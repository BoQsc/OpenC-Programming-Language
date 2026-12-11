"""Qualify all SH-37 retention and SH-38 obligations on one frozen executable."""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import datetime
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

from bootstrap_sh28 import BASE_COMMIT, LEGACY_SEED
from sh28_size_budget import inspect
from verify_sh28_final import Gate, run_gate, sha, source_inventory, validate_chain, validate_identity, write
from verify_sh37_final import EXCLUDED, matrix as retained_matrix

ROOT = Path(__file__).resolve().parents[2]
PROPOSAL = ROOT / 'proposals/0002-friendly-scripting'
CONTRACT = PROPOSAL / 'qualification.json'
MIB = 1024 * 1024
PARALLEL_FAST_GATES = frozenset({
    'evaluator', 'module-graph-windows', 'cli-regression', 'project-regression', 'lsp', 'semantic-lsp',
    'sh37-language', 'sh37-libraries', 'sh37-console', 'sh37-programs-native', 'sh37-programs-script',
    'sh37-generator-tests', 'sh38-contract-tests',
})
WIDE_COPY_OPERATIONS = ('threshold-127', 'threshold-128', 'threshold-129', 'unaligned-guards',
                        'argument-snapshot', 'return-out-self', 'nested-copies', 'block-word-tails')
WIDE_COPY_SIZES = (127, 128, 129, 131, 136, 144, 152, 159)


def load_contract():
    contract = json.loads(CONTRACT.read_text(encoding='utf-8'))
    if (contract.get('schema') != 'openc.sh38.contract.v1'
            or contract.get('hard_limit_bytes') != 12 * MIB
            or contract.get('compiler_private_bytes') != 256 * MIB
            or contract.get('compiler_working_set_bytes') != 64 * MIB
            or contract.get('bootstrap_generations') != 20):
        raise ValueError('SH-38 size/bootstrap/compiler guard contract changed')
    names = [group['name'] for group in contract['new_groups']]
    if not names or len(names) != len(set(names)):
        raise ValueError('missing or duplicate SH-38 groups')
    return contract


def matrix(compiler, output, baseline, project, network_profile=None):
    contract = load_contract()
    selected = retained_matrix(compiler, output, baseline, project)
    if len(selected) != contract['retained_sh37_gate_count']:
        raise ValueError('retained SH-37 inventory differs; reconcile without dropping gates')
    for group in contract['new_groups']:
        destination = output / group['name']
        extra = ['--load-profile', str(network_profile)] if group['name'] == 'sh38-network' and network_profile else []
        if group['name'] == 'sh38-data':
            extra += ['--runtime-project', str(project)]
        selected.append(Gate(group['name'], [sys.executable,
            str(ROOT / 'compiler/selfhost' / group['script']), '--executable', str(compiler),
            '--output', str(destination), *group['arguments'], *extra],
            str(destination / 'report.json'), 'status', 1200))
    selected.append(Gate('sh38-contract-tests',
        [sys.executable, str(ROOT / 'tests/test_sh38_contract.py')], timeout=120))
    names = [gate.name for gate in selected]
    if len(names) != len(set(names)):
        raise ValueError('duplicate complete-matrix gate name')
    return [gate for gate in selected if gate.name != 'native-retention'] + [
        gate for gate in selected if gate.name == 'native-retention']


def acceptance_errors(root=ROOT, contract=None):
    contract = contract or load_contract()
    errors = []
    for name in contract['acceptance_programs']:
        directory = root / 'programs' / name
        for filename in ('main.p', 'openc.project.json', 'README.md'):
            path = directory / filename
            if not path.is_file() or path.stat().st_size == 0:
                errors.append('missing maintained acceptance input: ' + str(path))
    return errors


def numeric(value):
    return type(value) in (int, float) and math.isfinite(value)


def network_profile_binding(profile_path=None, proposal=PROPOSAL, root=ROOT, source_fingerprint=None, observed_hardware=None):
    base_path = proposal / 'fixtures/network-load-profile.json'
    base = json.loads(base_path.read_text(encoding='utf-8'))
    if (base.get('schema') != 'openc.sh38.network_load_profile.v1' or base.get('status') != 'FROZEN'
            or base.get('independent_of_openc') is not True):
        raise ValueError('network base profile/independent driver is not frozen')
    driver = (root / base['driver_source']).resolve(strict=True)
    if not driver.is_relative_to(root.resolve()) or driver.suffix.lower() == '.p':
        raise ValueError('load driver must be frozen non-OpenC source within the checkout')
    if sha(driver) != base.get('driver_sha256'):
        raise ValueError('independent load driver identity differs')
    required = {'active-traffic', 'slow-readers', 'disconnects', 'malformed-input', 'cancellation', 'bounded-memory', 'clean-shutdown'}
    if not required.issubset(base.get('required_scenarios', [])):
        raise ValueError('network profile dropped a required scenario')
    for key, bound, minimum in (
            ('minimum_simultaneous_connections', 2000, True), ('minimum_completed_requests', 20000, True),
            ('minimum_duration_seconds', 30, True), ('maximum_p99_latency_ms', 1000, False),
            ('maximum_server_private_bytes', 256 * MIB, False)):
        budget = base.get(key)
        if not numeric(budget) or budget <= 0 or (budget < bound if minimum else budget > bound):
            raise ValueError('network base budget is absent or weakened: ' + key)
    path = (profile_path or base_path).resolve(strict=True)
    profile = base if path == base_path.resolve() else json.loads(path.read_text(encoding='utf-8'))
    if path != base_path.resolve():
        if profile.get('schema') != 'openc.sh38.network_load_resolved.v1' or profile.get('status') != 'FROZEN':
            raise ValueError('machine-specific network profile is not frozen')
        binding = profile.get('base_profile', {})
        if (binding.get('path') != base_path.resolve().relative_to(root.resolve()).as_posix()
                or binding.get('sha256') != sha(base_path)):
            raise ValueError('machine-specific profile differs from its committed base binding')
        for key, expected in base.items():
            if key not in {'schema', 'hardware', 'note'} and profile.get(key) != expected:
                raise ValueError('resolved profile changed a committed budget/contract: ' + key)
        fingerprint = profile.get('source_fingerprint', '')
        if (not isinstance(fingerprint, str) or len(fingerprint) != 64
                or any(character not in '0123456789abcdef' for character in fingerprint)
                or (source_fingerprint and fingerprint != source_fingerprint)):
            raise ValueError('resolved profile source fingerprint differs or is absent')
        frozen_at = datetime.datetime.fromisoformat(profile['frozen_at_utc'])
        if frozen_at.tzinfo is None:
            raise ValueError('network profile freeze timestamp needs an explicit timezone')
    elif source_fingerprint is not None:
        raise ValueError('full qualification requires a machine-specific resolved network profile')
    if path != base_path.resolve() and (not isinstance(profile.get('hardware'), dict) or not profile['hardware']):
        raise ValueError('network profile has no observed machine identity')
    if observed_hardware is not None and observed_hardware != profile['hardware']:
        raise ValueError('current load machine differs from its resolved frozen profile')
    return profile, driver, path


def freeze_network_profile(output):
    base_path = PROPOSAL / 'fixtures/network-load-profile.json'
    base, driver, _ = network_profile_binding()
    from verify_sh38_network import hardware
    before = source_inventory(ROOT)
    observed = hardware()
    if not isinstance(observed, dict) or not observed:
        raise ValueError('hardware observer did not return a machine identity')
    if source_inventory(ROOT)['fingerprint'] != before['fingerprint']:
        raise ValueError('source changed while resolving the network profile')
    resolved = dict(base, schema='openc.sh38.network_load_resolved.v1', hardware=observed,
        reference_hardware=base.get('hardware'),
        base_profile={'path': base_path.relative_to(ROOT).as_posix(), 'sha256': sha(base_path)},
        source_fingerprint=before['fingerprint'], source_revision=before['revision'],
        frozen_at_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
        note='Actual machine resolved before candidate evaluation; all committed budgets and driver identity are unchanged.')
    path = output / 'network-load-profile.json'
    write(path, resolved)
    network_profile_binding(path, source_fingerprint=before['fingerprint'], observed_hardware=observed)
    return {'scope': 'NETWORK_PROFILE_FREEZE_ONLY_NOT_QUALIFICATION', 'path': str(path),
            'sha256': sha(path), 'driver_sha256': sha(driver), 'source_fingerprint': before['fingerprint']}


def network_errors(value, proposal=PROPOSAL, root=ROOT, profile_path=None):
    errors = []
    try:
        profile, driver, profile_path = network_profile_binding(profile_path, proposal, root)
        load = value.get('load', {})
        if load.get('status') != 'PASS' or not profile.get('hardware') or load.get('hardware') != profile['hardware']:
            raise ValueError('missing passing load observation on the frozen machine')
        for key, path in (('profile', profile_path), ('driver', driver)):
            record = load.get(key, {})
            if Path(record.get('path', '')).resolve() != path.resolve() or record.get('sha256') != sha(path):
                errors.append('load ' + key + ' is not bound to the exact frozen source')
        comparisons = (
            ('simultaneous_connections', 'minimum_simultaneous_connections', True),
            ('completed_requests', 'minimum_completed_requests', True),
            ('duration_seconds', 'minimum_duration_seconds', True),
            ('p99_latency_ms', 'maximum_p99_latency_ms', False),
            ('peak_server_private_bytes', 'maximum_server_private_bytes', False),
        )
        if profile.get('minimum_simultaneous_connections', 0) < 2000:
            errors.append('network profile weakened below 2,000 simultaneous connections')
        for actual_name, budget_name, minimum in comparisons:
            actual = load.get(actual_name)
            budget = profile.get(budget_name)
            if (not numeric(actual) or not numeric(budget) or actual <= 0 or budget <= 0
                    or (actual < budget if minimum else actual > budget)):
                errors.append('network metric failed or is absent: ' + actual_name)
        scenarios = load.get('scenarios', {})
        for name in profile['required_scenarios']:
            if scenarios.get(name) != 'PASS':
                errors.append('network scenario did not pass: ' + name)
    except (OSError, ValueError, KeyError, TypeError) as error:
        errors.append(str(error))
    return errors


def runtime_project_binding(project):
    project = project.resolve(strict=True)
    value = json.loads(project.read_text(encoding='utf-8'))
    modules = value.get('modules')
    if not isinstance(modules, dict) or not modules:
        raise ValueError('frozen runtime project has no modules')
    sources = {}
    for paths in modules.values():
        if not isinstance(paths, list) or not all(isinstance(path, str) and path for path in paths):
            raise ValueError('frozen runtime project has invalid module sources')
        for path in paths:
            source = (project.parent / path).resolve(strict=True)
            sources[str(source)] = sha(source)
    if not sources:
        raise ValueError('frozen runtime project has no source bindings')
    return {'path': str(project), 'sha256': sha(project), 'sources_sha256': sources}


def allocator_errors(value, digest, runtime_project):
    errors = []
    try:
        if runtime_project is None:
            raise ValueError('data qualification requires the validated frozen runtime project')
        expected = runtime_project_binding(runtime_project)
        binding = value.get('runtime_project', {})
        if (value.get('allocator_probe_required') is not True
                or not isinstance(binding, dict)
                or Path(binding.get('path', '')).resolve() != Path(expected['path'])
                or binding.get('sha256') != expected['sha256']):
            errors.append('mandatory allocator probe lacks the frozen runtime project binding')
        rows = [row for row in value.get('cases', []) if isinstance(row, dict)
                and row.get('name') == 'allocator-live-boundaries' and row.get('mode') == 'internal-native']
        if len(rows) != 1:
            raise ValueError('data qualification requires exactly one allocator-live-boundaries/internal-native observation')
        probe = rows[0]
        if (probe.get('status') != 'PASS' or probe.get('compiler_sha256') != digest
                or Path(probe.get('runtime_project', '')).resolve() != Path(expected['path'])
                or probe.get('runtime_project_sha256') != expected['sha256']
                or probe.get('runtime_sources_sha256') != expected['sources_sha256']):
            errors.append('allocator probe did not pass on the exact compiler and frozen runtime sources')
    except (OSError, ValueError, KeyError, TypeError) as error:
        errors.append(str(error))
    return errors


def wide_copy_errors(value, digest):
    try:
        from verify_sh38_wide_copies import OPERATIONS, copy_templates, extracted_copies
        if tuple(OPERATIONS) != WIDE_COPY_OPERATIONS:
            raise ValueError('wide-copy verifier inventory differs from the qualification contract')
        report = value.get('wide_copies')
        if (value.get('execution') != 'both' or value.get('libraries') != 'embedded' or not isinstance(report, dict)
                or report.get('status') != 'PASS' or report.get('partial') is not False
                or report.get('sha256') != digest or report.get('libraries') != 'embedded'
                or report.get('allow_unrolled_baseline') is not False):
            raise ValueError('utilities require complete wide-copy evidence on the exact compiler in both execution modes')
        expected = []
        for mode in ('native', 'module-coff', 'script'):
            if mode != 'script':
                expected.append(mode + ':build')
            expected += [mode + ':' + operation for operation in WIDE_COPY_OPERATIONS]
            if mode != 'script':
                expected.append(mode + ':win64-copy-abi')
        rows = report.get('cases')
        if (not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows)
                or [row.get('name') for row in rows] != expected
                or any(row.get('status') != 'PASS' for row in rows)):
            raise ValueError('wide-copy evidence lacks the exact passing PE/COFF/script observation inventory')
        observations = {row['name']: row for row in rows}
        for row in rows:
            measured = row.get('measurement', {})
            private_limit = (256 if row['name'].endswith(':build') else 64) * MIB
            if (not isinstance(measured, dict) or measured.get('exit_code') != 0
                    or measured.get('job_assigned_before_child_execution') is not True
                    or measured.get('stderr') != ''
                    or any(measured.get(flag) is not False for flag in
                           ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated'))):
                raise ValueError('wide-copy observation lacks passing process guards: ' + row['name'])
            for key, limit in (('peak_job_private_bytes', private_limit), ('peak_working_set_bytes', 64 * MIB)):
                peak = measured.get(key)
                if not numeric(peak) or peak < 0 or peak > limit:
                    raise ValueError('wide-copy observation exceeds or lacks its memory guard: ' + row['name'])
            mode, operation = row['name'].split(':', 1)
            if operation in WIDE_COPY_OPERATIONS and measured.get('stdout') != operation + '-ok\n':
                raise ValueError('wide-copy operation output does not match its independent expectation: ' + row['name'])
        abi = report.get('abi')
        if (not isinstance(abi, list) or not all(isinstance(entry, dict) for entry in abi)
                or [entry.get('mode') for entry in abi] != ['native', 'module-coff']):
            raise ValueError('wide-copy ABI evidence requires both PE and module-COFF routes')
        artifacts = report.get('artifacts')
        if (not isinstance(artifacts, list) or not all(isinstance(artifact, dict) for artifact in artifacts)
                or [artifact.get('mode') for artifact in artifacts] != ['native', 'module-coff']):
            raise ValueError('wide-copy evidence requires both bound PE and module-COFF artifacts')
        images = {}
        for artifact in artifacts:
            image = Path(artifact.get('path', '')).resolve(strict=True)
            if artifact.get('sha256') != sha(image):
                raise ValueError('wide-copy artifact identity changed: ' + artifact['mode'])
            images[artifact['mode']] = image
        if len(set(images.values())) != 2:
            raise ValueError('wide-copy native routes reused the same artifact path')
        vectors = [(size, displacement) for size in WIDE_COPY_SIZES
                   for displacement in (0, 1, -1, 7, -7, 15, -15, size + 17)]
        for entry in abi:
            result = entry.get('result', {})
            if not isinstance(result, dict) or result.get('status') != 'PASS':
                raise ValueError('wide-copy ABI probe did not pass: ' + entry['mode'])
            if entry.get('image_sha256') != sha(images[entry['mode']]):
                raise ValueError('wide-copy ABI evidence is not bound to its actual native artifact')
            measured = observations[entry['mode'] + ':win64-copy-abi']['measurement']
            if json.loads(measured.get('stdout', '')) != result:
                raise ValueError('wide-copy ABI result differs from its measured process output: ' + entry['mode'])
            sequences = result.get('actual_emitted_sequences')
            if (not isinstance(sequences, list) or not all(isinstance(sequence, dict) for sequence in sequences)
                    or [sequence.get('size') for sequence in sequences] != list(WIDE_COPY_SIZES)):
                raise ValueError('wide-copy ABI evidence lacks the exact actual emitted-size inventory')
            if sequences != extracted_copies(images[entry['mode']]):
                raise ValueError('wide-copy ABI sequences differ from the actual emitted native image')
            strategies = {}
            for sequence in sequences:
                size = sequence['size']
                strategy = 'volatile-compact' if size >= 128 else 'unrolled'
                if type(size) is not int or sequence.get('strategy') != strategy:
                    raise ValueError('wide copies at or above 128 bytes must use the volatile compact sequence')
                if bytes.fromhex(sequence.get('bytes', '')) != dict(copy_templates(size))[strategy]:
                    raise ValueError('wide-copy strategy claim does not match its actual emitted bytes')
                if type(sequence.get('rva')) is not int or not 0 < sequence['rva'] < 4294967296:
                    raise ValueError('wide-copy sequence lacks a valid actual PE address')
                strategies[size] = strategy
            cases = result.get('cases')
            if (not isinstance(cases, list) or not all(isinstance(case, dict) for case in cases)
                    or [(case.get('size'), case.get('displacement')) for case in cases] != vectors
                    or any(type(case.get('size')) is not int or type(case.get('displacement')) is not int
                           or case.get('status') != 'PASS' or case.get('strategy') != strategies.get(case.get('size'))
                           for case in cases)):
                raise ValueError('wide-copy ABI evidence requires exactly 64 passing known vectors per native route')
        return []
    except (ImportError, OSError, ValueError, TypeError, KeyError, AttributeError, IndexError, struct.error) as error:
        return ['mandatory wide-copy evidence: ' + str(error)]


def compiler_command_sha256(command):
    return hashlib.sha256(json.dumps(command, ensure_ascii=False, separators=(',', ':')).encode('utf-8')).hexdigest()


def compiler_observation_errors(measured, digest, project, operation):
    try:
        if not isinstance(measured, dict) or measured.get('partial', False) is not False:
            raise ValueError('missing or partial compiler observation')
        limits = measured.get('limits', {})
        if (not isinstance(limits, dict) or limits.get('private_bytes') != 256 * MIB
                or limits.get('working_set_bytes') != 64 * MIB):
            raise ValueError('compiler observation changed or omitted the exact 256/64 MiB limits')
        if (measured.get('exit_code') != 0 or measured.get('job_assigned_before_child_execution') is not True
                or measured.get('sample_interval_seconds') != .01
                or measured.get('timing_basis') != 'parent_perf_counter_suspended_launch_to_process_exit_v3'
                or any(measured.get(flag) is not False for flag in
                       ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated'))):
            raise ValueError('compiler observation was not guarded before execution or did not pass')
        for key, limit in (('peak_private_bytes', 256 * MIB), ('peak_job_private_bytes', 256 * MIB),
                           ('peak_working_set_bytes', 64 * MIB)):
            peak = measured.get(key)
            if not numeric(peak) or peak < 0 or peak > limit:
                raise ValueError('compiler observation exceeds or lacks its resource peak: ' + key)
        command = measured.get('command')
        if (not isinstance(command, list) or not command or not all(isinstance(part, str) and part for part in command)
                or measured.get('command_sha256') != compiler_command_sha256(command)):
            raise ValueError('compiler command is absent or not bound to its exact argv hash')
        compiler = Path(command[0])
        if (not compiler.is_absolute() or measured.get('compiler_sha256') != digest
                or sha(compiler.resolve(strict=True)) != digest):
            raise ValueError('compiler observation used a different or unidentified executable')
        expected = [command[0], operation, '--project=' + str(project)]
        if operation == 'build':
            expected += ['--output=' + str(project.parent / 'program.exe'), '--no-cache']
        if command != expected or not project.is_file():
            raise ValueError('compiler command differs from its required fresh project/build inventory')
        return []
    except (OSError, ValueError, TypeError, KeyError) as error:
        return [str(error)]


def compiler_resource_errors(value, group_name, digest, report_directory):
    errors = []
    try:
        if report_directory is None:
            raise ValueError('compiler resource evidence needs the exact fresh group report directory')
        root = Path(report_directory).resolve(strict=True)
        if group_name == 'sh38-network':
            expected = {(directory, operation) for directory, operations in (
                ('client-native', ('check', 'build')), ('server-native', ('check', 'build')),
                ('client-script', ('check',)), ('server-script', ('check',)), ('server-load', ('check', 'build')))
                for operation in operations}
            rows = value.get('compiler_resource_observations')
            if not isinstance(rows, list) or len(rows) != len(expected):
                raise ValueError('network qualification requires all eight compiler check/build observations')
            found = set()
            for measured in rows:
                if not isinstance(measured, dict):
                    raise ValueError('network compiler observation is not an object')
                command = measured.get('command', [])
                if (not isinstance(command, list) or len(command) < 3 or not all(isinstance(part, str) for part in command)
                        or not command[2].startswith('--project=')):
                    raise ValueError('network compiler observation lacks a project command')
                project = Path(command[2][len('--project='):])
                identity = (project.parent.name, command[1])
                if (identity not in expected or identity in found or project != root / identity[0] / 'openc.project.json'):
                    raise ValueError('network compiler inventory is missing, duplicated or bound to another report directory')
                found.add(identity)
                errors += compiler_observation_errors(measured, digest, project, command[1])
            if found != expected:
                raise ValueError('network compiler inventory is incomplete')
        else:
            if group_name == 'sh38-filesystem':
                from verify_sh38_files import CASES
                names = [name + '-native' for name, *_ in CASES]
                expected = {name: name for name in names}
                if not names or len(names) != len(expected):
                    raise ValueError('filesystem compiler inventory has no cases or duplicate authored names')
            elif group_name == 'sh38-binary':
                from verify_sh38_binary import CASES
                names = [name + '-native' for name, *_ in CASES] + [
                    'child', 'sample-native', 'sample-usage-native', 'sample-malformed-native',
                    'sample-missing-program-native', 'sample-supervised-child-native',
                    'real-compiler-native', 'maximum-input-native']
                expected = {name: name for name in names}
            elif group_name == 'sh38-documents':
                from verify_sh38_documents import CASES, EXTERNAL_CASES
                expected = {name + '-native': name + '-native' for name, *_ in CASES}
                expected.update({name: name + '-native' for name, *_ in EXTERNAL_CASES})
                expected.update({name + '-native': name + '-native' for name in
                                 ('sample', 'not-found', 'no-overwrite', 'usage', 'invalid-utf8')})
            else:
                raise ValueError('unknown compiler resource inventory: ' + group_name)
            rows = value.get('cases', [])
            if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
                raise ValueError('compiler resource case inventory is not an object list')
            native = [row for row in rows if row.get('mode') == 'native']
            names = [row.get('name') for row in native]
            if len(names) != len(expected) or set(names) != set(expected):
                raise ValueError('native compiler resource inventory is missing, duplicated or unexpected')
            if any('compiler_measurement' in row for row in rows if row.get('mode') != 'native'):
                raise ValueError('compiler measurements appeared outside the native build inventory')
            for row in native:
                if not isinstance(row.get('build'), dict) or row['build'].get('exit') != 0:
                    raise ValueError('native compiler build record did not pass')
                errors += compiler_observation_errors(row.get('compiler_measurement'), digest,
                    root / expected[row['name']] / 'openc.project.json', 'build')
    except (ImportError, OSError, ValueError, TypeError, KeyError) as error:
        errors.append(str(error))
    return ['compiler resource evidence: ' + error for error in errors]


def filesystem_errors(value):
    try:
        from verify_sh38_files import CASES
        names = [name for name, *_ in CASES]
        if (not names or not all(isinstance(name, str) and name for name in names)
                or len(names) != len(set(names))):
            raise ValueError('filesystem verifier requires a nonempty unique authored case inventory')
        if value.get('execution') != 'both' or value.get('libraries') != 'embedded':
            raise ValueError('filesystem qualification requires both execution modes and embedded libraries')
        rows = value.get('cases')
        if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
            raise ValueError('filesystem observations are missing or malformed')
        expected = {(name + '-' + mode, mode) for name in names for mode in ('native', 'script')}
        identities = [(row.get('name'), row.get('mode')) for row in rows]
        if (len(identities) != len(expected) or set(identities) != expected
                or any(row.get('status') != 'PASS' for row in rows)):
            raise ValueError('filesystem native/script inventory is incomplete, duplicated or failed')
        return []
    except (ImportError, OSError, ValueError, TypeError, KeyError) as error:
        return ['mandatory filesystem evidence: ' + str(error)]


def sh38_report_errors(value, group, digest, contract=None, network_profile=None, runtime_project=None, report_directory=None):
    contract = contract or load_contract()
    if not isinstance(value, dict):
        return ['new group report is not an object']
    errors = []
    if value.get('status') != 'PASS' or value.get('partial') is not False:
        errors.append('new group must explicitly pass its complete, nonpartial suite')
    if value.get('sha256', value.get('compiler_sha256')) != digest:
        errors.append('new group used a different or unidentified compiler')
    rows = value.get('cases', [])
    valid_rows = isinstance(rows, list) and all(isinstance(row, dict) for row in rows)
    identities = [row.get('id', str(row.get('name', '')) + (':' + str(row['mode']) if 'mode' in row else ''))
                  for row in rows] if valid_rows else []
    if (not identities or any(not isinstance(identity, str) or not identity for identity in identities)
            or len(identities) != len(set(identities))
            or any(row.get('status') != 'PASS' for row in rows)):
        errors.append('new group lacks nonempty unique passing observations')
    coverage = value.get('coverage', [])
    if not isinstance(coverage, list) or not all(isinstance(name, str) for name in coverage) or not set(group['coverage']).issubset(coverage):
        errors.append('new group coverage is incomplete')
    if group['name'] == 'sh38-scripting':
        from verify_sh38_scripting import FIXTURES, expected_observations, load_fixtures
        expected = expected_observations(load_fixtures())
        if value.get('required_cases') != expected or identities != expected or value.get('fixture_sha256') != sha(FIXTURES):
            errors.append('scripting observations do not cover the exact authored fixture inventory')
    if group['name'].startswith('sh38-programs-'):
        programs = value.get('programs', [])
        valid_programs = isinstance(programs, list) and all(isinstance(program, dict) for program in programs)
        names = [program.get('name') for program in programs] if valid_programs else []
        mode = 'script' if group['arguments'] else 'native-script'
        if (not all(isinstance(name, str) for name in names) or sorted(names) != sorted(contract['acceptance_programs'])
                or any(program.get('status') != 'PASS' or program.get('execution') != mode for program in programs)):
            errors.append('all seven maintained programs must pass in the selected execution mode')
    if group['name'] == 'sh38-network':
        errors += network_errors(value, profile_path=network_profile)
    if group['name'] in {'sh38-network', 'sh38-binary', 'sh38-documents', 'sh38-filesystem'}:
        errors += compiler_resource_errors(value, group['name'], digest, report_directory)
    if group['name'] == 'sh38-filesystem':
        errors += filesystem_errors(value)
    if group['name'] == 'sh38-utilities':
        errors += wide_copy_errors(value, digest)
    if group['name'] == 'sh38-data':
        errors += allocator_errors(value, digest, runtime_project)
        try:
            from verify_sh38_vm_cache import qualification_errors
            errors += qualification_errors(value, digest, runtime_project)
        except (ImportError, OSError, ValueError, TypeError, KeyError) as error:
            errors.append('mandatory VM-cache evidence validation failed: ' + str(error))
    return errors


def bootstrap_errors(build, digest, root=ROOT):
    errors = validate_chain(build, digest, root)
    if (build.get('schema') != 'openc.sh28.pinned_bootstrap.v1'
            or build.get('base_commit') != BASE_COMMIT
            or build.get('seed', {}).get('sha256') != LEGACY_SEED
            or build.get('transition_byte_exact_fixed_point') is not True):
        errors.append('full pinned-seed provenance and bridge fixed point required')
    bridge = build.get('compiler_core_bridge', {})
    observation = bridge.get('measurement', {})
    transitions = build.get('transition_stages', [])
    if (not transitions or bridge.get('status') != 'PASS' or bridge.get('bootstrap_only') is not True
            or bridge.get('size', {}).get('status') != 'PASS'
            or bridge.get('size', {}).get('bytes', 13 * MIB) > 12 * MIB
            or bridge.get('input_compiler_sha256') != transitions[-1].get('size', {}).get('sha256')
            or observation.get('job_assigned_before_child_execution') is not True
            or observation.get('peak_private_bytes', 257 * MIB) > 256 * MIB
            or observation.get('peak_job_private_bytes', 257 * MIB) > 256 * MIB
            or observation.get('peak_working_set_bytes', 65 * MIB) > 64 * MIB
            or any(observation.get(key, True) for key in ('exit_code', 'memory_limit_exceeded',
                'timed_out', 'stdout_truncated', 'stderr_truncated'))):
        errors.append('compiler-only bridge provenance/resource/size guard did not pass')
    try:
        if sha(Path(bridge['executable'])) != bridge['size']['sha256']:
            errors.append('compiler-only bridge executable changed')
        snapshot = Path(bridge['project']).parent / 'snapshot'
        records = bridge['files']
        if not records:
            errors.append('compiler-only bridge source binding is empty')
        for record in records:
            if sha(root / record['path']) != record['source_sha256'] or sha(snapshot / record['path']) != record['snapshot_sha256']:
                errors.append('compiler-only bridge source binding changed: ' + record['path'])
    except (OSError, ValueError, KeyError, TypeError) as error:
        errors.append('cannot bind compiler-only bridge: ' + str(error))
    return errors


def complete(report):
    required = report.get('required_gates', [])
    rows = report.get('gates', [])
    return (bool(required) and len(required) == len(set(required)) and not report.get('errors')
            and [row.get('name') for row in rows] == required
            and all(row.get('status') == 'PASS' and not row.get('errors') for row in rows))


def run_selected_gates(selected, verify, record):
    fast = [gate for gate in selected if gate.name in PARALLEL_FAST_GATES]
    with ThreadPoolExecutor(max_workers=2) as pool:
        futures = [pool.submit(verify, gate) for gate in fast]
        for future in as_completed(futures):
            record(future.result())
    for gate in selected:
        if gate.name not in PARALLEL_FAST_GATES:
            record(verify(gate))


def validate_gate_bindings(compiler, digest, frozen, network_profile, network_digest, runtime_project, runtime_binding):
    validate_identity(ROOT, compiler, digest, frozen, frozen['fingerprint'])
    if sha(network_profile) != network_digest:
        raise ValueError('resolved network profile changed during qualification')
    if runtime_project_binding(runtime_project) != runtime_binding:
        raise ValueError('frozen runtime project or sources changed during qualification')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--freeze-source', action='store_true')
    parser.add_argument('--freeze-network-profile', action='store_true')
    parser.add_argument('--network-profile', type=Path)
    parser.add_argument('--list-gates', action='store_true')
    parser.add_argument('--compiler', type=Path)
    parser.add_argument('--bootstrap-report', type=Path)
    parser.add_argument('--source-freeze', type=Path)
    parser.add_argument('--baseline', type=Path)
    args = parser.parse_args()
    if sum((args.freeze_source, args.freeze_network_profile, args.list_gates)) > 1:
        parser.error('choose one freeze/list action or the full qualification action')
    output = args.output.resolve()
    if not output.is_relative_to((ROOT / 'build-output/z28').resolve()):
        parser.error('evidence must be under ignored build-output/z28')
    if args.list_gates:
        selected = matrix(args.compiler or Path('openc.exe'), output,
            args.baseline or Path('baseline.exe'), ROOT / 'compiler/selfhost/openc.project.json', args.network_profile)
        print(json.dumps([gate.name for gate in selected], indent=2))
        return 0
    output.mkdir(parents=True, exist_ok=False)
    if args.freeze_source:
        write(output / 'source-freeze.json', source_inventory(ROOT))
        return 0
    if args.freeze_network_profile:
        try:
            print(json.dumps(freeze_network_profile(output), indent=2))
            return 0
        except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
            print('network profile freeze failed: ' + str(error), file=sys.stderr)
            return 1
    report = {'schema': 'openc.sh38.qualification.v1', 'status': 'FAIL', 'milestone_complete': False,
              'partial': False, 'gates': [], 'errors': [], 'required_gates': [],
              'scope': 'Windows x64 language/compiler/libraries/CLI and headless automation/networking; no GUI qualification or publication',
              'excluded_historical_gates': EXCLUDED, 'network_isolation_qualified': False,
              'copy_alone_scope': 'functional copy-only tests retained; privileged Firewall isolation remains an external release gate'}
    try:
        if not all((args.compiler, args.bootstrap_report, args.source_freeze, args.baseline, args.network_profile)):
            raise ValueError('compiler, pinned bootstrap report, frozen source, pinned baseline and resolved network profile are required')
        contract = load_contract()
        compiler = args.compiler.resolve(strict=True)
        digest = sha(compiler)
        frozen = json.loads(args.source_freeze.read_text(encoding='utf-8'))
        build = json.loads(args.bootstrap_report.read_text(encoding='utf-8'))
        validate_identity(ROOT, compiler, digest, frozen, frozen['fingerprint'])
        network_profile = args.network_profile.resolve(strict=True)
        from verify_sh38_network import hardware
        network_profile_binding(network_profile, source_fingerprint=frozen['fingerprint'], observed_hardware=hardware())
        network_digest = sha(network_profile)
        errors = bootstrap_errors(build, digest)
        if errors:
            raise ValueError('; '.join(errors))
        runtime_project = Path(build['full_build']['project']).resolve(strict=True)
        runtime_binding = runtime_project_binding(runtime_project)
        report.update(compiler=inspect(compiler), source_fingerprint=frozen['fingerprint'],
            source_freeze={'path': str(args.source_freeze.resolve()), 'sha256': sha(args.source_freeze)},
            bootstrap_report={'path': str(args.bootstrap_report.resolve()), 'sha256': sha(args.bootstrap_report)},
            contract={'path': str(CONTRACT), 'sha256': sha(CONTRACT)})
        report['network_profile'] = {'path': str(network_profile), 'sha256': network_digest}
        report['runtime_project'] = runtime_binding
        if report['compiler']['status'] != 'PASS':
            raise ValueError('complete executable violates 12 MiB/PE guard')
        report['errors'] += acceptance_errors(contract=contract)
        selected = matrix(compiler, output, args.baseline.resolve(strict=True), runtime_project, network_profile)
        report['required_gates'] = [gate.name for gate in selected]
        report['execution'] = {'maximum_parallel_gates': 2,
            'parallel_fast_gates': [gate.name for gate in selected if gate.name in PARALLEL_FAST_GATES],
            'serial_gates': [gate.name for gate in selected if gate.name not in PARALLEL_FAST_GATES],
            'native_retention_last_alone': selected[-1].name == 'native-retention'}
        groups = {group['name']: group for group in contract['new_groups']}
        def verify(gate):
            validate_gate_bindings(compiler, digest, frozen, network_profile, network_digest, runtime_project, runtime_binding)
            row = run_gate(gate, output)
            if gate.name in groups and row.get('report'):
                value = json.loads(Path(row['report']['path']).read_text(encoding='utf-8-sig'))
                row['errors'] += sh38_report_errors(value, groups[gate.name], digest, contract, network_profile, runtime_project,
                                                    Path(row['report']['path']).parent)
                if row['errors']:
                    row['status'] = 'FAIL'
            validate_gate_bindings(compiler, digest, frozen, network_profile, network_digest, runtime_project, runtime_binding)
            row.update(compiler_sha256=digest, source_fingerprint=frozen['fingerprint'])
            return row
        observations = {}
        def record(row):
            name = row['name']
            if name in observations or name not in report['required_gates']:
                raise ValueError('duplicate or unexpected qualification gate observation: ' + name)
            observations[name] = row
            report['gates'] = [observations[gate.name] for gate in selected if gate.name in observations]
            write(output / (name + '-gate.json'), row)
            write(output / 'qualification.json', report)
        run_selected_gates(selected, verify, record)
        validate_gate_bindings(compiler, digest, frozen, network_profile, network_digest, runtime_project, runtime_binding)
        if complete(report):
            report.update(status='PASS', milestone_complete=True)
    except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
        report['errors'].append(type(error).__name__ + ': ' + str(error))
    report['failed_gates'] = [row['name'] for row in report['gates'] if row['status'] != 'PASS']
    report['remaining_gates'] = [name for name in report['required_gates']
                               if name not in {row['name'] for row in report['gates']}]
    write(output / 'qualification.json', report)
    print(json.dumps({key: report[key] for key in ('status', 'failed_gates', 'remaining_gates', 'errors')}, indent=2))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
