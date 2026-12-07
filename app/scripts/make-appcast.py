#!/usr/bin/env python3
"""Write the single-item Sparkle appcast for one signed release ZIP. Never uploads anything."""
import argparse
import base64
import binascii
import datetime
import email.utils
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

SPARKLE_NS = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
FEED_URL = 'https://brysonjl.github.io/remy/appcast.xml'
RELEASES = 'https://github.com/brysonjl/remy/releases'


def build(version, build_number, zip_path, signature, expected_length=None, now=None):
    if not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', version) or not re.fullmatch(r'[1-9][0-9]*', build_number):
        raise ValueError('Use numeric major.minor.patch and a positive build number')
    try:
        valid = len(base64.b64decode(signature, validate=True)) == 64
    except binascii.Error:
        valid = False
    if not valid:
        raise ValueError('Signature must be base64 of 64 bytes')
    zip_path = Path(zip_path)
    name = f'Remy-{version}-arm64.zip'
    if zip_path.name != name or not zip_path.is_file():
        raise ValueError(f'Expected an existing {name}')
    length = zip_path.stat().st_size
    if expected_length is not None and str(expected_length) != str(length):
        raise ValueError('sign_update length does not match the ZIP size')
    ET.register_namespace('sparkle', SPARKLE_NS)
    q = lambda tag: f'{{{SPARKLE_NS}}}{tag}'
    rss = ET.Element('rss', version='2.0')
    channel = ET.SubElement(rss, 'channel')
    ET.SubElement(channel, 'title').text = 'Remy'
    ET.SubElement(channel, 'link').text = FEED_URL
    item = ET.SubElement(channel, 'item')
    ET.SubElement(item, 'title').text = f'Remy {version}'
    ET.SubElement(item, q('version')).text = build_number
    ET.SubElement(item, q('shortVersionString')).text = version
    ET.SubElement(item, q('minimumSystemVersion')).text = '14.0'
    ET.SubElement(item, q('releaseNotesLink')).text = f'{RELEASES}/tag/v{version}'
    now = now or datetime.datetime.now(datetime.timezone.utc)
    ET.SubElement(item, 'pubDate').text = email.utils.format_datetime(now)
    ET.SubElement(item, 'enclosure', {
        'url': f'{RELEASES}/download/v{version}/{name}', 'length': str(length),
        'type': 'application/octet-stream', q('edSignature'): signature})
    ET.indent(rss)
    return ET.tostring(rss, encoding='unicode', xml_declaration=True) + '\n'


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    for argument in ('version', 'build', 'zip', 'signature', 'output'):
        parser.add_argument(argument)
    parser.add_argument('--length', help='length reported by sign_update, cross-checked against the ZIP')
    args = parser.parse_args(argv)
    try:
        Path(args.output).write_text(build(args.version, args.build, args.zip, args.signature, args.length))
    except (ValueError, OSError) as error:
        sys.exit(f'Appcast rejected: {error}')


if __name__ == '__main__':
    main(sys.argv[1:])
