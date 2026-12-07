#!/usr/bin/env python3
"""Validate the arm64 release bundle (manual or Sparkle update policy) without launching it."""
import base64
import binascii
import os
import plistlib
from pathlib import Path
import subprocess
import sys


def require(condition, message):
    if not condition:
        raise ValueError(message)


FEED_URL = 'https://brysonjl.github.io/remy/appcast.xml'
SPARKLE_FRAMEWORK = 'Contents/Frameworks/Sparkle.framework'
SPARKLE_HELPERS = ('Autoupdate', 'Updater.app', 'XPCServices/Downloader.xpc', 'XPCServices/Installer.xpc')


def valid_ed_key(value):
    try:
        return isinstance(value, str) and len(base64.b64decode(value, validate=True)) == 32
    except binascii.Error:
        return False


def check_signing(path, team):
    details = subprocess.check_output(['codesign', '-d', '--verbose=4', str(path)], stderr=subprocess.STDOUT, text=True)
    return details, f'TeamIdentifier={team}\n' in details


def verify(app, version=None, build=None, team=None, policy='manual'):
    require(policy in ('manual', 'sparkle'), 'Unknown update policy')
    app = Path(app)
    with (app / 'Contents/Info.plist').open('rb') as stream:
        info = plistlib.load(stream)
    require(info.get('CFBundleIdentifier') == 'io.github.brysonjl.remy', 'Wrong release bundle identity')
    if policy == 'manual':
        require(not any(info.get(key) for key in ('SUFeedURL', 'SUPublicEDKey', 'SUPublicDSAKey')), 'Updater trust must remain unconfigured')
    else:
        require(info.get('SUFeedURL') == FEED_URL, 'Sparkle feed URL must be the Remy appcast')
        require(valid_ed_key(info.get('SUPublicEDKey')), 'Sparkle public EdDSA key must be base64 of 32 bytes')
        require('SUPublicDSAKey' not in info, 'Legacy DSA key must not be configured')
    require(info.get('SUEnableAutomaticChecks') is False and info.get('SUAutomaticallyUpdate') is False
            and info.get('SUAllowsAutomaticUpdates') is False, 'Automatic updates must remain disabled')
    if version is not None:
        require(info.get('CFBundleShortVersionString') == version and str(info.get('CFBundleVersion')) == build, 'Packaged version/build differs from candidate')
    name = info['CFBundleExecutable']
    require(isinstance(name, str) and name not in ('', '.', '..') and '/' not in name and '\\' not in name,
            'Main executable must be a bundle-local filename')
    executable = app / 'Contents/MacOS' / name
    require(executable.is_file() and not executable.is_symlink(), 'Missing or linked main executable')
    require(os.access(executable, os.X_OK), 'Main executable has no executable permission')
    count = 0
    for path in app.rglob('*'):
        if path.is_symlink() or not path.is_file():
            continue
        description = subprocess.check_output(['/usr/bin/file', '-b', str(path)], text=True)
        if 'Mach-O' not in description:
            require(path != executable, 'Main executable is not Mach-O')
            continue
        subprocess.run(['xcrun', 'lipo', str(path), '-verify_arch', 'arm64'], check=True)
        count += 1
    require(count, 'No executable code found')
    if team is not None:
        details = subprocess.check_output(['codesign', '-d', '--verbose=4', str(app)], stderr=subprocess.STDOUT, text=True)
        require(f'TeamIdentifier={team}\n' in details and 'Authority=Developer ID Application:' in details,
                'Wrong distribution signing identity/team')
        require('(runtime)' in details, 'Hardened runtime missing')
        entitlements = plistlib.loads(subprocess.check_output(['codesign', '-d', '--entitlements', ':-', str(app)], stderr=subprocess.DEVNULL))
        require(not entitlements.get('com.apple.security.get-task-allow'), 'Debug entitlement in distributed app')
        require('com.apple.security.automation.apple-events' not in entitlements, 'Unexpected automation entitlement')
        if policy == 'sparkle':
            for relative in (SPARKLE_FRAMEWORK, *(f'{SPARKLE_FRAMEWORK}/Versions/B/{helper}' for helper in SPARKLE_HELPERS)):
                path = app / relative
                require(path.exists(), f'Missing Sparkle component: {relative}')
                details, same_team = check_signing(path, team)
                require(same_team, f'Sparkle component signed by a different team: {relative}')
                require('(runtime)' in details, f'Hardened runtime missing on Sparkle component: {relative}')
    return count


if __name__ == '__main__':
    try:
        count = verify(*sys.argv[1:])
        policy = sys.argv[5] if len(sys.argv) > 5 else 'manual'
        updater = 'disabled updater' if policy == 'manual' else 'opt-in Sparkle trust with automatic updates off'
        print(f'Verified release identity/version, {updater}, and arm64 in {count} bundle binaries.')
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f'Release bundle rejected: {error}')
