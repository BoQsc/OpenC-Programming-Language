"""Qualify SH-37 compiler/libraries on one frozen, pinned-bootstrap binary."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import sys

from bootstrap_sh28 import BASE_COMMIT, LEGACY_SEED
from sh28_size_budget import inspect
from verify_sh28_final import Gate, gates, run_gate, sha, source_inventory, validate_chain, validate_identity, write

ROOT = Path(__file__).resolve().parents[2]
EXCLUDED = {
    'workbench-full': 'GUI outside SH-37',
    'workbench-headless': 'Workbench product lifecycle outside SH-37',
    'console-layout': 'Terminal/editor layout outside SH-37',
    'native-performance': 'Historical cross-language comparison; replaced here by strict native-retention gate, not certified anew',
}


def matrix(compiler, output, baseline, project):
    selected = [gate for gate in gates(ROOT, compiler, output, source_project=project) if gate.name not in EXCLUDED]
    for gate in selected:
        if gate.name in {'content-copy-alone', 'script-cli'}:
            gate.command.remove('--offline')
            gate.policy = 'status'
    for name, script, extra in (
        ('sh37-language', 'verify_sh37_language.py', []),
        ('sh37-libraries', 'verify_sh37_libraries.py', []),
        ('sh37-console', 'verify_sh37_console.py', []),
        ('sh37-programs-native', 'verify_sh37_programs.py', []),
        ('sh37-programs-script', 'verify_sh37_programs.py', ['--script']),
    ):
        destination = output/name
        selected.append(Gate(name, [sys.executable, str(ROOT/'compiler/selfhost'/script),
            '--executable', str(compiler), '--output', str(destination), *extra], str(destination/'report.json'), 'status', 1200))
    selected.append(Gate('generated-reference', [sys.executable, str(ROOT/'scripts/refresh_reference.py'), '--check'], timeout=300))
    selected.append(Gate('reference-examples', [sys.executable, str(ROOT/'compiler/selfhost/verify_sh30_examples.py'),
        '--executable', str(compiler), '--output', str(output/'reference-examples')],
        str(output/'reference-examples/examples.json'), 'status', 1200, 512, None))
    selected.append(Gate('sh37-generator-tests', [sys.executable, str(ROOT/'tests/test_sh37_reference.py')], timeout=120))
    selected.append(Gate('native-retention', [sys.executable, str(ROOT/'compiler/selfhost/verify_sh37_performance.py'),
        '--compiler', str(compiler), '--baseline', str(baseline), '--output', str(output/'native-retention')],
        str(output/'native-retention/report.json'), 'status', 10800, None, None))
    return selected


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--freeze-source', action='store_true')
    parser.add_argument('--compiler', type=Path)
    parser.add_argument('--bootstrap-report', type=Path)
    parser.add_argument('--source-freeze', type=Path)
    parser.add_argument('--baseline', type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    if not output.is_relative_to((ROOT/'build-output/z28').resolve()):
        parser.error('evidence must be under ignored build-output/z28')
    output.mkdir(parents=True, exist_ok=False)
    if args.freeze_source:
        write(output/'source-freeze.json', source_inventory(ROOT))
        return 0
    report = {'schema': 'openc.sh37.qualification.v1', 'status': 'FAIL', 'gates': [],
              'scope': 'Windows x64 language/compiler/libraries/CLI; no GUI qualification or publication',
              'excluded_historical_gates': EXCLUDED,
              'network_isolation_qualified': False,
              'copy_alone_scope': 'functional copy-only tests retained; privileged Firewall isolation remains an external release gate',
              'errors': []}
    try:
        if not all((args.compiler, args.bootstrap_report, args.source_freeze, args.baseline)):
            raise ValueError('compiler, pinned bootstrap report, frozen source and pinned baseline are required')
        compiler = args.compiler.resolve(strict=True)
        digest = sha(compiler)
        frozen = json.loads(args.source_freeze.read_text(encoding='utf-8'))
        build = json.loads(args.bootstrap_report.read_text(encoding='utf-8'))
        validate_identity(ROOT, compiler, digest, frozen, frozen['fingerprint'])
        errors = validate_chain(build, digest, ROOT)
        if (build.get('schema') != 'openc.sh28.pinned_bootstrap.v1' or build.get('base_commit') != BASE_COMMIT
                or build.get('seed', {}).get('sha256') != LEGACY_SEED or build.get('transition_byte_exact_fixed_point') is not True):
            errors.append('full pinned-seed provenance and bridge fixed point required')
        if errors:
            raise ValueError('; '.join(errors))
        bridge = build.get('compiler_core_bridge', {})
        measurement = bridge.get('measurement', {})
        if (bridge.get('status') != 'PASS' or bridge.get('bootstrap_only') is not True
                or bridge.get('size', {}).get('status') != 'PASS'
                or bridge.get('size', {}).get('bytes', 13*1024*1024) > 12*1024*1024
                or bridge.get('input_compiler_sha256') != build['transition_stages'][-1]['size']['sha256']
                or measurement.get('job_assigned_before_child_execution') is not True
                or measurement.get('peak_private_bytes', 257*1024*1024) > 256*1024*1024
                or measurement.get('peak_job_private_bytes', 257*1024*1024) > 256*1024*1024
                or measurement.get('peak_working_set_bytes', 65*1024*1024) > 64*1024*1024
                or any(measurement.get(key, True) for key in ('exit_code', 'memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated'))):
            raise ValueError('compiler-only bridge provenance/resource/size guard did not pass')
        if sha(Path(bridge['executable'])) != bridge['size']['sha256']:
            raise ValueError('compiler-only bridge executable changed')
        snapshot = Path(bridge['project']).parent/'snapshot'
        for record in bridge['files']:
            if sha(ROOT/record['path']) != record['source_sha256'] or sha(snapshot/record['path']) != record['snapshot_sha256']:
                raise ValueError('compiler-only bridge source binding changed: '+record['path'])
        report.update(compiler=inspect(compiler), source_fingerprint=frozen['fingerprint'],
                      source_freeze={'path': str(args.source_freeze.resolve()), 'sha256': sha(args.source_freeze)},
                      bootstrap_report={'path': str(args.bootstrap_report.resolve()), 'sha256': sha(args.bootstrap_report)})
        if report['compiler']['status'] != 'PASS':
            raise ValueError('complete executable violates 12 MiB/PE guard')
        selected = matrix(compiler, output, args.baseline.resolve(strict=True), Path(build['full_build']['project']))
        report['required_gates'] = [gate.name for gate in selected]
        def verify(gate):
            validate_identity(ROOT, compiler, digest, frozen, frozen['fingerprint'])
            row = run_gate(gate, output)
            row.update(compiler_sha256=digest, source_fingerprint=frozen['fingerprint'])
            return row
        parallel = {'sh37-language', 'sh37-libraries', 'sh37-console', 'sh37-programs-native', 'sh37-programs-script',
                    'native-conformance', 'core-differential', 'hosted-differential', 'module-graph-windows',
                    'cli-regression', 'project-regression', 'lsp', 'semantic-lsp', 'evaluator'}
        with ThreadPoolExecutor(max_workers=2) as pool:
            for row in pool.map(verify, [gate for gate in selected if gate.name in parallel]):
                report['gates'].append(row)
                write(output/'qualification.json', report)
        for gate in selected:
            if gate.name in parallel:
                continue
            report['gates'].append(verify(gate))
            write(output/'qualification.json', report)
        validate_identity(ROOT, compiler, digest, frozen, frozen['fingerprint'])
        report['failed_gates'] = [row['name'] for row in report['gates'] if row['status'] != 'PASS']
        if not report['failed_gates'] and len(report['gates']) == len(selected):
            report['status'] = 'PASS'
    except Exception as error:
        report['errors'].append(type(error).__name__+': '+str(error))
    write(output/'qualification.json', report)
    print(json.dumps({key: report[key] for key in ('status', 'errors')}, indent=2))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
