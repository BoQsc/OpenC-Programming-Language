"""Compare SH-37 public library behavior in native and CLI-script execution."""
import argparse
import hashlib
import json
import re
from pathlib import Path
import subprocess

from verify_sh37_programs import project, command
from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
PREFIX = '''import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;
'''
ENVIRONMENT_CHILD = PREFIX + '''i32 main() {
text first; status found_first = process.environment("SH37_世界", out first); if !found_first.ok { return 1; } io.println(first);
text second; status found_second = process.environment("SH37_Z", out second); if !found_second.ok { return 2; } io.println(second);
text third; status found_third = process.environment("SH37_A", out third); if !found_third.ok { return 3; } io.println(third);
return 0;
}
'''
CASES = (
    ('process-path-scratch', '''text cwd = process.current_directory(); text executable = process.executable_path(); text directory = process.executable_directory(); usize index = 0;
while index < 512 { if process.current_directory() != cwd || process.executable_path() != executable || process.executable_directory() != directory { return 1; } index = index + 1; }
io.println("paths-ok");''', b'', b'paths-ok\n'),
    ('process-exit', 'io.println("exit"); process.exit(0);', b'', b'exit\n'),
    ('chunk-input', '''Bytes buffer; status allocated = memory.allocate(16, out buffer); if !allocated.ok { return 1; } scope memory.bytes_destroy(buffer);
usize count; status read = io.read_chunk(buffer, out count); if !read.ok { return 2; }
status written = io.write_chunk(buffer, count, false); if !written.ok { return 3; }''', b'chunk\x00bytes', b'chunk\x00bytes'),
    ('execution-environment', '''text program; status located = process.environment("SH37_HELPER", out program); if !located.ok { return 1; }
text[1] arguments = {""};
text[3] variables = {"SH37_Z=last", "SH37_世界=🙂", "sh37_a=first"};
i32 code; Bytes output; Bytes errors;
status executed = process.execute(program, arguments[0..0], "", variables, 5000, 4096, out code, out output, out errors);
if !executed.ok { io.print(executed.code); return 2; } scope memory.bytes_destroy(output); scope memory.bytes_destroy(errors);
if code != 0 || errors.length != 0 { return 3; }
text value; status decoded = text.decode_utf8(output, out value); if !decoded.ok { return 4; } io.print(value);
text[2] duplicate = {"Name=one", "nAME=two"};
i32 unavailable; Bytes absent_output; Bytes absent_errors;
status rejected = process.execute(program, arguments, "", duplicate, 5000, 4096, out unavailable, out absent_output, out absent_errors);
io.print(rejected.code); io.println("");''', b'', '🙂\nlast\nfirst\n2\n'.encode()),
    ('directory-invalid-path', '''DirectoryEntry entry; status found = file.info("*.p", out entry); io.print(found.code); io.println("");
Directory directory; status opened = file.open_directory("", out directory); io.print(opened.code); io.println("");''', b'', b'2\n2\n'),
    ('utf16-errors', '''Bytes bytes; status allocated = memory.allocate(2, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
status first = memory.set_byte(bytes, 0, 0); status second = memory.set_byte(bytes, 1, 216); if !first.ok || !second.ok { return 2; }
text malformed; status rejected = text.decode_utf16(bytes, false, out malformed); io.print(rejected.code); io.println("");
bytes.length = 1; text odd; status odd_length = text.decode_utf16(bytes, false, out odd); io.print(odd_length.code); io.println("");''', b'', b'3\n2\n'),
    ('float-specials', '''unsafe {
text nan; status nan_formatted = text.format_f64(reinterpret(f64, cast(u64, 9221120237041090560)), out nan); if !nan_formatted.ok { return 1; } io.println(nan);
text infinity; status infinity_formatted = text.format_f64(reinterpret(f64, cast(u64, 9218868437227405312)), out infinity); if !infinity_formatted.ok { return 2; } io.println(infinity);
text negative; status negative_formatted = text.format_f64(-reinterpret(f64, cast(u64, 9218868437227405312)), out negative); if !negative_formatted.ok { return 3; } io.println(negative);
}''', b'', b'nan\ninf\n-inf\n'),
    ('integers', '''u64 maximum; status unsigned_read = text.parse_u64("18446744073709551615", out maximum);
if !unsigned_read.ok { return 1; }
text unsigned_text; status unsigned_formatted = text.format_u64(maximum, out unsigned_text);
if !unsigned_formatted.ok { return 2; } io.println(unsigned_text);
i64 minimum; status signed_read = text.parse_i64("-9223372036854775808", out minimum);
if !signed_read.ok { return 3; }
text signed_text; status signed_formatted = text.format_i64(minimum, out signed_text);
if !signed_formatted.ok { return 4; } io.println(signed_text);
u64 overflow; status rejected = text.parse_u64("18446744073709551616", out overflow); io.print(rejected.code); io.println("");
i64 underflow; status rejected_signed = text.parse_i64("-9223372036854775809", out underflow); io.print(rejected_signed.code); io.println("");
u64 invalid; status rejected_syntax = text.parse_u64("12x", out invalid); io.print(rejected_syntax.code); io.println("");''', b'', b'18446744073709551615\n-9223372036854775808\n2\n2\n1\n'),
    ('float-display', '''io.print(1.25); io.println(""); io.print(cast(f32, 1.25)); io.println("");
text negative_zero; status formatted = text.format_f64(-0.0, out negative_zero);
if !formatted.ok { return 1; } io.println(negative_zero);''', b'', b'1.25\n1.25\n-0.0\n'),
    ('unicode-text', '''io.println(text.trim("  世界🙂  "));
io.println(text.concat("世界", "🙂"));
text part; status selected = text.slice("A🙂B", 1, 2, out part); if !selected.ok { return 1; } io.println(part);
usize offset; status found = text.find("A🙂B", "B", 0, out offset); if !found.ok { return 2; } io.print(offset); io.println("");
usize absent; status missing = text.find("hello", "z", 0, out absent); io.print(missing.code); io.println("");
Bytes wide; status encoded = text.encode_utf16("A🙂世界", true, out wide); if !encoded.ok { return 3; } scope memory.bytes_destroy(wide);
text decoded; status converted = text.decode_utf16(wide, true, out decoded); if !converted.ok { return 4; } io.println(decoded);''', b'', '世界🙂\n世界🙂\n🙂\n5\n1\nA🙂世界\n'.encode()),
    ('bytes', '''Bytes buffer; status allocated = memory.allocate(2, out buffer); if !allocated.ok { return 1; } scope memory.bytes_destroy(buffer);
status stored = memory.set_byte(buffer, 1, 65); if !stored.ok { return 2; }
u8 value; status read = memory.byte_at(buffer, 1, out value); if !read.ok { return 3; } io.print(value); io.println("");
status rejected = memory.set_byte(buffer, 2, 66); io.print(rejected.code); io.println("");
u8 unavailable; status missing = memory.byte_at(buffer, 2, out unavailable); io.print(missing.code); io.println("");''', b'', b'65\n2\n2\n'),
    ('line-input', '''io.print("prompt>");
text first; status read_first = io.read_line(out first); if !read_first.ok { return 1; } io.println(first);
text second; status read_second = io.read_line(out second); if !read_second.ok { return 2; } io.println(second);
text third; status read_third = io.read_line(out third); if !read_third.ok { return 3; } io.println(third);
text end; status eof = io.read_line(out end); io.print(eof.code); io.println("");''', '世界🙂\r\n\nlast'.encode(), 'prompt>世界🙂\n\nlast\n1\n'.encode()),
    ('invalid-input', '''text line; status read = io.read_line(out line); io.print(read.code); io.println("");''', b'\xff\n', b'3\n'),
    ('empty-input', '''text line; status read = io.read_line(out line); io.print(read.code); io.println("");''', b'', b'1\n'),
    ('line-limit', '''text line; status read = io.read_line(out line); io.print(read.code); io.println("");''', b'x' * 65537 + b'\n', b'2\n'),
    ('environment', '''text value; status found = process.environment("SH37_VALUE", out value); if !found.ok { return 1; } io.println(value);
text absent; status missing = process.environment("SH37_MISSING_9779345", out absent); io.print(missing.code); io.println("");''', b'', 'value 世界🙂\n1\n'.encode()),
    ('file-copy-atomic-path', '''status written=file.write_text("copy-source.txt","copy Україна 🙂"); if !written.ok {return 1;}
status copied=file.copy("copy-source.txt","copy-target.txt",false,4096); if !copied.ok {return 2;}
text first; status first_read=file.read_text("copy-target.txt",out first); if !first_read.ok {return 3;} io.println(first);
status no_replace=file.copy("copy-source.txt","copy-target.txt",false,4096); io.print(!no_replace.ok); io.print(" ");
text preserved; status preserved_read=file.read_text("copy-target.txt",out preserved); if !preserved_read.ok {return 4;} io.print(text.equal(preserved,"copy Україна 🙂")); io.println("");
status limited=file.copy("copy-source.txt","copy-target.txt",true,1); io.print(!limited.ok); io.print(" ");
text bounded; status bounded_read=file.read_text("copy-target.txt",out bounded); if !bounded_read.ok {return 5;} io.print(text.equal(bounded,"copy Україна 🙂")); io.println("");
status same=file.copy("copy-source.txt","./copy-source.txt",true,4096); io.print(!same.ok); io.print(" ");
text unchanged; status unchanged_read=file.read_text("copy-source.txt",out unchanged); if !unchanged_read.ok {return 6;} io.print(text.equal(unchanged,"copy Україна 🙂")); io.println("");
status changed=file.write_text("copy-source.txt","replacement 世界🙂"); if !changed.ok {return 7;}
status replaced=file.copy("copy-source.txt","copy-target.txt",true,4096); if !replaced.ok {return 8;}
text last; status last_read=file.read_text("copy-target.txt",out last); if !last_read.ok {return 9;} io.println(last);''', b'',
        'copy Україна 🙂\ntrue true\ntrue true\ntrue true\nreplacement 世界🙂\n'.encode()),
    ('file-temporary-owned-roundtrip', '''text selected="";
{
file.File owner; text candidate; status created=file.temporary(".",out owner,out candidate); if !created.ok {return 1;}
scope file.close(owner); status written=file.write_all(owner,"temporary 世界🙂"); if !written.ok {return 2;}
status flushed=file.flush(owner); if !flushed.ok {return 3;} selected=candidate;
}
status moved=file.rename(selected,"temporary-result.txt",false); if !moved.ok {return 4;}
text value; status loaded=file.read_text("temporary-result.txt",out value); if !loaded.ok {return 5;} io.println(value);''', b'',
        'temporary 世界🙂\n'.encode()),
    ('filesystem', '''status created = file.create_directory("created 世界🙂"); if !created.ok { return 1; }
status written = file.write_text("created 世界🙂/first.txt", "payload 世界🙂"); if !written.ok { return 2; }
DirectoryEntry entry; status observed = file.info("created 世界🙂/first.txt", out entry); if !observed.ok { return 3; } io.println(entry.name); io.print(entry.size); io.println("");
status moved = file.rename("created 世界🙂/first.txt", "created 世界🙂/second.txt", false); if !moved.ok { return 4; }
Directory directory; status opened = file.open_directory("created 世界🙂", out directory); if !opened.ok { return 5; }
DirectoryEntry child; status next = file.next_entry(directory, out child); if !next.ok { file.close_directory(directory); return 6; } io.println(child.name);
DirectoryEntry end; status finished = file.next_entry(directory, out end); io.print(finished.code); io.println(""); file.close_directory(directory);
status removed = file.remove("created 世界🙂/second.txt"); if !removed.ok { return 7; }
status directory_removed = file.remove("created 世界🙂"); if !directory_removed.ok { return 8; }
DirectoryEntry missing; status absent = file.info("created 世界🙂/second.txt", out missing); if absent.ok { return 9; } io.println("missing rejected");''', b'', 'first.txt\n18\nsecond.txt\n1\nmissing rejected\n'.encode()),
)


def verify(executable, output):
    import os
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    report = {'status': 'FAIL', 'sha256': digest, 'cases': [], 'libraries': 'embedded', 'gui': False}
    environment = dict(os.environ, SH37_VALUE='value 世界🙂')
    environment.pop('SH37_MISSING_9779345', None)
    try:
        helper = output/'environment-helper'
        helper.mkdir()
        helper_source = helper/'main.p'
        helper_source.write_text(ENVIRONMENT_CHILD, encoding='utf-8')
        helper_project = project(helper, helper_source, False)
        helper_executable = helper/'helper.exe'
        built, _ = command([executable, 'build', '--project='+str(helper_project), '--output='+str(helper_executable), '--no-cache'])
        report['helper_build'] = {'exit': built.returncode, 'stdout': built.stdout.decode('utf-8', 'replace'), 'stderr': built.stderr.decode('utf-8', 'replace')}
        assert built.returncode == 0, report['helper_build']
        environment['SH37_HELPER'] = str(helper_executable)
        for name, body, stdin, expected in CASES:
            for mode in ('native', 'script'):
                directory = output / (name + '-' + mode)
                directory.mkdir()
                source = directory / 'main.p'
                authored = PREFIX + '\ni32 main() {\n' + body + '\nreturn 0;\n}\n'
                if mode == 'script':
                    authored += '\ni32 test_exit = main(); io.print("test-exit="); io.print(test_exit); io.println("");\n'
                source.write_text(authored, encoding='utf-8')
                manifest = project(directory, source, False)
                row = {'name': name, 'mode': mode, 'public_calls': sorted(set(re.findall(r'\b(file|memory|path|process|text|io)\.(\w+)\s*\(', body)))}
                report['cases'].append(row)
                if mode == 'native':
                    binary = directory / 'program.exe'
                    built, _ = command([executable, 'build', '--project=' + str(manifest), '--output=' + str(binary), '--no-cache'])
                    row.update(build_exit=built.returncode, build_stdout=built.stdout.decode('utf-8', 'replace'), build_stderr=built.stderr.decode('utf-8', 'replace'))
                    assert built.returncode == 0, row
                    arguments = [str(binary)]
                else:
                    arguments = [str(executable), 'script', str(source)]
                if name == 'process-path-scratch':
                    measurement = run_measured(arguments, cwd=directory, environment=environment,
                        max_private_bytes=64*1024*1024, max_working_set_bytes=64*1024*1024,
                        max_captured_output_bytes=1024*1024, timeout_seconds=30, sample_interval=.01)
                    row['measurement'] = measurement
                    assert not any(measurement[key] for key in ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated')), row
                    result = subprocess.CompletedProcess(arguments, measurement['exit_code'],
                        measurement['stdout'].encode('utf-8'), measurement['stderr'].encode('utf-8'))
                else:
                    result = subprocess.run(arguments, input=stdin, cwd=directory, env=environment, capture_output=True,
                                            timeout=60, creationflags=subprocess.CREATE_NO_WINDOW)
                row.update(exit=result.returncode, stdout=result.stdout.decode('utf-8', 'replace'), stderr=result.stderr.decode('utf-8', 'replace'))
                wanted = expected + (b'test-exit=0\n' if mode == 'script' and name != 'process-exit' else b'')
                assert result.returncode == 0 and result.stdout == wanted and result.stderr == b'', row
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
