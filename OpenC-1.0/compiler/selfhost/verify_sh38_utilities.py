"""Independently verify bounded SH-38 numeric and common APIs in both execution modes."""
import argparse
import base64
from decimal import Decimal, localcontext
import hashlib
import json
import math
from pathlib import Path
import random
import struct
import subprocess
import time

from windows_process_measure import run_measured
from verify_sh38_data import CASES as DATA_CASES
from verify_sh38_wide_copies import verify as verify_wide_copies

ROOT = Path(__file__).resolve().parents[2]
MODULES = ('io', 'memory', 'process', 'text', 'numeric', 'utility', 'data')
HARNESS = '''import system.io;
import system.memory;
import system.process;
import system.text;
import system.numeric;
import system.utility;
import system.data;

status decode_input(text operation, text line, out Bytes result) {
    if operation == "hex" { return utility.hex_decode(line, out result); }
    return utility.base64_decode(line, out result);
}

struct ArrayBox { u32[2] values; }
struct NestedBox { ArrayBox first; ArrayBox second; }

u32 mutate_array(ref u32[2] values) { values[0] = 99; return 0; }
u32 observe_array(u32[2] values, u32 ignored) { values[1] = 77; return values[0]; }
ArrayBox return_box(ArrayBox value) { return value; }
status publish_box(ref const ArrayBox source, out ArrayBox result) { result = source; return status{code = 0}; }
void print_box(ArrayBox value) { io.print(value.values[0]); io.println(""); }
status choose_status(bool success) { if success { return status{code = 0}; } return status{code = 3}; }
usize observed_bytes_length(ref const Bytes value) { return value.length; }
void mutate_scalar(ref u32 value) { value = 31; }

i32 main() {
    text operation = process.argument(0);
    if operation == "reference-arguments" {
        Bytes bytes; status allocated = memory.allocate(8, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
        if bytes.length != 8 || observed_bytes_length(bytes) != 8 { return 2; }
        status stored = memory.set_byte(bytes, 0, 7); if !stored.ok { return 3; }
        u8 first; status read = memory.byte_at(bytes, 0, out first); if !read.ok || first != 7 { return 4; }
        u32 value = 7; mutate_scalar(value); if value != 31 { return 5; }
        io.println("reference-arguments-ok"); return 0;
    }
    if operation == "status-reuse" {
        usize index = 0;
        while index < 64 { bool expected = index % 2 == 0; status chosen = choose_status(expected); if chosen.ok != expected { return 1; } index = index + 1; }
        io.println("status-reuse-ok"); return 0;
    }
    if operation == "json-invalid-reuse" {
__SH38_JSON_INVALID_BODY__
        return 0;
    }
    if operation == "array-loads" {
        u32[64] values = {7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7};
        usize index = 0; u32 last = 0;
        while index < 9000 { last = values[0]; index = index + 1; }
        if last != 7 { return 1; } io.println("array-loads-ok"); return 0;
    }
    if operation == "array-snapshots" {
        u32[2] values = {7,8}; u32[2] copied = values;
        u32 observed = observe_array(values, mutate_array(values));
        if observed != 7 || values[0] != 99 || values[1] != 8 || copied[0] != 7 || copied[1] != 8 { return 1; }
        ArrayBox original = ArrayBox{values = copied}; ArrayBox independent = original;
        NestedBox nested = NestedBox{first = original, second = independent}; NestedBox saved = nested;
        original.values[0] = 10; nested.first.values[0] = 20;
        if independent.values[0] != 7 || saved.first.values[0] != 7 || saved.second.values[0] != 7 { return 2; }
        ArrayBox returned = return_box(independent); returned.values[0] = 30;
        if independent.values[0] != 7 { return 3; }
        ArrayBox output; status published = publish_box(independent, out output); if !published.ok { return 4; }
        independent.values[0] = 40; if output.values[0] != 7 { return 5; }
        io.println("array-snapshots-ok"); return 0;
    }
    if operation == "array-aliases" {
        u32[2] values = {7,8}; u32[] view = values[..]; u32[2] replacement = {9,10};
        values = replacement; if view[0] != 9 || view[1] != 10 { return 1; }
        values = values; if view[0] != 9 || view[1] != 10 { return 2; }
        u32[] first = values[..1]; u32[] second = values[1..]; second[0] = first[0];
        if values[1] != 9 || view[1] != 9 { return 3; }
        io.println("array-aliases-ok"); return 0;
    }
    if operation == "array-optionals" {
        u32[2] values = {7,8}; ArrayBox original = ArrayBox{values = values};
        optional ArrayBox current = original; optional ArrayBox saved = current;
        current = none; original.values[0] = 99;
        if !saved.present { return 1; } if saved.value.values[0] != 7 { return 2; }
        usize index = 0;
        while index < 256 { current = original; if !current.present { return 3; } if current.value.values[0] != 99 { return 4; } current = none; index = index + 1; }
        io.println("array-optionals-ok"); return 0;
    }
    if operation == "optional-array-shape" {
        u32[2] values = {7,8}; optional u32[2] present = values;
        values[0] = 99; if !present.present { return 1; } if present.value[0] != 7 || present.value[1] != 8 { return 2; }
        u32[2] snapshot = present.value; snapshot[0] = 31; if present.value[0] != 7 { return 3; }
        present = none; if present.present { return 4; }
        io.println("optional-array-shape-ok"); return 0;
    }
    if operation == "array-cleanup" {
        u32[2] values = {7,8}; ArrayBox original = ArrayBox{values = values}; scope print_box(original);
        original.values[0] = 99; io.println("before"); return 0;
    }
    if operation == "clock" {
        utility.Instant start = utility.monotonic();
        utility.WallTime wall; status observed = utility.wall_time(out wall); if !observed.ok { return 1; }
        utility.Deadline immediate; status created = utility.deadline(0, out immediate); if !created.ok || !utility.expired(immediate) || utility.remaining(immediate) != 0 { return 2; }
        utility.Deadline future; status future_created = utility.deadline(30000, out future); if !future_created.ok || utility.expired(future) || utility.remaining(future) > 30000 { return 3; }
        utility.Deadline invalid; status rejected = utility.deadline(utility.deadline_limit_ms() + 1, out invalid); if rejected.code != 2 { return 4; }
        status denied_sleep = utility.sleep(utility.sleep_limit_ms() + 1); if denied_sleep.code != 2 { return 5; }
        status slept = utility.sleep(25); if !slept.ok { return 6; }
        u64 duration; status measured = utility.elapsed(start, out duration); if !measured.ok || duration < 10 || duration > 10000 { return 7; }
        utility.Instant invalid_start = utility.Instant{milliseconds = 18446744073709551615};
        u64 absent; status invalid_elapsed = utility.elapsed(invalid_start, out absent); if invalid_elapsed.code != 2 { return 8; }
        io.print(wall.unix_milliseconds); io.println(""); return 0;
    }
    if operation == "random" {
        Bytes first; status generated = utility.random_bytes(4096, out first); if !generated.ok { return 1; } scope memory.bytes_destroy(first);
        Bytes second; status generated_second = utility.random_bytes(4096, out second); if !generated_second.ok { return 2; } scope memory.bytes_destroy(second);
        text first_hex; status first_encoded = utility.hex_encode(first, out first_hex); if !first_encoded.ok { return 3; }
        text second_hex; status second_encoded = utility.hex_encode(second, out second_hex); if !second_encoded.ok || first_hex == second_hex { return 4; }
        Bytes empty; status empty_generated = utility.random_bytes(0, out empty); if !empty_generated.ok || empty.length != 0 { return 5; } memory.bytes_destroy(empty);
        Bytes absent; status rejected = utility.random_bytes(utility.byte_limit() + 1, out absent); if rejected.code != 2 { return 6; }
        io.println(first_hex); io.println(second_hex); return 0;
    }
    if operation == "limits" {
        Bytes bytes; status allocated = memory.allocate(utility.byte_limit() + 1, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
        text hex; status hex_rejected = utility.hex_encode(bytes, out hex); if hex_rejected.code != 2 { return 2; }
        text base; status base_rejected = utility.base64_encode(bytes, out base); if base_rejected.code != 2 { return 3; }
        Bytes digest; status sha_rejected = utility.sha256(bytes, out digest); if sha_rejected.code != 2 { return 4; }
        memory.clear(bytes);
        text oversized; status oversized_created = text.decode_utf8(bytes, out oversized); if !oversized_created.ok { return 5; }
        Bytes decoded_hex; status decoded_hex_rejected = utility.hex_decode(oversized, out decoded_hex); if decoded_hex_rejected.code != 2 { return 6; }
        Bytes decoded_base; status decoded_base_rejected = utility.base64_decode(oversized, out decoded_base); if decoded_base_rejected.code != 2 { return 7; }
        Bytes zero; status zero_created = memory.allocate(1, out zero); if !zero_created.ok { return 8; } scope memory.bytes_destroy(zero); memory.clear(zero);
        text zero_text; status zero_decoded = text.decode_utf8(zero, out zero_text); if !zero_decoded.ok { return 9; }
        f64 invalid_number; status number_rejected = numeric.parse_f64(text.concat("1", zero_text), out invalid_number); if number_rejected.code != 1 { return 10; }
        Bytes invalid_hex; status nul_hex_rejected = utility.hex_decode(text.concat("0", zero_text), out invalid_hex); if nul_hex_rejected.code != 1 { return 11; }
        Bytes invalid_base; status nul_base_rejected = utility.base64_decode(text.concat("AAA", zero_text), out invalid_base); if nul_base_rejected.code != 1 { return 12; }
        io.println("limits-ok"); return 0;
    }
    if operation == "cleanup" {
        usize index = 0;
        while index < 64 {
            i32 cleaned = cleanup_once(); if cleaned != 0 { return cleaned; } index = index + 1;
        }
        io.println("cleanup-ok"); return 0;
    }
    usize argument_index = 1;
    while argument_index < process.argument_count() {
        text line = process.argument(argument_index); argument_index = argument_index + 1;
        if operation == "parse" {
            f64 number; status parsed = numeric.parse_f64(line, out number); io.print(parsed.code);
            if parsed.ok { u64 bits; unsafe { bits = reinterpret(u64, number); } io.print(":"); io.print(bits); }
            io.println("");
        } else if operation == "format" {
            u64 bits; status parsed = text.parse_u64(line, out bits); if !parsed.ok { return 11; }
            f64 number; unsafe { number = reinterpret(f64, bits); }
            text formatted; status converted = numeric.format_f64(number, out formatted); io.print(converted.code);
            if converted.ok {
                io.print(":"); io.print(formatted);
                f64 again; status reparsed = numeric.parse_f64(formatted, out again); if !reparsed.ok { return 12; }
                u64 roundtrip; unsafe { roundtrip = reinterpret(u64, again); } io.print(":"); io.print(roundtrip);
            }
            io.println("");
        } else if operation == "hex" || operation == "base64" {
            Bytes decoded; status converted = decode_input(operation, line, out decoded);
            io.print(converted.code);
            if converted.ok { text encoded; status written = utility.hex_encode(decoded, out encoded); if !written.ok { memory.bytes_destroy(decoded); return 13; } io.print(":"); io.print(encoded); memory.bytes_destroy(decoded); }
            io.println("");
        } else if operation == "vectors" {
            Bytes bytes; status decoded = utility.hex_decode(line, out bytes); if !decoded.ok { return 14; } scope memory.bytes_destroy(bytes);
            text hex; status encoded = utility.hex_encode(bytes, out hex); if !encoded.ok { return 15; } io.print(hex); io.print(":");
            text base; status base_encoded = utility.base64_encode(bytes, out base); if !base_encoded.ok { return 16; } io.print(base); io.print(":");
            Bytes restored; status base_decoded = utility.base64_decode(base, out restored); if !base_decoded.ok { return 17; } scope memory.bytes_destroy(restored);
            text restored_hex; status restored_encoded = utility.hex_encode(restored, out restored_hex); if !restored_encoded.ok || restored_hex != hex { return 18; }
            Bytes digest; status hashed = utility.sha256(bytes, out digest); if !hashed.ok { return 19; } scope memory.bytes_destroy(digest);
            text digest_hex; status digest_encoded = utility.hex_encode(digest, out digest_hex); if !digest_encoded.ok { return 20; } io.println(digest_hex);
        } else { return 21; }
    }
    return 0;
}
'''
CLEANUP = '''i32 cleanup_once() {
    Bytes scratch; status scratch_created = memory.allocate(1048576, out scratch); if !scratch_created.ok { return 6; } scope memory.bytes_destroy(scratch);
    f64 number; status parsed = numeric.parse_f64("1.25", out number); if !parsed.ok { return 1; }
    text formatted; status written = numeric.format_f64(number, out formatted); if !written.ok { return 2; }
    Bytes bytes; status decoded = utility.base64_decode("YWJj", out bytes); if !decoded.ok { return 3; } scope memory.bytes_destroy(bytes);
    Bytes digest; status hashed = utility.sha256(bytes, out digest); if !hashed.ok { return 4; } scope memory.bytes_destroy(digest);
    Bytes random; status generated = utility.random_bytes(32, out random); if !generated.ok { return 5; } scope memory.bytes_destroy(random);
    return 0;
}
'''


def binary_bits(value):
    return struct.unpack('<Q', struct.pack('<d', value))[0]


def from_bits(value):
    return struct.unpack('<d', struct.pack('<Q', value))[0]


def formatted_oracle(bits):
    value = from_bits(bits)
    if not math.isfinite(value):
        return '3'
    if value == 0:
        return '0:' + ('-0.0' if bits >> 63 else '0.0') + ':' + str(bits)
    mantissa, exponent = format(value, '.16e').split('e')
    mantissa = mantissa.rstrip('0').rstrip('.')
    if '.' not in mantissa:
        mantissa += '.0'
    return '0:' + mantissa + 'e' + str(int(exponent)) + ':' + str(bits)


def numeric_vectors():
    generator = random.Random(380038)
    bits = [0, 1 << 63, 1, 2, 3, 0x8000000000000001,
            0xfffffffffffff, 0x10000000000000, 0x10000000000001,
            0x7fefffffffffffff, 0xffefffffffffffff, 0x3ff0000000000000,
            0x3ff0000000000001, 0x3fefffffffffffff]
    bits += [(exponent << 52) | 1 for exponent in (1010, 1011, 1012)]
    for exponent in (-308, -300, -100, -20, -4, 0, 20, 100, 308):
        center = binary_bits(10.0 ** exponent)
        bits.extend((center - 1, center, center + 1))
    for exponent in range(0, 2047, 67):
        for fraction in (0, 1, 0xfffffffffffff):
            bits.append((exponent << 52) | fraction)
    bits += [generator.getrandbits(64) for unused in range(96)]
    bits = list(dict.fromkeys(bits))
    finite = [value for value in bits if math.isfinite(from_bits(value))]
    parse = [repr(from_bits(value)) for value in finite]
    parse += ['+1', '.5', '1.', '1e+1', '-0', '-0e99999', '0e-99999',
              '1e-99999', '-1e-99999', '1.7976931348623157e308',
              '1.7976931348623158e308', '1.7976931348623159e308',
              '2.4703282292062327e-324', '2.4703282292062328e-324',
              '4.9406564584124654e-324', '1e309', '-1e309',
              '9007199254740993', '9007199254740995',
              '0' * 4095 + '1', '1' * 4090 + 'e-4090']
    with localcontext() as context:
        context.prec = 2000
        for value in (0, 1, 2, 0xfffffffffffff, 0x10000000000000,
                      0x3ff0000000000000, 0x3ff0000000000001,
                      0x7feffffffffffffe):
            lower = Decimal.from_float(from_bits(value))
            upper = Decimal.from_float(from_bits(value + 1))
            middle = (lower + upper) / 2
            epsilon = Decimal(1).scaleb(middle.as_tuple().exponent - 1)
            parse.extend((str(middle), str(-middle), str(middle - epsilon), str(middle + epsilon), str(-middle - epsilon), str(-middle + epsilon)))
        middle = (Decimal.from_float(1.0) + Decimal.from_float(math.nextafter(1.0, math.inf))) / 2
        parse.extend((str(middle + Decimal('1e-1500')), str(middle - Decimal('1e-1500')),
                      str(-middle + Decimal('1e-1500')), str(-middle - Decimal('1e-1500'))))
    invalid = ['', '+', '-', '.', '1.2.3', '1e', '1e+', '1e-', '1_0',
               ' 1', '1 ', '0x1p0', '１', '世界', 'nonsense']
    nonfinite = ['inf', '-inf', '+inf', 'nan', '-nan', '+nan', 'Infinity', '-Infinity', '+Infinity', 'NaN']
    cases = []
    for value in parse:
        parsed = float(value)
        cases.append((value, '2' if math.isinf(parsed) else '0:' + str(binary_bits(parsed))))
    cases.extend((value, '1') for value in invalid)
    cases.extend((value, '3') for value in nonfinite)
    cases.append(('1' * 4097, '2'))
    return cases, finite + [0x7ff0000000000000, 0xfff0000000000000, 0x7ff8000000000000, 0xfff0000000000001]


def manifest(directory, source, disk_libraries):
    modules = {'app.main': [str(source).replace('\\', '/')]}
    for name in MODULES:
        relative = f'standard_library/system.{name}/source/{name}.p'
        modules['system.' + name] = [str(ROOT / relative).replace('\\', '/') if disk_libraries else '@openc/' + relative]
    target = directory / 'openc.project.json'
    target.write_text(json.dumps({'name': 'sh38-utilities', 'edition': 'OpenC 1.0', 'profile': 'standard',
        'target': 'windows-x86_64', 'modules': modules}, indent=2) + '\n', encoding='utf-8')
    return target


def observation_id(mode, name, batch):
    return f'{mode}:{name}:{batch}'


def verify(executable, output, disk_libraries=False, execution='both'):
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    source_hashes = {f'standard_library/system.{name}/source/{name}.p':
        hashlib.sha256((ROOT / f'standard_library/system.{name}/source/{name}.p').read_bytes()).hexdigest()
        for name in MODULES}
    report = {'status': 'FAIL', 'sha256': digest, 'gui': False, 'cases': [],
              'execution': execution, 'partial': execution != 'both',
              'coverage': [],
              'libraries': 'disk-diagnostic' if disk_libraries else 'embedded',
              'module_source_sha256': source_hashes,
              'oracle': 'Python binary64/Decimal, hashlib and base64; no target CRT conversion'}
    try:
        report['wide_copies'] = verify_wide_copies(executable, output / 'wide-copies', execution)
        assert report['wide_copies']['status'] == 'PASS', report['wide_copies']
        parses, formats = numeric_vectors()
        generator = random.Random(3883)
        byte_vectors = [b'', b'a', b'ab', b'abc', b'hello world', '世界🙂'.encode(), bytes(range(256))]
        byte_vectors += [generator.randbytes(length) for length in (55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1024, 4096)]
        for mode in (('native', 'script') if execution == 'both' else (execution,)):
            directory = output / mode
            directory.mkdir()
            source = directory / 'main.p'
            json_invalid = next(body for name, body, expected in DATA_CASES if name == 'json-invalid')
            declarations, main = HARNESS.replace('__SH38_JSON_INVALID_BODY__', json_invalid).split('i32 main() {', 1)
            source.write_text(declarations + CLEANUP + 'i32 main() {' + main + ('\nprocess.exit(main());\n' if mode == 'script' else ''), encoding='utf-8')
            project = manifest(directory, source, disk_libraries)
            if mode == 'native':
                binary = directory / 'program.exe'
                built = subprocess.run([str(executable), 'build', '--project=' + str(project), '--output=' + str(binary), '--no-cache'],
                    capture_output=True, timeout=120, creationflags=subprocess.CREATE_NO_WINDOW)
                report['build'] = {'exit': built.returncode, 'stdout': built.stdout.decode('utf-8', 'replace'), 'stderr': built.stderr.decode('utf-8', 'replace')}
                assert built.returncode == 0, report['build']
                invocation = [str(binary)]
            else:
                invocation = [str(executable), 'script', str(source), '--']

            def execute(name, values=(), expected=None, batch=0):
                row = {'id': observation_id(mode, name, batch), 'name': name, 'mode': mode, 'batch': batch, 'status': 'FAIL', 'input_count': len(values)}
                report['cases'].append(row)
                begin = time.time()
                measurement = run_measured([*invocation, name, *values], cwd=directory,
                    timeout_seconds=180, max_private_bytes=64*1024*1024,
                    max_working_set_bytes=64*1024*1024, max_captured_output_bytes=1024*1024, sample_interval=.01)
                row['measurement'] = measurement
                row.update(exit=measurement['exit_code'], stdout=measurement['stdout'], stderr=measurement['stderr'])
                assert not any(measurement[key] for key in ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated')), row
                assert row['exit'] == 0 and row['stderr'] == '', row
                lines = row['stdout'].splitlines()
                if expected is not None:
                    assert lines == expected, {'case': name, 'mode': mode, 'first_mismatch': next(((index, actual, wanted) for index, (actual, wanted) in enumerate(zip(lines, expected)) if actual != wanted), None), 'observed_count': len(lines), 'expected_count': len(expected), 'row': row}
                if name == 'clock':
                    assert len(lines) == 1 and (begin - 2) * 1000 <= int(lines[0]) <= (time.time() + 2) * 1000, row
                if name == 'random':
                    assert len(lines) == 2 and len(lines[0]) == len(lines[1]) == 8192 and lines[0] != lines[1], row
                    for line in lines:
                        assert len(set(bytes.fromhex(line))) > 240, row
                row['status'] = 'PASS'
                print('PASS', name, mode, batch, flush=True)
                return lines

            for offset in range(0, len(parses), 4):
                group = parses[offset:offset+4]
                execute('parse', [value for value, expected in group], [expected for value, expected in group], offset)
            formatted = []
            for offset in range(0, len(formats), 4):
                group = formats[offset:offset+4]
                formatted.extend(execute('format', [str(value) for value in group], [formatted_oracle(value) for value in group], offset))
            assert len(formatted) == len(formats)
            for value, line in zip(formats, formatted):
                if not math.isfinite(from_bits(value)):
                    assert line == '3', (value, line)
                else:
                    code, text_value, roundtrip = line.split(':')
                    assert code == '0' and int(roundtrip) == value and binary_bits(float(text_value)) == value, (value, line)
            for offset, value in enumerate(byte_vectors):
                execute('vectors', [value.hex()],
                    [value.hex() + ':' + base64.b64encode(value).decode() + ':' + hashlib.sha256(value).hexdigest()], offset)
            hex_values = ['', '00', 'aAbBcCdDeEfF', '0', 'zz', '0g', ' 00', '世界', '００']
            execute('hex', hex_values, ['0:', '0:00', '0:aabbccddeeff', *['1'] * 6])
            base_values = ['', 'AA==', 'AAA=', 'AAAA', '/w==', '//8=', 'A', 'AAA', '====', 'A===', 'AA=A', 'AA==AAAA', 'AB==', 'AAB=', 'AA-_', 'AA== ', '世界']
            execute('base64', base_values, ['0:', '0:00', '0:0000', '0:000000', '0:ff', '0:ffff', *['1'] * 11])
            execute('clock')
            execute('random')
            execute('limits', expected=['limits-ok'])
            execute('cleanup', expected=['cleanup-ok'])
            execute('reference-arguments', expected=['reference-arguments-ok'])
            execute('array-loads', expected=['array-loads-ok'])
            execute('array-snapshots', expected=['array-snapshots-ok'])
            execute('array-aliases', expected=['array-aliases-ok'])
            execute('array-optionals', expected=['array-optionals-ok'])
            execute('optional-array-shape', expected=['optional-array-shape-ok'])
            execute('array-cleanup', expected=['before', '7'])
            execute('status-reuse', expected=['status-reuse-ok'])
            execute('json-invalid-reuse', expected=['invalid rejected'])
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
        assert all(hashlib.sha256((ROOT / name).read_bytes()).hexdigest() == value for name, value in source_hashes.items()), 'Library source changed during qualification'
        report.update(status='PASS', parse_vectors=len(parses), format_vectors=len(formats), byte_vectors=len(byte_vectors))
        report['coverage'] = ['numeric-roundtrip', 'hex-base64', 'sha256', 'clocks-deadlines', 'time-deadlines',
            'encoding-checksums', 'time-sleep', 'random', 'limits-cleanup']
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
    parser.add_argument('--execution', choices=('both', 'native', 'script'), default='both', help='Single-mode diagnostics are marked partial; qualification defaults to both modes')
    options = parser.parse_args()
    result = verify(options.executable.resolve(strict=True), options.output.resolve(), options.disk_libraries, options.execution)
    print(json.dumps({key: result[key] for key in ('status', 'sha256', 'parse_vectors', 'format_vectors', 'byte_vectors')}))
