"""Tests for the CI job selection; no Git or network access."""
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('ci_scope', Path(__file__).with_name('ci_scope.py'))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class ScopeTests(unittest.TestCase):
    def test_docs_only_skips_platform_jobs(self):
        files = ['CHANGELOG.md', 'docs/privacy.md', 'validation/results/2026-12-07-release-0.3.0/README.md',
                 'app/RELEASE.md', 'windows/docs/ARCHITECTURE.md', 'validation/foundation-checks/README.md']
        self.assertEqual(module.scope(files), (False, False))

    def test_bundled_or_tested_markdown_is_not_docs(self):
        for path in ('THIRD_PARTY_NOTICES.md', 'ATTRIBUTION.md', 'docs/third-party/Sparkle/LICENSE',
                     'docs/engineering/asset-provenance.md', 'app/Dictate AnywhereTests/Fixtures/README.md',
                     'validation/run-tests.sh', 'research/upstream/x/README.md'):
            with self.subTest(path=path):
                self.assertEqual(module.scope([path]), (True, False))

    def test_platform_changes(self):
        self.assertEqual(module.scope(['app/Dictate Anywhere/AppState.swift']), (True, False))
        self.assertEqual(module.scope(['validation/foundation-checks/check.py']), (True, False))
        self.assertEqual(module.scope(['windows/src/Remy.Core/Settings.cs']), (False, True))
        self.assertEqual(module.scope(['windows/licenses/H.NotifyIcon/LICENSE.md']), (False, True))
        self.assertEqual(module.scope(['docs/privacy.md', 'windows/src/x.cs', 'app/x.swift']), (True, True))

    def test_workflow_or_unknown_runs_everything(self):
        self.assertEqual(module.scope(['.github/workflows/validate.yml']), (True, True))
        self.assertEqual(module.scope(None), (True, True))

    def test_events_without_a_known_base_run_everything(self):
        self.assertIsNone(module.changed_files('workflow_dispatch', ''))
        self.assertIsNone(module.changed_files('push', '0' * 40))
        self.assertIsNone(module.changed_files('push', ''))


if __name__ == '__main__':
    unittest.main()
