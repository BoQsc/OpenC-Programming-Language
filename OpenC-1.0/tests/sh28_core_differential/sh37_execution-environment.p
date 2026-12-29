import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
text program; status located = process.environment("SH37_HELPER", out program); if !located.ok { return 1; }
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
if rejected.ok { scope memory.bytes_destroy(absent_output); scope memory.bytes_destroy(absent_errors); return 6; }
io.print(rejected.code); io.println("");
return 0;
}
