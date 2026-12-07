"""Portable bundle-policy tests: no signing, Xcode, or executable launch."""
import base64
import importlib.util
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('release_app', Path(__file__).with_name('verify-release-app.py'))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class BundlePolicyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.app = Path(self.tmp.name) / 'Fixture with spaces.app'
        executable = self.app / 'Contents/MacOS/Remy'
        executable.parent.mkdir(parents=True)
        executable.write_bytes(b'fixture')
        executable.chmod(0o755)
        self.info = dict(CFBundleIdentifier='io.github.brysonjl.remy', CFBundleExecutable='Remy',
                         CFBundleShortVersionString='0.1.0', CFBundleVersion='1',
                         SUEnableAutomaticChecks=False, SUAutomaticallyUpdate=False,
                         SUAllowsAutomaticUpdates=False)
        self.write_info()
        self.file = patch.object(module.subprocess, 'check_output', side_effect=lambda args, **kwargs: 'Mach-O fixture' if Path(args[-1]).name != 'Info.plist' else 'XML plist').start()
        self.lipo = patch.object(module.subprocess, 'run').start()
        self.addCleanup(patch.stopall)

    def write_info(self):
        (self.app / 'Contents/Info.plist').write_bytes(plistlib.dumps(self.info))

    def test_valid_manual_arm_bundle(self):
        self.assertEqual(module.verify(self.app, '0.1.0', '1'), 1)
        self.assertTrue(all(call.kwargs['check'] for call in self.lipo.call_args_list))

    def signing_output(self, *, details=None, entitlements=None):
        details = details if details is not None else 'TeamIdentifier=TESTTEAMID\nAuthority=Developer ID Application: Fixture\nCodeDirectory flags=0x10000(runtime)\n'
        entitlements = entitlements if entitlements is not None else {'com.apple.security.device.audio-input': True}
        def output(args, **kwargs):
            if args[0] == 'codesign':
                return plistlib.dumps(entitlements) if '--entitlements' in args else details
            return 'XML plist' if Path(args[-1]).name == 'Info.plist' else 'Mach-O fixture'
        self.file.side_effect = output

    def test_distribution_signing_policy(self):
        self.signing_output()
        self.assertEqual(module.verify(self.app, '0.1.0', '1', 'TESTTEAMID'), 1)

    def test_bad_signing_policy(self):
        cases = [
            ({'details': 'TeamIdentifier=WRONG\nAuthority=Developer ID Application: Fixture\n(runtime)\n'}, 'identity/team'),
            ({'details': 'TeamIdentifier=TESTTEAMID\nAuthority=Developer ID Application: Fixture\n'}, 'runtime'),
            ({'entitlements': {'com.apple.security.get-task-allow': True}}, 'Debug entitlement'),
            ({'entitlements': {'com.apple.security.automation.apple-events': True}}, 'automation entitlement'),
        ]
        for parameters, reason in cases:
            with self.subTest(reason=reason):
                self.signing_output(**parameters)
                with self.assertRaisesRegex(ValueError, reason):
                    module.verify(self.app, '0.1.0', '1', 'TESTTEAMID')

    def test_wrong_identity(self):
        self.info['CFBundleIdentifier'] = 'upstream.product'
        self.write_info()
        with self.assertRaisesRegex(ValueError, 'identity'):
            module.verify(self.app)

    def test_wrong_version(self):
        with self.assertRaisesRegex(ValueError, 'version/build'):
            module.verify(self.app, '0.2.0', '1')

    def test_update_feed_or_key_rejected(self):
        for key in ('SUFeedURL', 'SUPublicEDKey', 'SUPublicDSAKey'):
            with self.subTest(key=key):
                self.info[key] = 'fixture'
                self.write_info()
                with self.assertRaisesRegex(ValueError, 'Updater trust'):
                    module.verify(self.app)
                del self.info[key]

    def test_automatic_or_unspecified_updates_rejected(self):
        for key in ('SUAutomaticallyUpdate', 'SUAllowsAutomaticUpdates'):
            for value in (True, None):
                with self.subTest(key=key, value=value):
                    self.info[key] = value
                    if value is None:
                        del self.info[key]
                    self.write_info()
                    with self.assertRaisesRegex(ValueError, 'Automatic updates'):
                        module.verify(self.app)
                    self.info[key] = False

    def sparkle_bundle(self, helper_details=None):
        self.info.update(SUFeedURL=module.FEED_URL, SUPublicEDKey=base64.b64encode(bytes(32)).decode())
        self.write_info()
        framework = self.app / module.SPARKLE_FRAMEWORK
        for relative in (module.SPARKLE_FRAMEWORK, *(f'{module.SPARKLE_FRAMEWORK}/Versions/B/{h}' for h in module.SPARKLE_HELPERS)):
            (self.app / relative).mkdir(parents=True, exist_ok=True) if relative != f'{module.SPARKLE_FRAMEWORK}/Versions/B/Autoupdate' else None
        (framework / 'Versions/B/Autoupdate').write_bytes(b'fixture')
        good = 'TeamIdentifier=TESTTEAMID\nAuthority=Developer ID Application: Fixture\nCodeDirectory flags=0x10000(runtime)\n'
        def output(args, **kwargs):
            if args[0] == 'codesign':
                if '--entitlements' in args:
                    return plistlib.dumps({'com.apple.security.device.audio-input': True})
                return (helper_details or {}).get(Path(args[-1]).name, good)
            return 'XML plist' if Path(args[-1]).name == 'Info.plist' else 'Mach-O fixture'
        self.file.side_effect = output

    def test_valid_sparkle_bundle(self):
        self.sparkle_bundle()
        module.verify(self.app, '0.1.0', '1', 'TESTTEAMID', 'sparkle')

    def test_sparkle_bad_trust_configuration(self):
        cases = [
            ({'SUFeedURL': 'http://brysonjl.github.io/remy/appcast.xml'}, 'feed URL'),
            ({'SUFeedURL': 'https://example.com/appcast.xml'}, 'feed URL'),
            ({'SUPublicEDKey': base64.b64encode(bytes(31)).decode()}, 'EdDSA key'),
            ({'SUPublicEDKey': 'not base64!'}, 'EdDSA key'),
            ({'SUPublicDSAKey': 'dsa'}, 'DSA'),
            ({'SUAutomaticallyUpdate': True}, 'Automatic updates'),
            ({'SUEnableAutomaticChecks': True}, 'Automatic updates'),
            ({'SUAllowsAutomaticUpdates': True}, 'Automatic updates'),
        ]
        for change, reason in cases:
            with self.subTest(change=change):
                self.info.update(SUEnableAutomaticChecks=False, SUAutomaticallyUpdate=False, SUAllowsAutomaticUpdates=False)
                self.info.pop('SUPublicDSAKey', None)
                self.sparkle_bundle()
                self.info.update(change)
                self.write_info()
                with self.assertRaisesRegex(ValueError, reason):
                    module.verify(self.app, policy='sparkle')

    def test_half_configured_feed_rejected_under_both_policies(self):
        self.info['SUFeedURL'] = module.FEED_URL
        self.write_info()
        for policy in ('manual', 'sparkle'):
            with self.subTest(policy=policy), self.assertRaises(ValueError):
                module.verify(self.app, policy=policy)

    def test_manual_policy_rejects_configured_bundle(self):
        self.sparkle_bundle()
        with self.assertRaisesRegex(ValueError, 'Updater trust'):
            module.verify(self.app)

    def test_sparkle_policy_rejects_unconfigured_bundle(self):
        with self.assertRaisesRegex(ValueError, 'feed URL'):
            module.verify(self.app, policy='sparkle')

    def test_unknown_policy_rejected(self):
        with self.assertRaisesRegex(ValueError, 'policy'):
            module.verify(self.app, policy='automatic')

    def test_sparkle_helper_signed_by_wrong_team_or_without_runtime(self):
        cases = [
            ('TeamIdentifier=WRONG\nAuthority=Developer ID Application: Fixture\n(runtime)\n', 'different team'),
            ('TeamIdentifier=TESTTEAMID\nAuthority=Developer ID Application: Fixture\n', 'Hardened runtime'),
        ]
        for name in ('Sparkle.framework', 'Autoupdate', 'Updater.app', 'Downloader.xpc', 'Installer.xpc'):
            for details, reason in cases:
                with self.subTest(helper=name, reason=reason):
                    self.sparkle_bundle({name: details})
                    with self.assertRaisesRegex(ValueError, reason):
                        module.verify(self.app, '0.1.0', '1', 'TESTTEAMID', 'sparkle')

    def test_missing_sparkle_helper_rejected(self):
        self.sparkle_bundle()
        (self.app / module.SPARKLE_FRAMEWORK / 'Versions/B/Autoupdate').unlink()
        with self.assertRaisesRegex(ValueError, 'Missing Sparkle'):
            module.verify(self.app, '0.1.0', '1', 'TESTTEAMID', 'sparkle')

    def test_missing_main(self):
        (self.app / 'Contents/MacOS/Remy').unlink()
        with self.assertRaisesRegex(ValueError, 'main executable'):
            module.verify(self.app)

    def test_executable_filename_cannot_escape_bundle(self):
        for value in ('../Remy', '/tmp/Remy', '.', 'folder\\Remy'):
            with self.subTest(value=value):
                self.info['CFBundleExecutable'] = value
                self.write_info()
                with self.assertRaisesRegex(ValueError, 'bundle-local'):
                    module.verify(self.app)

    def test_main_requires_executable_permission(self):
        (self.app / 'Contents/MacOS/Remy').chmod(0o644)
        with self.assertRaisesRegex(ValueError, 'executable permission'):
            module.verify(self.app)

    def test_non_macho_main(self):
        self.file.side_effect = None
        self.file.return_value = 'text'
        with self.assertRaisesRegex(ValueError, 'not Mach-O'):
            module.verify(self.app)

    def test_nested_intel_only_binary_rejected(self):
        helper = self.app / 'Contents/Frameworks/Helper'
        helper.parent.mkdir()
        helper.write_bytes(b'fixture')
        def lipo(arguments, **kwargs):
            if arguments[2] == str(helper):
                raise subprocess.CalledProcessError(1, arguments)
        self.lipo.side_effect = lipo
        with self.assertRaises(subprocess.CalledProcessError):
            module.verify(self.app)


if __name__ == '__main__':
    unittest.main()
