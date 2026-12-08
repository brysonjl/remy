#!/usr/bin/env python3
"""Decide which platform CI jobs a change needs. Prints GitHub step outputs.

Source checks always run. A platform job is skipped only when every changed
file is documentation that no build, test or bundle reads; anything unknown
runs both. Notices and provenance files are bundled into the app, so they are
not documentation here.
"""
import subprocess
import sys

DOC_PREFIXES = ('docs/', 'validation/results/', 'app/docs/', 'windows/docs/', '.github/ISSUE_TEMPLATE/')
NOT_DOC_PREFIXES = ('docs/third-party/', 'docs/engineering/asset-provenance.md')
DOC_FILES = {
    'README.md', 'CHANGELOG.md', 'SECURITY.md', 'CONTRIBUTING.md', 'CODE_OF_CONDUCT.md',
    '.github/pull_request_template.md',
    'app/README.md', 'app/RELEASE.md', 'app/AGENTS.md', 'app/CLAUDE.md',
    'windows/README.md', 'validation/README.md',
}


def is_doc(path):
    if path.startswith(NOT_DOC_PREFIXES):
        return False
    if path in DOC_FILES or path.startswith(DOC_PREFIXES):
        return True
    # Per-check READMEs, e.g. validation/foundation-checks/README.md.
    parts = path.split('/')
    return len(parts) == 3 and parts[0] == 'validation' and parts[2] == 'README.md'


def scope(files):
    """Return (mac, windows) for changed paths; None means unknown, so run all."""
    if files is None:
        return True, True
    mac = windows = False
    for path in files:
        if path.startswith('.github/workflows/'):
            mac = windows = True
        elif is_doc(path):
            continue
        elif path.startswith('windows/'):
            windows = True
        else:
            mac = True
    return mac, windows


def changed_files(event, before):
    if event == 'pull_request':
        # The checked-out merge commit's first parent is the base branch tip.
        base = 'HEAD^1'
    elif event == 'push' and before and before.strip('0'):
        base = before
    else:
        return None
    try:
        output = subprocess.check_output(['git', 'diff', '--name-only', '-z', base, 'HEAD'], stderr=subprocess.DEVNULL)
    except subprocess.CalledProcessError:
        return None  # e.g. the old head is unreachable after a force push
    return [name for name in output.decode().split('\0') if name]


if __name__ == '__main__':
    event = sys.argv[1] if len(sys.argv) > 1 else ''
    before = sys.argv[2] if len(sys.argv) > 2 else ''
    mac, windows = scope(changed_files(event, before))
    print(f'mac={str(mac).lower()}')
    print(f'windows={str(windows).lower()}')
