"""Reject stale signatures, missing contracts and falsely claimed test coverage."""
import hashlib
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'scripts'))
from generate_sh37_contracts import generate
sys.path.insert(0, str(ROOT/'compiler/selfhost'))
from verify_sh28_core_differential import raw, unraw, spool_raw_observations, raw_observations_intact
from verify_sh28_core_differential import load_cases
from verify_sh28_eval_hosted import approved_system32_catalog
from verify_sh37_libraries import CASES, PREFIX


class ContractTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        paths = ['docs/sh37/library_contracts.json', 'standard_library/openc.project.json']
        for module in ('file', 'io', 'memory', 'path', 'process', 'text'):
            paths.extend(['standard_library/system.'+module+'/README.md',
                          'standard_library/system.'+module+'/source/'+module+'.p'])
        for relative in paths:
            destination = self.root/relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT/relative, destination)

    def test_inventory_and_honest_claims(self):
        coverage = json.loads(generate(self.root)['docs/reference/HOSTED_CONTRACT_COVERAGE.json'])
        self.assertEqual(coverage['counts'], {'functions': 77, 'resources': 3, 'structs': 1, 'fields': 11})
        rows = coverage.get('entries', coverage.get('apis', []))
        self.assertEqual(len(rows), 92)
        added = {row['api_id'] for row in rows if row['api_id'] in {'system.file.copy', 'system.file.temporary'}}
        self.assertEqual(added, {'system.file.copy', 'system.file.temporary'})
        self.assertTrue(all(row['execution_verified'] is False for row in rows))
        self.assertTrue(all('runtime_' not in row['api_id'] for row in rows))

    def test_changed_signature_is_rejected(self):
        path = self.root/'docs/sh37/library_contracts.json'
        document = json.loads(path.read_text(encoding='utf-8'))
        document['system.memory'][0]['signature'] = document['system.memory'][0]['signature'].replace('usize index', 'u32 index')
        path.write_text(json.dumps(document), encoding='utf-8')
        with self.assertRaisesRegex(ValueError, 'signature differs'):
            generate(self.root)

    def test_retained_contract_inventory_is_separate_from_extensions(self):
        path = self.root/'standard_library/openc.project.json'
        project = json.loads(path.read_text(encoding='utf-8'))
        project['modules']['system.future'] = ['system.future/source/future.p']
        path.write_text(json.dumps(project), encoding='utf-8')
        coverage = json.loads(generate(self.root)['docs/reference/HOSTED_CONTRACT_COVERAGE.json'])
        self.assertEqual(len(coverage['entries']), 92)
        del project['modules']['system.io']
        path.write_text(json.dumps(project), encoding='utf-8')
        with self.assertRaisesRegex(ValueError, 'baseline module registration'):
            generate(self.root)

    def test_missing_public_contract_is_rejected(self):
        path = self.root/'standard_library/system.text/source/text.p'
        path.write_text(path.read_text(encoding='utf-8')+'\nexport i32 undocumented() { return 1; }\n', encoding='utf-8')
        with self.assertRaisesRegex(ValueError, 'Missing authored contract'):
            generate(self.root)

    def test_source_change_updates_identity(self):
        before = generate(self.root)['docs/reference/HOSTED_CONTRACT_COVERAGE.json']
        path = self.root/'standard_library/system.text/source/text.p'
        path.write_text(path.read_text(encoding='utf-8')+'\n', encoding='utf-8')
        after = generate(self.root)['docs/reference/HOSTED_CONTRACT_COVERAGE.json']
        self.assertNotEqual(before, after)

    def test_exact_raw_evidence_is_externalized_and_verified(self):
        payload = '世界🙂'.encode()*4096
        record = spool_raw_observations({'stdout': raw(payload)}, self.root/'raw')
        self.assertNotIn('base64', record['stdout'])
        self.assertEqual(unraw(record, 'stdout'), payload)
        self.assertTrue(raw_observations_intact(record))
        Path(record['stdout']['artifact']['path']).write_bytes(b'tampered')
        self.assertFalse(raw_observations_intact(record))
        with self.assertRaisesRegex(ValueError, 'identity changed'):
            unraw(record, 'stdout')

    def test_large_raw_evidence_is_not_duplicated_before_spooling(self):
        payload = b'bounded evidence'*4096
        with patch('verify_sh28_core_differential.RAW_DIRECTORY', self.root/'raw'):
            record = {'stdout': raw(payload)}
        self.assertNotIn('base64', record['stdout'])
        self.assertEqual(unraw(record, 'stdout'), payload)

    def test_public_core_cases_observe_the_real_library_graph(self):
        cases, sessions = load_cases()
        public = [case for case in cases if case['id'].startswith('sh37/')]
        self.assertEqual(len(public), 17)
        required = {'file-copy-atomic-path', 'file-temporary-owned-roundtrip'}
        self.assertTrue({'sh37/' + name for name in required}.issubset({case['id'] for case in public}))
        for name, body, stdin, expected in CASES:
            if name in required:
                path = ROOT / 'tests/sh28_core_differential' / ('sh37_' + name + '.p')
                self.assertEqual(path.read_bytes(), (PREFIX + '\ni32 main() {\n' + body + '\nreturn 0;\n}\n').encode('utf-8'))
        self.assertTrue(all(case.get('required_libraries') is True for case in public))

    def catalog_fixture(self, rows, count=None):
        count = len(rows) if count is None else count
        source = 'usize sh38_system_count() { return ' + str(count) + '; }\n'
        for index, name, arity in rows:
            source += 'if index == ' + str(index) + ' { return Sh38SystemApi{library = "kernel32.dll", name = "' + name + '", arity = ' + str(arity) + '}; }\n'
        path = self.root / 'sh38_system.p'
        path.write_text(source, encoding='utf-8')
        return path

    def test_catalog_accepts_bound_source_and_eight_argument_boundary(self):
        path = self.catalog_fixture([(0, 'First', 0), (1, 'Second', 8)])
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        entries, metadata = approved_system32_catalog(path, digest)
        self.assertEqual(entries['Second'], {'id': 1, 'library': 'kernel32.dll', 'arity': 8})
        self.assertEqual(metadata['sha256'], digest)
        self.assertEqual(metadata['maximum_scalar_arity'], 8)
        self.assertEqual(metadata['cache_end'], 160)

    def test_catalog_rejects_incomplete_entries(self):
        path = self.catalog_fixture([(0, 'First', 1)], count=2)
        with self.assertRaisesRegex(ValueError, 'incomplete'):
            approved_system32_catalog(path)

    def test_catalog_rejects_duplicate_ids(self):
        path = self.catalog_fixture([(0, 'First', 1), (0, 'Second', 1)])
        with self.assertRaisesRegex(ValueError, 'incomplete'):
            approved_system32_catalog(path)

    def test_catalog_rejects_duplicate_names(self):
        path = self.catalog_fixture([(0, 'Same', 1), (1, 'Same', 2)])
        with self.assertRaisesRegex(ValueError, 'duplicate names'):
            approved_system32_catalog(path)

    def test_catalog_rejects_cache_overflow(self):
        path = self.catalog_fixture([(index, 'Api' + str(index), 2) for index in range(47)])
        with self.assertRaisesRegex(ValueError, 'runtime cache'):
            approved_system32_catalog(path)

    def test_catalog_rejects_out_of_thunk_arities(self):
        for arity in (-1, 9, 16, 255):
            with self.subTest(arity=arity):
                path = self.catalog_fixture([(0, 'Invalid', arity)])
                with self.assertRaisesRegex(ValueError, 'eight-argument'):
                    approved_system32_catalog(path)

    def test_catalog_rejects_source_sha_mismatch(self):
        path = self.catalog_fixture([(0, 'First', 1)])
        with self.assertRaisesRegex(ValueError, 'source SHA'):
            approved_system32_catalog(path, '0' * 64)
        with self.assertRaisesRegex(ValueError, 'source SHA'):
            approved_system32_catalog(path, 'not-a-digest')

    def test_catalog_detects_source_change_after_freeze(self):
        path = self.catalog_fixture([(0, 'First', 1)])
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        path.write_bytes(path.read_bytes() + b'\n')
        with self.assertRaisesRegex(ValueError, 'source SHA'):
            approved_system32_catalog(path, digest)

    def test_compiler_inputs_fit_the_cache_source_bound(self):
        project_path = ROOT/'compiler/selfhost/openc.project.json'
        project = json.loads(project_path.read_text(encoding='utf-8'))
        for paths in project['modules'].values():
            for name in paths:
                self.assertLessEqual((project_path.parent/name).stat().st_size, 131072, name)


if __name__ == '__main__':
    unittest.main()
