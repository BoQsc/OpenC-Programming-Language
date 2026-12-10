"""Exercise SH-37 source-local name lookup through public check and build."""
import argparse
import hashlib
import json
import re
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
CASES = (
    ('own-type-overrides-imports', 'import library.alpha;\nimport library.beta;\nstruct Item { u64 number; }\ni32 main() { return cast(i32, size_of(Item)); }', True, 8),
    ('own-constructor-overrides-imports', 'import library.alpha;\nimport library.beta;\nstruct Item { i32 number; }\ni32 main() { Item value = Item{number = 9}; return value.number; }', True, 9),
    ('initializer-diagnostic-lf', '// Unicode 世界🙂\ni32 main() {\n    i32 invalid = true;\n    return 0;\n}', False, None),
    ('initializer-diagnostic-crlf', '// Unicode 世界🙂\r\ni32 main() {\r\n    i32 invalid = true;\r\n    return 0;\r\n}', False, None),
    ('loop-failed-output-publication', 'status example(bool first, bool second, out i32 result) { while first { result = 7; if second { break; } return status{code = 0}; } return status{code = 3}; }\ni32 main() { return 0; }', False, None),
    ('imported-type', 'import library.alpha;\ni32 main() { return cast(i32, size_of(Item)); }', True, 4),
    ('missing-type-import', 'i32 main() { return cast(i32, size_of(Item)); }', False, None),
    ('imported-call', 'import library.alpha;\ni32 main() { return alpha.visible(); }', True, 7),
    ('missing-call-import', 'i32 main() { return alpha.visible(); }', False, None),
    ('missing-full-call-import', 'i32 main() { return library.alpha.visible(); }', False, None),
    ('private-call', 'import library.alpha;\ni32 main() { return alpha.hidden(); }', False, None),
    ('short-constructor', 'import library.alpha;\ni32 main() { Item value = Item{number = 7}; return value.number; }', True, 7),
    ('mixed-constructor', 'import library.alpha;\ni32 main() { Item value = alpha.Item{number = 7}; return value.number; }', True, 7),
    ('qualified-constructor', 'import library.alpha;\ni32 main() { alpha.Item value = alpha.Item{number = 7}; return value.number; }', True, 7),
    ('ambiguous-type', 'import library.alpha;\nimport library.beta;\ni32 main() { return cast(i32, size_of(Item)); }', False, None),
    ('qualified-collision', 'import library.alpha;\nimport library.beta;\ni32 main() { return cast(i32, size_of(beta.Item)); }', True, 8),
    ('private-type', 'import library.alpha;\ni32 main() { return cast(i32, size_of(Secret)); }', False, None),
    ('idempotent-import', 'import library.alpha;\nimport library.alpha;\ni32 main() { return alpha.visible(); }', True, 7),
    ('unknown-type', 'i32 main() { return cast(i32, size_of(Unknown)); }', False, None),
    ('comment-is-not-import', '// import library.alpha;\ni32 main() { return alpha.visible(); }', False, None),
    ('separate-success-and-failure', 'status example(bool success, out i32 result) { if success { result = 7; return status{code = 0}; } return status{code = 3}; }\ni32 main() { i32 result; status attempted = example(false, out result); if attempted.ok { return result; } return 0; }', True, 0),
    ('failed-output-publication', 'status example(out i32 result) { result = 7; return status{code = 3}; }\ni32 main() { return 0; }', False, None),
    ('conditional-failed-output-publication', 'status example(bool success, out i32 result) { if success { result = 7; } return status{code = 3}; }\ni32 main() { return 0; }', False, None),
)


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    report = {'status': 'FAIL', 'sha256': digest, 'cases': [], 'gui': False}
    try:
        for name, source, accepted, expected_exit in CASES:
            for reverse in (False, True):
                directory = output / (name + ('-reordered' if reverse else ''))
                directory.mkdir()
                (directory / 'main.p').write_bytes((source + '\n').encode('utf-8'))
                (directory / 'alpha.p').write_text('export struct Item { i32 number; }\nstruct Secret { i32 number; }\nexport i32 visible() { return 7; }\ni32 hidden() { return 9; }\n', encoding='utf-8')
                (directory / 'beta.p').write_text('export struct Item { u64 other; }\n', encoding='utf-8')
                modules = {'app.main': ['main.p'], 'library.alpha': ['alpha.p'], 'library.beta': ['beta.p']}
                if reverse:
                    modules = dict(reversed(list(modules.items())))
                project = directory / 'openc.project.json'
                project.write_text(json.dumps({'name': name, 'edition': 'OpenC 1.0', 'profile': 'standard', 'target': 'windows-x86_64', 'modules': modules}), encoding='utf-8')
                row = {'name': name, 'reordered': reverse, 'expected_acceptance': accepted, 'commands': []}
                report['cases'].append(row)
                for mode in ('check', 'build'):
                    command = [str(executable), mode, '--project=' + str(project)]
                    if mode == 'build':
                        command.extend(['--output=' + str(directory / 'program.exe'), '--no-cache'])
                    result = subprocess.run(command, cwd=ROOT, capture_output=True, timeout=30, creationflags=subprocess.CREATE_NO_WINDOW)
                    detail = {'mode': mode, 'exit_code': result.returncode, 'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace')}
                    row['commands'].append(detail)
                    assert (result.returncode == 0) == accepted, (name, reverse, detail)
                    if mode == 'build' and name.startswith('initializer-diagnostic-'):
                        record = re.search(r'ACCEPTANCE_DETAIL locals initializer_type \d+ (\d+) \d+', detail['stdout'])
                        assert record, detail
                        start = int(record[1])
                        prefix = (source+'\n').encode('utf-8')[:start]
                        line = prefix.count(b'\n')+1
                        column = len(prefix.rsplit(b'\n',1)[-1])+1
                        location = f'main.p:{line}:{column}:'
                        assert location in detail['stderr'], (location, detail)
                        assert location in row['commands'][0]['stderr'], row['commands'][0]
                    if mode == 'build' and accepted:
                        executed = subprocess.run([str(directory / 'program.exe')], capture_output=True, timeout=10, creationflags=subprocess.CREATE_NO_WINDOW)
                        detail['program_exit_code'] = executed.returncode
                        assert executed.returncode == expected_exit, (name, executed.returncode, expected_exit)
                script = directory/'script.p'
                script.write_bytes(('import system.io;\n'+source+'\ni32 sh37_result = main(); io.print(sh37_result);\n').encode('utf-8'))
                modules['app.main'] = ['script.p']
                for module in ('file', 'io', 'memory', 'path', 'process', 'text'):
                    modules['system.'+module] = []
                project.write_text(json.dumps({'name': name, 'modules': modules}), encoding='utf-8')
                result = subprocess.run([str(executable), 'script', str(script)], cwd=directory,
                    capture_output=True, timeout=30, creationflags=subprocess.CREATE_NO_WINDOW)
                detail = {'mode': 'script', 'exit_code': result.returncode, 'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace')}
                row['commands'].append(detail)
                assert (result.returncode == 0) == accepted, (name, reverse, detail)
                if accepted:
                    assert result.stdout == str(expected_exit).encode() and result.stderr == b'', detail
                row['status'] = 'PASS'
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
        report['status'] = 'PASS'
    except Exception as error:
        report['error'] = str(error)
        raise
    finally:
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    arguments = parser.parse_args()
    result = verify(arguments.executable.resolve(strict=True), arguments.output.resolve())
    print(json.dumps({'status': result['status'], 'sha256': result['sha256'], 'cases': len(result['cases'])}))
