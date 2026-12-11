"""Build and exercise the three public-API-only SH-37 command-line programs."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
PROGRAMS = ('SH37_TEXT_FILTER', 'SH37_FOLDER_SEARCH', 'SH37_TASK_RUNNER')
LIBRARIES = ('file', 'io', 'memory', 'path', 'process', 'text')
CHILD = '''import system.io;
import system.process;
import system.text;
i32 main() {
    usize count = process.argument_count();
    if count > 0 && process.argument(0) == "hang" { while true { } }
    if count > 0 && process.argument(0) == "flood" {
        usize flood_index = 0;
        while flood_index < 131072 { io.print("abcdefghijklmnopqrstuvwxyz012345"); io.error("ABCDEFGHIJKLMNOPQRSTUVWXYZ012345"); flood_index = flood_index + 1; }
        return 0;
    }
    if count == 2 && process.argument(0) == "exit" {
        i64 code; status parsed = text.parse_i64(process.argument(1), out code);
        if !parsed.ok { return 2; } return cast(i32, code);
    }
    io.print("argc="); io.print(count); io.println("");
    usize index = 0;
    while index < count { io.print("arg="); io.println(process.argument(index)); index = index + 1; }
    io.print("cwd="); io.println(process.current_directory());
    io.error("child stderr 世界🙂\\n");
    return 0;
}
'''


def project(output, source, disk_libraries):
    modules = {'app.main': [str(source).replace('\\', '/')]}
    for name in LIBRARIES:
        relative = 'standard_library/system.' + name + '/source/' + name + '.p'
        modules['system.' + name] = [str(ROOT / relative).replace('\\', '/') if disk_libraries else '@openc/' + relative]
    path = output / 'openc.project.json'
    path.write_text(json.dumps({'name': output.name, 'edition': 'OpenC 1.0', 'profile': 'standard',
                                'target': 'windows-x86_64', 'modules': modules}, indent=2) + '\n', encoding='utf-8')
    return path


def command(arguments, *, stdin=None, cwd=ROOT, timeout=30):
    begin = time.perf_counter()
    result = subprocess.run([str(value) for value in arguments], input=stdin, cwd=cwd,
                            capture_output=True, timeout=timeout, creationflags=subprocess.CREATE_NO_WINDOW)
    return result, round((time.perf_counter() - begin) * 1000, 3)


def verify(executable, output, disk_libraries=False, script_mode=False):
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    report = {'status': 'FAIL', 'sha256': digest, 'library_source': 'disk-diagnostic' if disk_libraries else 'embedded',
              'programs': [], 'cases': [], 'gui': False, 'execution': 'cli-script' if script_mode else 'native'}
    try:
        binaries = {}
        for name in (*PROGRAMS, 'child'):
            directory = output / name
            directory.mkdir()
            if name == 'child':
                source = directory / 'main.p'
                source.write_text(CHILD, encoding='utf-8')
            else:
                source = ROOT / 'programs' / name / 'main.p'
                authored = source.read_text(encoding='utf-8')
                assert 'unsafe' not in authored and 'external(' not in authored, 'Acceptance programs must use public safe APIs'
                if script_mode:
                    source = directory / 'main.p'
                    source.write_text(authored + '\nprocess.exit(main());\n', encoding='utf-8')
            manifest = project(directory, source, disk_libraries)
            if script_mode and name != 'child':
                binaries[name] = source
                report['programs'].append({'name': name, 'execution': 'cli-script', 'source': str(source)})
                continue
            program = directory / 'program.exe'
            built, elapsed = command([executable, 'build', '--project=' + str(manifest), '--output=' + str(program), '--no-cache'])
            detail = {'name': name, 'build_exit': built.returncode, 'build_ms': elapsed,
                      'stdout': built.stdout.decode('utf-8', 'replace'), 'stderr': built.stderr.decode('utf-8', 'replace')}
            report['programs'].append(detail)
            assert built.returncode == 0, detail
            binaries[name] = program

        def case(name, arguments, expected_exit, *, stdin=None, stdout=None, stderr=None, cwd=ROOT):
            if script_mode and Path(arguments[0]).suffix == '.p':
                arguments = [executable, 'script', arguments[0], '--', *arguments[1:]]
            result, elapsed = command(arguments, stdin=stdin, cwd=cwd)
            row = {'name': name, 'exit': result.returncode, 'elapsed_ms': elapsed,
                   'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace'),
                   'stdout_bytes': len(result.stdout), 'stderr_bytes': len(result.stderr)}
            report['cases'].append(row)
            assert result.returncode == expected_exit, row
            if stdout is not None:
                assert result.stdout == stdout, row
            if stderr is not None:
                assert result.stderr == stderr, row
            row['status'] = 'PASS'
            return result

        filtered = binaries['SH37_TEXT_FILTER']
        case('filter-empty', [filtered], 0, stdin=b'', stdout=b'', stderr=b'')
        content = 'first 世界🙂\nsecond\r\nlast'.encode()
        case('filter-copy-unicode', [filtered], 0, stdin=content, stdout=content, stderr=b'')
        case('filter-uppercase', [filtered, '--upper'], 0, stdin=content, stdout='FIRST 世界🙂\nSECOND\r\nLAST'.encode(), stderr=b'')
        data = bytes(range(256)) * 2048
        case('filter-byte-preserving-chunk-boundaries', [filtered], 0, stdin=data, stdout=data, stderr=b'')
        case('filter-usage', [filtered, '--unknown'], 2, stdin=b'', stdout=b'')

        tree = output / 'tree 世界🙂'
        (tree / 'nested').mkdir(parents=True)
        (tree / 'one.txt').write_text('needle 世界🙂\n', encoding='utf-8')
        (tree / 'nested/two.txt').write_text('second needle\n', encoding='utf-8')
        (tree / 'empty.txt').write_bytes(b'')
        folder = binaries['SH37_FOLDER_SEARCH']
        found = case('folder-recursive-unicode', [folder, tree, 'needle'], 0, stderr=b'')
        paths = {Path(line.decode()).resolve() for line in found.stdout.splitlines()}
        assert paths == {(tree / 'one.txt').resolve(), (tree / 'nested/two.txt').resolve()}, paths
        case('folder-absent-search', [folder, tree, 'not-present'], 0, stdout=b'', stderr=b'')
        case('folder-missing', [folder, tree / 'missing', 'needle'], 3, stdout=b'')
        case('folder-usage', [folder], 2, stdout=b'')
        (tree / 'invalid.bin').write_bytes(b'\xff\xfe')
        case('folder-invalid-utf8', [folder, tree, 'needle'], 3)

        runner = binaries['SH37_TASK_RUNNER']
        child = binaries['child']
        work = output / 'working directory 世界🙂'
        work.mkdir()
        result = case('runner-spaces-quotes-empty-unicode', [runner, '5000', work, child, '', 'spaces 世界🙂', 'quoted"value', 'trailing\\'], 0,
                      stderr='child stderr 世界🙂\n'.encode())
        expected = 'argc=4\narg=\narg=spaces 世界🙂\narg=quoted"value\narg=trailing\\\n'
        assert result.stdout.startswith(expected.encode()), result.stdout
        assert Path(result.stdout.decode().split('cwd=', 1)[1].strip()).resolve() == work.resolve()
        case('runner-nonzero-child', [runner, '5000', work, child, 'exit', '7'], 7, stdout=b'', stderr=b'')
        case('runner-timeout', [runner, '50', work, child, 'hang'], 4, stdout=b'', stderr=b'Child timed out\n')
        case('runner-output-limit', [runner, '5000', work, child, 'flood'], 5, stdout=b'', stderr=b'Child output limit exceeded\n')
        for repetition in range(1, 10):
            case('runner-output-limit-repeat-' + str(repetition), [runner, '5000', work, child, 'flood'], 5,
                 stdout=b'', stderr=b'Child output limit exceeded\n')
        case('runner-missing-program', [runner, '5000', work, work / 'missing.exe'], 3, stdout=b'')
        case('runner-missing-directory', [runner, '5000', work / 'missing', child], 3, stdout=b'')
        case('runner-invalid-timeout', [runner, '18446744073709551616', work, child], 2, stdout=b'')
        case('runner-usage', [runner], 2, stdout=b'')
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
    parser.add_argument('--disk-libraries', action='store_true', help='Diagnostic only; does not qualify bundled libraries')
    parser.add_argument('--script', action='store_true', help='Execute each public-API program as a CLI script with explicit process.exit(main())')
    arguments = parser.parse_args()
    result = verify(arguments.executable.resolve(strict=True), arguments.output.resolve(), arguments.disk_libraries, arguments.script)
    print(json.dumps({'status': result['status'], 'sha256': result['sha256'], 'cases': len(result['cases'])}))
