"""Bind internal cache ownership/invalidation checks to a frozen compiler project."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'compiler/selfhost'))
from windows_process_measure import run_measured

EXPECTED_CASES = ('producer-map-and-reuse-ok', 'hard-cap-and-no-eviction-ok', 'failed-cell-rollback-ok',
                  'generation-invalidation-and-persistence-ok', 'recursive-fresh-frames-ok', 'cache-release-ok')


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def qualification_errors(value, digest, runtime_project):
    errors = []
    try:
        if value.get('cache_probe_required') is not True:
            errors.append('mandatory function-cache ownership probe is absent')
        probe = value.get('cache_probe')
        if not isinstance(probe, dict):
            raise ValueError('mandatory function-cache report is absent')
        project = runtime_project.resolve(strict=True)
        configuration = json.loads(project.read_text(encoding='utf-8'))
        bindings = {}
        for sources in configuration['modules'].values():
            for source in sources:
                path = (project.parent / source).resolve(strict=True)
                bindings[str(path)] = sha(path)
        fixture = ROOT / 'standard_library/system.http/tests/vm_cache_probe.p'
        if (probe.get('status') != 'PASS' or probe.get('compiler_sha256') != digest
                or probe.get('cache_hard_limit_bytes') != 16777216
                or Path(probe.get('runtime_project', '')).resolve() != project
                or probe.get('runtime_project_sha256') != sha(project)
                or probe.get('runtime_sources_sha256') != bindings
                or probe.get('probe_sha256') != sha(fixture)):
            errors.append('function-cache probe differs from the compiler, fixture or frozen runtime inputs')
        cases = probe.get('cases', [])
        if ([case.get('name') for case in cases] != list(EXPECTED_CASES)
                or any(case.get('status') != 'PASS' for case in cases)):
            errors.append('function-cache probe needs exactly six passing ownership observations')
        observations = [case for case in value.get('cases', []) if case.get('name') in EXPECTED_CASES]
        if ([case.get('name') for case in observations] != list(EXPECTED_CASES)
                or any(case.get('mode') != 'internal-native' or case.get('status') != 'PASS' for case in observations)):
            errors.append('data qualification lacks its six mandatory internal cache observations')
        for key, private_limit in (('build', 256 * 1024 * 1024), ('measurement', 64 * 1024 * 1024)):
            measured = probe.get(key, {})
            if (measured.get('exit_code') != 0 or measured.get('job_assigned_before_child_execution') is not True
                    or any(measured.get(flag, True) for flag in ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated'))
                    or measured.get('peak_job_private_bytes', private_limit + 1) > private_limit
                    or measured.get('peak_working_set_bytes', 64 * 1024 * 1024 + 1) > 64 * 1024 * 1024):
                errors.append('function-cache ' + key + ' did not pass its unchanged memory/time guards')
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
        errors.append(str(error))
    return errors


def verify(executable, runtime_project, output):
    executable = executable.resolve(strict=True)
    runtime_project = runtime_project.resolve(strict=True)
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    project = json.loads(runtime_project.read_text(encoding='utf-8'))
    report = {'status': 'FAIL', 'compiler_sha256': sha(executable), 'compiler_bytes': executable.stat().st_size,
              'runtime_project': str(runtime_project), 'runtime_project_sha256': sha(runtime_project),
              'runtime_sources_sha256': {}, 'cases': [], 'cache_hard_limit_bytes': 16777216}
    expected = list(EXPECTED_CASES)
    try:
        assert executable.stat().st_size <= 12 * 1024 * 1024
        renamed = 0
        for module, sources in project['modules'].items():
            resolved = []
            for value in sources:
                path = (runtime_project.parent / value).resolve(strict=True)
                report['runtime_sources_sha256'][str(path)] = sha(path)
                if path.name == 'main_driver.p':
                    authored, count = re.subn(r'\bunsafe i32 main\(\)', 'unsafe i32 unused_compiler_entry()', path.read_text(encoding='utf-8'))
                    assert count == 1
                    path = output / 'main_driver.p'
                    path.write_text(authored, encoding='utf-8')
                    renamed += count
                resolved.append(path.as_posix())
            project['modules'][module] = resolved
        assert renamed == 1
        source = output / 'vm_cache_probe.p'
        original = ROOT / 'standard_library/system.http/tests/vm_cache_probe.p'
        source.write_bytes(original.read_bytes())
        report['probe_sha256'] = sha(source)
        project['modules']['openc.selfhost.main'].append(source.as_posix())
        if project.get('windows_manifest'):
            project['windows_manifest'] = (runtime_project.parent / project['windows_manifest']).resolve(strict=True).as_posix()
        project['output_directory'] = (output / 'objects').as_posix()
        manifest = output / 'openc.project.json'
        manifest.write_text(json.dumps(project, indent=2) + '\n', encoding='utf-8')
        binary = output / 'cache-probe.exe'
        built = run_measured([str(executable), 'build', '--project=' + str(manifest), '--output=' + str(binary), '--no-cache'],
                             cwd=ROOT, timeout_seconds=120, max_private_bytes=256 * 1024 * 1024,
                             max_working_set_bytes=64 * 1024 * 1024, max_captured_output_bytes=4 * 1024 * 1024, sample_interval=.01)
        report['build'] = built
        assert built['exit_code'] == 0 and not built['memory_limit_exceeded'] and not built['timed_out'], 'Cache probe build failed'
        events = output / 'cleanup-events.txt'
        events.write_bytes(b'')
        observed = run_measured([str(binary), str(events)], cwd=output, timeout_seconds=120, max_private_bytes=64 * 1024 * 1024,
                               max_working_set_bytes=64 * 1024 * 1024, max_captured_output_bytes=65536, sample_interval=.01)
        report['measurement'] = observed
        lines = observed['stdout'].splitlines()
        report['cases'] = [{'name': name, 'status': 'PASS' if name in lines else 'FAIL'} for name in expected]
        assert observed['exit_code'] == 0 and not observed['memory_limit_exceeded'] and not observed['timed_out'], 'Cache ownership/invalidation probe failed'
        assert lines == expected and observed['stderr'] == '', 'Unexpected cache probe output'
        assert sha(executable) == report['compiler_sha256'] and sha(runtime_project) == report['runtime_project_sha256']
        assert all(sha(Path(path)) == digest for path, digest in report['runtime_sources_sha256'].items()), 'Frozen runtime inputs changed'
        report['status'] = 'PASS'
    except Exception as error:
        report['error'] = repr(error)
    (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--runtime-project', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    arguments = parser.parse_args()
    report = verify(arguments.executable, arguments.runtime_project, arguments.output)
    print(json.dumps({key: value for key, value in report.items() if key not in ('runtime_sources_sha256', 'build')}))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
