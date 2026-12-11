"""Exercise the bounded public text-document API in native and CLI-script modes."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import ctypes
import queue
import threading

from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]


def compiler_sha256(path):
    digest = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def compiler_command(arguments, *, cwd=ROOT, timeout=30):
    invocation = [str(value) for value in arguments]
    identity = compiler_sha256(invocation[0])
    measured = run_measured(invocation, cwd=cwd, max_private_bytes=256*1024*1024,
        max_working_set_bytes=64*1024*1024, max_captured_output_bytes=8*1024*1024,
        timeout_seconds=timeout, sample_interval=.01)
    measured['limits'] = {'private_bytes': 256*1024*1024, 'working_set_bytes': 64*1024*1024}
    measured['command'] = invocation
    measured['command_sha256'] = hashlib.sha256(json.dumps(invocation,
        ensure_ascii=False, separators=(',', ':')).encode('utf-8')).hexdigest()
    measured['compiler_sha256'] = identity
    assert compiler_sha256(invocation[0]) == identity, 'Compiler changed during guarded command'
    assert not any(measured[key] for key in ('timed_out', 'memory_limit_exceeded', 'stdout_truncated', 'stderr_truncated')), measured
    result = subprocess.CompletedProcess(invocation, measured['exit_code'],
        measured['stdout'].encode('utf-8'), measured['stderr'].encode('utf-8'))
    result.measurement = measured
    return result, round(measured['elapsed_seconds'] * 1000, 3)


PREFIX = '''import system.document;
import system.data;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
'''
HELPERS = '''status detached_snapshot(out text result) {
Document value; status created = document.create("detached 世界🙂", 128, out value); if !created.ok { return created; }
scope document.close(value); return document.snapshot(value, out result);
}
i32 document_cleanup_once() {
Document value; status created = document.create("abc", 262144, out value); if !created.ok { return 1; } scope document.close(value);
status begun = document.begin(value, 1); if !begun.ok { return 2; }
status edited = document.edit(value, 1, 1, 2, "世界"); if !edited.ok { return 3; }
status cancelled = document.cancel(value, 1); if !cancelled.ok { return 4; }
return 0;
}
i32 watch_cleanup_once() {
FileWatch value; status created = document.watch("absent-watch.txt", 524288, out value); if !created.ok { return 1; } scope document.watch_close(value);
status cancelled = document.watch_cancel(value); if !cancelled.ok { return 2; } return 0;
}
status repeated_status(bool failure) {
if failure { return status{code = 1, message = "bad"}; }
return status{code = 0};
}
'''
CASES = (
    ('repeated-status-members', '''usize index = 0;
while index < 6 {
bool failure = index % 2 == 0; status value = repeated_status(failure); bool ok = value.ok; text message = value.message;
if failure { if ok || message != "bad" { return 1; } }
else { if !ok || message != "" { return 2; } }
index = index + 1;
}
io.println("status-members-ok");''', 'status-members-ok\n'),
    ('watch-change-nochange-status', '''status written = file.write_text("state.txt", "base"); if !written.ok { return 1; }
FileWatch watch; status started = document.watch("state.txt", 64, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
usize index = 0;
while index < 6 {
if index % 2 == 0 { text value = "one"; if index == 2 { value = "two"; } status changed = file.write_text("state.txt", value); if !changed.ok { return 3; } }
FileChange change; status polled = document.watch_poll(watch, out change); bool ok = polled.ok;
if index % 2 == 0 { if !ok || polled.code != 0 { return 4; } }
else { if ok || polled.code != 1 { return 5; } }
index = index + 1;
}
io.println("watch-status-ok");''', 'watch-status-ok\n'),
    ('watch-cleanup', '''usize index = 0; while index < 128 { i32 code = watch_cleanup_once(); if code != 0 { return code; } index = index + 1; } io.println("watch-cleanup-ok");''', 'watch-cleanup-ok\n'),
    ('json-adapter', r'''Document value; status created = document.create("{\"name\":\"old\"}", 256, out value); if !created.ok { return 1; } scope document.close(value);
data.JsonDocument json; status parsed = document.json_snapshot(value, 256, 16, 8, out json); if !parsed.ok { return 2; } scope data.json_destroy(json);
data.JsonNode root = data.json_root(json); data.JsonNode name; status selected = data.json_member(json, root, "name", out name); if !selected.ok { return 3; }
status changed = data.json_set_string(json, name, "世界🙂"); if !changed.ok { return 4; }
status applied = document.json_apply(value, 1, json, 256); if !applied.ok { return 5; }
status stale = document.json_apply(value, 1, json, 256); if stale.code != 4 { return 6; }
text content; status captured = document.snapshot(value, out content); if !captured.ok { return 7; } io.println(content);
status undone = document.undo(value, 2); if !undone.ok { return 8; }
text original; status restored = document.snapshot(value, out original); if !restored.ok { return 9; } io.println(original);
Document invalid; status invalid_created = document.create("{", 16, out invalid); if !invalid_created.ok { return 10; } scope document.close(invalid);
data.JsonDocument absent; status rejected = document.json_snapshot(invalid, 16, 8, 8, out absent); if rejected.code != 3 { return 11; }''', '{"name":"世界🙂"}\n{"name":"old"}\n'),
    ('watch-events-and-cancel', '''status written = file.write_text("watched.txt", "same"); if !written.ok { return 1; }
FileWatch watch; status started = document.watch("watched.txt", 128, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
FileChange absent; status unchanged = document.watch_poll(watch, out absent); if unchanged.code != 1 { return 3; }
status replaced = file.write_text("watched.txt", "diff"); if !replaced.ok { return 4; }
FileChange modified; status polled = document.watch_poll(watch, out modified); if !polled.ok || modified.kind != 2 || modified.revision != 2 { return 5; }
text snapshot; status captured = document.watch_snapshot(watch, out snapshot); if !captured.ok || snapshot != "diff" { return 6; }
status removed = file.remove("watched.txt"); if !removed.ok { return 7; }
FileChange deleted; status deletion = document.watch_poll(watch, out deleted); if !deletion.ok || deleted.kind != 3 { return 8; }
status recreated = file.write_text("watched.txt", "new"); if !recreated.ok { return 9; }
FileChange created; status creation = document.watch_poll(watch, out created); if !creation.ok || created.kind != 1 || created.revision != 4 { return 10; }
status cancelled = document.watch_cancel(watch); if !cancelled.ok { return 11; }
status twice = document.watch_cancel(watch); if !twice.ok { return 12; }
FileChange cancelled_event; status stopped = document.watch_poll(watch, out cancelled_event); if stopped.code != 9 { return 13; }
text cancelled_text; status stopped_snapshot = document.watch_snapshot(watch, out cancelled_text); if stopped_snapshot.code != 9 { return 14; }
io.println("watch-ok");''', 'watch-ok\n'),
    ('checked-save-create-stale-cancel', '''Document value; status created = document.create("payload", 128, out value); if !created.ok { return 1; } scope document.close(value);
FileWatch watch; status started = document.watch("new-file.txt", 128, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
status saved = document.save_checked(value, 1, watch, 1); if !saved.ok || document.watch_revision(watch) != 2 { return 3; }
status stale_file = document.save_checked(value, 1, watch, 1); if stale_file.code != 4 { return 4; }
status stale_document = document.save_checked(value, 2, watch, 2); if stale_document.code != 4 { return 5; }
status cancelled = document.watch_cancel(watch); if !cancelled.ok { return 6; }
status stopped = document.save_checked(value, 1, watch, 2); if stopped.code != 9 { return 7; }
text contents; status read = file.read_text("new-file.txt", out contents); if !read.ok || contents != "payload" { return 8; }
io.println("checked-save-ok");''', 'checked-save-ok\n'),
    ('empty-and-full-deletion', '''Document value; status created = document.create("", 32, out value); if !created.ok { return 1; } scope document.close(value);
text empty; status captured = document.snapshot(value, out empty); if !captured.ok || empty != "" { return 2; }
status inserted = document.edit(value, 1, 0, 0, "🙂"); if !inserted.ok { return 3; }
status deleted = document.edit(value, 2, 0, 4, ""); if !deleted.ok { return 4; }
status undone = document.undo(value, 3); if !undone.ok { return 5; }
text restored; status read = document.snapshot(value, out restored); if !read.ok || restored != "🙂" { return 6; }
status redone = document.redo(value, 4); if !redone.ok { return 7; }
text final; status final_read = document.snapshot(value, out final); if !final_read.ok || final != "" { return 8; }
io.println("empty-ok");''', 'empty-ok\n'),
    ('detached-snapshot', '''text value; status captured = detached_snapshot(out value); if !captured.ok { return 1; } io.println(value);''', 'detached 世界🙂\n'),
    ('snapshots-and-utf8-ranges', '''Document value; status created = document.create("A🙂B", 128, out value); if !created.ok { return 1; } scope document.close(value);
text original; status snapshot = document.snapshot(value, out original); if !snapshot.ok { return 2; }
status split = document.edit(value, 1, 2, 5, "x"); if split.code != 6 { return 3; }
status edited = document.edit(value, 1, 1, 5, "世界"); if !edited.ok { return 4; }
status stale = document.edit(value, 1, 0, 0, "bad"); if stale.code != 4 { return 5; }
text updated; status captured = document.snapshot(value, out updated); if !captured.ok { return 6; }
io.println(original); io.println(updated);
Change change; status observed = document.observe(value, 1, out change); if !observed.ok { return 7; }
io.print(change.revision); io.print("/"); io.print(change.before_bytes); io.print("/"); io.print(change.after_bytes); io.print("/"); io.print(change.kind); io.println("");
Change absent; status unchanged = document.observe(value, 2, out absent); if unchanged.code != 1 { return 8; }
Change future; status future_read = document.observe(value, 3, out future); if future_read.code != 4 { return 9; }''', 'A🙂B\nA世界B\n2/6/8/1\n'),
    ('transactions-undo-redo', '''Document value; status created = document.create("one", 128, out value); if !created.ok { return 1; } scope document.close(value);
status begun = document.begin(value, 1); if !begun.ok { return 2; }
status nested = document.begin(value, 1); if nested.code != 5 { return 3; }
status first = document.edit(value, 1, 0, 3, "two"); if !first.ok { return 4; }
status second = document.edit(value, 1, 3, 3, "!"); if !second.ok { return 5; }
Change pending; status hidden = document.observe(value, 1, out pending); if hidden.code != 1 { return 6; }
status blocked = document.undo(value, 1); if blocked.code != 5 { return 7; }
status committed = document.commit(value, 1); if !committed.ok || document.revision(value) != 2 { return 8; }
text after; status captured = document.snapshot(value, out after); if !captured.ok { return 9; } io.println(after);
status undone = document.undo(value, 2); if !undone.ok { return 10; }
text before; status restored = document.snapshot(value, out before); if !restored.ok { return 11; } io.println(before);
status twice = document.undo(value, 3); if twice.code != 1 { return 12; }
status redone = document.redo(value, 3); if !redone.ok { return 13; }
text again; status repeated = document.snapshot(value, out again); if !repeated.ok { return 14; } io.println(again);
Change missed; status gap = document.observe(value, 1, out missed); if gap.code != 7 { return 15; }
status transaction = document.begin(value, 4); if !transaction.ok { return 16; }
status staged = document.edit(value, 4, 0, 4, "discard"); if !staged.ok { return 17; }
status cancelled = document.cancel(value, 4); if !cancelled.ok || document.revision(value) != 4 { return 18; }
text final; status final_read = document.snapshot(value, out final); if !final_read.ok { return 19; } io.println(final);
status empty = document.begin(value, 4); if !empty.ok { return 20; }
status empty_commit = document.commit(value, 4); if !empty_commit.ok || document.revision(value) != 4 { return 21; }
status after_commit = document.commit(value, 4); if after_commit.code != 5 { return 22; }''', 'two!\none\ntwo!\ntwo!\n'),
    ('limits-and-history-invalidation', '''Document absent; status rejected = document.create("x", 0, out absent); if rejected.code != 2 { return 1; }
Document oversized; status too_big = document.create("", 1048577, out oversized); if too_big.code != 2 { return 2; }
Document value; status created = document.create("abc", 4, out value); if !created.ok { return 3; } scope document.close(value);
status capacity = document.edit(value, 1, 0, 0, "zz"); if capacity.code != 2 { return 4; }
status backwards = document.edit(value, 1, 2, 1, ""); if backwards.code != 2 { return 5; }
status huge = document.edit(value, 1, ~cast(usize, 0), ~cast(usize, 0), ""); if huge.code != 2 { return 6; }
status edited = document.edit(value, 1, 0, 3, "x"); if !edited.ok { return 7; }
status undone = document.undo(value, 2); if !undone.ok { return 8; }
status replacement = document.edit(value, 3, 0, 3, "z"); if !replacement.ok { return 9; }
status redo = document.redo(value, 4); if redo.code != 1 { return 10; }
text final; status captured = document.snapshot(value, out final); if !captured.ok { return 11; } io.println(final);''', 'z\n'),
    ('save-policy-and-load', '''Document value; status created = document.create("saved 世界🙂", 128, out value); if !created.ok { return 1; } scope document.close(value);
status first = document.save(value, 1, "saved 世界🙂.txt", false); if !first.ok { return 2; }
status collision = document.save(value, 1, "saved 世界🙂.txt", false); if collision.ok { return 3; }
status edited = document.edit(value, 1, 0, 6, "new "); if !edited.ok { return 4; }
status stale = document.save(value, 1, "must-not-exist.txt", false); if stale.code != 4 { return 5; }
status replaced = document.save(value, 2, "saved 世界🙂.txt", true); if !replaced.ok { return 6; }
Document loaded; status opened = document.load("saved 世界🙂.txt", 128, out loaded); if !opened.ok { return 7; } scope document.close(loaded);
text content; status captured = document.snapshot(loaded, out content); if !captured.ok { return 8; } io.println(content);
Document limited; status bounded = document.load("saved 世界🙂.txt", 2, out limited); if bounded.code != 2 { return 9; }
status begun = document.begin(value, 2); if !begun.ok { return 10; }
status uncommitted = document.save(value, 2, "must-not-exist.txt", true); if uncommitted.code != 5 { return 11; }
status cancelled = document.cancel(value, 2); if !cancelled.ok { return 12; }
status busy = file.create_directory("locked.txt.openc-save"); if !busy.ok { return 13; }
status locked = document.save(value, 2, "locked.txt", true); if locked.ok { return 14; }
status removed = file.remove("locked.txt.openc-save"); if !removed.ok { return 15; }
io.println("save-ok");''', 'new 世界🙂\nsave-ok\n'),
    ('cleanup-return-reuse', '''usize index = 0;
while index < 256 { i32 code = document_cleanup_once(); if code != 0 { return code; } index = index + 1; }
io.println("cleanup-ok");''', 'cleanup-ok\n'),
    ('cleanup-stability', '''usize index = 0;
while index < 256 {
Document value; status created = document.create("abc", 262144, out value); if !created.ok { return 1; } scope document.close(value);
status begun = document.begin(value, 1); if !begun.ok { return 2; }
status edited = document.edit(value, 1, 1, 2, "世界"); if !edited.ok { return 3; }
status cancelled = document.cancel(value, 1); if !cancelled.ok { return 4; }
index = index + 1;
}
io.println("cleanup-ok");''', 'cleanup-ok\n'),
)
EXTERNAL_PREFIX = '''Document value; status created = document.create("ours", 128, out value); if !created.ok { return 1; } scope document.close(value);
FileWatch watch; status started = document.watch("external.txt", 128, out watch); if !started.ok { return 2; } scope document.watch_close(watch);
'''
EXTERNAL_WAIT = '''io.println("READY"); text command; status received = io.read_line(out command); if !received.ok { return 3; }
'''
EXTERNAL_CASES = (
    ('external-conflict', b'alpha', b'omega', EXTERNAL_PREFIX + EXTERNAL_WAIT + '''status conflict = document.save_checked(value, 1, watch, 1); if conflict.code != 8 { return 4; } io.println("conflict=8");
FileChange change; status observed = document.watch_poll(watch, out change); if !observed.ok || change.kind != 2 || change.revision != 2 { return 5; }
text latest; status captured = document.watch_snapshot(watch, out latest); if !captured.ok { return 6; } io.print("value="); io.println(latest);
status saved = document.save_checked(value, 1, watch, 2); if !saved.ok || document.watch_revision(watch) != 3 { return 7; } io.println("saved");''', b'READY\nconflict=8\nvalue=omega\nsaved\n', b'ours'),
    ('external-create-conflict', None, b'foreign', EXTERNAL_PREFIX + EXTERNAL_WAIT + '''status conflict = document.save_checked(value, 1, watch, 1); if conflict.code != 8 { return 4; }
FileChange change; status observed = document.watch_poll(watch, out change); if !observed.ok || change.kind != 1 { return 5; } io.println("created=8/1");''', b'READY\ncreated=8/1\n', b'foreign'),
    ('external-delete-conflict', b'alpha', None, EXTERNAL_PREFIX + EXTERNAL_WAIT + '''status conflict = document.save_checked(value, 1, watch, 1); if conflict.code != 8 { return 4; }
FileChange change; status observed = document.watch_poll(watch, out change); if !observed.ok || change.kind != 3 { return 5; } io.println("deleted=8/3");''', b'READY\ndeleted=8/3\n', None),
    ('external-cancel', b'alpha', b'after!', EXTERNAL_PREFIX + '''status cancelled = document.watch_cancel(watch); if !cancelled.ok { return 4; }
''' + EXTERNAL_WAIT + '''FileChange change; status stopped = document.watch_poll(watch, out change); if stopped.code != 9 { return 5; }
status saved = document.save_checked(value, 1, watch, 1); if saved.code != 9 { return 6; } io.println("cancelled=9/9");''', b'READY\ncancelled=9/9\n', b'after!'),
    ('external-invalid-utf8', b'alpha', b'\xff', EXTERNAL_PREFIX + EXTERNAL_WAIT + '''FileChange change; status rejected = document.watch_poll(watch, out change); if rejected.code != 6 || document.watch_revision(watch) != 1 { return 4; }
text original; status captured = document.watch_snapshot(watch, out original); if !captured.ok || original != "alpha" { return 5; } io.println("invalid=6");''', b'READY\ninvalid=6\n', b'\xff'),
    ('external-writer-lock', b'alpha', b'alpha', EXTERNAL_PREFIX + EXTERNAL_WAIT + '''status conflict = document.save_checked(value, 1, watch, 1); if conflict.code != 8 { return 4; } io.println("busy=8");''', b'READY\nbusy=8\n', b'alpha'),
)


def project(directory, source, modules, disk_libraries):
    membership = {'app.main': [str(source).replace('\\', '/')]}
    registered = json.loads((ROOT / 'standard_library/openc.project.json').read_text(encoding='utf-8'))['modules']
    for name in ('file', 'io', 'memory', 'process', 'text', *(('data',) if 'document' in modules else ()), *modules):
        sources = [ROOT / 'standard_library' / relative for relative in registered['system.' + name]]
        membership['system.' + name] = [source.as_posix() if disk_libraries else '@openc/' + source.relative_to(ROOT).as_posix() for source in sources]
    path = directory / 'openc.project.json'
    path.write_text(json.dumps({'name': directory.name, 'edition': 'OpenC 1.0', 'profile': 'standard',
        'target': 'windows-x86_64', 'modules': membership}, indent=2) + '\n', encoding='utf-8')
    return path


def run_case(executable, directory, source_text, modules, mode, disk_libraries, expected, arguments=(), expected_exit=0, expected_stderr=''):
    directory.mkdir()
    source = directory / 'main.p'
    source.write_text(source_text + ('\nprocess.exit(main());\n' if mode == 'script' else ''), encoding='utf-8')
    manifest = project(directory, source, modules, disk_libraries)
    row = {'name': directory.name, 'mode': mode, 'status': 'FAIL'}
    if mode == 'native':
        binary = directory / 'program.exe'
        result, _ = compiler_command([executable, 'build', '--project=' + str(manifest), '--output=' + str(binary), '--no-cache'], timeout=120)
        row['build'] = {'exit': result.returncode, 'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace')}
        row['compiler_measurement'] = result.measurement
        if result.returncode != 0:
            return row
        invocation = [str(binary), *map(str, arguments)]
    else:
        invocation = [str(executable), 'script', str(source), '--', *map(str, arguments)]
    measured = run_measured(invocation, cwd=directory, max_private_bytes=128*1024*1024,
        max_working_set_bytes=64*1024*1024, max_captured_output_bytes=1024*1024, timeout_seconds=120, sample_interval=.01)
    row['measurement'] = measured
    bounded = not any(measured[key] for key in ('timed_out', 'memory_limit_exceeded', 'stdout_truncated', 'stderr_truncated'))
    if bounded and measured['exit_code'] == expected_exit and measured['stdout'] == expected and measured['stderr'] == expected_stderr:
        row['status'] = 'PASS'
    row['expected'] = {'stdout': expected, 'stderr': expected_stderr, 'exit': expected_exit}
    return row


def external_case(executable, output, fixture, mode, disk_libraries):
    name, before, after, body, expected, final = fixture
    directory = output / (name + '-' + mode)
    directory.mkdir()
    path = directory / 'external.txt'
    if before is not None:
        path.write_bytes(before)
    source = directory / 'main.p'
    source.write_text(PREFIX + '\ni32 main(){\n' + body + '\nreturn 0;\n}\n' + ('process.exit(main());\n' if mode == 'script' else ''), encoding='utf-8')
    manifest = project(directory, source, ('document',), disk_libraries)
    row = {'name': name, 'mode': mode, 'status': 'FAIL', 'errors': []}
    process = None
    handle = None
    try:
        if mode == 'native':
            binary = directory / 'program.exe'
            result, _ = compiler_command([executable, 'build', '--project=' + str(manifest), '--output=' + str(binary), '--no-cache'], timeout=120)
            row['build'] = {'exit': result.returncode, 'stdout': result.stdout.decode('utf-8', 'replace'), 'stderr': result.stderr.decode('utf-8', 'replace')}
            row['compiler_measurement'] = result.measurement
            assert result.returncode == 0, 'External observation fixture did not build'
            arguments = [str(binary)]
        else:
            arguments = [str(executable), 'script', str(source)]
        diagnostics = directory / 'stderr.bin'
        with diagnostics.open('wb') as stderr:
            process = subprocess.Popen(arguments, cwd=directory, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                stderr=stderr, creationflags=subprocess.CREATE_NO_WINDOW)
            ready = queue.Queue()
            threading.Thread(target=lambda: ready.put(process.stdout.readline()), daemon=True).start()
            first = ready.get(timeout=60)
            assert first == b'READY\n', 'Expected readiness before external action: ' + repr(first)
            if name == 'external-writer-lock':
                kernel = ctypes.WinDLL('kernel32', use_last_error=True)
                kernel.CreateFileW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p]
                kernel.CreateFileW.restype = ctypes.c_void_p
                kernel.CloseHandle.argtypes = [ctypes.c_void_p]
                handle = kernel.CreateFileW(str(path), 0x40000000, 1, None, 3, 128, None)
                assert handle not in (None, ctypes.c_void_p(-1).value), 'Could not acquire independent writer handle'
            elif after is None:
                path.unlink()
            else:
                path.write_bytes(after)
            row['external_action_after_ready'] = True
            process.stdin.write(b'go\n')
            process.stdin.close()
            code = process.wait(timeout=60)
            actual = first + process.stdout.read()
            process.stdout.close()
        diagnostic = diagnostics.read_bytes()
        row.update(exit=code, stdout=actual.decode('utf-8', 'replace'), stderr=diagnostic.decode('utf-8', 'replace'))
        assert code == 0 and actual == expected and not diagnostic, 'External observation output/exit mismatch'
        if handle is not None:
            kernel.CloseHandle(handle)
            handle = None
        if final is None:
            assert not path.exists(), 'Conflict incorrectly recreated the removed file'
        else:
            assert path.read_bytes() == final, 'External file contents were overwritten incorrectly'
        row['status'] = 'PASS'
    except (OSError, ValueError, AssertionError, RuntimeError, subprocess.SubprocessError, queue.Empty) as error:
        row['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        if handle is not None:
            kernel.CloseHandle(handle)
        if process is not None:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=10)
            if process.stdin and not process.stdin.closed:
                process.stdin.close()
            if process.stdout and not process.stdout.closed:
                process.stdout.close()
    return row


def verify(executable, output, disk_libraries=False, execution='both'):
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    modes = ('native', 'script') if execution == 'both' else (execution,)
    report = {'schema': 'openc.sh38.documents.v1', 'status': 'FAIL', 'partial': execution != 'both', 'sha256': digest, 'cases': [], 'coverage': [],
        'libraries': 'disk-diagnostic' if disk_libraries else 'embedded', 'gui': False,
        'resource_scope': 'Final qualification supplies an inherited guarded Job, including interactive external-actor fixtures.'}
    try:
        report['compiler_bytes'] = executable.stat().st_size
        assert report['compiler_bytes'] <= 12*1024*1024, 'Compiler exceeds 12 MiB'
        sources = tuple(path.relative_to(ROOT).as_posix() for path in sorted((ROOT / 'standard_library/system.document/source').glob('*.p'))) + ('standard_library/system.data/source/data.p', 'programs/SH38_LIVE_DOCUMENT/main.p')
        report['source_sha256'] = {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in sources}
        assert all((ROOT / name).stat().st_size <= 131072 for name in sources)
        for name, body, expected in CASES:
            for mode in modes:
                row = run_case(executable, output / (name + '-' + mode), PREFIX + HELPERS + '\ni32 main() {\n' + body + '\nreturn 0;\n}\n',
                    ('document',), mode, disk_libraries, expected)
                report['cases'].append(row)
                if name == 'save-policy-and-load' and row['status'] == 'PASS':
                    directory = output / (name + '-' + mode)
                    assert not (directory / 'must-not-exist.txt').exists()
                    assert not (directory / 'locked.txt').exists()
                    assert not list(directory.glob('*.openc-save'))
                    assert (directory / 'saved 世界🙂.txt').read_bytes() == 'new 世界🙂'.encode()
                print(row['status'], name, mode, flush=True)
        for fixture in EXTERNAL_CASES:
            for mode in modes:
                row = external_case(executable, output, fixture, mode, disk_libraries)
                report['cases'].append(row)
                print(row['status'], fixture[0], mode, flush=True)
        for mode in modes:
            directory = output / ('sample-' + mode)
            source = output / ('input-' + mode + '.txt')
            destination = output / ('output-' + mode + '.txt')
            source.write_text('Hello 世界🙂!', encoding='utf-8')
            authored = (ROOT / 'programs/SH38_LIVE_DOCUMENT/main.p').read_text(encoding='utf-8')
            assert 'unsafe' not in authored and 'external(' not in authored
            row = run_case(executable, directory, authored, ('document',), mode, disk_libraries, 'revision=2 bytes=14\n',
                (source, destination, 'Hello', 'Hi'))
            report['cases'].append(row)
            if row['status'] == 'PASS':
                assert destination.read_text(encoding='utf-8') == 'Hi 世界🙂!'
            print(row['status'], 'sample', mode, flush=True)
            conflict = output / ('conflict-' + mode + '.txt')
            conflict.write_text('keep original', encoding='utf-8')
            for name, arguments, code, diagnostic in (
                ('not-found', (source, output / ('absent-' + mode), 'missing', 'x'), 4, 'Text not found\n'),
                ('no-overwrite', (source, conflict, 'Hello', 'Hi'), 5, 'Could not save new destination; existing files are not replaced\n'),
                ('usage', (), 2, 'usage: live-document INPUT OUTPUT NEEDLE REPLACEMENT\n'),
            ):
                row = run_case(executable, output / (name + '-' + mode), authored, ('document',), mode, disk_libraries,
                    '', arguments, code, diagnostic)
                report['cases'].append(row)
                print(row['status'], name, mode, flush=True)
            assert conflict.read_text(encoding='utf-8') == 'keep original'
            invalid = output / ('invalid-' + mode + '.txt')
            invalid.write_bytes(b'\xff')
            row = run_case(executable, output / ('invalid-utf8-' + mode), authored, ('document',), mode, disk_libraries,
                '', (invalid, output / ('unwritten-' + mode), 'x', 'y'), 3, 'Could not load UTF-8 document\n')
            report['cases'].append(row)
            print(row['status'], 'invalid-utf8', mode, flush=True)
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
        assert all(hashlib.sha256((ROOT / name).read_bytes()).hexdigest() == identity for name, identity in report['source_sha256'].items()), 'Library source changed during suite'
        failed = [row['name'] for row in report['cases'] if row['status'] != 'PASS']
        assert not failed, 'Failed cases: ' + ', '.join(failed)
        report['coverage'] = ['text-document', 'json-document', 'revisions', 'unicode-ranges', 'transactions', 'undo', 'notifications', 'conflicts', 'watch-cancellation']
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
    parser.add_argument('--disk-libraries', action='store_true')
    parser.add_argument('--execution', choices=('both', 'native', 'script'), default='both', help='Single-mode diagnostics are explicitly partial; qualification requires both')
    options = parser.parse_args()
    result = verify(options.executable.resolve(strict=True), options.output.resolve(), options.disk_libraries, options.execution)
    print(json.dumps({'status': result['status'], 'sha256': result['sha256'], 'cases': len(result['cases'])}))
