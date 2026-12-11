"""Fail-closed harness tests, not compiler or program execution qualification."""
from contextlib import nullcontext, redirect_stdout
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'compiler/selfhost'))
import verify_sh38_programs as programs


class ProgramHarnessTests(unittest.TestCase):
    def test_exact_seven_maintained_sources_exist(self):
        value = programs.contract()
        self.assertEqual(tuple(value['acceptance_programs']), programs.EXPECTED)
        for name in programs.EXPECTED:
            for filename in ('main.p', 'openc.project.json', 'README.md'):
                path = ROOT / 'programs' / name / filename
                self.assertTrue(path.is_file() and path.stat().st_size, str(path))

    def test_multisource_closure_and_canonical_paths(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            source = directory / 'task.p'
            source.write_text('import system.http; import system.task;')
            identities = programs.source_manifest(directory, source, source.read_text(), True)
            project = json.loads((directory / 'openc.project.json').read_text())
            self.assertEqual(len(project['modules']['system.http']), 2)
            self.assertEqual(len(project['modules']['system.task']), 1)
            self.assertTrue(all('\\' not in path for paths in project['modules'].values() for path in paths))
            self.assertIn('standard_library/system.http/source/server.p', identities)
            self.assertIn('standard_library/system.task/source/task.p', identities)

    def test_default_manifest_requires_embedded_library_sources(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            source = directory / 'task.p'
            source.write_text('import system.http;')
            programs.source_manifest(directory, source, source.read_text(), False)
            project = json.loads((directory / 'openc.project.json').read_text())
            self.assertTrue(all(path.startswith('@openc/') for name, paths in project['modules'].items()
                                if name != 'app.script' for path in paths))

    def test_unknown_dependency_does_not_disappear(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            source = directory / 'task.p'
            source.write_text('import system.nonexistent;')
            with self.assertRaisesRegex(ValueError, 'Unregistered public dependency'):
                programs.source_manifest(directory, source, source.read_text(), True)

    def test_zero_exit_without_native_artifact_is_not_success(self):
        with tempfile.TemporaryDirectory() as temporary:
            with patch.object(programs, 'observe', return_value=({'exit_code': 0}, b'', b'')):
                with self.assertRaisesRegex(AssertionError, 'Native-script build failed'):
                    programs.prepare(Path('not-executed.exe'), Path(temporary), 'missing-artifact',
                                     'i32 main(){return 0;}', 'native-script', True)

    def test_missing_programs_fail_the_whole_suite_in_each_mode(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            executable = root / 'not-executed.exe'
            executable.write_bytes(b'unit-test identity, never executed')
            for script in (False, True):
                with (patch.object(programs, 'ROOT', root), patch.object(programs, 'oracle',
                        side_effect=lambda *arguments: nullcontext('http://127.0.0.1:1')),
                        patch.object(programs, 'observe', side_effect=AssertionError('unit test forbids execution')),
                        redirect_stdout(io.StringIO())):
                    result = programs.verify(executable, root / ('script' if script else 'native'), script)
                self.assertEqual(result['status'], 'FAIL')
                self.assertFalse(result['partial'])
                self.assertEqual(result['coverage'], [])
                self.assertEqual([row['name'] for row in result['programs']], list(programs.EXPECTED))
                self.assertTrue(all(row['status'] == 'FAIL' for row in result['programs']))
                identities = [row['id'] for row in result['cases']]
                self.assertEqual(len(identities), len(set(identities)))
                self.assertTrue(result['errors'])

    def test_document_mode_cases_include_real_confirmation_barriers(self):
        cases = []
        programs.document_modes('SH38_LIVE_DOCUMENT', lambda *arguments, **options: cases.append((arguments, options)))
        names = [arguments[1] for arguments, _options in cases]
        self.assertEqual(len(names), len(set(names)))
        self.assertIn('json-transaction-undo-stale', names)
        self.assertIn('json-invalid', names)
        self.assertIn('checked-conflict', names)
        self.assertIn('checked-deleted', names)
        self.assertIn('checked-no-confirmation', names)
        for arguments, options in cases:
            if arguments[1] in ('checked-save', 'checked-conflict', 'checked-deleted'):
                self.assertTrue(options['prompt'])
                self.assertTrue(callable(options['before_input']))

    def test_download_cancellation_cases_require_pre_and_partial_write_paths(self):
        cases = []
        programs.download_cancellation_cases({}, lambda *arguments, **options: cases.append((arguments, options)))
        self.assertEqual([arguments[1] for arguments, _options in cases],
                         ['missing-event-name', 'empty-event-name', 'duplicate-http', 'duplicate-event',
                          'missing-named-event', 'oversize-event-name',
                          'pre-cancel-new', 'pre-cancel-existing', 'during-cancel-new', 'during-cancel-existing',
                          'cancel-signal-public-contract'])
        self.assertTrue(all('execute' not in options and options['code'] in (2, 3) for _arguments, options in cases[:6]))
        self.assertTrue(all(callable(options['execute']) for _arguments, options in cases[6:]))


if __name__ == '__main__':
    unittest.main()
