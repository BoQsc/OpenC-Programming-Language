"""Run all seven maintained SH-38 programs on one compiler, without GUI/tools."""
from __future__ import annotations

import argparse
import contextlib
import ctypes
import hashlib
import http.client
import http.server
import json
from pathlib import Path
import re
import socket
import struct
import subprocess
import threading
import time
import uuid

from verify_sh38_scripting import observe
from verify_sh38_network import oracle, PAYLOAD, service
from verify_sh38_binary import pe_fixture

ROOT = Path(__file__).resolve().parents[2]
EXPECTED = ('SH38_INPUT_FILE', 'SH38_DATA_REPORT', 'SH38_DOWNLOADER', 'SH38_TASK_PIPELINE',
            'SH38_LIVE_DOCUMENT', 'SH38_HTTP_SERVICE', 'SH38_BINARY_TOOL')
BASE = ('system.io', 'system.file', 'system.memory', 'system.path', 'system.process', 'system.text', 'system.script')
CHILD = '''import system.io;
import system.process;
i32 main() {
    text value = ""; if process.argument_count() > 0 { value = process.argument(0); }
    if value == "hang" { while true { } }
    io.print("child:"); io.println(value); io.error("child-error\\n"); return 7;
}
'''
PIPELINE_CHILD = '''import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
import system.utility;
i32 main() {
    text mode = process.argument(0);
    if mode == "produce" || mode == "produce9" || mode == "stream" {
        Bytes bytes; status encoded = text.encode_utf8("pipeline 世界🙂\\n", out bytes); if !encoded.ok { return 11; } scope memory.bytes_destroy(bytes);
        status written = io.write_chunk(bytes, bytes.length, false); if !written.ok { return 12; }
        io.error("producer-error\\n");
        if mode == "stream" {
            while true {
                DirectoryEntry entry; status exists = file.info(process.argument(1), out entry); if exists.ok { break; }
                status slept = utility.sleep(10); if !slept.ok { return 13; }
            }
        }
        if mode == "produce9" { return 9; } return 0;
    }
    Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return 14; } scope memory.bytes_destroy(buffer);
    while true {
        usize received; status read = io.read_chunk(buffer, out received); if !read.ok { return 15; } if received == 0 { break; }
        status written = io.write_chunk(buffer, received, false); if !written.ok { return 16; }
    }
    io.error("consumer-error\\n");
    if mode == "consume6" { return 6; } return 0;
}
'''
PATH_CHECK = '''import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
i32 main() {
    if path.is_absolute("C:relative") || !path.is_absolute("C:/absolute") { return 1; }
    if path.normalize("folder/./first/../世界🙂.txt") != "folder/世界🙂.txt" { return 2; }
    Bytes joined; status combined = path.join("C:/base", "D:/root/世界🙂.txt", out joined); if !combined.ok { return 3; } scope memory.bytes_destroy(joined);
    text absolute; status decoded = text.decode_utf8(joined, out absolute); if !decoded.ok || absolute != "D:/root/世界🙂.txt" { return 4; }
    Bytes relative; status relative_joined = path.join("folder", "child.txt", out relative); if !relative_joined.ok { return 5; } scope memory.bytes_destroy(relative);
    text child; status child_decoded = text.decode_utf8(relative, out child); if !child_decoded.ok || child != "folder/child.txt" { return 6; }
    status made = file.create_directory("paths 世界🙂"); if !made.ok { return 7; }
    status written = file.write_text("paths 世界🙂/first.txt", "abc"); if !written.ok { return 8; }
    DirectoryEntry entry; status observed = file.info("paths 世界🙂/first.txt", out entry); if !observed.ok || entry.size != 3 || entry.is_directory { return 9; }
    status renamed = file.rename("paths 世界🙂/first.txt", "paths 世界🙂/second.txt", false); if !renamed.ok { return 10; }
    status duplicate = file.rename("paths 世界🙂/missing.txt", "paths 世界🙂/second.txt", false); if duplicate.ok { return 11; }
    text contents; status read = file.read_text("paths 世界🙂/second.txt", out contents); if !read.ok || contents != "abc" { return 12; }
    status removed = file.remove("paths 世界🙂/second.txt"); if !removed.ok { return 13; }
    status directory_removed = file.remove("paths 世界🙂"); if !directory_removed.ok { return 14; }
    io.println("paths-files-ok"); return 0;
}
'''
CANCEL_SIGNAL_CHECK = '''import system.http;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 rejected(text name) {
    http.CancelSignal value; status opened = http.open_cancel_signal(name, out value);
    if opened.ok { http.cancel_signal_destroy(value); return 1; }
    if opened.code != 2 { return 2; } return 0;
}
i32 main() {
    if rejected("") != 0 || rejected("bad\\0name") != 0 { return 1; }
    text oversized = ""; usize index = 0;
    while index < 256 { oversized = text.concat(oversized, "x"); index = index + 1; }
    if rejected(oversized) != 0 { return 2; }
    index = 0;
    while index < 32 {
        http.CancelSignal signal; status opened = http.open_cancel_signal(process.argument(0), out signal);
        if !opened.ok { return 3; } scope http.cancel_signal_destroy(signal);
        http.Options options = http.defaults(); options.allow_http = true; options.cancel_event = http.cancel_signal_handle(signal);
        u32 code; Bytes response; status received = http.get(process.argument(1), options, out code, out response);
        if received.ok { memory.bytes_destroy(response); return 4; }
        if received.code != 6 { return 5; }
        index = index + 1;
    }
    io.println("cancel-signal-ok"); return 0;
}
'''


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def contract(root=ROOT):
    value = json.loads((root / 'proposals/0002-friendly-scripting/qualification.json').read_text(encoding='utf-8'))
    if tuple(value.get('acceptance_programs', [])) != EXPECTED:
        raise ValueError('Seven-program acceptance inventory changed; reconcile the complete verifier')
    return value


def source_manifest(directory, source, authored, disk_libraries, root=ROOT):
    project = json.loads((root / 'standard_library/openc.project.json').read_text(encoding='utf-8'))
    available = project['modules']
    pending = list(BASE) + re.findall(r'\bimport\s+([A-Za-z_]\w*(?:\.\w+)*)\s*;', authored)
    selected = {}
    hashes = {}
    while pending:
        module = pending.pop(0)
        if module in selected:
            continue
        if module not in available:
            raise ValueError('Unregistered public dependency: ' + module)
        paths = available[module]
        if not paths or len(paths) != len(set(paths)):
            raise ValueError('Missing/duplicate module sources: ' + module)
        selected[module] = []
        for relative in paths:
            path = (root / 'standard_library' / relative).resolve(strict=True)
            if not path.is_relative_to((root / 'standard_library').resolve()):
                raise ValueError('Library source escapes the standard library')
            logical = 'standard_library/' + relative
            selected[module].append(path.as_posix() if disk_libraries else '@openc/' + logical)
            hashes[logical] = sha(path)
            pending.extend(re.findall(r'\bimport\s+([A-Za-z_]\w*(?:\.\w+)*)\s*;', path.read_text(encoding='utf-8')))
    manifest = {'name': directory.name, 'edition': 'OpenC 1.0', 'profile': 'standard',
                'target': 'windows-x86_64', 'modules': {'app.script': [source.as_posix()], **selected}}
    path = directory / 'openc.project.json'
    path.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    return hashes


def prepare(executable, output, name, authored, mode, disk_libraries):
    directory = output / name
    directory.mkdir()
    if re.search(r'\bunsafe\b|\bexternal\s*\(', authored):
        raise ValueError('Acceptance programs must use public safe APIs: ' + name)
    if not re.search(r'\bi32\s+main\s*\(\s*\)', authored):
        raise ValueError('Maintained program lacks its shared main entry: ' + name)
    source = directory / 'task.p'
    source.write_text(authored.rstrip() + '\nprocess.exit(main());\n', encoding='utf-8')
    hashes = source_manifest(directory, source, authored, disk_libraries)
    build = None
    if mode == 'native-script':
        program = directory / 'program.exe'
        build, stdout, stderr = observe([executable, 'build', '--script', source, '--output=' + str(program), '--no-cache'],
                                        directory, 'build', timeout=180)
        if build['exit_code'] != 0 or not program.is_file() or stdout or stderr:
            raise AssertionError('Native-script build failed: ' + stdout.decode('utf-8', 'replace') + stderr.decode('utf-8', 'replace'))
        invocation = [program]
    else:
        invocation = [executable, 'script', source, '--']
    return {'directory': directory, 'invocation': invocation, 'library_sha256': hashes,
            'prepared_source_sha256': sha(source), 'build': build}


def verify(executable, output, script_mode=False, disk_libraries=False):
    output.mkdir(parents=True, exist_ok=False)
    definition = contract()
    mode = 'script' if script_mode else 'native-script'
    digest = sha(executable)
    report = {'schema': 'openc.sh38.programs.v1', 'status': 'FAIL', 'partial': False,
        'sha256': digest, 'compiler_bytes': executable.stat().st_size, 'execution': mode,
        'libraries': 'disk-diagnostic' if disk_libraries else 'embedded', 'gui': False,
        'programs': [], 'cases': [], 'coverage': [], 'errors': [],
        'resource_scope': 'Final qualification supplies the inherited guarded Job; standalone fixtures do not qualify compiler resource bounds.'}
    prepared = {}
    program_rows = {}
    libraries = {}

    def save():
        (output / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')

    def case(program, name, arguments=(), *, data=b'', stdout=b'', stderr=b'', code=0, prompt=None, before_input=None, check=None, execute=None):
        directory = output / ('case-' + program.lower() + '-' + name)
        directory.mkdir()
        row = {'id': program + ':' + name, 'program': program, 'mode': mode, 'status': 'FAIL', 'errors': []}
        report['cases'].append(row)
        try:
            if program not in prepared:
                raise AssertionError('Program was not successfully prepared; no runtime pass is inferred')
            if execute is not None:
                execute(directory, row)
            else:
                values = arguments(directory) if callable(arguments) else arguments
                interaction = {'prompt': prompt} if prompt else {}
                if before_input is not None:
                    interaction['before_input'] = lambda: before_input(directory)
                observation, actual, diagnostic = observe([*prepared[program]['invocation'], *values], directory,
                    'execution', data, timeout=90, **interaction)
                row['observation'] = observation
                row.update(stdout_preview=actual[:1024].decode('utf-8', 'replace'), stderr_preview=diagnostic[:1024].decode('utf-8', 'replace'))
                if code == 'nonzero':
                    assert observation['exit_code'] not in (0, None), 'Expected operational failure'
                else:
                    assert observation['exit_code'] == code, 'Unexpected exit: ' + str(observation['exit_code'])
                assert actual == stdout, 'stdout differs: ' + repr(actual[:1024])
                if callable(stderr):
                    assert stderr(diagnostic), 'stderr streams differ: ' + repr(diagnostic[:1024])
                elif isinstance(stderr, bytes):
                    assert diagnostic == stderr, 'stderr differs: ' + repr(diagnostic[:1024])
                else:
                    assert re.search(stderr, diagnostic.decode('utf-8', 'replace'), re.IGNORECASE), 'Missing explanatory failure'
                assert not re.search(rb'SH28-BRIDGE|missing runtime bridge', diagnostic, re.IGNORECASE), 'Internal bridge diagnostic leaked'
                if check:
                    check(directory, actual, diagnostic)
            row['status'] = 'PASS'
        except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
            row['errors'].append(type(error).__name__ + ': ' + str(error))
        print(row['status'], row['id'], '; '.join(row['errors']), flush=True)
        save()
        return row

    try:
        assert report['compiler_bytes'] <= definition['hard_limit_bytes'], 'Compiler exceeds 12 MiB'
        for name in EXPECTED:
            row = {'name': name, 'execution': mode, 'status': 'FAIL', 'errors': []}
            report['programs'].append(row)
            program_rows[name] = row
            try:
                folder = ROOT / 'programs' / name
                for filename in ('main.p', 'openc.project.json', 'README.md'):
                    path = folder / filename
                    assert path.is_file() and path.stat().st_size, 'Missing maintained acceptance input: ' + str(path)
                row['maintained_sha256'] = {filename: sha(folder / filename) for filename in ('main.p', 'openc.project.json', 'README.md')}
                authored = (folder / 'main.p').read_text(encoding='utf-8')
                prepared[name] = prepare(executable, output, name, authored, mode, disk_libraries)
                row['library_sha256'] = prepared[name]['library_sha256']
                for source_path, identity in row['library_sha256'].items():
                    if source_path in libraries and libraries[source_path] != identity:
                        raise AssertionError('Library source changed between program preparations: ' + source_path)
                    libraries[source_path] = identity
                row['prepared_source_sha256'] = prepared[name]['prepared_source_sha256']
                row['build'] = prepared[name]['build']
            except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
                row['errors'].append(type(error).__name__ + ': ' + str(error))
                report['cases'].append({'id': name + ':preparation', 'program': name, 'mode': mode, 'status': 'FAIL', 'errors': row['errors']})
            save()

        input_name = 'SH38_INPUT_FILE'
        for name, value in (('unicode', '世界🙂'), ('empty', ''), ('replacement', 'Ada')):
            content = ('Hello, ' + value + '!\nSaved by OpenC.\n').encode()
            def input_path(directory, existing=name == 'replacement'):
                path = directory / 'greeting 世界🙂.txt'
                if existing:
                    path.write_bytes(b'old contents must be replaced')
                return [path]
            def input_check(directory, _actual, _diagnostic, expected=content):
                assert (directory / 'greeting 世界🙂.txt').read_bytes() == expected
            case(input_name, name, input_path, data=(value + '\n').encode(),
                stdout=('Your name: Saved ' + str(len(content)) + ' UTF-8 bytes\n').encode(), prompt='Your name: ', check=input_check)
        case(input_name, 'usage', code=2, stderr=b'usage: input-file DESTINATION\n')
        for name, data, diagnostic in (('eof', b'', r'end of input'), ('invalid-utf8', b'\xff\n', r'UTF-8|input')):
            case(input_name, name, lambda directory: [directory / 'absent.txt'], data=data, stdout=b'Your name: ', code='nonzero', stderr=diagnostic,
                 prompt='Your name: ', check=lambda directory, *_arguments: require_absent(directory / 'absent.txt'))

        report_name = 'SH38_DATA_REPORT'
        def report_tree(directory):
            tree = directory / 'files 世界🙂'
            tree.mkdir()
            for name in ('first.txt', '世界🙂.txt', 'empty.txt'):
                (tree / name).write_bytes(b'')
            (tree / 'ignored-directory').mkdir()
            return [tree]
        def data_report(directory, row):
            tree = report_tree(directory)[0]
            observation, stdout, stderr = observe([*prepared[report_name]['invocation'], tree], directory, 'execution', timeout=90)
            row['observation'] = observation
            assert observation['exit_code'] == 0 and stderr == b'' and stdout.endswith(b'\n')
            expected = {'count': 3, 'files': ['first.txt', '世界🙂.txt', 'empty.txt']}
            value = json.loads(stdout)
            assert set(value) == set(expected) and value['count'] == 3 and sorted(value['files']) == sorted(expected['files'])
        case(report_name, 'json-directory', execute=data_report)
        case(report_name, 'missing-directory', lambda directory: [directory / 'missing'], code=3, stderr=b'Cannot read directory\n')
        case(report_name, 'usage', code=2, stderr=b'usage: data-report DIRECTORY\n')

        downloader = 'SH38_DOWNLOADER'
        with oracle() as base, oracle(True) as untrusted:
            for name, url, code in (('payload', base + '/payload', 0), ('http-opt-in-required', base + '/payload', 2),
                    ('redirect', base + '/redirect', 8), ('not-found', base + '/missing', 8),
                    ('certificate-validation', untrusted + '/payload', 7), ('no-overwrite', base + '/payload', 3)):
                def download_arguments(directory, selected=url, scenario=name):
                    destination = directory / 'download 世界🙂.bin'
                    if scenario == 'no-overwrite':
                        destination.write_bytes(b'preserve this file')
                    flags = [] if scenario in ('http-opt-in-required', 'certificate-validation') else ['--allow-http']
                    return [selected, destination, *flags]
                def download_check(directory, _actual, _diagnostic, scenario=name):
                    destination = directory / 'download 世界🙂.bin'
                    if scenario == 'payload':
                        assert destination.read_bytes() == PAYLOAD
                    elif scenario == 'no-overwrite':
                        assert destination.read_bytes() == b'preserve this file'
                    else:
                        require_absent(destination)
                    assert not list(directory.glob('*.openc-*')), 'Leaked downloader staging file'
                case(downloader, name, download_arguments, code=code,
                    stdout=('Downloaded ' + str(len(PAYLOAD)) + ' bytes\n').encode() if code == 0 else b'',
                    stderr=b'' if code == 0 else ('Download failed (status ' + str(code) + ')\n').encode(), check=download_check)
        case(downloader, 'usage', code=2, stderr=b'usage: downloader URL DESTINATION [--allow-http] [--cancel-event NAME]\n')
        download_cancellation_cases(prepared, case, executable=executable, mode=mode, disk_libraries=disk_libraries)

        document = 'SH38_LIVE_DOCUMENT'
        def document_arguments(directory, scenario='success'):
            source = directory / 'input.txt'
            destination = directory / 'output.txt'
            source.write_bytes(b'\xff' if scenario == 'invalid' else 'Hello 世界🙂!'.encode())
            if scenario == 'existing':
                destination.write_bytes(b'preserve destination')
            return [source, destination, 'missing' if scenario == 'not-found' else 'Hello', 'Hi']
        def document_check(directory, _actual, _diagnostic, scenario='success'):
            if scenario == 'success':
                assert (directory / 'output.txt').read_bytes() == 'Hi 世界🙂!'.encode()
            elif scenario == 'existing':
                assert (directory / 'output.txt').read_bytes() == b'preserve destination'
            else:
                require_absent(directory / 'output.txt')
            assert not list(directory.glob('*.openc-save'))
        case(document, 'transaction-save', document_arguments, stdout=b'revision=2 bytes=14\n', check=document_check)
        for scenario, code, diagnostic in (('not-found', 4, b'Text not found\n'),
                ('existing', 5, b'Could not save new destination; existing files are not replaced\n'),
                ('invalid', 3, b'Could not load UTF-8 document\n')):
            case(document, scenario, lambda directory, selected=scenario: document_arguments(directory, selected), code=code, stderr=diagnostic,
                check=lambda directory, actual, diagnostic, selected=scenario: document_check(directory, actual, diagnostic, selected))
        case(document, 'usage', code=2, stderr=b'usage: live-document INPUT OUTPUT NEEDLE REPLACEMENT\n')
        document_modes(document, case)

        server = 'SH38_HTTP_SERVICE'
        def serve(directory, row):
            observations = []
            with service(prepared[server]['invocation'], directory, 32, 5000) as (child, port):
                for method, target, expected_code, body in (('GET', '/health', 200, b'OpenC SH-38\n'),
                        ('HEAD', '/health', 200, b''), ('GET', '/missing', 404, b'OpenC SH-38\n')):
                    connection = http.client.HTTPConnection('127.0.0.1', port, timeout=10)
                    try:
                        connection.request(method, target, headers={'Connection': 'close'})
                        response = connection.getresponse()
                        actual = response.read()
                        assert response.status == expected_code and actual == body
                        observations.append({'method': method, 'target': target, 'status': response.status, 'body_sha256': hashlib.sha256(actual).hexdigest()})
                    finally:
                        connection.close()
                with socket.create_connection(('127.0.0.1', port), timeout=10) as invalid:
                    invalid.sendall(b'GET /health HTTP/1.1\r\n\r\n')
                    assert invalid.recv(1024) == b'', 'Malformed request was not rejected by closing'
                assert child.poll() is None
            row['http_observations'] = observations
            row['graceful_stop_exit'] = child.returncode
        case(server, 'http-health-head-malformed-shutdown', execute=serve)
        case(server, 'usage', ['0', '32', '1000', 'extra'], code=2, stderr=b'usage: http-service [PORT [CONNECTIONS [TIMEOUT_MS]]]\n')
        case(server, 'invalid-port', ['65536'], code=2)
        case(server, 'invalid-capacity', ['0', '0'], code=2)

        binary = 'SH38_BINARY_TOOL'
        def binary_fixture(directory):
            path = directory / 'metadata.dll'
            path.write_bytes(pe_fixture())
            return ['inspect', path]
        case(binary, 'pe-metadata', binary_fixture,
            stdout=b'format=PE32+\nmachine=34404\nsections=1\nimports=1\nexports=2\nsection=.rdata bytes=1536\nlibrary=KERNEL32.dll\n')
        def invalid_binary(directory):
            path = directory / 'bad.exe'
            path.write_bytes(b'MZ')
            return ['inspect', path]
        case(binary, 'malformed', invalid_binary, code=3, stderr=b'Could not inspect AMD64 PE/COFF file\n')
        case(binary, 'missing-program', lambda directory: ['run', directory / 'missing.exe', 'argument'], code=4, stderr=b'Supervised execution failed\n')
        case(binary, 'usage', code=2, stderr=b'usage: binary-tool inspect PATH | run PROGRAM ARGUMENT\n')
        try:
            child = prepare(executable, output, 'child-helper', CHILD, 'native-script', disk_libraries)
            case(binary, 'supervised-child', ['run', child['invocation'][0], 'argument 世界🙂'], code=7,
                stdout='child:argument 世界🙂\n'.encode(), stderr=b'child-error\n')
        except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
            report['cases'].append({'id': binary + ':supervised-child', 'program': binary, 'mode': mode, 'status': 'FAIL', 'errors': [str(error)]})

        pipeline_cases(executable, output, prepared, case, disk_libraries)
        def paths_files(directory, row):
            helper = prepare(executable, output, 'public-path-helper', PATH_CHECK, mode, disk_libraries)
            observation, stdout, stderr = observe(helper['invocation'], directory, 'execution', timeout=90)
            row['observation'] = observation
            row['support_fixture'] = 'public path and filesystem operations, not a replacement for the maintained input program'
            row['prepared_source_sha256'] = helper['prepared_source_sha256']
            assert observation['exit_code'] == 0 and stdout == b'paths-files-ok\n' and stderr == b'', 'Public paths/files fixture failed: ' + repr(stdout) + repr(stderr)
            assert not (directory / 'paths 世界🙂').exists()
        case('SH38_INPUT_FILE', 'public-path-operations', execute=paths_files)
        for name in EXPECTED:
            row = program_rows[name]
            observed = [item for item in report['cases'] if item['program'] == name]
            if name in prepared and observed and all(item['status'] == 'PASS' for item in observed):
                row['status'] = 'PASS'
            row['case_ids'] = [item['id'] for item in observed]
            if 'maintained_sha256' in row:
                for filename, identity in row['maintained_sha256'].items():
                    assert sha(ROOT / 'programs' / name / filename) == identity, 'Maintained source changed during suite: ' + name
        identities = [row['id'] for row in report['cases']]
        assert identities and len(identities) == len(set(identities)), 'Duplicate/missing observations'
        assert sha(executable) == digest, 'Compiler changed during complete suite'
        for source_path, identity in libraries.items():
            assert sha(ROOT / source_path) == identity, 'Library source changed during suite: ' + source_path
        assert all(row['status'] == 'PASS' for row in report['programs']), 'One or more of the seven programs failed'
        assert all(row['status'] == 'PASS' for row in report['cases']), 'Program observations failed'
        report['coverage'] = ['seven-programs', 'script' if script_mode else 'native-script', 'success-failure', 'paths-files']
        report['status'] = 'PASS'
    except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
        report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        save()
    return report


@contextlib.contextmanager
def named_cancel_event(signalled):
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    kernel.CreateEventW.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_wchar_p]
    kernel.CreateEventW.restype = ctypes.c_void_p
    kernel.SetEvent.argtypes = [ctypes.c_void_p]
    kernel.SetEvent.restype = ctypes.c_int
    kernel.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    kernel.WaitForSingleObject.restype = ctypes.c_uint32
    kernel.CloseHandle.argtypes = [ctypes.c_void_p]
    kernel.CloseHandle.restype = ctypes.c_int
    name = 'Local\\OpenC_SH38_' + uuid.uuid4().hex + '_世界'
    handle = kernel.CreateEventW(None, 1, int(signalled), name)
    if not handle:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        yield kernel, handle, name
    finally:
        if not kernel.CloseHandle(handle):
            raise ctypes.WinError(ctypes.get_last_error())


@contextlib.contextmanager
def cancellation_oracle():
    progress = {'requests': 0, 'body_started': threading.Event(), 'release': threading.Event()}
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, *_arguments):
            pass
        def do_GET(self):
            progress['requests'] += 1
            try:
                self.send_response(200)
                self.send_header('Content-Length', '65536')
                self.send_header('Connection', 'close')
                self.end_headers()
                self.wfile.write(b'a' * 32768)
                self.wfile.flush()
                progress['body_started'].set()
                if progress['release'].wait(30):
                    self.wfile.write(b'b' * 32768)
                    self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError, OSError):
                pass
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    server.daemon_threads = True
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        yield 'http://127.0.0.1:' + str(server.server_port) + '/payload', progress
    finally:
        progress['release'].set()
        server.shutdown()
        server.server_close()
        worker.join(timeout=3)


def download_cancellation_cases(prepared, case, *, executable=None, mode='script', disk_libraries=False):
    name = 'SH38_DOWNLOADER'
    usage = b'usage: downloader URL DESTINATION [--allow-http] [--cancel-event NAME]\n'
    for scenario, arguments in [('missing-event-name', ['--cancel-event']),
            ('empty-event-name', ['--cancel-event', '']),
            ('duplicate-http', ['--allow-http', '--allow-http']),
            ('duplicate-event', ['--cancel-event', 'first', '--cancel-event', 'second'])]:
        case(name, scenario, ['not-a-url', 'must-not-exist.bin', *arguments], code=2, stderr=usage,
             check=lambda directory, *_arguments: require_absent(directory / 'must-not-exist.bin'))
    missing_name = 'Local\\OpenC_SH38_missing_' + uuid.uuid4().hex
    case(name, 'missing-named-event', ['not-a-url', 'must-not-exist.bin', '--cancel-event', missing_name], code=3,
         stderr=b'Could not open cancellation event\n',
         check=lambda directory, *_arguments: require_absent(directory / 'must-not-exist.bin'))
    case(name, 'oversize-event-name', ['not-a-url', 'must-not-exist.bin', '--cancel-event', 'x' * 256], code=2,
         stderr=b'Could not open cancellation event\n',
         check=lambda directory, *_arguments: require_absent(directory / 'must-not-exist.bin'))
    for during in (False, True):
        for existing in (False, True):
            def execute(directory, row, active=during, preserved=existing):
                destination = directory / 'cancelled 世界🙂.bin'
                if preserved:
                    destination.write_bytes(b'preserve destination')
                failures = []
                triggered = threading.Event()
                actor_stop = threading.Event()
                with named_cancel_event(not active) as (kernel, handle, event_name), cancellation_oracle() as (url, progress):
                    def signal_after_write():
                        try:
                            deadline = time.monotonic() + 30
                            while time.monotonic() < deadline and not actor_stop.is_set():
                                stages = list(directory.glob('*.openc-*'))
                                sizes = []
                                for path in stages:
                                    try:
                                        sizes.append(path.stat().st_size)
                                    except OSError:
                                        pass
                                if progress['body_started'].is_set() and any(size > 0 for size in sizes):
                                    row['staged_bytes_before_cancellation'] = max(sizes)
                                    if not kernel.SetEvent(handle):
                                        raise ctypes.WinError(ctypes.get_last_error())
                                    triggered.set()
                                    progress['release'].set()
                                    return
                                time.sleep(.01)
                            raise AssertionError('No real partial staging write before cancellation')
                        except Exception as error:
                            failures.append(type(error).__name__ + ': ' + str(error))
                            progress['release'].set()
                    actor = threading.Thread(target=signal_after_write, daemon=True) if active else None
                    if actor:
                        actor.start()
                    try:
                        flags = ['--cancel-event', event_name, '--allow-http'] if preserved else ['--allow-http', '--cancel-event', event_name]
                        observation, stdout, stderr = observe([*prepared[name]['invocation'], url, destination, *flags], directory, 'execution', timeout=90)
                        row['observation'] = observation
                    finally:
                        actor_stop.set()
                        progress['release'].set()
                        if actor:
                            actor.join(timeout=3)
                    assert not failures, failures
                    assert observation['exit_code'] == 6 and stdout == b'' and stderr == b'Download failed (status 6)\n'
                    assert kernel.WaitForSingleObject(handle, 0) == 0, 'Program reset or invalidated the borrowed event'
                    if active:
                        assert triggered.is_set() and progress['requests'] == 1
                    else:
                        assert progress['requests'] == 0, 'Pre-cancelled download reached the network'
                if preserved:
                    assert destination.read_bytes() == b'preserve destination'
                else:
                    require_absent(destination)
                assert not list(directory.glob('*.openc-*')), 'Leaked cancelled staging file'
            case(name, ('during-cancel' if during else 'pre-cancel') + ('-existing' if existing else '-new'), execute=execute)
    def signal_contract(directory, row):
        if executable is None:
            raise AssertionError('Public cancellation probe requires the actual compiler')
        probe = prepare(executable, directory, 'signal-contract', CANCEL_SIGNAL_CHECK, mode, disk_libraries)
        row['public_signal_probe'] = {key: probe[key] for key in ('prepared_source_sha256', 'library_sha256', 'build')}
        with named_cancel_event(True) as (kernel, handle, event_name), cancellation_oracle() as (url, progress):
            observation, stdout, stderr = observe([*probe['invocation'], event_name, url], directory, 'execution', timeout=90)
            row['observation'] = observation
            assert observation['exit_code'] == 0 and stdout == b'cancel-signal-ok\n' and stderr == b'', (observation, stdout, stderr)
            assert progress['requests'] == 0, 'Pre-cancelled public API reached the network'
            assert kernel.WaitForSingleObject(handle, 0) == 0
    case(name, 'cancel-signal-public-contract', execute=signal_contract)


def document_modes(document, case):
    original = b' { "name" : "old", "count":1 }\n'
    replacement = '世界🙂'
    expected = ('{"name":"' + replacement + '","count":1}').encode()
    def json_arguments(directory, scenario='success'):
        contents = original
        if scenario == 'invalid':
            contents = b'{"name":}'
        elif scenario == 'missing':
            contents = b'{"other":"old"}'
        elif scenario == 'non-string':
            contents = b'{"name":3}'
        source = directory / 'input 世界🙂.json'
        destination = directory / 'output 世界🙂.json'
        source.write_bytes(contents)
        if scenario == 'existing':
            destination.write_bytes(b'preserve destination')
        return ['--json', source, destination, 'name', replacement]
    def json_check(directory, _actual, _diagnostic, scenario='success'):
        destination = directory / 'output 世界🙂.json'
        if scenario == 'success':
            assert destination.read_bytes() == expected
            assert (directory / 'input 世界🙂.json').read_bytes() == original
        elif scenario == 'existing':
            assert destination.read_bytes() == b'preserve destination'
        else:
            require_absent(destination)
        assert not list(directory.glob('*.openc-save')), 'Leaked document staging directory'
    case(document, 'json-transaction-undo-stale', json_arguments,
         stdout=('json revision=4 bytes=' + str(len(expected)) + ' stale=4 node-stale=5 undo=restored\n').encode(), check=json_check)
    for scenario, code, diagnostic in [('invalid', 6, b'Could not parse JSON document\n'),
            ('missing', 7, b'JSON string member not found\n'), ('non-string', 7, b'JSON member must be a string\n'),
            ('existing', 5, b'Could not save new destination; existing files are not replaced\n')]:
        case(document, 'json-' + scenario, lambda directory, selected=scenario: json_arguments(directory, selected),
             code=code, stderr=diagnostic,
             check=lambda directory, actual, diagnostic, selected=scenario: json_check(directory, actual, diagnostic, selected))
    case(document, 'json-usage', ['--json'], code=2, stderr=b'usage: live-document --json INPUT OUTPUT MEMBER VALUE\n')
    initial = 'Hello 世界🙂!'.encode()
    external = 'Other 世界🙂!'.encode()
    ready = b'Ready to save; press Enter after any external edits.\n'
    def checked_arguments(directory):
        path = directory / 'checked 世界🙂.txt'
        path.write_bytes(initial)
        return ['--checked', path, 'Hello', 'Hi']
    def actor(directory, scenario):
        path = directory / 'checked 世界🙂.txt'
        assert path.read_bytes() == initial, 'Stale save changed the file before confirmation'
        if scenario == 'conflict':
            assert len(external) == len(initial)
            path.write_bytes(external)
        elif scenario == 'deleted':
            path.unlink()
    def checked_result(directory, _actual, _diagnostic, scenario):
        path = directory / 'checked 世界🙂.txt'
        if scenario == 'success':
            assert path.read_bytes() == 'Hi 世界🙂!'.encode()
        elif scenario == 'deleted':
            require_absent(path)
        else:
            assert path.read_bytes() == (external if scenario == 'conflict' else initial)
        assert not list(directory.glob('*.openc-save'))
    case(document, 'checked-save', checked_arguments, data=b'\n', prompt=ready.decode(),
         before_input=lambda directory: actor(directory, 'success'), stdout=ready + b'checked revision=2 bytes=14 stale=4\n',
         check=lambda directory, actual, diagnostic: checked_result(directory, actual, diagnostic, 'success'))
    for scenario in ['conflict', 'deleted']:
        case(document, 'checked-' + scenario, checked_arguments, data=b'\n', prompt=ready.decode(),
             before_input=lambda directory, selected=scenario: actor(directory, selected), code=8, stdout=ready,
             stderr=b'External file conflict; external contents preserved\n',
             check=lambda directory, actual, diagnostic, selected=scenario: checked_result(directory, actual, diagnostic, selected))
    case(document, 'checked-no-confirmation', checked_arguments, prompt=ready.decode(), code=9, stdout=ready,
         stderr=b'Save cancelled: no confirmation\n',
         check=lambda directory, actual, diagnostic: checked_result(directory, actual, diagnostic, 'cancelled'))
    case(document, 'checked-usage', ['--checked'], code=2,
         stderr=b'usage: live-document --checked PATH NEEDLE REPLACEMENT\n')


def require_absent(path):
    assert not path.exists(), 'Unexpected file effect: ' + str(path)


def pipeline_cases(executable, output, prepared, case, disk_libraries):
    name = 'SH38_TASK_PIPELINE'
    usage = b'usage: task-pipeline PRODUCER [ARG ...] -- CONSUMER [ARG ...]\n'
    case(name, 'usage', code=2, stderr=usage)
    child = None
    error = ''
    try:
        child = prepare(executable, output, 'pipeline-child', PIPELINE_CHILD, 'native-script', disk_libraries)
    except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError) as failure:
        error = str(failure)

    def arguments(directory, producer='produce', consumer='consume'):
        if child is None:
            raise AssertionError('Public pipeline helper could not compile: ' + error)
        program = child['invocation'][0]
        return [program, producer, '--', program, consumer]

    def streams(diagnostic):
        return sorted(diagnostic.splitlines()) == [b'consumer-error', b'producer-error']

    for label, producer, consumer, code in (('streamed-payload', 'produce', 'consume', 0),
            ('producer-exit', 'produce9', 'consume', 9), ('consumer-exit-precedence', 'produce9', 'consume6', 6)):
        case(name, label, lambda directory, first=producer, second=consumer: arguments(directory, first, second),
            stdout='pipeline 世界🙂\n'.encode(), stderr=streams, code=code)
    case(name, 'missing-producer', lambda directory: [directory / 'missing.exe', '--',
        child['invocation'][0], 'consume'] if child else arguments(directory),
        code=3, stderr=b'Could not run or forward pipeline\n')
    case(name, 'missing-consumer', lambda directory: [child['invocation'][0], 'stream', directory / 'never-release',
        '--', directory / 'missing.exe'] if child else arguments(directory),
        code=3, stderr=b'Could not run or forward pipeline\n')

    def live(directory, row):
        if child is None:
            raise AssertionError('Public pipeline helper could not compile: ' + error)
        program = child['invocation'][0]
        release = directory / 'release.txt'
        invocation = [str(value) for value in [*prepared[name]['invocation'], program, 'stream', release, '--', program, 'consume']]
        stdout_path = directory / 'live.stdout.bin'
        stderr_path = directory / 'live.stderr.bin'
        expected = 'pipeline 世界🙂\n'.encode()
        with stdout_path.open('wb') as stdout, stderr_path.open('wb') as stderr:
            process = subprocess.Popen(invocation, cwd=directory, stdin=subprocess.DEVNULL, stdout=stdout, stderr=stderr,
                creationflags=subprocess.CREATE_NO_WINDOW)
            started = time.monotonic()
            try:
                while stdout_path.read_bytes() != expected:
                    if process.poll() is not None or time.monotonic() - started > 60:
                        raise AssertionError('Consumer output was not observed while producer awaited release')
                    time.sleep(.01)
                assert process.poll() is None and not release.exists()
                row['consumer_output_before_producer_release'] = True
                release.write_bytes(b'continue')
                assert process.wait(timeout=20) == 0
            finally:
                if process.poll() is None:
                    process.kill()
                    process.wait(timeout=10)
        actual = stdout_path.read_bytes()
        diagnostic = stderr_path.read_bytes()
        assert actual == expected and streams(diagnostic)
        row['observation'] = {'command': invocation, 'exit_code': process.returncode,
            'stdout_sha256': hashlib.sha256(actual).hexdigest(), 'stderr_sha256': hashlib.sha256(diagnostic).hexdigest()}
    case(name, 'consumer-output-before-producer-exit', execute=live)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--script', action='store_true')
    parser.add_argument('--disk-libraries', action='store_true')
    options = parser.parse_args()
    result = verify(options.executable.resolve(strict=True), options.output.resolve(), options.script, options.disk_libraries)
    print(json.dumps({key: result[key] for key in ('status', 'sha256', 'execution', 'errors')}))
    raise SystemExit(0 if result['status'] == 'PASS' else 1)
