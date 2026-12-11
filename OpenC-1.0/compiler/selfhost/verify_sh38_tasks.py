"""Qualify public live child streams and the maintained bounded task pipeline."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from verify_sh37_programs import command
from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
COVERAGE = ['process-streams', 'pipelines', 'timeouts-cancellation', 'limits-cleanup']
LIBRARIES = ('file', 'io', 'memory', 'process', 'task', 'text')
CHILD = r'''import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
external(c, "GetTickCount64") unsafe u64 ticks();
i32 main() {
    text operation = process.argument(0);
    if operation == "exit" { return 7; }
    if operation == "hang" { unsafe { u64 started = ticks(); while ticks() - started < 15000 { } } return 99; }
    if operation == "memory" {
        Bytes bytes; status allocated = memory.allocate(50331648, out bytes); if !allocated.ok { return 11; }
        scope memory.bytes_destroy(bytes); memory.clear(bytes); io.println("memory-unbounded"); return 0;
    }
    if operation == "flood" { usize index = 0; while index < 8192 { io.print("abcdefghijklmnopqrstuvwxyz012345"); index = index + 1; } return 0; }
    if operation == "limits" { io.print("12345678"); io.error("ABCDEFGH"); return 0; }
    if operation == "arguments" {
        usize index = 1; while index < process.argument_count() { io.print("["); io.print(process.argument(index)); io.println("]"); index = index + 1; }
        io.println(process.current_directory()); text value; status found = process.environment("OPENCTEST", out value);
        if !found.ok { return 10; } io.println(value); return 0;
    }
    if operation == "prompt" {
        io.print("READY>"); io.error("ERR>"); text answer; status read = io.read_line(out answer); if !read.ok { return 12; }
        io.print("reply:"); io.println(answer); io.error("done\n"); return 7;
    }
    if operation == "producer" {
        io.println("first"); io.error("producer-error\n");
        unsafe {
            u64 started = ticks();
            while true {
                DirectoryEntry entry; status observed = file.info(process.argument(1), out entry); if observed.ok { break; }
                if ticks() - started > 10000 { return 90; }
            }
        }
        io.println("second"); return 0;
    }
    if operation == "consumer" {
        text first; status read = io.read_line(out first); if !read.ok || first != "first" { return 91; }
        status marked = file.write_text(process.argument(1), "consumer-read-before-producer-exit"); if !marked.ok { return 92; }
        io.print("seen:"); io.println(first); io.error("consumer-error\n");
        text second; status second_read = io.read_line(out second); if !second_read.ok { return 93; }
        io.print("seen:"); io.println(second); return 0;
    }
    if operation == "echo" {
        Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return 13; }
        scope memory.bytes_destroy(buffer);
        while true { usize count; status read = io.read_chunk(buffer, out count); if !read.ok { return 14; } if count == 0 { break; }
            status written = io.write_chunk(buffer, count, false); if !written.ok { return 15; } }
        return 0;
    }
    return 2;
}
'''
PREFIX = r'''import system.io;
import system.memory;
import system.process;
import system.task;
import system.text;
external(c, "GetProcessHandleCount") unsafe i32 handle_count(usize process_handle, ptr u32 count);
external(c, "GetTickCount64") unsafe u64 ticks();
external(c, "CreateProcessW") unsafe i32 control_start(ptr const byte program, ptr byte command, ptr byte process_security, ptr byte thread_security, i32 inherit, u32 flags, ptr byte variables, ptr const byte directory, ptr byte startup, ptr byte information);
external(c, "TerminateProcess") unsafe i32 control_terminate(usize handle, u32 code);
external(c, "CloseHandle") unsafe i32 control_close(usize handle);
external(c, "WaitForSingleObject") unsafe u32 control_wait(usize handle, u32 milliseconds);
status warm_process_api() {
    text missing = text.concat(process.current_directory(), "/OpenC-control-absent.exe");
    Bytes application; status encoded = text.encode_utf16(missing, true, out application); if !encoded.ok { return encoded; } scope memory.bytes_destroy(application);
    Bytes command; status commanded = text.encode_utf16(missing, true, out command); if !commanded.ok { return commanded; } scope memory.bytes_destroy(command);
    Bytes startup; status allocated = memory.allocate(104, out startup); if !allocated.ok { return allocated; } scope memory.bytes_destroy(startup); memory.clear(startup);
    Bytes information; status info = memory.allocate(24, out information); if !info.ok { return info; } scope memory.bytes_destroy(information); memory.clear(information);
    unsafe {
        memory.store_usize(startup.data, 104);
        if control_start(application.data, command.data, null, null, 0, 134218756, null, null, startup.data, information.data) != 0 {
            usize child = memory.load_usize(information.data); control_terminate(child, 1);
            control_close(memory.load_usize(information.data + 8)); control_close(child); return status{code = 2};
        }
    }
    Bytes helper; status helper_encoded = text.encode_utf16(process.argument(0), true, out helper); if !helper_encoded.ok { return helper_encoded; } scope memory.bytes_destroy(helper);
    text invocation = text.concat(text.concat("\"", process.argument(0)), "\" exit");
    Bytes helper_command; status helper_commanded = text.encode_utf16(invocation, true, out helper_command); if !helper_commanded.ok { return helper_commanded; } scope memory.bytes_destroy(helper_command);
    unsafe {
        if control_start(helper.data, helper_command.data, null, null, 0, 134218752, null, null, startup.data, information.data) == 0 { return status{code = 3}; }
        usize child = memory.load_usize(information.data); u32 waited = control_wait(child, 5000);
        if waited != 0 { control_terminate(child, 1); }
        control_close(memory.load_usize(information.data + 8)); control_close(child);
        if waited != 0 { return status{code = 3}; }
    }
    return status{code = 0};
}
status launch(text operation, u32 timeout_ms, usize output_limit, usize memory_limit, out Task child) {
    text[1] arguments = {operation}; text[1] variables = {""};
    return task.start(process.argument(0), arguments, "", variables[0..0], timeout_ms, output_limit, memory_limit, out child);
}
status drain(ref Task child, out text output, out text errors, out i32 code) {
    Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer); text captured = ""; text diagnostic = "";
    while true {
        usize received; status read = task.read_chunk(child, false, buffer, out received); if !read.ok { return read; }
        if received != 0 { buffer.length = received; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return decoded; } captured = text.concat(captured, part); }
        usize error_received; status error_read = task.read_chunk(child, true, buffer, out error_received); if !error_read.ok { return error_read; }
        if error_received != 0 { buffer.length = error_received; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return decoded; } diagnostic = text.concat(diagnostic, part); }
        State state; status polled = task.poll(child, 5, out state); if !polled.ok { return polled; }
        if state.finished { output = captured; errors = diagnostic; code = state.exit_code; return status{code = 0}; }
    }
    return status{code = 3};
}
i32 cleanup_once(bool pending) {
    Task child; status started = launch("hang", 15000, 1048576, 33554432, out child); if !started.ok { return 1; }
    scope task.close(child);
    if pending {
        Bytes buffer; status allocated = memory.allocate(16384, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer); memory.clear(buffer);
        usize index = 0; while index < 8 { status sent = task.write_chunk(child, buffer, buffer.length); if sent.code == 1 { break; } if !sent.ok { return 3; } index = index + 1; }
    }
    return 0;
}
'''
CASES = (
    ('prompt-before-input', r'''Task child; status started = launch("prompt", 10000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer);
text output = ""; text errors = "";
while output != "READY>" || errors != "ERR>" {
usize received; status read = task.read_chunk(child, false, buffer, out received); if !read.ok { return 3; }
if received != 0 { buffer.length = received; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return 4; } output = text.concat(output, part); }
usize diagnostic; status error_read = task.read_chunk(child, true, buffer, out diagnostic); if !error_read.ok { return 5; }
if diagnostic != 0 { buffer.length = diagnostic; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return 6; } errors = text.concat(errors, part); }
State state; status polled = task.poll(child, 5, out state); if !polled.ok || !state.running { return 7; }
}
Bytes answer; status encoded = text.encode_utf8("Alice\n", out answer); if !encoded.ok { return 8; } scope memory.bytes_destroy(answer);
status written = task.write_chunk(child, answer, answer.length); if !written.ok { return 9; }
memory.clear(answer); status ended = task.end_input(child); if !ended.ok { return 10; }
text rest; text diagnostics; i32 code; status drained = drain(child, out rest, out diagnostics, out code);
if !drained.ok || rest != "reply:Alice\n" || diagnostics != "done\n" || code != 7 { return 11; }
io.println("prompt-before-input-ok");''', 'prompt-before-input-ok\n'),
    ('exit-and-eof', r'''Task child; status started = launch("exit", 10000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
status ended = task.end_input(child); if !ended.ok { return 2; } status twice = task.end_input(child); if !twice.ok { return 3; }
Bytes bytes; status allocated = memory.allocate(1, out bytes); if !allocated.ok { return 4; } scope memory.bytes_destroy(bytes);
status late = task.write_chunk(child, bytes, 1); if late.code != 7 { return 5; }
text output; text errors; i32 code; status drained = drain(child, out output, out errors, out code);
if !drained.ok || output != "" || errors != "" || code != 7 { return 6; } io.println("exit-ok");''', 'exit-ok\n'),
    ('separate-stream-limits', r'''Task child; status started = launch("limits", 10000, 8, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
text output; text errors; i32 code; status drained = drain(child, out output, out errors, out code);
if !drained.ok || output != "12345678" || errors != "ABCDEFGH" || code != 0 { return 2; } io.println("separate-ok");''', 'separate-ok\n'),
    ('timeout', r'''Task child; status started = launch("hang", 80, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
while true { State state; status polled = task.poll(child, 5, out state); if polled.code == 4 { break; } if !polled.ok { return 2; } }
State final; status repeated = task.poll(child, 0, out final); if repeated.code != 4 { return 3; } io.println("timeout-ok");''', 'timeout-ok\n'),
    ('output-cap', r'''Task child; status started = launch("flood", 10000, 1024, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
while true { State state; status polled = task.poll(child, 5, out state); if polled.code == 5 { break; } if !polled.ok { return 2; } }
io.println("output-cap-ok");''', 'output-cap-ok\n'),
    ('cancel-pending-backpressure', r'''Task child; status started = launch("hang", 10000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
Bytes buffer; status allocated = memory.allocate(16384, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer); memory.clear(buffer);
bool busy = false; usize index = 0;
while index < 8 { status sent = task.write_chunk(child, buffer, buffer.length); if sent.code == 1 { busy = true; break; } if !sent.ok { return 3; } index = index + 1; }
if !busy { return 4; } State before; status polled = task.poll(child, 0, out before); if !polled.ok || before.input_ready { return 5; }
status cancelled = task.cancel(child); if !cancelled.ok { return 6; } status twice = task.cancel(child); if !twice.ok { return 7; }
State after; status rejected = task.poll(child, 0, out after); if rejected.code != 6 { return 8; } io.println("backpressure-cancel-ok");''', 'backpressure-cancel-ok\n'),
    ('stdin-drain-before-eof', r'''Task child; status started = launch("echo", 15000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
Bytes buffer; status allocated = memory.allocate(16384, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer); memory.clear(buffer);
text original; status original_decoded = text.decode_utf8(buffer, out original); if !original_decoded.ok { return 11; }
Bytes output; status output_allocated = memory.allocate(4096, out output); if !output_allocated.ok { return 3; } scope memory.bytes_destroy(output);
usize sent_count = 0; usize received_count = 0; bool ended = false;
while true {
if sent_count < 4 { status sent = task.write_chunk(child, buffer, buffer.length); if sent.ok { sent_count = sent_count + 1; } else if sent.code != 1 { return 4; } }
if sent_count == 4 && !ended { status closed = task.end_input(child); if !closed.ok { return 5; } ended = true; }
usize received; status read = task.read_chunk(child, false, output, out received); if !read.ok { return 6; }
if received != 0 {
output.length = received; text part; status decoded = text.decode_utf8(output, out part); output.length = 4096; if !decoded.ok { return 7; }
text expected; status sliced = text.slice(original, 0, received, out expected); if !sliced.ok || part != expected { return 8; }
}
received_count = received_count + received;
State state; status polled = task.poll(child, 0, out state); if !polled.ok { return 9; }
if state.finished { if state.exit_code != 0 || received_count != 65536 { return 10; } break; }
}
io.println("stdin-eof-ok");''', 'stdin-eof-ok\n'),
    ('memory-job', r'''Task child; status started = launch("memory", 10000, 1048576, 16777216, out child); if !started.ok { return 1; } scope task.close(child);
text output; text errors; i32 code; status drained = drain(child, out output, out errors, out code);
if !drained.ok || code == 0 || output == "memory-unbounded\n" { return 2; } io.println("memory-job-ok");''', 'memory-job-ok\n'),
    ('failed-launch-and-arguments', r'''text[1] empty = {""}; text[2] duplicate = {"OPENCTEST=one", "openctest=two"};
Task absent; status failed = task.start("Z:\\OpenC-missing-task.exe", empty[0..0], "", empty[0..0], 1000, 1024, 33554432, out absent); if failed.code != 3 { return 1; }
Task invalid_cwd; status cwd = task.start(process.argument(0), empty[0..0], "Z:\\OpenC-missing-directory", empty[0..0], 1000, 1024, 33554432, out invalid_cwd); if cwd.code != 3 { return 2; }
Task repeated; status duplicates = task.start(process.argument(0), empty[0..0], "", duplicate, 1000, 1024, 33554432, out repeated); if duplicates.code != 2 { return 3; }
Task invalid; status rejected = task.start(process.argument(0), empty[0..0], "", empty[0..0], 0, 1024, 33554432, out invalid); if rejected.code != 2 { return 4; }
Task memory; status memory_rejected = task.start(process.argument(0), empty[0..0], "", empty[0..0], 1000, 1024, 1, out memory); if memory_rejected.code != 2 { return 5; }
io.println("launch-failures-ok");''', 'launch-failures-ok\n'),
    ('buffer-and-poll-bounds', r'''Task child; status started = launch("echo", 10000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
Bytes buffer; status allocated = memory.allocate(65537, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer);
status sent = task.write_chunk(child, buffer, 16385); if sent.code != 2 { return 3; }
usize received; status read = task.read_chunk(child, false, buffer, out received); if read.code != 2 { return 4; }
State state; status polled = task.poll(child, 1001, out state); if polled.code != 2 { return 5; }
status ended = task.end_input(child); if !ended.ok { return 6; }
text output; text errors; i32 code; status drained = drain(child, out output, out errors, out code); if !drained.ok || code != 0 { return 7; }
io.println("bounds-ok");''', 'bounds-ok\n'),
    ('failed-launch-cleanup', r'''status warmed = warm_process_api(); if !warmed.ok { return 121; }
u32 before = 0; unsafe { if handle_count(~cast(usize, 0), &before) == 0 { return 1; } }
text[1] empty = {""}; usize index = 0;
while index < 128 {
Task absent; status failed = task.start("Z:\\OpenC-missing-task.exe", empty[0..0], "", empty[0..0], 1000, 1024, 33554432, out absent);
if failed.code != 3 { return 2; } index = index + 1;
}
u32 after = 0; unsafe { if handle_count(~cast(usize, 0), &after) == 0 { return 3; } }
if after > before + 2 { return 4; } io.println("failed-launch-cleanup-ok");''', 'failed-launch-cleanup-ok\n'),
    ('structured-argv-env-cwd', r'''text[6] arguments = {"arguments", "", "space argument", "quote\"value", "trailing\\", "&|<>^%() 世界🙂"}; text[2] variables = {"z=last", "OPENCTEST=custom 世界🙂"};
Task child; status started = task.start(process.argument(0), arguments, process.argument(1), variables, 15000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
text output; text errors; i32 code; status drained = drain(child, out output, out errors, out code);
text expected = text.concat("[]\n[space argument]\n[quote\"value]\n[trailing\\]\n[&|<>^%() 世界🙂]\n", text.concat(process.argument(1), "\ncustom 世界🙂\n"));
if !drained.ok || code != 0 || output != expected || errors != "" { io.error(output); return 2; } io.println("argv-env-cwd-ok");''', 'argv-env-cwd-ok\n'),
    ('cleanup-return-and-pending-handles', r'''status warmed = warm_process_api(); if !warmed.ok { return 121; }
u32 before = 0; unsafe { if handle_count(~cast(usize, 0), &before) == 0 { return 1; } }
usize index = 0; while index < 96 { i32 code = cleanup_once(index % 2 == 0); if code != 0 { return 2; } index = index + 1; }
u32 after = 0; unsafe { if handle_count(~cast(usize, 0), &after) == 0 { return 3; } }
if after > before + 2 { return 4; } io.println("cleanup-handles-ok");''', 'cleanup-handles-ok\n'),
    ('cleanup-loop-scope', r'''status warmed = warm_process_api(); if !warmed.ok { return 121; }
u32 before = 0; unsafe { if handle_count(~cast(usize, 0), &before) == 0 { return 1; } }
usize index = 0; while index < 64 {
Task child; status started = launch("hang", 10000, 1048576, 33554432, out child); if !started.ok { return 2; } scope task.close(child);
index = index + 1;
}
u32 after = 0; unsafe { if handle_count(~cast(usize, 0), &after) == 0 { return 3; } }
if after > before + 2 { return 4; } io.println("cleanup-scope-ok");''', 'cleanup-scope-ok\n'),
)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def project(directory, source, disk_libraries):
    membership = {'app.main': [source.as_posix()]}
    for name in LIBRARIES:
        if name in ('file', 'task') and 'import system.' + name + ';' not in source.read_text(encoding='utf-8'):
            continue
        relative = f'standard_library/system.{name}/source/{name}.p'
        membership['system.' + name] = [(ROOT / relative).as_posix() if disk_libraries else '@openc/' + relative]
    manifest = directory / 'openc.project.json'
    manifest.write_text(json.dumps({'name': directory.name, 'edition': 'OpenC 1.0', 'profile': 'standard',
        'target': 'windows-x86_64', 'modules': membership}, indent=2) + '\n', encoding='utf-8')
    return manifest


def prepare(executable, directory, source_text, mode, disk_libraries, check_only=False):
    directory.mkdir()
    source = directory / 'main.p'
    source.write_text(source_text, encoding='utf-8')
    manifest = project(directory, source, disk_libraries)
    row = {'name': directory.name, 'mode': mode, 'status': 'FAIL'}
    checked, _ = command([executable, 'check', '--project=' + str(manifest)], timeout=120)
    row['check'] = {'exit': checked.returncode, 'stdout': checked.stdout.decode('utf-8', 'replace'), 'stderr': checked.stderr.decode('utf-8', 'replace')}
    if checked.returncode != 0 or check_only:
        if checked.returncode == 0:
            row['status'] = 'CHECK-PASS'
        return row, None
    if mode == 'native':
        program = directory / 'program.exe'
        built, _ = command([executable, 'build', '--project=' + str(manifest), '--output=' + str(program), '--no-cache'], timeout=180)
        row['build'] = {'exit': built.returncode, 'stdout': built.stdout.decode('utf-8', 'replace'), 'stderr': built.stderr.decode('utf-8', 'replace')}
        if built.returncode != 0:
            return row, None
        row['status'] = 'BUILD-PASS'
        return row, [str(program)]
    source.write_text(source_text + '\nprocess.exit(main());\n', encoding='utf-8')
    return row, [str(executable), 'script', str(source), '--']


def observe(row, invocation, directory, arguments, expected, expected_stderr='', expected_exit=0, timeout=90):
    assert not (directory / 'OpenC-control-absent.exe').exists(), 'Cold-start control must not launch an existing executable'
    measured = run_measured(invocation + list(map(str, arguments)), cwd=directory,
        max_private_bytes=128*1024*1024, max_working_set_bytes=64*1024*1024,
        max_captured_output_bytes=1024*1024, timeout_seconds=timeout, sample_interval=.01)
    row['measurement'] = measured
    row['expected'] = {'stdout': expected, 'stderr': expected_stderr, 'exit': expected_exit}
    bounded = not any(measured[key] for key in ('timed_out', 'memory_limit_exceeded', 'stdout_truncated', 'stderr_truncated'))
    if (bounded and measured['exit_code'] == expected_exit and measured['stdout'] == expected
            and (measured['stderr'] == expected_stderr if isinstance(expected_stderr, str)
                 else sorted(measured['stderr'].splitlines()) == sorted(expected_stderr))):
        row['status'] = 'PASS'
    return row


def verify(executable, output, disk_libraries=False, check_only=False):
    output.mkdir(parents=True, exist_ok=False)
    digest = sha(executable)
    report = {'schema': 'openc.sh38.tasks.v1', 'status': 'FAIL', 'partial': True,
        'sha256': digest, 'compiler_sha256': digest, 'compiler_bytes': executable.stat().st_size,
        'coverage': COVERAGE, 'libraries': 'disk-diagnostic' if disk_libraries else 'embedded', 'gui': False, 'cases': []}
    authored_paths = ('standard_library/system.task/source/task.p', 'standard_library/system.task/imports.json',
        'standard_library/system.task/README.md', 'programs/SH38_TASK_PIPELINE/main.p',
        'programs/SH38_TASK_PIPELINE/openc.project.json', 'programs/SH38_TASK_PIPELINE/README.md',
        'compiler/selfhost/verify_sh38_tasks.py')
    try:
        assert executable.stat().st_size <= 12*1024*1024, 'Compiler exceeds 12 MiB'
        report['source_sha256'] = {name: sha(ROOT / name) for name in authored_paths}
        assert all((ROOT / name).stat().st_size < 131072 for name in authored_paths if name.endswith('.p'))
        helper_directory = output / 'helper'
        helper, helper_invocation = prepare(executable, helper_directory, CHILD, 'native', disk_libraries, check_only)
        report['helper'] = helper
        helper_program = helper_directory / 'program.exe'
        if helper_invocation:
            helper['sha256'] = sha(helper_program)
            helper['compiled_by_sha256'] = digest
        working = output / 'cwd space 世界🙂'
        working.mkdir()
        for name, body, expected in CASES:
            for mode in ('native', 'script'):
                directory = output / (name + '-' + mode)
                row, invocation = prepare(executable, directory, PREFIX + '\ni32 main() {\n' + body + '\nreturn 0;\n}\n', mode, disk_libraries, check_only)
                if invocation and helper_invocation:
                    observe(row, invocation, directory, (helper_program, working), expected)
                row['id'] = name + ':' + mode
                report['cases'].append(row)
                print(row['status'], row['id'], flush=True)
        authored = (ROOT / 'programs/SH38_TASK_PIPELINE/main.p').read_text(encoding='utf-8')
        assert 'unsafe' not in authored and 'external(' not in authored
        for mode in ('native', 'script'):
            for name in ('live-handshake', 'failed-producer', 'failed-consumer', 'exit-code', 'usage'):
                directory = output / ('pipeline-' + name + '-' + mode)
                row, invocation = prepare(executable, directory, authored, mode, disk_libraries, check_only)
                marker = directory / 'live-marker.txt'
                if invocation and helper_invocation:
                    cases = {
                        'live-handshake': ((helper_program, 'producer', marker, '--', helper_program, 'consumer', marker),
                            'seen:first\nseen:second\n', ['producer-error', 'consumer-error'], 0),
                        'failed-producer': (('Z:\\OpenC-missing-task.exe', '--', helper_program, 'echo'), '', 'Could not run or forward pipeline\n', 3),
                        'failed-consumer': ((helper_program, 'hang', '--', 'Z:\\OpenC-missing-task.exe'), '', 'Could not run or forward pipeline\n', 3),
                        'exit-code': ((helper_program, 'exit', '--', helper_program, 'echo'), '', '', 7),
                        'usage': ((), '', 'usage: task-pipeline PRODUCER [ARG ...] -- CONSUMER [ARG ...]\n', 2),
                    }
                    arguments, expected, expected_stderr, expected_exit = cases[name]
                    observe(row, invocation, directory, arguments, expected, expected_stderr, expected_exit)
                    if name == 'live-handshake' and row['status'] == 'PASS':
                        assert marker.read_text(encoding='utf-8') == 'consumer-read-before-producer-exit'
                        row['consumer_observed_before_producer_exit'] = True
                row['id'] = 'pipeline-' + name + ':' + mode
                report['cases'].append(row)
                print(row['status'], row['id'], flush=True)
        assert sha(executable) == digest, 'Compiler changed during qualification'
        assert all(sha(ROOT / name) == value for name, value in report['source_sha256'].items()), 'Owned source changed during qualification'
        report['required_cases'] = [row['id'] for row in report['cases']]
        report['partial'] = check_only or not bool(helper_invocation)
        if not check_only and helper_invocation and all(row['status'] == 'PASS' for row in report['cases']):
            report['status'] = 'PASS'
        else:
            report['error'] = 'Qualification incomplete or failed; check-only and import-blocked observations are not runtime passes'
    finally:
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--disk-libraries', action='store_true')
    parser.add_argument('--check-only', action='store_true')
    arguments = parser.parse_args()
    result = verify(arguments.executable.resolve(strict=True), arguments.output.resolve(), arguments.disk_libraries, arguments.check_only)
    print(json.dumps({'status': result['status'], 'partial': result['partial'], 'cases': len(result['cases']), 'sha256': result['sha256']}))
    raise SystemExit(0 if result['status'] == 'PASS' else 1)
