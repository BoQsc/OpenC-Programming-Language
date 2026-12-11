"""Verify bounded file copy and owned temporary files in native and script modes."""
import argparse
from contextlib import contextmanager, nullcontext
import ctypes
import hashlib
import json
import os
from pathlib import Path

from verify_sh38_documents import ROOT, compiler_sha256, run_case


PREFIX = '''import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
external(c, "GetProcessHandleCount") unsafe i32 process_handles(usize process, ptr u32 count);
'''
HELPERS = '''text fixture_path(text root, text name) { return text.concat(text.concat(root, "/"), name); }
status temporary_cycle(text root, out text result) {
    File value; text selected; status created = file.temporary(root, out value, out selected);
    if !created.ok { return created; } scope file.close(value);
    status written = file.write_all(value, "temporary 世界🙂"); if !written.ok { return written; }
    status flushed = file.flush(value); if !flushed.ok { return flushed; }
    result = selected; return status{code = 0};
}
status exclusive_cycle(text root, out text first, out text second) {
    File value; text selected; status created = file.temporary(root, out value, out selected);
    if !created.ok { return created; } scope file.close(value);
    File other; status opened = file.open_read(selected, out other);
    if opened.ok { file.close(other); return status{code = 7}; }
    File concurrent; text another; status acquired = file.temporary(root, out concurrent, out another);
    if !acquired.ok { return acquired; } scope file.close(concurrent);
    if another == selected { return status{code = 8}; }
    first = selected; second = another; return status{code = 0};
}
status observed_handles(out u32 result) {
    u32 count = 0; i32 observed;
    unsafe { observed = process_handles(~cast(usize, 0), &count); }
    if observed == 0 || count == 0 { return status{code = 9}; }
    result = count; return status{code = 0};
}
i32 record_handles(text root, u32 before, u32 after) {
    text first; status formatted_first = text.format_u64(cast(u64, before), out first); if !formatted_first.ok { return 81; }
    text second; status formatted_second = text.format_u64(cast(u64, after), out second); if !formatted_second.ok { return 82; }
    status written = file.write_text(fixture_path(root, "handles.txt"), text.concat(text.concat(first, "/"), second));
    if !written.ok { return 83; } if after > before + 2 { return 84; } return 0;
}
i32 reject_copy_path(text root, text invalid) {
    status source = file.copy(invalid, fixture_path(root, "must-not-exist.bin"), false, 64);
    if source.code != 2 { return 1; }
    status destination = file.copy(fixture_path(root, "source.bin"), invalid, false, 64);
    if destination.code != 2 { return 2; } return 0;
}
'''

CASES = (
    ('temporary-roundtrip', '''text selected; status created = temporary_cycle(root, out selected); if !created.ok { return 1; }
text content; status read = file.read_text(selected, out content); if !read.ok || content != "temporary 世界🙂" { return 2; }
status recorded = file.write_text(fixture_path(root, "selected.txt"), selected); if !recorded.ok { return 3; }
status removed = file.remove(selected); if !removed.ok { return 4; }''', 'temporary-roundtrip-ok\n'),
    ('temporary-exclusivity', '''text first; text second; status checked = exclusive_cycle(root, out first, out second); if !checked.ok { return 1; }
status removed_first = file.remove(first); if !removed_first.ok { return 2; }
status removed_second = file.remove(second); if !removed_second.ok { return 3; }''', 'temporary-exclusivity-ok\n'),
    ('temporary-missing', '''File absent; text path; status rejected = file.temporary(fixture_path(root, "missing/child"), out absent, out path);
if rejected.code != 1003 { return 1; }''', 'temporary-missing-ok\n'),
    ('temporary-denied', '''File absent; text path; status rejected = file.temporary(fixture_path(root, "blocked"), out absent, out path);
if rejected.code != 1005 { return 1; }''', 'temporary-denied-ok\n'),
    ('temporary-invalid-paths', r'''File empty; text empty_path; status empty_status = file.temporary("", out empty, out empty_path); if empty_status.code != 2 { return 1; }
File nul; text nul_path; status nul_status = file.temporary("bad\0path", out nul, out nul_path); if nul_status.code != 2 { return 2; }
File wildcard; text wildcard_path; status wildcard_status = file.temporary("bad*path", out wildcard, out wildcard_path); if wildcard_status.code != 2 { return 3; }
File device; text device_path; status device_status = file.temporary("\\\\?\\C:\\bad", out device, out device_path); if device_status.code != 2 { return 4; }
File oversized; text oversized_path; status oversized_status = file.temporary(process.argument(1), out oversized, out oversized_path); if oversized_status.code != 2 { return 5; }''', 'temporary-invalid-paths-ok\n'),
    ('temporary-repeated-cleanup', '''text warm; status warmed = temporary_cycle(root, out warm); if !warmed.ok { return 1; }
status warm_removed = file.remove(warm); if !warm_removed.ok { return 2; }
u32 before; status counted_before = observed_handles(out before); if !counted_before.ok { return 3; }
usize index = 0; while index < 128 {
text selected; status created = temporary_cycle(root, out selected); if !created.ok { return 4; }
status removed = file.remove(selected); if !removed.ok { return 5; } index = index + 1;
}
u32 after; status counted_after = observed_handles(out after); if !counted_after.ok { return 6; }
i32 recorded = record_handles(root, before, after); if recorded != 0 { return recorded; }''', 'temporary-repeated-cleanup-ok\n'),
    ('copy-unicode-binary', '''status copied = file.copy(fixture_path(root, "source 世界🙂.bin"), fixture_path(root, "copied 世界🙂.bin"), false, 1048593);
if !copied.ok { return 1; }''', 'copy-unicode-binary-ok\n'),
    ('copy-empty', '''status copied = file.copy(fixture_path(root, "empty.bin"), fixture_path(root, "copied.bin"), false, 0); if !copied.ok { return 1; }''', 'copy-empty-ok\n'),
    ('copy-limit', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "must-not-exist.bin"), false, 63);
if rejected.code != 2 { return 1; }
status copied = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "copied.bin"), false, 64); if !copied.ok { return 2; }''', 'copy-limit-ok\n'),
    ('copy-limit-preserves', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "existing.bin"), true, 63);
if rejected.code != 2 { return 1; }''', 'copy-limit-preserves-ok\n'),
    ('copy-collision', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "existing.bin"), false, 64);
if rejected.code != 1080 && rejected.code != 1183 { return 1; }''', 'copy-collision-ok\n'),
    ('copy-overwrite', '''status copied = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "existing.bin"), true, 64); if !copied.ok { return 1; }''', 'copy-overwrite-ok\n'),
    ('copy-missing-source', '''status rejected = file.copy(fixture_path(root, "missing.bin"), fixture_path(root, "must-not-exist.bin"), false, 64);
if rejected.code != 1002 { return 1; }''', 'copy-missing-source-ok\n'),
    ('copy-missing-parent', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "missing/copied.bin"), false, 64);
if rejected.code != 1003 { return 1; }''', 'copy-missing-parent-ok\n'),
    ('copy-denied-source', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "must-not-exist.bin"), false, 64);
if rejected.code != 1005 { return 1; }''', 'copy-denied-source-ok\n'),
    ('copy-denied-destination', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "blocked/copied.bin"), false, 64);
if rejected.code != 1005 { return 1; }''', 'copy-denied-destination-ok\n'),
    ('copy-locked-source', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "must-not-exist.bin"), false, 64);
if rejected.code != 1032 { return 1; }''', 'copy-locked-source-ok\n'),
    ('copy-same-path', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "source.bin"), true, 64);
if rejected.ok { return 1; }''', 'copy-same-path-ok\n'),
    ('copy-alias', '''status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "alias.bin"), true, 64);
if rejected.ok { return 1; }''', 'copy-alias-ok\n'),
    ('copy-repeated-cleanup', '''status warmed = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "copied.bin"), true, 64); if !warmed.ok { return 1; }
u32 before; status counted_before = observed_handles(out before); if !counted_before.ok { return 2; }
usize index = 0; while index < 128 {
status copied = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "copied.bin"), true, 64); if !copied.ok { return 3; }
status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "must-not-exist.bin"), true, 63); if rejected.code != 2 { return 4; }
index = index + 1;
}
u32 after; status counted_after = observed_handles(out after); if !counted_after.ok { return 5; }
i32 recorded = record_handles(root, before, after); if recorded != 0 { return recorded; }''', 'copy-repeated-cleanup-ok\n'),
    ('copy-invalid-paths', r'''if reject_copy_path(root, "") != 0 { return 1; }
if reject_copy_path(root, "bad\0path") != 0 { return 2; }
if reject_copy_path(root, "bad*path") != 0 { return 3; }
if reject_copy_path(root, "bad?path") != 0 { return 4; }
if reject_copy_path(root, "bad:path") != 0 { return 5; }
if reject_copy_path(root, "bad\"path") != 0 { return 6; }
if reject_copy_path(root, process.argument(1)) != 0 { return 7; }''', 'copy-invalid-paths-ok\n'),
)


@contextmanager
def denied_access(path, mask):
    security = ctypes.WinDLL('advapi32', use_last_error=True)
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    security.GetFileSecurityW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_uint32)]
    security.GetFileSecurityW.restype = ctypes.c_int32
    security.SetFileSecurityW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_void_p]
    security.SetFileSecurityW.restype = ctypes.c_int32
    security.ConvertStringSecurityDescriptorToSecurityDescriptorW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(ctypes.c_uint32)]
    security.ConvertStringSecurityDescriptorToSecurityDescriptorW.restype = ctypes.c_int32
    security.GetSecurityDescriptorControl.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint16), ctypes.POINTER(ctypes.c_uint32)]
    security.GetSecurityDescriptorControl.restype = ctypes.c_int32
    kernel.LocalFree.argtypes = [ctypes.c_void_p]
    kernel.LocalFree.restype = ctypes.c_void_p
    required = ctypes.c_uint32()
    security.GetFileSecurityW(str(path), 4, None, 0, ctypes.byref(required))
    assert required.value, 'Cannot measure owned fixture DACL'
    original = ctypes.create_string_buffer(required.value)
    if not security.GetFileSecurityW(str(path), 4, original, required, ctypes.byref(required)):
        raise ctypes.WinError(ctypes.get_last_error())
    control = ctypes.c_uint16()
    revision = ctypes.c_uint32()
    if not security.GetSecurityDescriptorControl(original, ctypes.byref(control), ctypes.byref(revision)):
        raise ctypes.WinError(ctypes.get_last_error())
    descriptor = ctypes.c_void_p()
    if not security.ConvertStringSecurityDescriptorToSecurityDescriptorW(
            f'D:P(D;;0x{mask:x};;;WD)(A;;FA;;;WD)', 1, ctypes.byref(descriptor), None):
        raise ctypes.WinError(ctypes.get_last_error())
    changed = False
    try:
        if not security.SetFileSecurityW(str(path), 0x80000004, descriptor):
            raise ctypes.WinError(ctypes.get_last_error())
        changed = True
        yield
    finally:
        kernel.LocalFree(descriptor)
        if changed and not security.SetFileSecurityW(str(path),
                4 | (0x80000000 if control.value & 0x1000 else 0x20000000), original):
            raise ctypes.WinError(ctypes.get_last_error())


@contextmanager
def locked_source(path):
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    kernel.CreateFileW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p]
    kernel.CreateFileW.restype = ctypes.c_void_p
    kernel.CloseHandle.argtypes = [ctypes.c_void_p]
    kernel.CloseHandle.restype = ctypes.c_int32
    handle = kernel.CreateFileW(str(path), 0x80000000, 0, None, 3, 128, None)
    if handle in (None, ctypes.c_void_p(-1).value):
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        yield
    finally:
        if not kernel.CloseHandle(handle):
            raise ctypes.WinError(ctypes.get_last_error())


def prepare(directory, name):
    directory.mkdir()
    source = bytes(range(64))
    original = b'pre-existing destination\x00\xff'
    expected = {'source.bin': source}
    if name == 'copy-unicode-binary':
        expected = {'source 世界🙂.bin': bytes(range(256)) * 4096 + b'\x00\xffbinary-tail-end'}
    if name == 'copy-empty':
        expected['empty.bin'] = b''
    if name in ('copy-overwrite', 'copy-collision', 'copy-limit-preserves'):
        expected['existing.bin'] = original
    for relative, content in expected.items():
        (directory / relative).write_bytes(content)
    if name in ('temporary-denied', 'copy-denied-destination'):
        (directory / 'blocked').mkdir()
    if name == 'copy-alias':
        os.link(directory / 'source.bin', directory / 'alias.bin')
        expected['alias.bin'] = source
    return expected


def independent_checks(directory, name, initial):
    expected = dict(initial)
    if name == 'copy-unicode-binary':
        expected['copied 世界🙂.bin'] = initial['source 世界🙂.bin']
    elif name == 'copy-empty':
        expected['copied.bin'] = b''
    elif name in ('copy-limit', 'copy-repeated-cleanup'):
        expected['copied.bin'] = initial['source.bin']
    elif name == 'copy-overwrite':
        expected['existing.bin'] = initial['source.bin']
    evidence = {'files': {}, 'temporary_residue': [], 'status': 'FAIL'}
    actual = {path.relative_to(directory).as_posix(): path for path in directory.rglob('*') if path.is_file()}
    permitted = set(expected)
    if name == 'temporary-roundtrip':
        selected = (directory / 'selected.txt').read_text(encoding='utf-8')
        chosen = Path(selected)
        assert chosen.parent.resolve() == directory.resolve() and chosen.name.startswith('.openc-temp-'), selected
        assert not chosen.exists(), 'Temporary file could not be removed after owner cleanup'
        evidence['selected_temporary'] = selected
        permitted.add('selected.txt')
    if name in ('temporary-repeated-cleanup', 'copy-repeated-cleanup'):
        before, after = map(int, (directory / 'handles.txt').read_text(encoding='utf-8').split('/'))
        assert before > 0 and 0 < after <= before + 2, (before, after)
        evidence['handles'] = {'before': before, 'after': after, 'maximum_growth': 2, 'iterations': 128}
        permitted.add('handles.txt')
    residue = [relative for relative in actual if Path(relative).name.startswith(('.openc-temp-', '.openc-copy-'))]
    evidence['temporary_residue'] = residue
    assert not residue, 'Owned temporary/stage files remain: ' + repr(residue)
    assert set(actual) == permitted, {'actual': sorted(actual), 'expected': sorted(permitted)}
    for relative, wanted in expected.items():
        observed = actual[relative].read_bytes()
        assert observed == wanted, 'Independent file contents differ: ' + relative
        evidence['files'][relative] = {'bytes': len(observed), 'sha256': hashlib.sha256(observed).hexdigest()}
    assert not (directory / 'missing').exists(), 'Failed operation created a missing parent'
    if name == 'copy-alias':
        assert os.path.samefile(directory / 'source.bin', directory / 'alias.bin'), 'Hard-link alias identity changed'
    evidence['status'] = 'PASS'
    return evidence


def verify(executable, output, disk_libraries=False):
    output.mkdir(parents=True, exist_ok=False)
    digest = compiler_sha256(executable)
    library = ROOT / 'standard_library/system.file/source/file.p'
    source_digest = compiler_sha256(library)
    report = {'schema': 'openc.sh38.filesystem.v1', 'status': 'FAIL', 'partial': disk_libraries,
        'sha256': digest, 'compiler_sha256': digest, 'execution': 'both',
        'libraries': 'disk-diagnostic' if disk_libraries else 'embedded', 'gui': False,
        'source_sha256': {'standard_library/system.file/source/file.p': source_digest}, 'cases': [], 'coverage': []}
    try:
        report['compiler_bytes'] = executable.stat().st_size
        assert report['compiler_bytes'] <= 12*1024*1024, 'Compiler exceeds 12 MiB'
        assert library.stat().st_size <= 131072, 'Library source exceeds 128 KiB'
        assert len({name for name, *_ in CASES}) == len(CASES)
        for name, body, expected in CASES:
            for mode in ('native', 'script'):
                directory = output / (name + '-' + mode)
                fixture = output / (name + '-' + mode + '-fixtures 世界🙂')
                row = {'name': directory.name, 'mode': mode, 'status': 'FAIL'}
                try:
                    initial = prepare(fixture, name)
                    guard = nullcontext()
                    if name in ('temporary-denied', 'copy-denied-destination'):
                        guard = denied_access(fixture / 'blocked', 2)
                    elif name == 'copy-denied-source':
                        guard = denied_access(fixture / 'source.bin', 1)
                    elif name == 'copy-locked-source':
                        guard = locked_source(fixture / 'source.bin')
                    arguments = [os.path.relpath(fixture, directory) if name.endswith('repeated-cleanup') else fixture]
                    if name in ('temporary-invalid-paths', 'copy-invalid-paths'):
                        arguments.append('x' * 16001)
                    marker = expected.rstrip('\n')
                    source = PREFIX + HELPERS + '\ni32 main() {\ntext root = process.argument(0);\n' + body + '\nio.println("' + marker + '"); return 0;\n}\n'
                    with guard:
                        row = run_case(executable, directory, source, (), mode, disk_libraries, expected, arguments)
                    row['id'] = row['name']
                    row['independent'] = independent_checks(fixture, name, initial)
                except Exception as error:
                    row.update(status='FAIL', error=type(error).__name__ + ': ' + str(error))
                report['cases'].append(row)
                (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
                print(row['status'], row['name'], flush=True)
        assert compiler_sha256(executable) == digest, 'Compiler changed during qualification'
        assert compiler_sha256(library) == source_digest, 'Library source changed during qualification'
        failed = [row['name'] for row in report['cases'] if row['status'] != 'PASS']
        assert not failed, 'Failed filesystem cases: ' + ', '.join(failed)
        report.update(status='PASS', coverage=['filesystem-copy', 'temporary-files', 'limits-cleanup'])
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
    options = parser.parse_args()
    result = verify(options.executable.resolve(strict=True), options.output.resolve(), options.disk_libraries)
    print(json.dumps({'status': result['status'], 'sha256': result['sha256'], 'cases': len(result['cases']), 'partial': result['partial']}))
