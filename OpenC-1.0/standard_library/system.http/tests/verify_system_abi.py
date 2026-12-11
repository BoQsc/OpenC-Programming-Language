"""Check approved System32 cache lifetime, error preservation and ABI rejection."""
import argparse
import hashlib
import json
import struct
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'compiler/selfhost'))
from verify_sh38_network import build, manifest, command
from test_module_coff_set import coff_symbols

SOURCE = '''import system.io;
import system.memory;
import system.text;
import system.process;
external(c, "SetLastError") unsafe void set_error(u32 code);
external(c, "GetLastError") unsafe u32 get_error();
external(c, "GetCurrentProcessId") unsafe u32 identity();
external(c, "GetSystemTimeAsFileTime") unsafe void system_time(ptr byte value);
external(c, "WinHttpOpen") unsafe usize open_client(ptr const byte name, u32 access, ptr byte proxy, ptr byte bypass, u32 flags);
external(c, "WinHttpSetTimeouts") unsafe i32 set_timeouts(usize session, i32 resolve, i32 connect, i32 send, i32 receive);
external(c, "WinHttpCloseHandle") unsafe i32 close_client(usize handle);
external(c, "WSAStartup") unsafe i32 start_sockets(u32 version, ptr byte output);
external(c, "WSASocketW") unsafe usize create_socket(i32 family, i32 kind, i32 protocol, ptr byte information, u32 group, u32 flags);
external(c, "closesocket") unsafe i32 close_socket(usize socket);
external(c, "WSACleanup") unsafe i32 cleanup_sockets();
external(c, "CreateIoCompletionPort") unsafe usize create_port(usize file, usize port, usize key, u32 concurrency);
external(c, "GetQueuedCompletionStatus") unsafe i32 poll_port(usize port, ptr u32 count, ptr usize key, ptr usize overlapped, u32 timeout);
external(c, "CloseHandle") unsafe i32 close_port(usize port);
external(c, "BCryptGenRandom") unsafe i32 random_bytes(usize provider, ptr byte output, u32 count, u32 flags);
external(c, "GetProcessHandleCount") unsafe i32 process_handles(usize process, ptr u32 count);
external(c, "CreateEventW") unsafe usize create_event(ptr byte security, i32 manual, i32 initial, ptr const byte name);
external(c, "OpenEventW") unsafe usize open_event(u32 access, i32 inherit, ptr const byte name);
external(c, "WaitForSingleObject") unsafe u32 wait_event(usize handle, u32 timeout);
void release_client(usize session) { if session != 0 { unsafe { close_client(session); } } }
void release_sockets(usize owner) { if owner != 0 { unsafe { cleanup_sockets(); } } }
void release_port(usize port) { if port != 0 { unsafe { close_port(port); } } }
i32 verify_open_event() {
    u32 process_id; unsafe { process_id = identity(); }
    text event_name = text("OpenC_SH38_ABI_Event_", process_id);
    memory.Bytes event_wide; status encoded = text.encode_utf16(event_name, true, out event_wide);
    if !encoded.ok { return 1; } scope memory.bytes_destroy(event_wide);
    memory.Bytes missing_wide; status missing_encoded = text.encode_utf16(text(event_name, "_missing"), true, out missing_wide);
    if !missing_encoded.ok { return 2; } scope memory.bytes_destroy(missing_wide);
    unsafe { set_error(12345); if open_event(1048576, 0, missing_wide.data) != 0 || get_error() != 2 { return 3; } }
    usize owner; unsafe { owner = create_event(null, 1, 1, event_wide.data); }
    if owner == 0 { return 4; } scope release_port(owner);
    u32 before = 0; unsafe { if process_handles(~cast(usize, 0), &before) == 0 { return 5; } }
    usize iteration = 0;
    while iteration < 100 {
        usize opened; unsafe { opened = open_event(1048576, 0, event_wide.data); }
        if opened == 0 { return 6; }
        u32 waited; i32 released;
        unsafe { waited = wait_event(opened, 0); released = close_port(opened); }
        if waited != 0 || released == 0 { return 7; }
        iteration = iteration + 1;
    }
    unsafe { set_error(23456); if open_event(1048576, 0, missing_wide.data) != 0 || get_error() != 2 { return 8; } }
    u32 after = 0; unsafe { if process_handles(~cast(usize, 0), &after) == 0 || after != before { return 9; } }
    return 0;
}
i32 main() {
    unsafe { set_error(12345); if identity() == 0 { return 1; } if get_error() != 12345 { return 2; }
        set_error(23456); if identity() == 0 { return 3; } if get_error() != 23456 { return 4; } }
    i32 event_result = verify_open_event();
    if event_result != 0 { io.print("open-event-failure="); io.print(event_result); io.println(""); return 21; }
    memory.Bytes wide; status encoded = text.encode_utf16("OpenC ABI lifetime", true, out wide); if !encoded.ok { return 5; } scope memory.bytes_destroy(wide);
    usize session; unsafe { session = open_client(wide.data, 1, null, null, 0); } if session == 0 { return 6; } scope release_client(session);
    memory.Bytes startup; status allocated = memory.allocate(512, out startup); if !allocated.ok { return 7; } scope memory.bytes_destroy(startup);
    unsafe { if start_sockets(514, startup.data) != 0 { return 8; } } usize socket_owner = 1; scope release_sockets(socket_owner);
    usize repeat = 0;
    while repeat < 100 {
        unsafe { if set_timeouts(session, 1000, 1000, 1000, 1000) == 0 { return 9; }
            usize socket = create_socket(2, 1, 6, null, 0, 1); if socket == ~cast(usize, 0) { return 10; } if close_socket(socket) != 0 { return 11; } }
        repeat = repeat + 1;
    }
    usize port; unsafe { port = create_port(~cast(usize, 0), 0, 0, 1); } if port == 0 { return 12; } scope release_port(port);
    u32 count = 0; usize key = 0; usize overlapped = 0;
    unsafe { if poll_port(port, &count, &key, &overlapped, 0) != 0 { return 13; } if get_error() != 258 { return 14; }
        if close_client(0) != 0 { return 15; } if get_error() == 0 { return 16; }
        system_time(startup.data); if memory.load_usize(startup.data) == 0 { return 17; }
        memory.store_usize(startup.data, 0); if random_bytes(0, startup.data, 32, 2) != 0 { return 18; }
        if memory.load_usize(startup.data) == 0 { return 19; }
        u32 handles = 0; if process_handles(~cast(usize, 0), &handles) == 0 || handles == 0 { return 20; } }
    io.println("abi-ok"); return 0;
}
'''
NEGATIVE = {
    'open-event-wrong-arity': 'external(c, "OpenEventW") unsafe usize invalid(u32 access, ptr const byte name); unsafe i32 main() { return cast(i32, invalid(1048576,null)); }',
    'wrong-arity': 'external(c, "WinHttpOpen") unsafe usize invalid(usize first, usize second, usize third, usize fourth); unsafe i32 main() { return cast(i32, invalid(0,0,0,0)); }',
    'floating-result': 'external(c, "GetCurrentProcessId") unsafe f64 invalid(); unsafe i32 main() { f64 value = invalid(); if value == 0.0 { return 1; } return 0; }',
    'managed-array': 'external(c, "WinHttpReadData") unsafe i32 invalid(usize handle, const byte[] bytes, u32 count, ptr u32 received); unsafe i32 main() { byte[2] bytes = {0,0}; u32 received = 0; return invalid(0,bytes,2,&received); }',
}
PREFLIGHT = {
    'open-event-catalog-arity': ('OpenEventW', 'external(c, "OpenEventW") unsafe usize unavailable(u32 access, ptr const byte name);\nio.println("MUST_NOT_RUN"); unsafe { usize handle = unavailable(1048576,null); }'),
    'floating-return': ('GetTickCount64', 'external(c, "GetTickCount64") unsafe f64 unavailable();\nio.println("MUST_NOT_RUN"); unsafe { f64 value = unavailable(); }'),
    'floating-argument': ('Sleep', 'external(c, "Sleep") unsafe void unavailable(f64 milliseconds);\nio.println("MUST_NOT_RUN"); unsafe { unavailable(1.0); }'),
    'managed-array-argument': ('WinHttpReadData', 'external(c, "WinHttpReadData") unsafe i32 unavailable(usize handle, const byte[] bytes, u32 count, ptr u32 received);\nio.println("MUST_NOT_RUN"); byte[2] bytes = {0,0}; u32 received = 0; unsafe { i32 code = unavailable(0,bytes,2,&received); }'),
    'catalog-arity': ('WinHttpOpen', 'external(c, "WinHttpOpen") unsafe usize unavailable(usize first, usize second, usize third, usize fourth);\nio.println("MUST_NOT_RUN"); unsafe { usize handle = unavailable(0,0,0,0); }'),
    'missing-export': ('OpenC_SH38_MissingExport', 'external(c, "OpenC_SH38_MissingExport") unsafe u32 unavailable();\nio.println("MUST_NOT_RUN"); unsafe { u32 value = unavailable(); }'),
    'transitive-floating-return': ('GetTickCount64', 'external(c, "GetTickCount64") unsafe f64 unavailable();\nunsafe void later() { f64 value = unavailable(); }\nio.println("MUST_NOT_RUN"); unsafe { later(); }'),
    'cleanup-floating-return': ('GetTickCount64', 'external(c, "GetTickCount64") unsafe f64 unavailable();\nvoid cleanup(usize marker) { if marker != 0 { unsafe { f64 value = unavailable(); } } }\nio.println("MUST_NOT_RUN"); usize marker = 1; scope cleanup(marker);'),
}


def verify_preflight(executable, directory, report, only_open_event=False):
    for name, (external, source) in PREFLIGHT.items():
        if only_open_event and name != 'open-event-catalog-arity':
            continue
        for mode in ('eval', 'script'):
            case = directory / (name + '-' + mode)
            case.mkdir()
            authored = 'import system.io;\n' + source + '\n'
            entry = case / 'main.p'
            entry.write_text(authored, encoding='utf-8')
            manifest(case, entry)
            arguments = [executable, 'eval', authored] if mode == 'eval' else [executable, 'script', entry]
            result = command(arguments, cwd=case, timeout=30)
            row = {'name': 'preflight-' + name, 'mode': mode, 'exit': result.returncode,
                   'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace'), 'status': 'FAIL'}
            report['cases'].append(row)
            assert result.returncode != 0 and result.stdout == b'', row
            assert b'OPENC-CAPABILITY-ABI-001' in result.stderr and external.encode() in result.stderr, row
            row['status'] = 'PASS'
    if only_open_event:
        return
    for variant in ('direct', 'transitive'):
        case = directory / ('imported-floating-return-' + variant)
        case.mkdir()
        operation = 'foreign.unavailable()' if variant == 'direct' else 'foreign.wrapper()'
        authored = 'import system.io;\nimport capability.foreign;\nio.println("MUST_NOT_RUN"); unsafe { f64 value = ' + operation + '; }\n'
        entry = case / 'main.p'
        entry.write_text(authored, encoding='utf-8')
        foreign = case / 'foreign.p'
        foreign.write_text('export external(c, "GetTickCount64") unsafe f64 unavailable();\nexport unsafe f64 wrapper() { return unavailable(); }\n', encoding='utf-8')
        project = manifest(case, entry)
        configuration = json.loads(project.read_text(encoding='utf-8'))
        configuration['modules']['capability.foreign'] = ['foreign.p']
        project.write_text(json.dumps(configuration, indent=2) + '\n', encoding='utf-8')
        arguments = [executable, 'script', entry]
        result = command(arguments, cwd=case, timeout=30)
        row = {'name': 'preflight-imported-floating-return-' + variant, 'mode': 'script', 'exit': result.returncode,
               'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace'), 'status': 'FAIL'}
        report['cases'].append(row)
        assert result.returncode != 0 and result.stdout == b'', row
        assert b'OPENC-CAPABILITY-ABI-001' in result.stderr and b'GetTickCount64' in result.stderr, row
        row['status'] = 'PASS'
    for mode in ('eval', 'script'):
        case = directory / ('unused-declaration-' + mode)
        case.mkdir()
        authored = 'import system.io;\nexternal(c, "GetTickCount64") unsafe f64 unused();\nio.println("abi-unused-ok");\n'
        entry = case / 'main.p'
        entry.write_text(authored, encoding='utf-8')
        manifest(case, entry)
        arguments = [executable, 'eval', authored] if mode == 'eval' else [executable, 'script', entry]
        result = command(arguments, cwd=case, timeout=30)
        row = {'name': 'preflight-unused-declaration', 'mode': mode, 'exit': result.returncode,
               'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace'), 'status': 'FAIL'}
        report['cases'].append(row)
        assert result.returncode == 0 and result.stdout == b'abi-unused-ok\n' and result.stderr == b'', row
        row['status'] = 'PASS'


def verify_coff(executable, directory, report):
    prefix = directory / 'api-cache'
    linked = directory / 'api-cache-linked.exe'
    result = command([executable, 'artifact', '--project=' + str(directory / 'openc.project.json'),
                      '--kind=module-coff-set', '--output=' + str(prefix), '--linked-exe=' + str(linked)])
    assert result.returncode == 0, result.stderr.decode('utf-8', 'replace')
    executed = command([linked], timeout=20)
    assert executed.returncode == 0 and executed.stdout == b'abi-ok\n' and not executed.stderr, executed
    report['cases'].append({'name': 'coff-api-lifetime-and-process-exit', 'mode': 'native', 'status': 'PASS'})
    modules = json.loads(Path(str(prefix) + '.modules.json').read_text(encoding='utf-8'))
    authored = next(item for item in modules['modules'] if item['module'] == 'app.main')
    payload = Path(authored['object']).read_bytes()
    assert struct.unpack_from('<I', payload, 116)[0] == 512
    code_size, code_raw, relocation_raw = struct.unpack_from('<III', payload, 36)
    count = struct.unpack_from('<H', payload, 52)[0]
    selected = None
    open_event_cache_slot = False
    for index in range(count):
        offset, symbol, kind = struct.unpack_from('<IIH', payload, relocation_raw + index * 10)
        assert kind == 4 and offset + 4 <= code_size
        addend = struct.unpack_from('<I', payload, code_raw + offset)[0]
        if symbol == 2 and addend == 144 + 40 * 8:
            open_event_cache_slot = True
        if symbol == 2 and 128 <= addend < 512:
            if selected is None:
                selected = offset
    assert selected is not None, 'No actual API-cache runtime data relocation was emitted'
    assert open_event_cache_slot, 'OpenEventW slot40 runtime data relocation was not emitted'
    changed = bytearray(payload)
    struct.pack_into('<I', changed, code_raw + selected, 512)
    corrupt = directory / 'invalid-runtime-data.obj'
    corrupt.write_bytes(changed)
    entry = next(name for name, (section, storage) in coff_symbols(payload).items()
                 if name.startswith('$openc$') and section == 1 and storage == 2)
    target = directory / 'invalid-runtime-data.exe'
    arguments = [executable, 'module-coff-link', '--entry=' + entry, '--output=' + str(target)]
    for item in modules['modules']:
        path = corrupt if item['module'] == 'app.main' else Path(item['object'])
        arguments += ['--object=' + str(path), '--sha256=' + hashlib.sha256(path.read_bytes()).hexdigest()]
    rejected = command(arguments)
    assert rejected.returncode != 0 and not target.exists() and b'OPENC-COFF-LINK' in rejected.stderr, rejected
    report['cases'].append({'name': 'coff-authenticated-runtime-data-bound', 'mode': 'native', 'status': 'PASS'})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--open-event-only', action='store_true')
    arguments = parser.parse_args()
    executable = arguments.executable.resolve(strict=True)
    output = arguments.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(), 'cases': [],
              'scope': 'open-event-focused' if arguments.open_event_only else 'complete-system-abi'}
    try:
        source = SOURCE
        if arguments.open_event_only:
            source = SOURCE.replace('i32 main() {', 'i32 abi_unused_main() {', 1)
            source += '\ni32 main() { i32 code = verify_open_event(); if code != 0 { io.print("open-event-failure="); io.print(code); io.println(""); return code; } io.println("abi-ok"); return 0; }\n'
        for mode in ('native', 'script'):
            prefix, directory = build(executable, output / mode, source, mode)
            result = command(prefix, cwd=directory, timeout=60)
            row = {'name': 'lifetime-and-last-error', 'mode': mode, 'exit': result.returncode,
                   'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace'), 'status': 'FAIL'}
            report['cases'].append(row)
            assert result.returncode == 0 and result.stdout == b'abi-ok\n' and result.stderr == b'', row
            row['status'] = 'PASS'
        for name, source in NEGATIVE.items():
            if arguments.open_event_only and name != 'open-event-wrong-arity':
                continue
            directory = output / name
            directory.mkdir()
            entry = directory / 'main.p'
            entry.write_text(source + '\n', encoding='utf-8')
            project = manifest(directory, entry)
            checked = command([executable, 'check', '--project=' + str(project)])
            assert checked.returncode == 0, checked.stderr.decode('utf-8', 'replace')
            target = directory / 'invalid.exe'
            result = command([executable, 'build', '--project=' + str(project), '--output=' + str(target), '--no-cache'])
            row = {'name': name, 'mode': 'native', 'exit': result.returncode, 'stderr': result.stderr.decode('utf-8', 'replace'), 'status': 'FAIL'}
            report['cases'].append(row)
            assert result.returncode != 0 and not target.exists(), row
            row['status'] = 'PASS'
        verify_coff(executable, output / 'native', report)
        verify_preflight(executable, output, report, arguments.open_event_only)
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == report['sha256']
        report['status'] = 'PASS'
    except Exception as error:
        report['error'] = repr(error)
    (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
