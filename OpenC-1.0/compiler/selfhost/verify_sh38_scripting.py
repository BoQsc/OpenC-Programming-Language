"""Check authored SH-38 scripting behavior without replacing missing features."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
PROPOSAL = ROOT / 'proposals/0002-friendly-scripting'
FIXTURES = PROPOSAL / 'fixtures/scripting.json'
MIB = 1024 * 1024
MODES = ('eval', 'script', 'native-script')
KINDS = {'success', 'compile-error', 'runtime-error'}
NATIVE_ROUTES = (
    'native-run-arguments-streams', 'native-build-independent', 'native-project-main-not-entry',
    'native-syntax-original-location', 'native-declaration-original-location',
    'native-statement-original-location', 'native-compile-no-effects-preserve-output', 'native-argument-errors',
    'native-tooling-entry-provenance',
)
TEXT_PROVIDERS = ('core-text-provider:native', 'core-text-provider:module-coff')
DOWNLOAD_REJECTIONS = tuple(name + ':' + mode for name in ('download-file-http-rejection', 'download-replace-http-rejection')
                            for mode in ('script', 'native-script'))
HTTP_REJECTION_PROVIDER = '''import system.io;
import system.memory;
export struct Options { u32 timeout_ms; usize byte_limit; usize cancel_event; bool allow_http; }
export status get(text url, Options options, out u32 code, out memory.Bytes bytes) { return status{code = 8}; }
export status download(text url, text destination, bool replace, Options options, out usize count) {
    io.println("HTTP_STATUS=8"); return status{code = 8};
}
'''


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        while chunk := stream.read(MIB):
            digest.update(chunk)
    return digest.hexdigest()


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n', encoding='utf-8')


def local_path(directory, name):
    path = (directory / name).resolve()
    if not name or Path(name).is_absolute() or not path.is_relative_to(directory.resolve()):
        raise ValueError('fixture path must remain in its owned directory: ' + name)
    return path


def case_modes(case):
    if case.get('scope') == 'core':
        return ('core',)
    return tuple(case.get('modes', MODES))


def load_fixtures(path=FIXTURES):
    document = json.loads(path.read_text(encoding='utf-8'))
    if document.get('schema') != 'openc.sh38.scripting_fixtures.v1':
        raise ValueError('unsupported SH-38 fixture schema')
    identities = set()
    for collection in ('cases', 'sessions'):
        if not document.get(collection):
            raise ValueError('missing nonempty fixture collection: ' + collection)
        for case in document[collection]:
            identity = case.get('id', '')
            if not re.fullmatch(r'[a-z0-9]+(?:-[a-z0-9]+)*', identity) or identity in identities:
                raise ValueError('missing, unsafe or duplicate fixture identity: ' + identity)
            identities.add(identity)
            if not isinstance(case.get('stdout'), str):
                raise ValueError('fixture requires independent expected stdout: ' + identity)
            if case.get('kind', 'success') not in KINDS or case.get('scope', 'script') not in {'core', 'script'}:
                raise ValueError('unsupported fixture kind/scope: ' + identity)
            if 'modes' in case and (not (case.get('module_overrides') or case.get('legacy_builtin_providers')) or case['modes'] != ['script', 'native-script']):
                raise ValueError('only configured module-override cases may select file execution contexts')
            for name, body in case.get('module_overrides', {}).items():
                if name != 'system.script' or not isinstance(body, str) or not body:
                    raise ValueError('unsupported module-override fixture')
            if 'sdk_copy_suffix' in case and case.get('module_overrides', {}).get('system.script') != '@sdk-copy':
                raise ValueError('SDK copy mutation requires an SDK-copy fixture')
            if collection == 'cases':
                if 'parts' in case:
                    if type(case['parts']) is not int or not 1 <= case['parts'] <= 1024:
                        raise ValueError('invalid multipart fixture count')
                    case['source'] = 'println(text(' + ', '.join(['"x"'] * case['parts']) + '));'
                if 'stdout_repeat' in case:
                    case['stdout'] = 'x' * case['stdout_repeat'] + '\n'
                if not isinstance(case.get('source'), str) or not case['source']:
                    raise ValueError('missing source: ' + identity)
                if 'native_callsite' in case and (case.get('kind') != 'runtime-error'
                        or not isinstance(case['native_callsite'], str) or not case['native_callsite']
                        or case['native_callsite'] not in case['source']):
                    raise ValueError('native checked-failure callsite must identify an original runtime expression')
            elif not isinstance(case.get('stdin'), str):
                raise ValueError('session requires input: ' + identity)
            for pattern in case.get('diagnostics', []):
                re.compile(pattern)
            for field in ('files_before', 'files_after', 'files_absent'):
                for name in case.get(field, []):
                    local_path(ROOT, name)
    return document


def input_bytes(case):
    choices = [name for name in ('stdin', 'stdin_hex', 'stdin_repeat') if name in case]
    if len(choices) > 1:
        raise ValueError('fixture has conflicting input encodings')
    if 'stdin_hex' in case:
        return bytes.fromhex(case['stdin_hex'])
    if 'stdin_repeat' in case:
        return b'x' * case['stdin_repeat'] + b'\n'
    return case.get('stdin', '').encode('utf-8')


def observe(arguments, directory, label, data=b'', timeout=30, prompt=None, before_input=None):
    if before_input is not None and prompt is None:
        raise ValueError('input action requires an observed prompt')
    stdout_path = directory / (label + '.stdout.bin')
    stderr_path = directory / (label + '.stderr.bin')
    command = [str(argument) for argument in arguments]
    row = {'command': command, 'timeout_seconds': timeout, 'timed_out': False}
    environment = os.environ.copy()
    environment['PATH'] = str(Path(environment.get('SystemRoot', r'C:\Windows')) / 'System32')
    for name in ('OPENC_HOME', 'OPENC_ROOT'):
        environment.pop(name, None)
    with tempfile.TemporaryFile() as input_stream, stdout_path.open('wb') as stdout_stream, stderr_path.open('wb') as stderr_stream:
        input_stream.write(data)
        input_stream.seek(0)
        try:
            if prompt is None:
                process = subprocess.Popen(command, cwd=directory, stdin=input_stream, env=environment,
                    stdout=stdout_stream, stderr=stderr_stream,
                    creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
                row['process_id'] = process.pid
                try:
                    row['exit_code'] = process.wait(timeout=timeout)
                finally:
                    if process.poll() is None:
                        process.kill()
                        process.wait()
            else:
                started = time.monotonic()
                process = subprocess.Popen(command, cwd=directory, stdin=subprocess.PIPE, env=environment,
                    stdout=stdout_stream, stderr=stderr_stream,
                    creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
                row['process_id'] = process.pid
                try:
                    expected = prompt.encode('utf-8')
                    while True:
                        with stdout_path.open('rb') as current:
                            visible = current.read(len(expected))
                        if visible == expected:
                            row['prompt_observed_before_input'] = True
                            break
                        if process.poll() is not None or time.monotonic() - started >= timeout:
                            raise RuntimeError('prompt was not visible before input was supplied')
                        time.sleep(.01)
                    if before_input is not None:
                        before_input()
                    process.stdin.write(data)
                    process.stdin.close()
                    row['exit_code'] = process.wait(timeout=max(.001, timeout - (time.monotonic() - started)))
                finally:
                    if process.poll() is None:
                        process.kill()
                        process.wait()
                    if process.stdin and not process.stdin.closed:
                        process.stdin.close()
        except subprocess.TimeoutExpired:
            row.update(exit_code=None, timed_out=True)
    for name, path in (('stdout', stdout_path), ('stderr', stderr_path)):
        row[name] = {'path': str(path), 'bytes': path.stat().st_size, 'sha256': sha(path)}
    if row['timed_out']:
        raise RuntimeError('command exceeded existing fixture deadline: ' + json.dumps(row))
    if any(row[name]['bytes'] > 4 * MIB for name in ('stdout', 'stderr')):
        raise RuntimeError('command exceeded bounded observation output: ' + json.dumps(row))
    return row, stdout_path.read_bytes(), stderr_path.read_bytes()


def check_diagnostics(stderr, case, source=None, native_callsite=False):
    message = stderr.decode('utf-8', 'replace')
    if re.search(r'SH28-BRIDGE|missing runtime bridge', message, re.IGNORECASE):
        raise AssertionError('internal bridge fallback leaked into a user diagnostic: ' + message)
    for pattern in case.get('diagnostics', []):
        if not re.search(pattern, message, re.IGNORECASE):
            raise AssertionError('missing diagnostic explanation ' + pattern + ': ' + message)
    if source and not re.search(re.escape(source.name) + r':\d+:\d+(?::|\r?$)', message, re.MULTILINE):
        raise AssertionError('missing user-source line/column: ' + message)
    if native_callsite:
        call = re.search(r'(?m)^called from ([^\r\n]+):(\d+):(\d+)\r?$', message)
        if not call or source is None or Path(call[1]).resolve() != source.resolve():
            raise AssertionError('native checked failure lacks the actual original user called-from location: ' + message)
        before = case['source'].split(case['native_callsite'], 1)[0]
        expected_line = before.count('\n') + 1
        expected_column = len(before.rsplit('\n', 1)[-1].encode('utf-8')) + 1
        if (int(call[2]), int(call[3])) != (expected_line, expected_column):
            raise AssertionError('native checked failure points to the wrong original user expression: ' + message)
        excerpt = case['source'].splitlines()[expected_line - 1]
        if '  | ' + excerpt + '\n' not in message[call.end():].replace('\r\n', '\n'):
            raise AssertionError('native checked failure lacks the original user source excerpt: ' + message)
    if case.get('kind', 'success') == 'success' and not case.get('diagnostics') and stderr:
        raise AssertionError('unexpected stderr: ' + message)


def check_files(case, directory):
    for name, content in case.get('files_after', {}).items():
        actual = local_path(directory, name).read_bytes()
        if actual != content.encode('utf-8'):
            raise AssertionError('file content differs: ' + name)
    for name in case.get('files_absent', []):
        if local_path(directory, name).exists():
            raise AssertionError('unexpected user effect: ' + name)


def fixture_project(case, source, directory):
    if not case.get('module_overrides') and not case.get('minimal_project') and not case.get('legacy_builtin_providers'):
        return None, []
    modules = {'app.main': [source.name]}
    if case.get('legacy_builtin_providers'):
        modules.update({'system.' + name: [] for name in ('file', 'io', 'memory', 'path', 'process', 'text')})
    identities = []
    for name, body in case.get('module_overrides', {}).items():
        relative = 'overrides/' + name.replace('.', '_') + '.p'
        path = local_path(directory, relative)
        path.parent.mkdir(parents=True, exist_ok=True)
        if body == '@sdk-copy':
            data = (ROOT / 'standard_library/system.script/source/script.p').read_bytes().replace(b'\r\n', b'\n')
            data += case.get('sdk_copy_suffix', '').encode('utf-8')
        else:
            data = body.encode('utf-8')
        path.write_bytes(data)
        modules[name] = [relative]
        identities.append({'module': name, 'path': relative, 'sha256': sha(path), 'sdk_copy': body == '@sdk-copy'})
    project = directory / 'openc.project.json'
    write(project, {'edition': 'OpenC 1.0', 'profile': 'standard', 'target': 'windows-x86_64', 'modules': modules})
    return project, identities


def run_case(executable, case, mode, directory):
    directory.mkdir()
    source = directory / 'task.p'
    source.write_text(case['source'] + '\n', encoding='utf-8')
    for name, content in case.get('files_before', {}).items():
        path = local_path(directory, name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding='utf-8')
    row = {'id': case['id'] + ':' + mode, 'fixture': case['id'], 'mode': mode,
           'status': 'FAIL', 'source_sha256': sha(source), 'observations': [], 'errors': []}
    kind = case.get('kind', 'success')
    try:
        project, identities = fixture_project(case, source, directory)
        row['project_overrides'] = identities
        if mode in {'native-script', 'core'}:
            program = directory / 'program.exe'
            arguments = [executable, 'build']
            if mode == 'native-script':
                arguments.append('--script')
            entry = '--project=' + str(project) if mode == 'core' and project else source
            arguments.extend([entry, '--output=' + str(program), '--no-cache'])
            observation, stdout, stderr = observe(arguments, directory, 'build')
            row['observations'].append(observation)
            if kind == 'compile-error':
                if observation['exit_code'] == 0 or program.exists():
                    raise AssertionError('invalid source produced a successful native artifact')
                if b'MUST_NOT_RUN' in stdout:
                    raise AssertionError('compile failure executed a user effect')
                check_diagnostics(stderr, case, source)
                check_files(case, directory)
                row['status'] = 'PASS'
                return row
            if observation['exit_code'] != 0 or not program.is_file():
                raise AssertionError('native script/Core build failed: ' + stderr.decode('utf-8', 'replace'))
            row['program_sha256'] = sha(program)
            arguments = [program]
        elif mode == 'eval':
            arguments = [executable, 'eval', case['source']]
        else:
            arguments = [executable, 'script', source]
        extra = {'prompt': case['prompt']} if 'prompt' in case else {}
        observation, stdout, stderr = observe(arguments, directory, 'execution', input_bytes(case), **extra)
        row['observations'].append(observation)
        if (observation['exit_code'] == 0) != (kind == 'success'):
            raise AssertionError('unexpected execution exit: ' + str(observation['exit_code']) + ': ' + stderr.decode('utf-8', 'replace'))
        if stdout != case['stdout'].encode('utf-8'):
            raise AssertionError('stdout differs: ' + repr(stdout[:1024]))
        trace = mode == 'native-script' and bool(case.get('native_callsite'))
        check_diagnostics(stderr, case, source if trace or kind == 'compile-error' and mode == 'script' else None, trace)
        check_files(case, directory)
        row['status'] = 'PASS'
    except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
        row['errors'].append(type(error).__name__ + ': ' + str(error))
    return row


def run_session(executable, case, directory):
    directory.mkdir()
    row = {'id': case['id'] + ':repl', 'fixture': case['id'], 'mode': 'repl',
           'status': 'FAIL', 'observations': [], 'errors': []}
    try:
        observation, stdout, stderr = observe([executable, 'repl'], directory, 'session', input_bytes(case))
        row['observations'].append(observation)
        if observation['exit_code'] != 0 or stdout != case['stdout'].encode('utf-8'):
            raise AssertionError('persistent-session exit/stdout differs')
        check_diagnostics(stderr, case)
        row['status'] = 'PASS'
    except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
        row['errors'].append(type(error).__name__ + ': ' + str(error))
    return row


def expected_observations(fixtures):
    identities = [case['id'] + ':' + mode for case in fixtures['cases']
                  for mode in case_modes(case)]
    return identities + [case['id'] + ':repl' for case in fixtures['sessions']] + list(NATIVE_ROUTES) + list(TEXT_PROVIDERS) + list(DOWNLOAD_REJECTIONS)


def verify_download_failures(executable, output):
    output.mkdir()
    rows = []
    for replace in (False, True):
        case = {'id': 'download-replace-http-rejection' if replace else 'download-file-http-rejection',
            'kind': 'runtime-error', 'source': 'import system.script; script.download("https://example.invalid/missing", "preserve.txt"' +
                (', true' if replace else '') + '); io.println("MUST_NOT_RUN");',
            'stdout': 'HTTP_STATUS=8\n', 'diagnostics': [r'download: HTTP response was not 2xx'],
            'files_before': {'preserve.txt': 'preserve existing contents'},
            'files_after': {'preserve.txt': 'preserve existing contents'},
            'module_overrides': {'system.script': '@sdk-copy', 'system.http': HTTP_REJECTION_PROVIDER}}
        for mode in ('script', 'native-script'):
            row = run_case(executable, case, mode, output / (case['id'] + '-' + mode))
            row['scope'] = 'Actual script facade with an explicit typed HTTP status-8 provider; not transport/TLS qualification'
            if row['status'] == 'PASS':
                diagnostic = Path(row['observations'][-1]['stderr']['path']).read_bytes()
                if b'network operation failed' in diagnostic:
                    row['status'] = 'FAIL'
                    row['errors'].append('HTTP rejection was mislabeled as a transport failure')
            rows.append(row)
    return rows


def verify_text_providers(executable, output):
    rows = [{'id': identity, 'mode': identity.rsplit(':', 1)[1], 'status': 'FAIL', 'errors': []}
            for identity in TEXT_PROVIDERS]
    try:
        from verify_sh38_text_provider import verify as verify_provider
        report = verify_provider(executable, output)
        if (report.get('status') != 'PASS' or report.get('partial') is not False
                or report.get('compiler_sha256') != sha(executable)
                or len(report.get('vectors', [])) != 35
                or [row.get('id') for row in report.get('cases', [])] != list(TEXT_PROVIDERS)):
            raise ValueError('complete independent 35-vector PE/COFF provider report required: ' + report.get('error', 'missing identity/inventory'))
        evidence = {'path': str(output / 'report.json'), 'sha256': sha(output / 'report.json')}
        for row, observation in zip(rows, report['cases']):
            row.update(provider_report=evidence, vector_count=observation.get('vector_count'), observation=observation)
            if observation.get('status') != 'PASS' or observation.get('vector_count') != 35:
                raise ValueError('Core provider did not pass all 35 raw IEEE vectors')
            row['status'] = 'PASS'
    except (ImportError, OSError, ValueError, RuntimeError, KeyError, TypeError, subprocess.SubprocessError) as error:
        for row in rows:
            row['status'] = 'FAIL'
            row['errors'].append(type(error).__name__ + ': ' + str(error))
    for row in rows:
        print(row['status'], row['id'], '; '.join(row['errors']), flush=True)
    return rows


def verify_native_routes(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    for identity in NATIVE_ROUTES:
        directory = output / identity
        directory.mkdir()
        row = {'id': identity, 'mode': 'native-route', 'status': 'FAIL', 'errors': [], 'observations': []}
        rows.append(row)
        task = directory / 'task 世界.p'
        program = directory / 'explicit.exe'
        def command(arguments, label, data=b''):
            observation, stdout, stderr = observe(arguments, directory, label, data, timeout=30)
            row['observations'].append(observation)
            leftovers = list(Path(tempfile.gettempdir()).glob('openc-sh28-' + str(observation['process_id']) + '-*'))
            if leftovers:
                raise AssertionError('owned native build temporaries leaked: ' + str(leftovers))
            return observation['exit_code'], stdout, stderr
        try:
            if identity == 'native-run-arguments-streams':
                task.write_text('import system.io; import system.process;\n'
                    'println(process.current_directory()); usize index=0; while index < process.argument_count() { println("[",process.argument(index),"]"); index=index+1; } '
                    'text line; status received=io.read_line(out line); if received.ok { println(line); } else { process.exit(3); } io.error("error-stream\\n"); process.exit(7);\n', encoding='utf-8')
                arguments = ['', '世界🙂', 'two words', 'quoted"value', 'trailing\\']
                code, stdout, stderr = command([executable, 'run', '--script', task, '--', *arguments], 'run', 'input 世界🙂\n'.encode())
                expected = str(directory) + '\n' + ''.join('[' + value + ']\n' for value in arguments) + 'input 世界🙂\n'
                if code != 7 or stdout != expected.encode() or stderr != b'error-stream\n':
                    raise AssertionError('argv/cwd/streams/exit differ: ' + repr((code, stdout, stderr)))
            elif identity == 'native-build-independent':
                task.write_text('println("independent ", 42, true);\n', encoding='utf-8')
                code, stdout, stderr = command([executable, 'build', '--script', task, '--output=' + str(program), '--no-cache'], 'build')
                if code != 0 or stdout or stderr or not program.is_file() or program.with_name(program.name + '.build.json').exists():
                    raise AssertionError('build did not publish only the explicit executable')
                standalone = directory / 'standalone'
                standalone.mkdir()
                copied = standalone / 'program.exe'
                shutil.copyfile(program, copied)
                row['program_sha256'] = sha(copied)
                observation, stdout, stderr = observe([copied], standalone, 'run')
                row['observations'].append(observation)
                if observation['exit_code'] != 0 or stdout != b'independent 42true\n' or stderr:
                    raise AssertionError('independent native script behavior differs')
            elif identity == 'native-project-main-not-entry':
                task.write_text('i32 main(){println("WRONG ENTRY");return 9;} println("script-entry");\n', encoding='utf-8')
                (directory / 'openc.project.json').write_text(json.dumps({'modules': {'A': [task.name]}}, ensure_ascii=False), encoding='utf-8')
                code, stdout, stderr = command([executable, 'run', '--script', task], 'run')
                if code != 0 or stdout != b'script-entry\n' or stderr:
                    raise AssertionError('user main became the native script entry')
            elif identity == 'native-syntax-original-location':
                task.write_bytes(b'\xef\xbb\xbf// Unicode ' + '世界🙂'.encode() + b'\r\ntext okay="value";\r\ntext bad = ;\r\n')
                code, stdout, stderr = command([executable, 'build', '--script', task, '--output=' + str(program)], 'build')
                expected = (str(task) + ':3:12:').encode()
                if code == 0 or expected not in stderr or program.exists():
                    raise AssertionError('BOM/CRLF syntax error lost its original byte/line/column')
            elif identity in {'native-declaration-original-location', 'native-statement-original-location'}:
                if identity == 'native-declaration-original-location':
                    source = '// Unicode 世界🙂\nvoid helper(){does_not_exist();}\nprintln("MUST_NOT_RUN");\n'
                    line = 2
                else:
                    source = '// Unicode 世界🙂\nprintln("MUST_NOT_RUN");\ni32 bad = true;\n'
                    line = 3
                task.write_text(source, encoding='utf-8')
                code, stdout, stderr = command([executable, 'build', '--script', task, '--output=' + str(program)], 'build')
                if code == 0 or program.exists() or not re.search(re.escape(task.name) + ':' + str(line) + r':\d+:', stderr.decode('utf-8', 'replace')):
                    raise AssertionError('expanded native diagnostic lost the original declaration/statement location: ' + stderr.decode('utf-8', 'replace'))
            elif identity == 'native-compile-no-effects-preserve-output':
                task.write_text('println("MUST_NOT_RUN"); write("sentinel.txt","bad"); does_not_exist();\n', encoding='utf-8')
                program.write_bytes(b'existing explicit output must survive failed validation')
                before = program.read_bytes()
                code, stdout, stderr = command([executable, 'build', '--script', task, '--output=' + str(program)], 'build')
                if code == 0 or program.read_bytes() != before or (directory / 'sentinel.txt').exists() or b'MUST_NOT_RUN' in stdout:
                    raise AssertionError('failed build published output or executed user effects')
                code, stdout, stderr = command([executable, 'run', '--script', task], 'run')
                if code == 0 or (directory / 'sentinel.txt').exists() or b'MUST_NOT_RUN' in stdout:
                    raise AssertionError('run executed a compile-failed source')
            elif identity == 'native-tooling-entry-provenance':
                original = 'external(c, "GetCurrentProcessId") unsafe u32 native_id();\nvoid __openc_sh38_script_entry() { unsafe { u32 identifier = native_id(); } }\n'
                generated = '// openc-sh38-script-entry-v1\n' + original + 'i32 main() { return 0; }\n'
                task.write_text(generated, encoding='utf-8')
                project = directory / 'openc.project.json'
                map_path = task.with_name(task.name + '.sh38-map')
                original_path = str(directory / 'original.p').encode('utf-8')
                original_bytes = original.encode('utf-8')
                generated_bytes = generated.encode('utf-8')
                forged = (b'OCS38MAP' + struct.pack('<QQQQ', len(original_path), len(original_bytes), len(generated_bytes), 0)
                          + original_path + original_bytes + generated_bytes)
                for variant in ('no-marker', 'no-map', 'invalid-map', 'forged-map', 'wrong-source', 'duplicate-marker'):
                    manifest = {'modules': {'app.main': [task.name]}}
                    if variant != 'no-marker':
                        manifest['_openc_tooling_script_entry_v1'] = (directory / 'other.p' if variant == 'wrong-source' else task).as_posix()
                    if map_path.exists():
                        map_path.unlink()
                    if variant not in {'no-marker', 'no-map'}:
                        map_path.write_bytes(b'invalid' if variant == 'invalid-map' else forged)
                    encoded = json.dumps(manifest, ensure_ascii=False)
                    if variant == 'duplicate-marker':
                        encoded = encoded[:-1] + ', "_openc_tooling_script_entry_v1": ' + json.dumps(task.as_posix(), ensure_ascii=False) + '}'
                    project.write_text(encoded, encoding='utf-8')
                    code, stdout, stderr = command([executable, 'build', '--project=' + str(project), '--output=' + str(program), '--no-cache'], variant)
                    if code == 0 or program.exists() or not re.search(rb'unsafe', stderr, re.IGNORECASE):
                        raise AssertionError('ordinary Core callable gained tooling privileges from a name, marker or forged map: ' + variant)
            else:
                task.write_text('println("MUST_NOT_RUN");\n', encoding='utf-8')
                original = task.read_bytes()
                for index, arguments in enumerate((['build', '--script'], ['run', '--script'],
                        ['build', '--script', task], ['run', '--script', task, 'unseparated'],
                        ['build', '--script', task, '--output=' + str(task)])):
                    code, stdout, stderr = command([executable, *arguments], 'invalid-' + str(index))
                    if code == 0 or not stderr or b'MUST_NOT_RUN' in stdout or task.read_bytes() != original:
                        raise AssertionError('invalid native script arguments were accepted or changed source')
            row['status'] = 'PASS'
        except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
            row['errors'].append(type(error).__name__ + ': ' + str(error))
        print(row['status'], identity, '; '.join(row['errors']), flush=True)
    return rows


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    digest = sha(executable)
    report = {'schema': 'openc.sh38.scripting.v1', 'status': 'FAIL', 'partial': False,
              'sha256': digest, 'fixture_sha256': sha(FIXTURES), 'cases': [], 'coverage': [],
              'gui': False, 'errors': [],
              'resource_scope': 'Full qualification supplies the retained guarded verification Job; a standalone fixture run does not qualify compiler memory.'}
    try:
        fixtures = load_fixtures()
        report['required_cases'] = expected_observations(fixtures)
        for case in fixtures['cases']:
            for mode in case_modes(case):
                row = run_case(executable, case, mode, output / (case['id'] + '-' + mode))
                report['cases'].append(row)
                write(output / 'report.json', report)
                print(row['status'], row['id'], '; '.join(row['errors']), flush=True)
        for case in fixtures['sessions']:
            row = run_session(executable, case, output / case['id'])
            report['cases'].append(row)
            write(output / 'report.json', report)
            print(row['status'], row['id'], '; '.join(row['errors']), flush=True)
        report['cases'].extend(verify_native_routes(executable, output / 'native-routes'))
        report['cases'].extend(verify_text_providers(executable, output / 'text-providers'))
        report['cases'].extend(verify_download_failures(executable, output / 'download-failures'))
        if sha(executable) != digest or sha(FIXTURES) != report['fixture_sha256']:
            raise ValueError('compiler or expected fixture identity changed')
        if ([row['id'] for row in report['cases']] == report['required_cases']
                and all(row['status'] == 'PASS' for row in report['cases'])):
            contract = json.loads((PROPOSAL / 'qualification.json').read_text(encoding='utf-8'))
            report['coverage'] = next(group['coverage'] for group in contract['new_groups'] if group['name'] == 'sh38-scripting')
            report['status'] = 'PASS'
    except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
        report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        write(output / 'report.json', report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    arguments = parser.parse_args()
    report = verify(arguments.executable.resolve(strict=True), arguments.output.resolve())
    print(json.dumps({'status': report['status'], 'cases': len(report['cases']), 'errors': report['errors']}))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
