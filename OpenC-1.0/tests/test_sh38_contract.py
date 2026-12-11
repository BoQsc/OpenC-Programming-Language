"""Check SH-38 scaffolding honestly, without qualifying a compiler or network."""
import ast
import copy
from contextlib import redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
from types import SimpleNamespace
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'compiler/selfhost'))
import verify_sh38_final as final
import verify_sh38_scripting as scripting
from verify_sh28_final import Gate, run_gate
import bootstrap_sh28
sys.path.insert(0, str(ROOT / 'scripts'))
import refresh_reference


class DiagnosticProtocolTests(unittest.TestCase):
    def test_utility_batch_identities_are_unique(self):
        from verify_sh38_utilities import observation_id
        identities = [observation_id(mode, name, batch)
            for mode in ('native', 'script')
            for name in ('parse', 'format', 'vectors')
            for batch in (0, 4)]
        self.assertEqual(len(identities), len(set(identities)))
        self.assertEqual(observation_id('native', 'parse', 4), 'native:parse:4')

    def test_retained_diagnostic_unit_suite(self):
        command = "import sys,runpy;sys.path.insert(0,'compiler/selfhost');runpy.run_path('tests/sh28_core_differential/test_diagnostic_evidence.py',run_name='__main__')"
        result = subprocess.run([sys.executable, '-B', '-c', command], cwd=ROOT,
            capture_output=True, text=True, timeout=60,
            creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_retained_harness_memory_unit_suite(self):
        result = subprocess.run([sys.executable, '-B', str(ROOT / 'docs/sh38/test_harness_memory.py'), '-q'],
            cwd=ROOT, capture_output=True, text=True, timeout=60,
            creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


class ReferencePipelineTests(unittest.TestCase):
    def test_check_validates_packaging_hashes_without_refreshing(self):
        with patch.object(sys, 'argv', ['refresh_reference.py', '--check']), \
                patch.object(refresh_reference.subprocess, 'run', return_value=SimpleNamespace(returncode=0)) as invoked, \
                redirect_stdout(io.StringIO()):
            self.assertEqual(refresh_reference.main(), 0)
        commands = [call.args[0] for call in invoked.call_args_list]
        self.assertTrue(all('--check' in command for command in commands[:-1]))
        self.assertEqual(commands[-1], [sys.executable, '-B',
            str(ROOT / 'compiler/selfhost/verify_sh28_source_inventory.py'), '--root', str(ROOT), '--require-plan'])

    def test_check_rejects_stale_packaging_hashes(self):
        expected = len(refresh_reference.STAGES) + 1
        results = [SimpleNamespace(returncode=0)] * expected + [SimpleNamespace(returncode=1)]
        with patch.object(sys, 'argv', ['refresh_reference.py', '--check']), \
                patch.object(refresh_reference.subprocess, 'run', side_effect=results), \
                redirect_stdout(io.StringIO()), patch.object(sys, 'stderr', io.StringIO()) as errors:
            self.assertEqual(refresh_reference.main(), 1)
        self.assertIn('source inventory is stale', errors.getvalue())


class ProposalTests(unittest.TestCase):
    def test_lazy_prelude_inventory_matches_facade(self):
        source = (ROOT / 'standard_library/system.script/source/script.p').read_text(encoding='utf-8')
        exports = set(re.findall(r'^export\s+\w+\s+(\w+)\(', source, re.MULTILINE))
        admission = (ROOT / 'compiler/selfhost/source/sh38_prelude.p').read_text(encoding='utf-8')
        names = set(re.findall(r'name == "(\w+)"', admission))
        self.assertEqual(names, exports)

    def test_prelude_prefix_preserves_retained_symbol_positions(self):
        source = (ROOT / 'compiler/selfhost/source/sh38_script_build.p').read_text(encoding='utf-8')
        self.assertIn('if friendly_prelude { d_put(output, "import system.script;\\n"); }', source)
        self.assertIn('else { d_put(output, "' + ' ' * 21 + '\\n"); }', source)
        self.assertEqual(len('import system.script;\n'), len(' ' * 21 + '\n'))

    def test_packet_matches_template_and_honest_state(self):
        required = {path.name for path in (ROOT / 'proposals/TEMPLATE').iterdir()}
        self.assertTrue(required.issubset({path.name for path in final.PROPOSAL.iterdir()}))
        metadata = json.loads((final.PROPOSAL / 'metadata.json').read_text(encoding='utf-8'))
        self.assertIn(metadata['status'], {'draft', 'experimental', 'accepted'})
        self.assertIn(metadata['implementation_state'], {'implementation-in-progress', 'integrated-pending-qualification', 'integrated'})
        self.assertIn(metadata['evidence_state'], {'AUTHORED_NOT_QUALIFIED', 'INTEGRATED_NOT_QUALIFIED'})
        if metadata['implementation_state'] in {'integrated-pending-qualification', 'integrated'}:
            self.assertEqual(metadata['status'], 'accepted')
            self.assertEqual(metadata['evidence_state'], 'INTEGRATED_NOT_QUALIFIED')
        self.assertIs(metadata['qualified'], False)
        rules = json.loads((final.PROPOSAL / 'rule_patch.json').read_text(encoding='utf-8'))
        changed = rules['add'] + rules['rewrite']
        self.assertEqual(set(metadata['rule_ids']), {rule if isinstance(rule, str) else rule['id'] for rule in changed})
        self.assertEqual(rules['retire'], [])

    def test_fixed_limits_and_canonical_constructor(self):
        contract = final.load_contract()
        self.assertEqual(contract['hard_limit_bytes'], 12 * 1024 * 1024)
        self.assertEqual(contract['compiler_private_bytes'], 256 * 1024 * 1024)
        self.assertEqual(contract['compiler_working_set_bytes'], 64 * 1024 * 1024)
        self.assertEqual(contract['canonical_text_constructor'], 'text')
        self.assertEqual(contract['maximum_text_parts'], 256)
        self.assertEqual(contract['maximum_text_result_bytes'], 1024 * 1024)
        self.assertEqual(contract['native_script_arguments'], ['build', '--script'])
        self.assertEqual(contract['script_facade'], 'system.script')
        self.assertEqual(len(contract['acceptance_programs']), 7)
        self.assertEqual(len(set(contract['acceptance_programs'])), 7)

    def test_accepted_packet_keeps_existing_core_authority(self):
        metadata = json.loads((final.PROPOSAL / 'metadata.json').read_text(encoding='utf-8'))
        self.assertEqual(metadata['active_core_rule_count'], 466)
        self.assertEqual(metadata['core_grammar_production_count'], 174)
        self.assertEqual(metadata['grammar_productions'], [])
        self.assertEqual(set(metadata['rule_ids']), {'OPENC-LEX-TYPEQUALIFIER-001', 'OPENC-CALL-COUNT-001', 'OPENC-TEXT-CONVERT-001'})
        change = json.loads((ROOT / metadata['change_path'] / 'metadata.json').read_text(encoding='utf-8'))
        self.assertEqual(change['proposal_id'], metadata['id'])
        self.assertEqual(change['added_core_rules'], [])
        self.assertEqual(change['retired_core_rules'], [])
        self.assertEqual(change['added_grammar_productions'], [])
        self.assertIs(change['qualified'], False)

    def test_complete_retained_matrix_is_extended(self):
        compiler = Path('candidate.exe')
        output = Path('evidence')
        baseline = Path('baseline.exe')
        project = ROOT / 'compiler/selfhost/openc.project.json'
        retained = final.retained_matrix(compiler, output, baseline, project)
        selected = final.matrix(compiler, output, baseline, project)
        self.assertEqual(len(retained), 62)
        self.assertEqual(len(selected), 73)
        self.assertEqual([gate.name for gate in selected if not gate.name.startswith('sh38-')],
                         [gate.name for gate in retained if gate.name != 'native-retention'] + ['native-retention'])
        self.assertEqual(selected[-1].name, 'native-retention')
        for gate in retained:
            same = next(row for row in selected if row.name == gate.name)
            self.assertEqual(same.command, gate.command)
            self.assertEqual(same.private_mib, gate.private_mib)
            self.assertEqual(same.working_set_mib, gate.working_set_mib)

    def test_matrix_forwards_machine_specific_network_profile(self):
        profile = Path('frozen-machine/network-load-profile.json')
        gates = final.matrix(Path('candidate.exe'), Path('evidence'), Path('baseline.exe'),
                             ROOT / 'compiler/selfhost/openc.project.json', profile)
        network = next(gate for gate in gates if gate.name == 'sh38-network')
        self.assertEqual(network.command[-2:], ['--load-profile', str(profile)])
        self.assertEqual(len(gates), 73)

    def test_filesystem_is_an_independent_required_guarded_gate(self):
        output = Path('fresh-matrix')
        compiler = Path('candidate.exe')
        gates = final.matrix(compiler, output, Path('baseline.exe'),
            ROOT / 'compiler/selfhost/openc.project.json')
        gate = next(gate for gate in gates if gate.name == 'sh38-filesystem')
        self.assertEqual(gate.command, [sys.executable,
            str(ROOT / 'compiler/selfhost/verify_sh38_files.py'), '--executable', str(compiler),
            '--output', str(output / 'sh38-filesystem')])
        self.assertEqual(gate.report_glob, str(output / 'sh38-filesystem/report.json'))
        self.assertEqual((gate.private_mib, gate.working_set_mib), (256, 64))
        self.assertNotIn(gate.name, final.PARALLEL_FAST_GATES)

    def test_data_gate_uses_exact_frozen_bootstrap_project(self):
        project = Path('frozen-bootstrap/snapshot/openc.project.json')
        gates = final.matrix(Path('candidate.exe'), Path('evidence'), Path('baseline.exe'), project)
        data = next(gate for gate in gates if gate.name == 'sh38-data')
        self.assertEqual(data.command.count('--runtime-project'), 1)
        self.assertEqual(data.command[data.command.index('--runtime-project') + 1], str(project))
        self.assertNotIn(str(ROOT / 'compiler/selfhost/openc.project.json'), data.command)
        self.assertEqual(len(gates), 73)

    def test_coverage_moves_to_owning_tracks_without_dropping_obligations(self):
        groups = {group['name']: group for group in final.load_contract()['new_groups']}
        self.assertEqual(set(groups['sh38-data']['coverage']), {'text-builders', 'text-splitting', 'collections', 'json', 'limits-cleanup'})
        self.assertEqual(groups['sh38-tasks']['script'], 'verify_sh38_tasks.py')
        self.assertTrue({'process-streams', 'pipelines', 'timeouts-cancellation', 'limits-cleanup'}.issubset(groups['sh38-tasks']['coverage']))
        self.assertTrue({'numeric-roundtrip', 'time-deadlines', 'encoding-checksums'}.issubset(groups['sh38-utilities']['coverage']))
        self.assertEqual(groups['sh38-filesystem']['script'], 'verify_sh38_files.py')
        self.assertEqual(set(groups['sh38-filesystem']['coverage']), {'filesystem-copy', 'temporary-files', 'limits-cleanup'})
        self.assertIn('file-facades', groups['sh38-scripting']['coverage'])
        for name in ('sh38-programs-native', 'sh38-programs-script'):
            self.assertIn('paths-files', groups[name]['coverage'])
        previous_data_obligations = {'text-builders', 'collections', 'numeric-roundtrip', 'json',
                                     'paths-files', 'process-streams', 'time-deadlines', 'encoding-checksums', 'limits-cleanup'}
        coverage = {obligation for group in groups.values() for obligation in group['coverage']}
        self.assertTrue(previous_data_obligations.issubset(coverage))

    def test_missing_verifier_is_failure_not_skip(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            gate = Gate('missing', [sys.executable, str(output / 'not-integrated.py')],
                        str(output / 'report.json'), 'status')
            with redirect_stdout(io.StringIO()):
                row = run_gate(gate, output)
            self.assertEqual(row['status'], 'FAIL')
            self.assertTrue(any('not been integrated' in error for error in row['errors']))
            self.assertNotIn('measurement', row)

    def test_missing_acceptance_programs_are_errors(self):
        with tempfile.TemporaryDirectory() as temporary:
            errors = final.acceptance_errors(Path(temporary))
        self.assertEqual(len(errors), 21)
        self.assertTrue(all('missing maintained acceptance input' in error for error in errors))


class FixtureTests(unittest.TestCase):
    def setUp(self):
        self.fixtures = scripting.load_fixtures()

    def test_cross_mode_inventory_is_complete(self):
        expected = scripting.expected_observations(self.fixtures)
        self.assertEqual(len(expected), len(set(expected)))
        for case in self.fixtures['cases']:
            modes = scripting.case_modes(case)
            for mode in modes:
                self.assertIn(case['id'] + ':' + mode, expected)
        identities = {case['id'] for case in self.fixtures['cases']}
        self.assertTrue({'maximum-parts', 'too-many-parts', 'text-empty', 'maximum-text-result',
                         'text-result-limit', 'no-resource-conversion', 'no-unsafe-pointer-conversion',
                         'unknown-qualified-function', 'compile-failure-no-effects', 'failure-cleanup',
                         'unsupported-f64-foreign-before-effects', 'transitive-foreign-before-effects',
                         'input-eof', 'input-line-limit', 'input-invalid-utf8'}.issubset(identities))

    def test_parts_and_input_are_independent_expected_values(self):
        cases = {case['id']: case for case in self.fixtures['cases']}
        self.assertEqual(cases['maximum-parts']['source'].count('"x"'), 256)
        self.assertEqual(cases['maximum-parts']['stdout'], 'x' * 256 + '\n')
        self.assertEqual(cases['too-many-parts']['source'].count('"x"'), 257)
        self.assertEqual(scripting.input_bytes(cases['input-invalid-utf8']), b'\xff\n')
        self.assertEqual(len(scripting.input_bytes(cases['input-line-limit'])), 65538)

    def test_override_cases_do_not_change_default_contexts(self):
        cases = {case['id']: case for case in self.fixtures['cases']}
        for identity in ('user-print-declaration', 'user-declaration-type-check'):
            self.assertEqual(scripting.case_modes(cases[identity]), scripting.MODES)
        for identity in ('override-fixed-functions', 'override-custom-arity', 'override-no-extra-parts',
                         'override-type-check', 'override-write-and-fail-ordinary',
                         'override-identical-sdk-trusted', 'override-modified-sdk-fixed-signature'):
            self.assertEqual(scripting.case_modes(cases[identity]), ('script', 'native-script'))
        self.assertIn('text-float-negative-zero', cases)
        self.assertIn('text-float-special-values', cases)

    def test_sdk_copy_pair_is_byte_identical_then_deliberately_changed(self):
        cases = {case['id']: case for case in self.fixtures['cases']}
        canonical = (ROOT / 'standard_library/system.script/source/script.p').read_bytes().replace(b'\r\n', b'\n')
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for identity, expected in (('override-identical-sdk-trusted', canonical),
                                       ('override-modified-sdk-fixed-signature', canonical + b'\n')):
                directory = root / identity
                directory.mkdir()
                source = directory / 'task.p'
                source.write_text(cases[identity]['source'], encoding='utf-8')
                project, records = scripting.fixture_project(cases[identity], source, directory)
                module = json.loads(project.read_text(encoding='utf-8'))['modules']['system.script'][0]
                self.assertEqual((directory / module).read_bytes(), expected)
                self.assertEqual(records[0]['sha256'], scripting.sha(directory / module))

    def test_legacy_empty_providers_remain_explicit_and_keep_real_override(self):
        cases = {case['id']: case for case in self.fixtures['cases']}
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for identity in ('legacy-builtin-qualified-io', 'legacy-builtin-friendly-unavailable', 'legacy-builtin-real-script-override'):
                directory = root / identity
                directory.mkdir()
                source = directory / 'task.p'
                source.write_text(cases[identity]['source'], encoding='utf-8')
                project, records = scripting.fixture_project(cases[identity], source, directory)
                modules = json.loads(project.read_text(encoding='utf-8'))['modules']
                for name in ('file', 'io', 'memory', 'path', 'process', 'text'):
                    self.assertEqual(modules['system.' + name], [])
                self.assertEqual('system.script' in modules, identity.endswith('real-script-override'))

    def test_minimal_core_provider_has_no_sdk_mapping(self):
        case = next(case for case in self.fixtures['cases'] if case['id'] == 'core-float-no-hidden-import')
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            source = directory / 'task.p'
            source.write_text(case['source'], encoding='utf-8')
            project, records = scripting.fixture_project(case, source, directory)
            self.assertEqual(json.loads(project.read_text(encoding='utf-8'))['modules'], {'app.main': ['task.p']})
            self.assertEqual(records, [])
        expected = scripting.expected_observations(self.fixtures)
        for identity in scripting.TEXT_PROVIDERS:
            self.assertEqual(expected.count(identity), 1)

    def test_failed_or_missing_provider_cannot_synthesize_passing_rows(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            compiler = directory / 'compiler.exe'
            compiler.write_bytes(b'unit fixture, not a compiler')
            with patch('verify_sh38_text_provider.verify', return_value={'status': 'FAIL', 'error': 'missing provider'}), redirect_stdout(io.StringIO()):
                rows = scripting.verify_text_providers(compiler, directory / 'providers')
            self.assertEqual([row['id'] for row in rows], list(scripting.TEXT_PROVIDERS))
            self.assertTrue(all(row['status'] == 'FAIL' for row in rows))

    def test_unknown_fixture_modes_or_duplicates_are_rejected(self):
        document = copy.deepcopy(self.fixtures)
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / 'cases.json'
            document['cases'][0]['kind'] = 'skip'
            path.write_text(json.dumps(document), encoding='utf-8')
            with self.assertRaisesRegex(ValueError, 'unsupported fixture kind'):
                scripting.load_fixtures(path)
            document['cases'][0]['kind'] = 'success'
            document['cases'].append(document['cases'][0])
            path.write_text(json.dumps(document), encoding='utf-8')
            with self.assertRaisesRegex(ValueError, 'duplicate fixture'):
                scripting.load_fixtures(path)

    def test_internal_bridge_error_never_counts_as_useful(self):
        case = {'kind': 'compile-error', 'diagnostics': ['unknown']}
        with self.assertRaisesRegex(AssertionError, 'internal bridge'):
            scripting.check_diagnostics(b'error[SH28-BRIDGE]: unknown missing runtime bridge', case)

    def test_diagnostics_need_user_location_and_explanation(self):
        case = {'kind': 'compile-error', 'diagnostics': ['unknown', 'bad_call']}
        scripting.check_diagnostics(b'task.p:1:2: error[OPENC-NAME-UNKNOWN-001]: unknown function bad_call', case, Path('task.p'))
        with self.assertRaisesRegex(AssertionError, 'line/column'):
            scripting.check_diagnostics(b'unknown bad_call', case, Path('task.p'))

    def test_native_failure_requires_actual_callsite_and_excerpt(self):
        case = {'kind': 'runtime-error', 'source': 'println(read("missing.txt"));',
                'native_callsite': 'read(', 'diagnostics': ['read']}
        source = (ROOT / 'task.p').resolve()
        sdk_only = 'error: read failed\n  at @openc/system.script/script.p:33:5\n'
        trace = 'called from ' + str(source) + ':1:9\n  | ' + case['source'] + '\n'
        scripting.check_diagnostics((sdk_only + trace).encode(), case, source, True)
        for invalid in (sdk_only, sdk_only + trace.replace(':1:9', ':1:1'),
                        sdk_only + trace.replace('called from ', '  at '),
                        sdk_only + trace.replace(case['source'], 'SDK source, not the user')):
            with self.assertRaises(AssertionError):
                scripting.check_diagnostics(invalid.encode(), case, source, True)

    def test_checked_failure_and_unsafe_boundaries_remain_mandatory(self):
        cases = {case['id']: case for case in self.fixtures['cases']}
        for identity in ('input-eof', 'input-line-limit', 'input-invalid-utf8', 'failure-cleanup',
                         'failure-cleanup-lifo', 'failed-argument-no-partial-output', 'failed-write-cleanup'):
            self.assertIn(cases[identity]['native_callsite'], cases[identity]['source'])
            self.assertEqual(cases[identity]['kind'], 'runtime-error')
        self.assertEqual(scripting.case_modes(cases['unsafe-call-needs-explicit-region']), scripting.MODES)
        self.assertEqual(scripting.case_modes(cases['core-tooling-name-no-privilege']), ('core',))
        self.assertEqual(cases['core-tooling-name-no-privilege']['kind'], 'compile-error')
        self.assertIn('native-tooling-entry-provenance', scripting.NATIVE_ROUTES)

    def test_actionable_core_diagnostics_keep_machine_reasons(self):
        cases = {case['id']: case for case in self.fixtures['cases']}
        for identity, reason, explanation in (
                ('core-tooling-name-no-privilege', 'functions/unsafe_call', 'explicit unsafe block'),
                ('core-assignment-actionable-diagnostic', 'value_type', 'destination type'),
                ('core-index-actionable-diagnostic', 'index_base_type', 'array or slice')):
            case = cases[identity]
            self.assertEqual(scripting.case_modes(case), ('core',))
            self.assertEqual(case['kind'], 'compile-error')
            self.assertIs(case['minimal_project'], True)
            self.assertIn(reason, case['diagnostics'])
            self.assertTrue(any(explanation in pattern for pattern in case['diagnostics']))

    def test_native_entry_metadata_and_unsafe_diagnostics_use_shared_validation(self):
        directory = ROOT / 'compiler/selfhost/source'
        shared = (directory / 'acceptance_driver_source.p').read_text(encoding='utf-8')
        validation = shared[shared.index('unsafe usize acceptance_validate_context('):]
        self.assertLess(validation.index('sh38_script_tooling_entry(context)'),
                        validation.index('acceptance_mask_external_declarations(context)'))
        for name in ('acceptance_driver_project.p', 'backend_c_project_source.p', 'sh28_eval_compile.p'):
            self.assertIn('acceptance_validate_context(context, timings)', (directory / name).read_text(encoding='utf-8'))
        emitter = (directory / 'backend_emit.p').read_text(encoding='utf-8')
        self.assertIn('sh38_native_flow_diagnostics(project_source, project_root, source_data, sources.length, error_data, errors)', emitter)
        self.assertIn('flow_emit_errors(module_data, modules, error_data, errors)', emitter)
        image = (directory / 'backend_native_image.p').read_text(encoding='utf-8')
        self.assertLess(image.index('sh38_native_unresolved_target(context, target)'),
                        image.index('error[OPENC-NATIVE-LINK-DETAIL]'))
        functions = (directory / 'acceptance_functions.p').read_text(encoding='utf-8')
        self.assertIn('read_record_field(context.symbol_data, function_symbol, 1) == context.source_record', functions)

    def test_paths_cannot_escape_owned_fixture(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with self.assertRaisesRegex(ValueError, 'owned directory'):
                scripting.local_path(root, '../elsewhere.txt')

    def test_prompt_is_observed_before_sending_input(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            program = 'import sys; sys.stdout.buffer.write(b"Name: "); sys.stdout.buffer.flush(); value=sys.stdin.buffer.readline(); sys.stdout.buffer.write(value)'
            row, stdout, stderr = scripting.observe([sys.executable, '-c', program], directory,
                'prompt', b'accepted\n', timeout=3, prompt='Name: ')
            self.assertIs(row['prompt_observed_before_input'], True)
            self.assertEqual(row['exit_code'], 0)
            self.assertEqual(stdout, b'Name: accepted\n')
            self.assertEqual(stderr, b'')

    def test_compile_failure_cannot_leave_native_artifact(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary) / 'case'
            case = {'id': 'invalid', 'source': 'does_not_exist();', 'kind': 'compile-error',
                    'stdout': '', 'diagnostics': ['unknown']}
            def fake_build(arguments, work, label, data=b'', timeout=30):
                (work / 'program.exe').write_bytes(b'bad artifact')
                return {'exit_code': 1}, b'', b'task.p:1:1: unknown function'
            with patch.object(scripting, 'observe', side_effect=fake_build):
                row = scripting.run_case(Path('compiler.exe'), case, 'native-script', directory)
            self.assertEqual(row['status'], 'FAIL')
            self.assertTrue(any('artifact' in error for error in row['errors']))

    def test_compile_failure_cannot_execute_file_effect(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary) / 'case'
            case = {'id': 'invalid', 'source': 'does_not_exist();', 'kind': 'compile-error',
                    'stdout': '', 'diagnostics': ['unknown'], 'files_absent': ['sentinel.txt']}
            def fake_eval(arguments, work, label, data=b'', timeout=30):
                (work / 'sentinel.txt').write_text('effect', encoding='utf-8')
                return {'exit_code': 1}, b'', b'unknown function'
            with patch.object(scripting, 'observe', side_effect=fake_eval):
                row = scripting.run_case(Path('compiler.exe'), case, 'eval', directory)
            self.assertEqual(row['status'], 'FAIL')
            self.assertTrue(any('user effect' in error for error in row['errors']))

    def test_native_error_source_excerpt_is_not_a_user_output_effect(self):
        case = {'id': 'invalid', 'source': 'println("MUST_NOT_RUN"); does_not_exist();',
                'kind': 'compile-error', 'stdout': '', 'diagnostics': ['unknown'], 'files_absent': ['sentinel.txt']}
        diagnostic = b'task.p:1:26: unknown function does_not_exist\n  | println("MUST_NOT_RUN"); does_not_exist();\n'
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with patch.object(scripting, 'observe', return_value=({'exit_code': 1}, b'', diagnostic)):
                row = scripting.run_case(Path('compiler.exe'), case, 'native-script', root / 'quoted')
            self.assertEqual(row['status'], 'PASS')
            with patch.object(scripting, 'observe', return_value=({'exit_code': 1}, b'MUST_NOT_RUN\n', diagnostic)):
                row = scripting.run_case(Path('compiler.exe'), case, 'native-script', root / 'executed')
            self.assertEqual(row['status'], 'FAIL')
            self.assertTrue(any('user effect' in error for error in row['errors']))


class CoreBridgeTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.source = self.root / 'compiler/selfhost/source'
        self.source.mkdir(parents=True)
        self.index = (ROOT / 'compiler/selfhost/source/sh28_content_index.p').read_bytes()
        (self.source / 'sh28_content_index.p').write_bytes(self.index)
        (self.source / 'sh28_content_data_00.p').write_bytes(b'// Generated by sh28_generate_content.py; DO NOT EDIT.\ntext sh28_content_blob_00() {\n    return "000a";\n}\n')
        (self.source / 'main.p').write_bytes(b'i32 main() { return 0; }\n')
        self.manifest = self.root / 'compiler/selfhost/sh28_content_manifest.json'
        self.manifest.write_text(json.dumps({'resources': [{'id': 0}]}), encoding='utf-8')
        self.compiler = self.root / 'fixture-seed.exe'
        self.compiler.write_bytes(b'unit fixture; never executed')

    def make_project(self, root, output):
        snapshot = output / 'snapshot/compiler/selfhost/source'
        snapshot.mkdir(parents=True)
        for path in self.source.iterdir():
            shutil.copyfile(path, snapshot / path.name)
        project = output / 'openc.project.json'
        project.write_text(json.dumps({'modules': {'application.core': [
            'snapshot/compiler/selfhost/source/' + path.name for path in self.source.iterdir()]}}), encoding='utf-8')
        return project

    def test_exact_thirteen_resource_signatures_stub_only_generated_inputs(self):
        class StopBeforeExecution(RuntimeError):
            pass
        output = self.root / 'bridge'
        with patch('build_sh28.make_project', side_effect=self.make_project), patch('bootstrap_sh28.run_measured', side_effect=StopBeforeExecution()) as measured:
            with self.assertRaises(StopBeforeExecution):
                bootstrap_sh28.compiler_core_bridge(self.root, self.compiler, output)
        snapshot = output / 'input/snapshot/compiler/selfhost/source'
        declarations = re.findall(rb'(?m)^(text|usize) (sh28_content_\w+)\(([^)]*)\) \{', self.index)
        stubbed = re.findall(rb'(?m)^(text|usize) (sh28_content_\w+)\(([^)]*)\) \{', (snapshot / 'sh28_content_index.p').read_bytes())
        self.assertEqual(len(declarations), 13)
        self.assertEqual(stubbed, declarations)
        self.assertTrue({b'sh28_content_module_count', b'sh28_content_module_name',
                         b'sh28_content_module_source_count', b'sh28_content_module_source_path'}.issubset({name for _, name, _ in stubbed}))
        self.assertEqual((snapshot / 'main.p').read_bytes(), (self.source / 'main.p').read_bytes())
        self.assertEqual((snapshot / 'sh28_content_data_00.p').read_bytes(), b'text sh28_content_blob_00() { return ""; }\n')
        self.assertEqual(measured.call_args.kwargs['max_private_bytes'], 256 * 1024 * 1024)
        self.assertEqual(measured.call_args.kwargs['max_working_set_bytes'], 64 * 1024 * 1024)

    def test_unexpected_missing_or_duplicate_resource_helper_is_rejected(self):
        mutations = (
            self.index + b'usize sh28_content_unapproved() { return 0; }\n',
            self.index.replace(b'usize sh28_content_module_count()', b'usize sh28_changed_module_count()', 1),
            self.index + b'usize sh28_content_module_count() { return 0; }\n',
        )
        for index, mutated in enumerate(mutations):
            with self.subTest(index=index):
                (self.source / 'sh28_content_index.p').write_bytes(mutated)
                with patch('build_sh28.make_project', side_effect=self.make_project), patch('bootstrap_sh28.run_measured') as measured:
                    with self.assertRaisesRegex(ValueError, 'resource index shape'):
                        bootstrap_sh28.compiler_core_bridge(self.root, self.compiler, self.root / ('bridge-' + str(index)))
                    measured.assert_not_called()

    def test_omitted_resource_blob_cannot_enter_core_bridge(self):
        self.manifest.write_text(json.dumps({'resources': [{'id': 0}, {'id': 1}]}), encoding='utf-8')
        with patch('build_sh28.make_project', side_effect=self.make_project), patch('bootstrap_sh28.run_measured') as measured:
            with self.assertRaisesRegex(ValueError, 'every generated resource blob'):
                bootstrap_sh28.compiler_core_bridge(self.root, self.compiler, self.root / 'bridge')
            measured.assert_not_called()


class CompilerResourceTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.compiler = self.root / 'compiler with spaces.exe'
        self.compiler.write_bytes(b'unit fixture, never executed')
        self.digest = final.sha(self.compiler)

    def observation(self, directory, operation='build'):
        directory.mkdir(parents=True, exist_ok=True)
        project = directory / 'openc.project.json'
        project.write_text('{}', encoding='utf-8')
        command = [str(self.compiler), operation, '--project=' + str(project)]
        if operation == 'build':
            command += ['--output=' + str(directory / 'program.exe'), '--no-cache']
        measured = {'command': command, 'compiler_sha256': self.digest,
            'command_sha256': final.compiler_command_sha256(command),
            'limits': {'private_bytes': 256 * final.MIB, 'working_set_bytes': 64 * final.MIB},
            'exit_code': 0, 'job_assigned_before_child_execution': True,
            'sample_interval_seconds': .01,
            'timing_basis': 'parent_perf_counter_suspended_launch_to_process_exit_v3',
            'memory_limit_exceeded': False, 'timed_out': False,
            'stdout_truncated': False, 'stderr_truncated': False,
            'peak_private_bytes': 2 * final.MIB, 'peak_job_private_bytes': 3 * final.MIB,
            'peak_working_set_bytes': 4 * final.MIB, 'stdout': '', 'stderr': ''}
        return measured, project

    def network_report(self):
        rows = [self.observation(self.root / directory, operation)[0]
            for directory, operations in (
                ('client-native', ('check', 'build')), ('server-native', ('check', 'build')),
                ('client-script', ('check',)), ('server-script', ('check',)),
                ('server-load', ('check', 'build')))
            for operation in operations]
        return {'compiler_resource_observations': rows}

    def test_exact_guarded_compiler_command_is_hash_bound(self):
        measured, project = self.observation(self.root / 'source 世界')
        self.assertEqual(final.compiler_observation_errors(measured, self.digest, project, 'build'), [])
        self.assertEqual(final.compiler_command_sha256(measured['command']),
            hashlib.sha256(json.dumps(measured['command'], ensure_ascii=False,
                separators=(',', ':')).encode('utf-8')).hexdigest())
        for key in ('compiler_sha256', 'command_sha256', 'limits', 'command',
                    'job_assigned_before_child_execution', 'peak_private_bytes',
                    'peak_job_private_bytes', 'peak_working_set_bytes'):
            with self.subTest(missing=key):
                changed = copy.deepcopy(measured)
                del changed[key]
                self.assertTrue(final.compiler_observation_errors(changed, self.digest, project, 'build'))

    def test_partial_overbudget_unguarded_and_changed_commands_fail(self):
        measured, project = self.observation(self.root / 'native')
        mutations = [
            (('partial',), True), (('exit_code',), 1),
            (('job_assigned_before_child_execution',), False),
            (('compiler_sha256',), 'b' * 64), (('command_sha256',), 'c' * 64),
            (('limits', 'private_bytes'), 512 * final.MIB),
            (('limits', 'working_set_bytes'), 128 * final.MIB),
            (('peak_private_bytes',), 256 * final.MIB + 1),
            (('peak_job_private_bytes',), 256 * final.MIB + 1),
            (('peak_working_set_bytes',), 64 * final.MIB + 1),
            (('sample_interval_seconds',), .1), (('timing_basis',), 'unguarded'),
            *[((flag,), True) for flag in ('memory_limit_exceeded', 'timed_out',
                                          'stdout_truncated', 'stderr_truncated')]]
        for path, invalid in mutations:
            with self.subTest(path=path):
                changed = copy.deepcopy(measured)
                destination = changed
                for part in path[:-1]:
                    destination = destination[part]
                destination[path[-1]] = invalid
                self.assertTrue(final.compiler_observation_errors(changed, self.digest, project, 'build'))
        for command in (measured['command'][:-1], measured['command'] + ['--relaxed'],
                        [*measured['command'][:3], '--output=' + str(self.root / 'outside.exe'), '--no-cache']):
            changed = dict(measured, command=command, command_sha256=final.compiler_command_sha256(command))
            self.assertTrue(final.compiler_observation_errors(changed, self.digest, project, 'build'))
        self.compiler.write_bytes(b'changed executable')
        self.assertTrue(final.compiler_observation_errors(measured, self.digest, project, 'build'))

    def test_network_requires_all_eight_fresh_compiler_observations(self):
        report = self.network_report()
        self.assertEqual(final.compiler_resource_errors(report, 'sh38-network', self.digest, self.root), [])
        rows = report['compiler_resource_observations']
        for invalid in ([], rows[:-1], [rows[0], *rows[1:-1], rows[0]], [*rows, rows[0]]):
            self.assertTrue(final.compiler_resource_errors({'compiler_resource_observations': invalid},
                'sh38-network', self.digest, self.root))
        self.assertTrue(final.compiler_resource_errors({}, 'sh38-network', self.digest, self.root))
        self.assertTrue(final.compiler_resource_errors(report, 'sh38-network', self.digest, None))
        other = self.root / 'other-report'
        other.mkdir()
        self.assertTrue(final.compiler_resource_errors(report, 'sh38-network', self.digest, other))

    def test_real_compiler_helper_emits_bound_measurement_and_exact_guards(self):
        import verify_sh38_documents as documents
        measured, project = self.observation(self.root / 'producer')
        observed = {key: value for key, value in measured.items()
                    if key not in {'command', 'command_sha256', 'compiler_sha256', 'limits'}}
        observed['elapsed_seconds'] = .125
        with patch.object(documents, 'run_measured', return_value=observed) as run:
            result, elapsed = documents.compiler_command(measured['command'], cwd=self.root, timeout=120)
        self.assertEqual(elapsed, 125)
        run.assert_called_once_with(measured['command'], cwd=self.root,
            max_private_bytes=256 * final.MIB, max_working_set_bytes=64 * final.MIB,
            max_captured_output_bytes=8 * final.MIB, timeout_seconds=120, sample_interval=.01)
        self.assertEqual(final.compiler_observation_errors(result.measurement, self.digest, project, 'build'), [])

    def test_every_native_binary_and_document_build_is_mandatory(self):
        from verify_sh38_binary import CASES as BINARY_CASES
        from verify_sh38_documents import CASES as DOCUMENT_CASES, EXTERNAL_CASES
        binary = {name + '-native': name + '-native' for name, *_ in BINARY_CASES}
        binary.update({name: name for name in ('child', 'sample-native', 'sample-usage-native',
            'sample-malformed-native', 'sample-missing-program-native', 'sample-supervised-child-native',
            'real-compiler-native', 'maximum-input-native')})
        documents = {name + '-native': name + '-native' for name, *_ in DOCUMENT_CASES}
        documents.update({name: name + '-native' for name, *_ in EXTERNAL_CASES})
        documents.update({name + '-native': name + '-native' for name in
            ('sample', 'not-found', 'no-overwrite', 'usage', 'invalid-utf8')})
        for group, inventory in (('sh38-binary', binary), ('sh38-documents', documents)):
            with self.subTest(group=group):
                directory = self.root / group
                rows = [{'name': name, 'mode': 'native', 'status': 'PASS', 'build': {'exit': 0},
                         'compiler_measurement': self.observation(directory / path)[0]}
                        for name, path in inventory.items()]
                report = {'cases': rows}
                self.assertEqual(final.compiler_resource_errors(report, group, self.digest, directory), [])
                changed = copy.deepcopy(report)
                del changed['cases'][0]['compiler_measurement']
                self.assertTrue(final.compiler_resource_errors(changed, group, self.digest, directory))
                for invalid in (rows[:-1], [rows[0], *rows[1:-1], rows[0]],
                                [dict(rows[0], mode='script'), *rows[1:]],
                                [*rows, dict(rows[0], name='extra-native')]):
                    self.assertTrue(final.compiler_resource_errors({'cases': invalid}, group,
                        self.digest, directory))

    def binary_producer_report(self, name='binary', **options):
        import verify_sh38_binary as binary
        directory = self.root / name
        def fake_case(executable, case_directory, source, modules, mode, disk_libraries, expected, *arguments):
            case_directory.mkdir()
            row = {'name': case_directory.name, 'mode': mode, 'status': 'PASS'}
            if mode == 'native':
                row.update(build={'exit': 0}, compiler_measurement=self.observation(case_directory)[0])
            return row
        with patch.object(binary, 'run_case', side_effect=fake_case), \
                patch.object(binary, 'pe_section_count', return_value=1), \
                patch.object(binary, 'padded_fixture'), redirect_stdout(io.StringIO()):
            report = binary.verify(self.compiler, directory, **options)
        self.assertEqual(json.loads((directory / 'report.json').read_text(encoding='utf-8')), report)
        return report, directory

    def test_binary_default_producer_emits_complete_consumer_protocol(self):
        report, directory = self.binary_producer_report()
        group = next(group for group in final.load_contract()['new_groups'] if group['name'] == 'sh38-binary')
        self.assertEqual(report['status'], 'PASS')
        self.assertIs(report['partial'], False)
        self.assertEqual(report['coverage'], group['coverage'])
        self.assertEqual(len(report['cases']), 27)
        self.assertEqual(final.sh38_report_errors(report, group, self.digest, report_directory=directory), [])
        for missing in ('partial', 'coverage'):
            changed = copy.deepcopy(report)
            del changed[missing]
            self.assertTrue(final.sh38_report_errors(changed, group, self.digest, report_directory=directory))
        for key, invalid in (('partial', True), ('partial', None), ('coverage', []),
                             ('status', 'FAIL'), ('sha256', 'b' * 64)):
            with self.subTest(key=key, invalid=invalid):
                self.assertTrue(final.sh38_report_errors(dict(report, **{key: invalid}), group,
                    self.digest, report_directory=directory))
        changed = copy.deepcopy(report)
        native = next(row for row in changed['cases'] if row['mode'] == 'native')
        del native['compiler_measurement']
        self.assertTrue(final.sh38_report_errors(changed, group, self.digest, report_directory=directory))

    def test_binary_diagnostic_producer_reports_honest_partial_subsets(self):
        import verify_sh38_binary as binary
        group = next(group for group in final.load_contract()['new_groups'] if group['name'] == 'sh38-binary')
        for name, options, count in (
                ('api', {'component_api': True}, 12),
                ('disk', {'disk_libraries': True}, 27),
                ('disk-api', {'disk_libraries': True, 'component_api': True}, 12)):
            with self.subTest(name=name):
                report, directory = self.binary_producer_report(name, **options)
                self.assertEqual(report['status'], 'PASS')
                self.assertIs(report['partial'], True)
                self.assertEqual(len(report['cases']), count)
                self.assertEqual(report['coverage'], [] if options.get('disk_libraries') else list(binary.API_COVERAGE))
                self.assertNotIn('supervised-launch', report['coverage'])
                self.assertTrue(set(report['coverage']) < set(group['coverage']))
                self.assertTrue(final.sh38_report_errors(report, group, self.digest, report_directory=directory))
                if options.get('component_api'):
                    self.assertTrue(all(not row['name'].startswith(('child', 'sample', 'real-compiler', 'maximum-input'))
                        for row in report['cases']))

    def test_binary_summary_rejects_missing_duplicate_failed_or_unexpected_rows(self):
        import verify_sh38_binary as binary
        report, _directory = self.binary_producer_report()
        rows = report['cases']
        for invalid in (None, [], [None], rows[:-1], [rows[0], *rows[1:-1], rows[0]],
                        [*rows, rows[0]], [dict(rows[0], status='FAIL'), *rows[1:]],
                        [dict(rows[0], name='unexpected'), *rows[1:]],
                        [dict(rows[0], mode='script'), *rows[1:]]):
            with self.subTest(invalid=invalid):
                with self.assertRaisesRegex(ValueError, 'Binary observations'):
                    binary.report_summary(invalid)
        api_rows = [row for row in rows if any(row['name'] == name + '-' + row['mode'] for name, *_ in binary.CASES)]
        self.assertIs(binary.report_summary(api_rows, component_api=True)['partial'], True)
        with self.assertRaisesRegex(ValueError, 'selected inventory'):
            binary.report_summary(api_rows)
        for invalid in (api_rows[:-1], [api_rows[0], *api_rows[1:-1], api_rows[0]],
                        [dict(api_rows[0], status='FAIL'), *api_rows[1:]], rows):
            with self.assertRaisesRegex(ValueError, 'selected inventory'):
                binary.report_summary(invalid, component_api=True)

    def test_binary_failed_producer_never_advertises_full_coverage(self):
        import verify_sh38_binary as binary
        for name, options in (('default', {}), ('api', {'component_api': True}),
                              ('disk', {'disk_libraries': True})):
            with self.subTest(name=name):
                directory = self.root / name
                with patch.object(binary, 'run_case', side_effect=ValueError('fixture failed')), \
                        patch.object(binary, 'padded_fixture'), redirect_stdout(io.StringIO()):
                    with self.assertRaisesRegex(ValueError, 'fixture failed'):
                        binary.verify(self.compiler, directory, **options)
                report = json.loads((directory / 'report.json').read_text(encoding='utf-8'))
                self.assertEqual(report['status'], 'FAIL')
                self.assertIs(report['partial'], True)
                self.assertEqual(report['coverage'], [])

    def test_filesystem_requires_both_exact_case_and_guarded_build_inventories(self):
        authored = SimpleNamespace(CASES=(('copy-limit', '', ''), ('temporary-collision', '', '')))
        contract = final.load_contract()
        group = next(group for group in contract['new_groups'] if group['name'] == 'sh38-filesystem')
        rows = []
        for name, *_ in authored.CASES:
            for mode in ('native', 'script'):
                row = {'name': name + '-' + mode, 'mode': mode, 'status': 'PASS'}
                if mode == 'native':
                    row.update(build={'exit': 0},
                        compiler_measurement=self.observation(self.root / row['name'])[0])
                rows.append(row)
        report = {'status': 'PASS', 'partial': False, 'sha256': self.digest,
            'execution': 'both', 'libraries': 'embedded', 'coverage': group['coverage'], 'cases': rows}
        with patch.dict(sys.modules, {'verify_sh38_files': authored}):
            self.assertEqual(final.sh38_report_errors(report, group, self.digest,
                report_directory=self.root), [])
            for invalid in (rows[:-1], [rows[0], *rows[1:-1], rows[0]],
                            [dict(rows[0], status='FAIL'), *rows[1:]],
                            [dict(rows[0], name='extra-native'), *rows[1:]]):
                self.assertTrue(final.sh38_report_errors(dict(report, cases=invalid), group,
                    self.digest, report_directory=self.root))
            for key, invalid in (('coverage', []), ('partial', True), ('execution', 'native'),
                                 ('libraries', 'disk-diagnostic')):
                self.assertTrue(final.sh38_report_errors(dict(report, **{key: invalid}), group,
                    self.digest, report_directory=self.root))
            changed = copy.deepcopy(report)
            del changed['cases'][0]['compiler_measurement']
            self.assertTrue(final.sh38_report_errors(changed, group, self.digest,
                report_directory=self.root))
        with patch.dict(sys.modules, {'verify_sh38_files': None}):
            self.assertTrue(final.sh38_report_errors(report, group, self.digest,
                report_directory=self.root))
        for cases in ((), (('duplicate', '', ''), ('duplicate', '', ''))):
            with patch.dict(sys.modules, {'verify_sh38_files': SimpleNamespace(CASES=cases)}):
                self.assertTrue(final.filesystem_errors(report))


class EvidenceTests(unittest.TestCase):
    def setUp(self):
        self.digest = 'a' * 64
        self.contract = final.load_contract()
        self.group = next(group for group in self.contract['new_groups'] if group['name'] == 'sh38-tasks')
        self.report = {'status': 'PASS', 'partial': False, 'sha256': self.digest,
                       'cases': [{'id': 'actually-observed', 'status': 'PASS'}],
                       'coverage': self.group['coverage']}

    def cache_evidence(self, project, binding):
        from verify_sh38_vm_cache import EXPECTED_CASES
        self.assertEqual(len(EXPECTED_CASES), 6)
        self.assertEqual(len(set(EXPECTED_CASES)), 6)
        measurement = {'exit_code': 0, 'job_assigned_before_child_execution': True,
            'memory_limit_exceeded': False, 'timed_out': False, 'stdout_truncated': False,
            'stderr_truncated': False, 'peak_job_private_bytes': 1, 'peak_working_set_bytes': 1}
        probe = {'status': 'PASS', 'compiler_sha256': self.digest, 'runtime_project': str(project),
            'runtime_project_sha256': binding['sha256'], 'runtime_sources_sha256': binding['sources_sha256'],
            'probe_sha256': final.sha(ROOT / 'standard_library/system.http/tests/vm_cache_probe.p'),
            'cache_hard_limit_bytes': 16777216, 'build': dict(measurement), 'measurement': dict(measurement),
            'cases': [{'name': name, 'status': 'PASS'} for name in EXPECTED_CASES]}
        return probe, [dict(row, mode='internal-native') for row in probe['cases']]

    def wide_evidence(self, unrolled=False):
        from verify_sh38_wide_copies import copy_templates, extracted_copies
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        code = b''
        for size in final.WIDE_COPY_SIZES:
            strategy = 'unrolled' if unrolled or size < 128 else 'volatile-compact'
            code += dict(copy_templates(size))[strategy] + b'\x90' * 16
        image = bytearray(512 + len(code))
        image[:2] = b'MZ'
        struct.pack_into('<I', image, 60, 128)
        image[128:132] = b'PE\0\0'
        struct.pack_into('<H', image, 134, 1)
        image[152:160] = b'.text\0\0\0'
        struct.pack_into('<IIII', image, 160, len(code), 4096, len(code), 512)
        image[512:] = code
        wide = {'status': 'PASS', 'sha256': self.digest, 'partial': False,
                'libraries': 'embedded', 'allow_unrolled_baseline': False, 'cases': [], 'abi': [], 'artifacts': []}
        def observation(name, stdout=''):
            wide['cases'].append({'name': name, 'status': 'PASS', 'measurement': {
                'exit_code': 0, 'job_assigned_before_child_execution': True,
                'memory_limit_exceeded': False, 'timed_out': False, 'stdout_truncated': False,
                'stderr_truncated': False, 'peak_job_private_bytes': 1, 'peak_working_set_bytes': 1,
                'stdout': stdout, 'stderr': ''}})
        for mode in ('native', 'module-coff', 'script'):
            if mode != 'script':
                path = root / (mode + '-unit-image.exe')
                path.write_bytes(image + mode.encode('ascii'))
                wide['artifacts'].append({'mode': mode, 'path': str(path), 'sha256': final.sha(path)})
                observation(mode + ':build')
            for operation in final.WIDE_COPY_OPERATIONS:
                observation(mode + ':' + operation, operation + '-ok\n')
            if mode != 'script':
                sequences = extracted_copies(path, allow_unrolled=unrolled)
                result = {'status': 'PASS', 'actual_emitted_sequences': sequences, 'cases': [
                    {'size': sequence['size'], 'displacement': displacement, 'strategy': sequence['strategy'], 'status': 'PASS'}
                    for sequence in sequences for displacement in (0, 1, -1, 7, -7, 15, -15, sequence['size'] + 17)]}
                wide['abi'].append({'mode': mode, 'image_sha256': final.sha(path), 'result': result})
                observation(mode + ':win64-copy-abi', json.dumps(result))
        return wide

    def test_utilities_require_complete_bound_wide_copy_evidence(self):
        group = next(group for group in self.contract['new_groups'] if group['name'] == 'sh38-utilities')
        report = dict(self.report, coverage=group['coverage'], execution='both', libraries='embedded',
                      wide_copies=self.wide_evidence())
        self.assertEqual(final.sh38_report_errors(report, group, self.digest), [])
        mutations = [
            (('wide_copies',), None), (('execution',), 'native'),
            (('wide_copies', 'partial'), True), (('wide_copies', 'status'), 'FAIL'),
            (('wide_copies', 'sha256'), 'b' * 64), (('wide_copies', 'libraries'), 'disk-diagnostic'),
            (('wide_copies', 'allow_unrolled_baseline'), True), (('wide_copies', 'cases'), []),
            (('wide_copies', 'abi'), []), (('wide_copies', 'artifacts'), []),
            (('wide_copies', 'artifacts', 0, 'sha256'), 'c' * 64),
            (('wide_copies', 'abi', 0, 'image_sha256'), 'd' * 64),
            (('wide_copies', 'cases', 0, 'measurement', 'timed_out'), True)]
        for path, invalid in mutations:
            with self.subTest(path=path):
                changed = copy.deepcopy(report)
                destination = changed
                for part in path[:-1]:
                    destination = destination[part]
                destination[path[-1]] = invalid
                self.assertTrue(final.sh38_report_errors(changed, group, self.digest))

    def test_utility_multiple_batches_use_real_producer_ids_without_weakening_uniqueness(self):
        from verify_sh38_utilities import observation_id
        source = (ROOT / 'compiler/selfhost/verify_sh38_utilities.py').read_text(encoding='utf-8')
        constructors = []
        for node in ast.walk(ast.parse(source)):
            if not isinstance(node, ast.Dict):
                continue
            fields = {key.value: value for key, value in zip(node.keys, node.values)
                      if isinstance(key, ast.Constant) and isinstance(key.value, str)}
            if {'name', 'mode', 'batch', 'status', 'input_count'}.issubset(fields):
                constructors.append(fields)
        self.assertEqual(len(constructors), 1)
        expected = ast.parse('observation_id(mode, name, batch)', mode='eval').body
        self.assertEqual(ast.dump(constructors[0]['id']), ast.dump(expected))
        rows = [{'id': observation_id(mode, name, batch), 'mode': mode, 'name': name,
                 'batch': batch, 'input_count': 4, 'status': 'PASS'}
                for mode in ('native', 'script')
                for name, batches in (('parse', (0, 4, 8)), ('format', (0, 4, 8)), ('vectors', (0, 1, 2)))
                for batch in batches]
        self.assertEqual([row['id'] for row in rows],
                         [row['mode'] + ':' + row['name'] + ':' + str(row['batch']) for row in rows])
        group = next(group for group in self.contract['new_groups'] if group['name'] == 'sh38-utilities')
        report = dict(self.report, coverage=group['coverage'], execution='both', libraries='embedded',
                      wide_copies=self.wide_evidence(), cases=rows)
        self.assertEqual(final.sh38_report_errors(report, group, self.digest), [])
        without_ids = [{key: value for key, value in row.items() if key != 'id'} for row in rows]
        for invalid in (without_ids, [*rows, dict(rows[0])], [dict(rows[0], id=''), *rows[1:]],
                        [rows[0], dict(rows[1], id=rows[0]['id']), *rows[2:]]):
            self.assertTrue(final.sh38_report_errors(dict(report, cases=invalid), group, self.digest))

    def test_wide_copy_abi_requires_known_vectors_and_actual_compact_bytes(self):
        valid = {'execution': 'both', 'libraries': 'embedded', 'wide_copies': self.wide_evidence()}
        self.assertEqual(final.wide_copy_errors(valid, self.digest), [])
        mutations = [
            (('abi', 1, 'mode'), 'native'),
            (('abi', 0, 'result', 'cases'), valid['wide_copies']['abi'][0]['result']['cases'][:-1]),
            (('abi', 0, 'result', 'cases', 0, 'displacement'), 99),
            (('abi', 0, 'result', 'cases', 0, 'status'), 'FAIL'),
            (('abi', 0, 'result', 'actual_emitted_sequences', 1, 'strategy'), 'unrolled'),
            (('abi', 0, 'result', 'actual_emitted_sequences', 1, 'bytes'), '90')]
        for path, invalid in mutations:
            with self.subTest(path=path):
                changed = copy.deepcopy(valid)
                destination = changed['wide_copies']
                for part in path[:-1]:
                    destination = destination[part]
                destination[path[-1]] = invalid
                for entry in changed['wide_copies']['abi']:
                    row = next(row for row in changed['wide_copies']['cases'] if row['name'] == entry['mode'] + ':win64-copy-abi')
                    row['measurement']['stdout'] = json.dumps(entry['result'])
                self.assertTrue(final.wide_copy_errors(changed, self.digest))
        self.assertTrue(final.wide_copy_errors(dict(valid, wide_copies=self.wide_evidence(unrolled=True)), self.digest))
        image = Path(valid['wide_copies']['artifacts'][0]['path'])
        image.write_bytes(image.read_bytes() + b'changed after probe')
        self.assertTrue(final.wide_copy_errors(valid, self.digest))

    def test_wrong_identity_partial_empty_or_missing_coverage_fails(self):
        self.assertEqual(final.sh38_report_errors(self.report, self.group, self.digest), [])
        for key, invalid in (('sha256', 'b' * 64), ('partial', True), ('partial', None),
                             ('cases', []), ('coverage', []), ('status', 'FAIL')):
            report = dict(self.report, **{key: invalid})
            self.assertTrue(final.sh38_report_errors(report, self.group, self.digest), key)

    def test_failed_or_duplicate_cases_fail_even_with_pass_header(self):
        for rows in ([{'id': 'failure', 'status': 'FAIL'}],
                     [{'id': 'duplicate', 'status': 'PASS'}] * 2):
            report = dict(self.report, cases=rows)
            self.assertTrue(final.sh38_report_errors(report, self.group, self.digest))

    def test_data_allocator_probe_is_fail_closed_and_frozen(self):
        group = next(group for group in self.contract['new_groups'] if group['name'] == 'sh38-data')
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            source = root / 'runtime.p'
            source.write_text('runtime identity fixture, not qualification', encoding='utf-8')
            project = root / 'openc.project.json'
            project.write_text(json.dumps({'modules': {'runtime': [source.name]}}), encoding='utf-8')
            binding = final.runtime_project_binding(project)
            probe = {'name': 'allocator-live-boundaries', 'mode': 'internal-native', 'status': 'PASS',
                     'compiler_sha256': self.digest, 'runtime_project': str(project),
                     'runtime_project_sha256': binding['sha256'], 'runtime_sources_sha256': binding['sources_sha256']}
            cache, cache_rows = self.cache_evidence(project, binding)
            report = dict(self.report, coverage=group['coverage'], allocator_probe_required=True,
                          runtime_project={'path': str(project), 'sha256': binding['sha256']}, cases=[probe, *cache_rows],
                          cache_probe_required=True, cache_probe=cache)
            self.assertEqual(final.sh38_report_errors(report, group, self.digest, runtime_project=project), [])
            self.assertTrue(final.sh38_report_errors(report, group, self.digest))
            invalid_reports = [dict(report, cases=cache_rows), dict(report, cases=[probe, probe, *cache_rows]), dict(report, partial=True),
                dict(report, allocator_probe_required=False), dict(report, runtime_project={}),
                dict(report, cache_probe_required=False), dict(report, cache_probe=None),
                dict(report, cases=[probe, *cache_rows[:-1]]),
                dict(report, cache_probe=dict(cache, compiler_sha256='b' * 64))]
            for key, invalid in (('status', 'FAIL'), ('compiler_sha256', 'b' * 64),
                                 ('runtime_project_sha256', 'c' * 64), ('runtime_project', str(root / 'other.json')),
                                 ('runtime_sources_sha256', {}), ('mode', 'native')):
                invalid_reports.append(dict(report, cases=[dict(probe, **{key: invalid}), *cache_rows]))
            for invalid in invalid_reports:
                self.assertTrue(final.sh38_report_errors(invalid, group, self.digest, runtime_project=project))
            source.write_text('changed runtime after probe', encoding='utf-8')
            self.assertTrue(final.sh38_report_errors(report, group, self.digest, runtime_project=project))

    def test_data_cache_evidence_rejects_missing_stale_subset_or_unguarded_observations(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            source = root / 'runtime.p'
            source.write_text('cache binding test fixture, not runtime qualification', encoding='utf-8')
            project = root / 'openc.project.json'
            project.write_text(json.dumps({'modules': {'runtime': [source.name]}}), encoding='utf-8')
            binding = final.runtime_project_binding(project)
            cache, rows = self.cache_evidence(project, binding)
            report = {'cache_probe_required': True, 'cache_probe': cache, 'cases': rows}
            from verify_sh38_vm_cache import qualification_errors
            self.assertEqual(qualification_errors(report, self.digest, project), [])
            invalid_reports = [dict(report, cache_probe_required=False), dict(report, cache_probe=None),
                dict(report, cases=rows[:-1]), dict(report, cases=[*rows, rows[0]]),
                dict(report, cases=[dict(rows[0], mode='script'), *rows[1:]])]
            for key, invalid in (('status', 'FAIL'), ('compiler_sha256', 'b' * 64),
                                 ('runtime_project_sha256', 'c' * 64), ('runtime_sources_sha256', {}),
                                 ('runtime_project', str(root / 'other.json')), ('probe_sha256', 'd' * 64),
                                 ('cache_hard_limit_bytes', 33554432), ('cases', cache['cases'][:-1])):
                invalid_reports.append(dict(report, cache_probe=dict(cache, **{key: invalid})))
            for key in ('build', 'measurement'):
                for field, invalid in (('job_assigned_before_child_execution', False), ('timed_out', True),
                                       ('memory_limit_exceeded', True), ('peak_job_private_bytes', 257 * final.MIB)):
                    invalid_probe = dict(cache, **{key: dict(cache[key], **{field: invalid})})
                    invalid_reports.append(dict(report, cache_probe=invalid_probe))
            for invalid in invalid_reports:
                self.assertTrue(qualification_errors(invalid, self.digest, project))

    def test_subset_or_reordered_matrix_cannot_complete(self):
        report = {'required_gates': ['first', 'second'], 'errors': [],
                  'gates': [{'name': 'first', 'status': 'PASS', 'errors': []}]}
        self.assertFalse(final.complete(report))
        report['gates'].append({'name': 'second', 'status': 'PASS', 'errors': []})
        self.assertTrue(final.complete(report))
        report['gates'].reverse()
        self.assertFalse(final.complete(report))

    def test_two_fast_lanes_join_before_serial_and_native_retention(self):
        names = ['native-conformance', 'evaluator', 'lsp', 'sh38-utilities', 'sh37-language',
                 'sh38-network', 'native-retention']
        gates = [Gate(name, []) for name in names]
        lock = threading.Lock()
        barrier = threading.Barrier(2)
        active = []
        observed = []
        peak = 0
        def verify(gate):
            nonlocal peak
            with lock:
                if gate.name not in final.PARALLEL_FAST_GATES:
                    self.assertFalse(active)
                active.append(gate.name)
                peak = max(peak, len(active))
            if gate.name in {'evaluator', 'lsp'}:
                barrier.wait(timeout=3)
            with lock:
                active.remove(gate.name)
            return {'name': gate.name, 'status': 'PASS', 'errors': []}
        final.run_selected_gates(gates, verify, observed.append)
        self.assertEqual(peak, 2)
        self.assertCountEqual([row['name'] for row in observed], names)
        self.assertEqual([row['name'] for row in observed if row['name'] not in final.PARALLEL_FAST_GATES],
                         ['native-conformance', 'sh38-utilities', 'sh38-network', 'native-retention'])
        self.assertEqual(observed[-1]['name'], 'native-retention')
        for name in ('native-conformance', 'core-differential', 'hosted-differential',
                     'sh38-utilities', 'sh38-network', 'worker-resources', 'native-retention'):
            self.assertNotIn(name, final.PARALLEL_FAST_GATES)

    def test_gate_bindings_reject_profile_and_runtime_source_changes(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            compiler = root / 'not-a-real-compiler.exe'
            compiler.write_bytes(b'identity validation fixture')
            profile = root / 'network-profile.json'
            profile.write_text('{}', encoding='utf-8')
            source = root / 'runtime.p'
            source.write_text('frozen runtime source', encoding='utf-8')
            project = root / 'openc.project.json'
            project.write_text(json.dumps({'modules': {'runtime': [source.name]}}), encoding='utf-8')
            binding = final.runtime_project_binding(project)
            profile_digest = final.sha(profile)
            arguments = (compiler, self.digest, {'fingerprint': 'f' * 64}, profile, profile_digest, project, binding)
            with patch.object(final, 'validate_identity') as identity:
                final.validate_gate_bindings(*arguments)
                self.assertEqual(identity.call_count, 1)
                source.write_text('changed runtime source', encoding='utf-8')
                with self.assertRaisesRegex(ValueError, 'runtime project or sources'):
                    final.validate_gate_bindings(*arguments)
                source.write_text('frozen runtime source', encoding='utf-8')
                profile.write_text('{"changed":true}', encoding='utf-8')
                with self.assertRaisesRegex(ValueError, 'network profile'):
                    final.validate_gate_bindings(*arguments)

    def test_program_report_must_include_all_seven_and_mode(self):
        group = next(group for group in self.contract['new_groups'] if group['name'] == 'sh38-programs-native')
        report = dict(self.report, coverage=group['coverage'], programs=[])
        self.assertTrue(final.sh38_report_errors(report, group, self.digest))
        report['programs'] = [{'name': name, 'status': 'PASS', 'execution': 'native-script'}
                              for name in self.contract['acceptance_programs']]
        self.assertEqual(final.sh38_report_errors(report, group, self.digest), [])
        report['programs'][0]['execution'] = 'script'
        self.assertTrue(final.sh38_report_errors(report, group, self.digest))

    def test_repeated_program_usage_scenarios_keep_actual_program_scoped_ids(self):
        source = (ROOT / 'compiler/selfhost/verify_sh38_programs.py').read_text(encoding='utf-8')
        function = next(node for node in ast.walk(ast.parse(source))
                        if isinstance(node, ast.FunctionDef) and node.name == 'case')
        fields = next({key.value: value for key, value in zip(node.keys, node.values)
                       if isinstance(key, ast.Constant) and isinstance(key.value, str)}
                      for node in ast.walk(function) if isinstance(node, ast.Dict)
                      and {'id', 'program', 'mode', 'status'}.issubset(
                          {key.value for key in node.keys if isinstance(key, ast.Constant)}))
        identity = compile(ast.Expression(fields['id']), '<program observation identity>', 'eval')
        for group in (group for group in self.contract['new_groups'] if group['name'].startswith('sh38-programs-')):
            mode = 'script' if group['arguments'] else 'native-script'
            rows = [{'id': eval(identity, {'__builtins__': {}}, {'program': program, 'name': 'usage'}),
                     'program': program, 'mode': mode, 'status': 'PASS'} for program in self.contract['acceptance_programs']]
            self.assertEqual([row['id'] for row in rows], [row['program'] + ':usage' for row in rows])
            report = dict(self.report, coverage=group['coverage'], cases=rows,
                          programs=[{'name': program, 'status': 'PASS', 'execution': mode}
                                    for program in self.contract['acceptance_programs']])
            self.assertEqual(final.sh38_report_errors(report, group, self.digest), [])
            for invalid in ([dict(row, id='usage') for row in rows],
                            [{key: value for key, value in row.items() if key != 'id'} for row in rows],
                            [*rows, dict(rows[0])]):
                self.assertTrue(final.sh38_report_errors(dict(report, cases=invalid), group, self.digest))

    def test_unfrozen_network_profile_is_not_qualification(self):
        profile = json.loads((final.PROPOSAL / 'fixtures/network-load-profile.json').read_text(encoding='utf-8'))
        profile['status'] = 'NOT_FROZEN'
        with tempfile.TemporaryDirectory() as temporary:
            proposal = Path(temporary)
            (proposal / 'fixtures').mkdir()
            (proposal / 'fixtures/network-load-profile.json').write_text(json.dumps(profile), encoding='utf-8')
            errors = final.network_errors({'load': {'status': 'PASS'}}, proposal, proposal)
        self.assertTrue(any('not frozen' in error for error in errors))

    def test_network_metrics_and_independent_driver_are_bound(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            proposal = root / 'proposal'
            (proposal / 'fixtures').mkdir(parents=True)
            driver = root / 'driver.py'
            driver.write_text('fixture driver identity', encoding='utf-8')
            profile_path = proposal / 'fixtures/network-load-profile.json'
            profile = json.loads((final.PROPOSAL / 'fixtures/network-load-profile.json').read_text(encoding='utf-8'))
            profile.update(status='FROZEN', hardware={'machine': 'unit-test fixture, not load evidence'},
                           driver_source='driver.py', driver_sha256=final.sha(driver))
            profile_path.write_text(json.dumps(profile), encoding='utf-8')
            load = {'status': 'PASS', 'hardware': profile['hardware'],
                    'profile': {'path': str(profile_path), 'sha256': final.sha(profile_path)},
                    'driver': {'path': str(driver), 'sha256': final.sha(driver)},
                    'simultaneous_connections': 2000, 'completed_requests': 20000,
                    'duration_seconds': 30, 'p99_latency_ms': 10, 'peak_server_private_bytes': 32 * 1024 * 1024,
                    'scenarios': {name: 'PASS' for name in profile['required_scenarios']}}
            self.assertEqual(final.network_errors({'load': load}, proposal, root), [])
            load['simultaneous_connections'] = 1999
            self.assertTrue(final.network_errors({'load': load}, proposal, root))
            load['simultaneous_connections'] = 2000
            load['p99_latency_ms'] = float('nan')
            self.assertTrue(final.network_errors({'load': load}, proposal, root))
            load['p99_latency_ms'] = 10
            driver.write_text('changed', encoding='utf-8')
            self.assertTrue(final.network_errors({'load': load}, proposal, root))

    def test_ci_machine_resolution_keeps_committed_budgets_and_driver(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            proposal = root / 'proposal'
            (proposal / 'fixtures').mkdir(parents=True)
            driver = root / 'driver.py'
            driver.write_text('unit-test driver identity, not network evidence', encoding='utf-8')
            base_path = proposal / 'fixtures/network-load-profile.json'
            base = json.loads((final.PROPOSAL / 'fixtures/network-load-profile.json').read_text(encoding='utf-8'))
            base.update(status='FROZEN', hardware={'machine': 'reference desktop'},
                        driver_source='driver.py', driver_sha256=final.sha(driver))
            base_path.write_text(json.dumps(base), encoding='utf-8')
            machine = {'machine': 'different CI runner', 'logical_processors': 4}
            profile_path = root / 'machine-profile.json'
            resolved = dict(base, schema='openc.sh38.network_load_resolved.v1', hardware=machine,
                            base_profile={'path': 'proposal/fixtures/network-load-profile.json', 'sha256': final.sha(base_path)},
                            source_fingerprint='c' * 64, frozen_at_utc='2026-12-10T12:00:00+00:00')
            profile_path.write_text(json.dumps(resolved), encoding='utf-8')
            profile, actual_driver, actual_path = final.network_profile_binding(profile_path, proposal, root, 'c' * 64, machine)
            self.assertEqual(profile['hardware'], machine)
            self.assertEqual(actual_driver, driver.resolve())
            self.assertEqual(actual_path, profile_path.resolve())
            load = {'status': 'PASS', 'hardware': machine,
                    'profile': {'path': str(profile_path), 'sha256': final.sha(profile_path)},
                    'driver': {'path': str(driver), 'sha256': final.sha(driver)},
                    'simultaneous_connections': 2000, 'completed_requests': 20000, 'duration_seconds': 30,
                    'p99_latency_ms': 10, 'peak_server_private_bytes': 32 * 1024 * 1024,
                    'scenarios': {name: 'PASS' for name in base['required_scenarios']}}
            self.assertEqual(final.network_errors({'load': load}, proposal, root, profile_path), [])
            with self.assertRaisesRegex(ValueError, 'current load machine'):
                final.network_profile_binding(profile_path, proposal, root, 'c' * 64, base['hardware'])
            with self.assertRaisesRegex(ValueError, 'source fingerprint'):
                final.network_profile_binding(profile_path, proposal, root, 'd' * 64, machine)
            resolved['maximum_p99_latency_ms'] = 1001
            profile_path.write_text(json.dumps(resolved), encoding='utf-8')
            with self.assertRaisesRegex(ValueError, 'changed a committed budget'):
                final.network_profile_binding(profile_path, proposal, root)
            resolved['maximum_p99_latency_ms'] = base['maximum_p99_latency_ms']
            resolved['required_scenarios'] = []
            profile_path.write_text(json.dumps(resolved), encoding='utf-8')
            with self.assertRaisesRegex(ValueError, 'changed a committed budget'):
                final.network_profile_binding(profile_path, proposal, root)


if __name__ == '__main__':
    unittest.main()
