"""Check public byte access and bounded AMD64 PE/COFF inspection in both modes."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

from verify_sh38_documents import ROOT, run_case

API_COVERAGE = ('byte-endian', 'pe-headers', 'coff-sections', 'imports-exports',
                'malformed-ranges', 'inert-inspection')

PREFIX = '''import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
'''
HELPERS = '''i32 binary_cleanup_once(text path) {
Image image; status loaded = binary.load(path, out image); if !loaded.ok { return 1; } scope binary.close(image);
Header header = binary.header(image); if header.sections != 1 { return 2; }
return 0;
}
'''


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        while chunk := stream.read(1024*1024):
            digest.update(chunk)
    return digest.hexdigest()


def padded_fixture(path, length, prefix=None):
    written = 0
    with path.open('wb') as destination:
        if prefix is not None:
            with prefix.open('rb') as source:
                while chunk := source.read(1024*1024):
                    destination.write(chunk)
                    written += len(chunk)
        assert written <= length
        zeros = bytes(min(1024*1024, length - written))
        while written < length:
            count = min(len(zeros), length - written)
            destination.write(memoryview(zeros)[:count])
            written += count
    assert path.stat().st_size == length


def pe_section_count(path):
    with path.open('rb') as image:
        image.seek(60)
        signature = struct.unpack('<I', image.read(4))[0]
        image.seek(signature + 6)
        return struct.unpack('<H', image.read(2))[0]
CASES = (
    ('checked-endian', '''Bytes bytes; status allocated = memory.allocate(8, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
usize index = 0; while index < 8 { status stored = memory.set_byte(bytes, index, cast(u8, index + 1)); if !stored.ok { return 2; } index = index + 1; }
u8 first; status first_read = binary.read_u8(bytes, 0, out first); if !first_read.ok || first != 1 { return 3; }
u16 little; status short_read = binary.read_u16(bytes, 0, false, out little); if !short_read.ok || little != 513 { return 4; }
u16 big; status big_read = binary.read_u16(bytes, 0, true, out big); if !big_read.ok || big != 258 { return 5; }
u32 word; status word_read = binary.read_u32(bytes, 0, true, out word); if !word_read.ok || word != 16909060 { return 6; }
u64 wide; status wide_read = binary.read_u64(bytes, 0, false, out wide); if !wide_read.ok || wide != 578437695752307201 { return 7; }
u64 big_wide; status big_wide_read = binary.read_u64(bytes, 0, true, out big_wide); if !big_wide_read.ok || big_wide != 72623859790382856 { return 8; }
u64 absent; status past_end = binary.read_u64(bytes, 1, false, out absent); if past_end.code != 2 { return 9; }
u32 overflow; status rejected = binary.read_u32(bytes, ~cast(usize, 0), false, out overflow); if rejected.code != 2 { return 10; }
Bytes copied; status copy = binary.copy(bytes, 2, 3, out copied); if !copy.ok { return 11; } scope memory.bytes_destroy(copied);
u8 last; status read_last = binary.read_u8(copied, 2, out last); if !read_last.ok || last != 5 { return 12; }
Bytes invalid; status rejected_copy = binary.copy(bytes, 7, 2, out invalid); if rejected_copy.code != 2 { return 13; }
io.println("endian-ok");''', 'endian-ok\n'),
    ('pe-import-export', '''Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { io.print(loaded.code); return 1; } scope binary.close(image);
Header header = binary.header(image); if header.format != 2 || header.machine != 34404 || header.sections != 1 || header.import_libraries != 1 || header.exports != 2 { return 2; }
Section section; status section_read = binary.section(image, 0, out section); if !section_read.ok || section.name != ".rdata" || section.file_bytes != 1536 { return 3; }
usize raw; status mapped = binary.rva_offset(image, 4352, 20, out raw); if !mapped.ok || raw != 768 { return 4; }
usize invalid; status rejected = binary.rva_offset(image, 4294967295, 16, out invalid); if rejected.code != 3 { return 5; }
text library; status library_read = binary.import_library(image, 0, out library); if !library_read.ok { return 6; } io.println(library);
Import named; status imported = binary.import_symbol(image, 0, 0, out named); if !imported.ok || named.by_ordinal { return 7; } io.println(named.name);
Import ordinal; status ordinal_read = binary.import_symbol(image, 0, 1, out ordinal); if !ordinal_read.ok || !ordinal.by_ordinal || ordinal.ordinal != 17 { return 8; } io.print(ordinal.ordinal); io.println("");
Import absent; status finished = binary.import_symbol(image, 0, 2, out absent); if finished.code != 1 { return 9; }
Import far; status beyond = binary.import_symbol(image, 0, 3000, out far); if beyond.code != 1 { return 10; }
Export exported; status export_read = binary.export_symbol(image, 0, out exported); if !export_read.ok || exported.ordinal != 7 || !exported.present || exported.forwarder != "" { return 11; } io.println(exported.name);
Export forwarded; status forward_read = binary.export_symbol(image, 1, out forwarded); if !forward_read.ok || forwarded.ordinal != 8 { return 12; } io.println(forwarded.forwarder);
Export no_export; status end = binary.export_symbol(image, 2, out no_export); if end.code != 1 { return 13; }
Section no_section; status missing = binary.section(image, 1, out no_section); if missing.code != 1 { return 14; }''', 'KERNEL32.dll\nExitProcess\n17\nhello\nOTHER.forward\n'),
    ('coff-and-independent-owner', '''Bytes bytes; status read = file.read_bytes(process.argument(0), out bytes); if !read.ok { return 1; }
Image image; status inspected = binary.inspect(bytes, out image); if !inspected.ok { memory.bytes_destroy(bytes); return 2; }
memory.bytes_destroy(bytes); scope binary.close(image);
Header header = binary.header(image); if header.format != 3 || header.sections != 1 { return 3; }
Section section; status found = binary.section(image, 0, out section); if !found.ok { return 4; } io.println(section.name);
usize offset; status rejected = binary.rva_offset(image, 0, 1, out offset); if rejected.code != 4 { return 5; }
text library; status absent = binary.import_library(image, 0, out library); if absent.code != 1 { return 6; }''', '.text\n'),
    ('malformed', '''usize index = 0;
while index < process.argument_count() {
Image absent; status rejected = binary.load(process.argument(index), out absent);
if rejected.ok { binary.close(absent); return 1; }
io.print(rejected.code); io.println(""); index = index + 1;
}''', None),
    ('cleanup-stability', '''usize index = 0;
while index < 128 {
Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { return 1; } scope binary.close(image);
Header header = binary.header(image); if header.sections != 1 { return 2; }
index = index + 1;
}
io.println("cleanup-ok");''', 'cleanup-ok\n'),
    ('cleanup-return-reuse', '''usize index = 0;
while index < 128 { i32 code = binary_cleanup_once(process.argument(0)); if code != 0 { return code; } index = index + 1; }
io.println("cleanup-ok");''', 'cleanup-ok\n'),
)


def pe_fixture():
    data = bytearray(2048)
    data[:2] = b'MZ'
    struct.pack_into('<I', data, 60, 128)
    data[128:132] = b'PE\0\0'
    struct.pack_into('<HHIIIHH', data, 132, 0x8664, 1, 0, 0, 0, 240, 0x2022)
    optional = 152
    struct.pack_into('<H', data, optional, 0x20b)
    struct.pack_into('<I', data, optional + 16, 0x1300)
    struct.pack_into('<Q', data, optional + 24, 0x140000000)
    struct.pack_into('<II', data, optional + 32, 4096, 512)
    struct.pack_into('<II', data, optional + 56, 8192, 512)
    struct.pack_into('<I', data, optional + 108, 16)
    struct.pack_into('<IIII', data, optional + 112, 0x1200, 0xc0, 0x1100, 40)
    data[392:400] = b'.rdata\0\0'
    struct.pack_into('<IIIIIIHHI', data, 400, 1536, 0x1000, 1536, 512, 0, 0, 0, 0, 0x40000040)
    struct.pack_into('<IIIII', data, 0x300, 0x1160, 0, 0, 0x1140, 0x1180)
    data[0x340:0x34d] = b'KERNEL32.dll\0'
    struct.pack_into('<QQQ', data, 0x360, 0x11a0, 0x8000000000000011, 0)
    struct.pack_into('<QQQ', data, 0x380, 0x11a0, 0x8000000000000011, 0)
    data[0x3a2:0x3ae] = b'ExitProcess\0'
    struct.pack_into('<IIHHIIIIIII', data, 0x400, 0, 0, 0, 0, 0x1240, 7, 2, 1, 0x1260, 0x1270, 0x1280)
    data[0x440:0x44c] = b'example.dll\0'
    struct.pack_into('<II', data, 0x460, 0x1300, 0x12a0)
    struct.pack_into('<I', data, 0x470, 0x1290)
    struct.pack_into('<H', data, 0x480, 0)
    data[0x490:0x496] = b'hello\0'
    data[0x4a0:0x4ae] = b'OTHER.forward\0'
    return data


def fixtures(output):
    valid = output / 'valid.dll'
    original = pe_fixture()
    valid.write_bytes(original)
    coff = output / 'valid.obj'
    data = bytearray(64)
    struct.pack_into('<HHIIIHH', data, 0, 0x8664, 1, 0, 0, 0, 0, 0)
    data[20:28] = b'.text\0\0\0'
    struct.pack_into('<IIIIIIHHI', data, 28, 0, 0, 4, 60, 0, 0, 0, 0, 0x60000020)
    data[60:64] = b'\x90\x90\x90\xc3'
    coff.write_bytes(data)
    hostile = []

    def malformed(name, content, status=3):
        path = output / (name + '.bin')
        path.write_bytes(content)
        hostile.append((path, status))

    def mutation(name, offset, fmt, value, status=3):
        changed = bytearray(original)
        struct.pack_into(fmt, changed, offset, value)
        malformed(name, changed, status)

    for length in (0, 1, 19, 63, 130, 410):
        malformed('truncated-' + str(length), original[:length])
    mutation('dos-offset-overflow', 60, '<I', 0xffffffff)
    mutation('wrong-signature', 128, '<I', 0)
    mutation('wrong-machine', 132, '<H', 0x14c, 4)
    mutation('section-limit', 134, '<H', 97, 2)
    mutation('optional-magic', 152, '<H', 0x10b, 4)
    mutation('directory-count', 260, '<I', 17)
    mutation('header-bounds', 212, '<I', 0xffffffff)
    mutation('raw-bounds', 412, '<I', 0xffffffff)
    mutation('raw-overlap-header', 412, '<I', 0)
    mutation('virtual-overflow', 404, '<I', 0xfffffff0)
    mutation('import-name-unmapped', 0x30c, '<I', 0xfffffffe)
    mutation('import-reserved-ordinal', 0x368, '<Q', 0x8000000100000011)
    mutation('import-hint-unmapped', 0x360, '<Q', 0xfffffffe)
    mutation('import-no-terminator', 276, '<I', 20)
    mutation('export-name-ordinal', 0x480, '<H', 2)
    mutation('export-count-limit', 0x414, '<I', 4097, 2)
    mutation('export-function-table', 0x41c, '<I', 0xfffffff0)
    mutation('coff-symbol-table', 140, '<I', 0xfffffff0)
    mutation('export-directory-unmapped-extent', 268, '<I', 0x2000)
    mutation('import-directory-unmapped-extent', 276, '<I', 0x2000)
    mutation('export-zero-library-name', 0x40c, '<I', 0)
    mutation('invalid-section-name', 392, '<B', 0xff)
    mutation('unterminated-metadata', 0x340, '<I', 0xffffffff)
    oversized = output / 'input-limit.bin'
    padded_fixture(oversized, 16777216 + 1)
    hostile.append((oversized, 2))
    return valid, coff, hostile


def report_summary(rows, disk_libraries=False, component_api=False):
    expected = {(name + '-' + mode, mode) for name, *_ in CASES for mode in ('native', 'script')}
    if not component_api:
        expected.add(('child', 'native'))
        expected.update((name + '-' + mode, mode) for name in (
            'sample', 'sample-usage', 'sample-malformed', 'sample-missing-program',
            'sample-supervised-child', 'real-compiler', 'maximum-input') for mode in ('native', 'script'))
    if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
        raise ValueError('Binary observations must be an object list')
    identities = [(row.get('name'), row.get('mode')) for row in rows]
    if (any(not isinstance(part, str) for identity in identities for part in identity)
            or len(identities) != len(expected) or set(identities) != expected
            or any(row.get('status') != 'PASS' for row in rows)):
        raise ValueError('Binary observations must exactly match the complete passing selected inventory')
    coverage = [] if disk_libraries else list(API_COVERAGE)
    if not disk_libraries and not component_api:
        coverage.append('supervised-launch')
    return {'status': 'PASS', 'partial': bool(disk_libraries or component_api), 'coverage': coverage}


def verify(executable, output, disk_libraries=False, component_api=False):
    output.mkdir(parents=True, exist_ok=False)
    digest = sha(executable)
    report = {'schema': 'openc.sh38.binary.v1', 'status': 'FAIL', 'partial': True,
        'sha256': digest, 'cases': [], 'coverage': [], 'execution': 'both',
        'component_api': component_api, 'libraries': 'disk-diagnostic' if disk_libraries else 'embedded', 'gui': False}
    try:
        report['compiler_bytes'] = executable.stat().st_size
        assert report['compiler_bytes'] <= 12*1024*1024, 'Compiler exceeds 12 MiB'
        sources = ('standard_library/system.binary/source/binary.p', 'programs/SH38_BINARY_TOOL/main.p')
        report['source_sha256'] = {name: sha(ROOT / name) for name in sources}
        assert all((ROOT / name).stat().st_size <= 131072 for name in sources)
        valid, coff, hostile = fixtures(output)
        padded = output / 'cleanup.dll'
        padded_fixture(padded, 1048576, valid)
        for name, body, expected in CASES:
            arguments = ()
            if name == 'pe-import-export':
                arguments = (valid,)
            elif name in ('cleanup-stability', 'cleanup-return-reuse'):
                arguments = (padded,)
            elif name == 'coff-and-independent-owner':
                arguments = (coff,)
            elif name == 'malformed':
                arguments = tuple(path for path, _ in hostile)
                expected = ''.join(str(code) + '\n' for _, code in hostile)
            for mode in ('native', 'script'):
                row = run_case(executable, output / (name + '-' + mode), PREFIX + HELPERS + '\ni32 main() {\n' + body + '\nreturn 0;\n}\n',
                    ('binary',), mode, disk_libraries, expected, arguments)
                report['cases'].append(row)
                print(row['status'], name, mode, flush=True)
        if component_api:
            assert sha(executable) == digest
            report.update(report_summary(report['cases'], disk_libraries, component_api))
            return report
        authored = (ROOT / 'programs/SH38_BINARY_TOOL/main.p').read_text(encoding='utf-8')
        assert 'unsafe' not in authored and 'external(' not in authored
        child = PREFIX + '''i32 main() { io.print("child:"); io.println(process.argument(0)); io.error("child-error\\n"); return 7; }'''
        child_row = run_case(executable, output / 'child', child, ('binary',), 'native', disk_libraries,
            'child:argument 世界🙂\n', ('argument 世界🙂',), 7, 'child-error\n')
        report['cases'].append(child_row)
        child_program = output / 'child/program.exe'
        for mode in ('native', 'script'):
            row = run_case(executable, output / ('sample-' + mode), authored, ('binary',), mode, disk_libraries,
                'format=PE32+\nmachine=34404\nsections=1\nimports=1\nexports=2\nsection=.rdata bytes=1536\nlibrary=KERNEL32.dll\n', ('inspect', valid))
            report['cases'].append(row)
            print(row['status'], 'sample', mode, flush=True)
            for name, arguments, code, diagnostic in (
                ('sample-usage', (), 2, 'usage: binary-tool inspect PATH | run PROGRAM ARGUMENT\n'),
                ('sample-malformed', ('inspect', hostile[0][0]), 3, 'Could not inspect AMD64 PE/COFF file\n'),
                ('sample-missing-program', ('run', output / 'does-not-exist.exe', 'argument'), 4, 'Supervised execution failed\n'),
            ):
                row = run_case(executable, output / (name + '-' + mode), authored, ('binary',), mode, disk_libraries,
                    '', arguments, code, diagnostic)
                report['cases'].append(row)
                print(row['status'], name, mode, flush=True)
            if child_row['status'] == 'PASS':
                row = run_case(executable, output / ('sample-supervised-child-' + mode), authored, ('binary',), mode, disk_libraries,
                    'child:argument 世界🙂\n', ('run', child_program, 'argument 世界🙂'), 7, 'child-error\n')
                report['cases'].append(row)
                print(row['status'], 'sample-supervised-child', mode, flush=True)
        sections = pe_section_count(executable)
        real_source = PREFIX + '''i32 main() {
Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { io.print(loaded.code); return 1; } scope binary.close(image);
Header header = binary.header(image); if header.format != 2 || header.machine != 34404 || header.sections != ''' + str(sections) + ''' { return 2; }
io.println("real-compiler-ok"); return 0;
}'''
        for mode in ('native', 'script'):
            row = run_case(executable, output / ('real-compiler-' + mode), real_source, ('binary',), mode, disk_libraries,
                'real-compiler-ok\n', (executable,))
            report['cases'].append(row)
            print(row['status'], 'real-compiler', mode, flush=True)
        maximum = output / 'maximum.dll'
        padded_fixture(maximum, 16777216, valid)
        maximum_source = PREFIX + '''i32 main() {
Image image; status loaded = binary.load(process.argument(0), out image); if !loaded.ok { return 1; } scope binary.close(image);
Header header = binary.header(image); if header.format != 2 || header.sections != 1 { return 2; }
io.println("maximum-input-ok"); return 0;
}'''
        for mode in ('native', 'script'):
            row = run_case(executable, output / ('maximum-input-' + mode), maximum_source, ('binary',), mode, disk_libraries,
                'maximum-input-ok\n', (maximum,))
            report['cases'].append(row)
            print(row['status'], 'maximum-input', mode, flush=True)
        report['hostile_fixtures'] = len(hostile)
        assert sha(executable) == digest
        report.update(report_summary(report['cases'], disk_libraries, component_api))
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
    parser.add_argument('--component-api', action='store_true', help='Run only API fixtures; explicitly partial, without maintained-program or supervised-launch qualification')
    options = parser.parse_args()
    result = verify(options.executable.resolve(strict=True), options.output.resolve(), options.disk_libraries, options.component_api)
    print(json.dumps({'status': result['status'], 'sha256': result['sha256'], 'cases': len(result['cases'])}))
