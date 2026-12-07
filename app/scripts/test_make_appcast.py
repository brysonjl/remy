"""Appcast generation tests: no network, signing keys, or Sparkle tools."""
import base64
import datetime
import importlib.util
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

spec = importlib.util.spec_from_file_location('make_appcast', Path(__file__).with_name('make-appcast.py'))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

NS = {'s': module.SPARKLE_NS}
SIGNATURE = base64.b64encode(bytes(range(64))).decode()


class AppcastTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.zip = Path(tmp.name) / 'Remy-0.2.0-arm64.zip'
        self.zip.write_bytes(b'fixture archive')

    def make(self, version='0.2.0', build='7', signature=SIGNATURE, length=None, zip_path=None):
        now = datetime.datetime(2026, 1, 2, 3, 4, 5, tzinfo=datetime.timezone.utc)
        return module.build(version, build, zip_path or self.zip, signature, length, now)

    def test_every_field(self):
        root = ET.fromstring(self.make(length='15'))
        items = root.findall('./channel/item')
        self.assertEqual(len(items), 1)
        item = items[0]
        self.assertEqual(item.findtext('title'), 'Remy 0.2.0')
        self.assertEqual(item.findtext('s:version', namespaces=NS), '7')
        self.assertEqual(item.findtext('s:shortVersionString', namespaces=NS), '0.2.0')
        self.assertEqual(item.findtext('s:minimumSystemVersion', namespaces=NS), '14.0')
        self.assertEqual(item.findtext('s:releaseNotesLink', namespaces=NS), 'https://github.com/brysonjl/remy/releases/tag/v0.2.0')
        self.assertEqual(item.findtext('pubDate'), 'Fri, 02 Jan 2026 03:04:05 +0000')
        enclosure = item.find('enclosure')
        self.assertEqual(enclosure.get('url'), 'https://github.com/brysonjl/remy/releases/download/v0.2.0/Remy-0.2.0-arm64.zip')
        self.assertEqual(enclosure.get('length'), str(len(b'fixture archive')))
        self.assertEqual(enclosure.get('type'), 'application/octet-stream')
        self.assertEqual(enclosure.get(f'{{{module.SPARKLE_NS}}}edSignature'), SIGNATURE)

    def test_rejects_bad_input(self):
        cases = [
            dict(version='0.2'), dict(version='0.2.0-beta'), dict(version='0.2.0<'), dict(build='0'), dict(build='x'),
            dict(signature='not base64!'), dict(signature=base64.b64encode(b'short').decode()), dict(signature=''),
            dict(length='16'), dict(zip_path=self.zip.with_name('Remy-0.2.0-arm64.zip.missing')),
        ]
        for parameters in cases:
            with self.subTest(**{k: str(v) for k, v in parameters.items()}):
                with self.assertRaises(ValueError):
                    self.make(**parameters)

    def test_zip_name_must_match_version(self):
        with self.assertRaises(ValueError):
            self.make(version='0.3.0')


if __name__ == '__main__':
    unittest.main()
