"""Read-only contract checks; generated outputs are written only into temporary roots."""
import copy
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
import generate_sh38_contracts as contracts


class ContractGenerationTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='openc-sh38-contracts-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        paths = ['standard_library/openc.project.json', contracts.SPEC]
        for module in contracts.MODULES:
            paths.extend(str(path.relative_to(ROOT)) for path in (ROOT / 'standard_library' / module).rglob('*')
                         if path.is_file() and (path.suffix == '.p' or path.name == 'README.md'))
        for relative in paths:
            destination = self.root / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / relative, destination)

    def spec(self):
        return json.loads((self.root / contracts.SPEC).read_text(encoding='utf-8'))

    def write_spec(self, value):
        (self.root / contracts.SPEC).write_text(json.dumps(value), encoding='utf-8')

    def test_complete_source_and_field_inventory_without_execution_claims(self):
        outputs = contracts.generate(self.root)
        metadata = json.loads(outputs['docs/sh38/generated/API_CONTRACT_COVERAGE.json'])
        self.assertEqual(metadata['reading_order'][0], 'docs/REFERENCE.md')
        self.assertEqual({row['module'] for row in metadata['entries']}, set(contracts.MODULES))
        self.assertFalse(metadata['execution_verified'])
        self.assertTrue(all(row['execution_verified'] is False and row['execution_evidence'] is None for row in metadata['entries']))
        self.assertTrue(any(row['api_id'] == 'system.http.respond' and row['source'].endswith('/server.p') for row in metadata['entries']))
        self.assertTrue(any(row['api_id'] == 'system.http.get' and row['source'].endswith('/http.p') for row in metadata['entries']))
        self.assertTrue(any(row['kind'] == 'field' and row['api_id'] == 'system.document.Document.revision' for row in metadata['entries']))
        self.assertEqual(len(metadata['entries']), len({row['api_id'] for row in metadata['entries']}))

    def test_generation_is_deterministic(self):
        self.assertEqual(contracts.generate(self.root), contracts.generate(self.root))

    def test_readme_anchor_outputs_reach_a_single_pass_fixed_point(self):
        outputs = contracts.generate(self.root)
        for relative, content in outputs.items():
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        self.assertEqual(outputs, contracts.generate(self.root))
        readme = (self.root / 'standard_library/system.binary/README.md').read_text(encoding='utf-8')
        self.assertIn('<a id="system.binary.Header"></a>', readme)
        self.assertIn('<a id="system.binary.Header.machine"></a>', readme)
        self.assertIn('<a id="system.binary.read-u16"></a>', readme)

    def test_generated_anchors_cannot_replace_missing_authored_docs(self):
        for relative, content in contracts.generate(self.root).items():
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        path = self.root / 'standard_library/system.numeric/README.md'
        value = path.read_text().replace('export status parse_f64(text value, out f64 result);', 'removed signature', 1)
        path.write_text(value)
        with self.assertRaisesRegex(ValueError, 'Missing source signature'):
            contracts.generate(self.root)

    def test_missing_multisource_membership_is_rejected(self):
        path = self.root / 'standard_library/openc.project.json'
        project = json.loads(path.read_text())
        project['modules']['system.http'].pop()
        path.write_text(json.dumps(project))
        with self.assertRaisesRegex(ValueError, 'multi-source'):
            contracts.generate(self.root)

    def test_unknown_export_requires_authored_contract(self):
        path = self.root / 'standard_library/system.numeric/source/numeric.p'
        path.write_text(path.read_text() + '\nexport usize undocumented() { return 0; }\n')
        with self.assertRaisesRegex(ValueError, 'unreviewed declaration'):
            contracts.generate(self.root)

    def test_changed_signature_rejected(self):
        path = self.root / 'standard_library/system.numeric/source/numeric.p'
        path.write_text(path.read_text().replace('export status parse_f64(text value,', 'export status parse_f64(text altered,', 1))
        with self.assertRaisesRegex(ValueError, 'Signature drift'):
            contracts.generate(self.root)

    def test_changed_field_rejected(self):
        path = self.root / 'standard_library/system.http/source/http.p'
        path.write_text(path.read_text().replace('u32 timeout_ms;', 'u64 timeout_ms;', 1))
        with self.assertRaisesRegex(ValueError, 'Signature drift'):
            contracts.generate(self.root)

    def test_missing_field_contract_rejected(self):
        spec = self.spec()
        entry = next(row for row in spec['modules']['system.document']['declarations'] if row['name'] == 'Document')
        entry['fields'].pop()
        self.write_spec(spec)
        with self.assertRaisesRegex(ValueError, 'Field drift'):
            contracts.generate(self.root)

    def test_missing_readme_section_rejected(self):
        path = self.root / 'standard_library/system.numeric/README.md'
        path.write_text(path.read_text().replace('## Parsing', '## Removed'))
        with self.assertRaisesRegex(ValueError, 'Missing detailed README'):
            contracts.generate(self.root)

    def test_missing_documented_signature_rejected(self):
        path = self.root / 'standard_library/system.numeric/README.md'
        path.write_text(path.read_text().replace('export status parse_f64(text value, out f64 result);', 'removed signature'))
        with self.assertRaisesRegex(ValueError, 'Missing source signature'):
            contracts.generate(self.root)

    def test_private_provider_not_promoted_to_public_api(self):
        path = self.root / 'standard_library/system.numeric/source/numeric.p'
        path.write_text(path.read_text() + '\nexternal(c, "DoNotExpose") void private_provider();\n')
        metadata = json.loads(contracts.generate(self.root)['docs/sh38/generated/API_CONTRACT_COVERAGE.json'])
        self.assertFalse(any('private_provider' in row['api_id'] for row in metadata['entries']))

    def test_reference_order_and_family_bounds_cannot_drift(self):
        original = self.spec()
        for altered in ('order', 'bound'):
            spec = copy.deepcopy(original)
            if altered == 'order':
                spec['reading_order'].reverse()
            else:
                spec['compiler_families'][0]['maximum_arguments'] = 999
            self.write_spec(spec)
            with self.assertRaises(ValueError):
                contracts.generate(self.root)

    def test_check_is_read_only_and_rejects_stale_generated_metadata(self):
        for relative, content in contracts.generate(self.root).items():
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        invocation = [sys.executable, str(ROOT / 'scripts/generate_sh38_contracts.py'), '--root', str(self.root), '--check']
        result = subprocess.run(invocation, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        path = self.root / 'docs/sh38/generated/API_REFERENCE.md'
        path.write_text('stale')
        result = subprocess.run(invocation, capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(path.read_text(), 'stale')


if __name__ == '__main__':
    unittest.main()
