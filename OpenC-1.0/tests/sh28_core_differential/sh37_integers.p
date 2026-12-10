import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
u64 maximum; status unsigned_read = text.parse_u64("18446744073709551615", out maximum);
if !unsigned_read.ok { return 1; }
text unsigned_text; status unsigned_formatted = text.format_u64(maximum, out unsigned_text);
if !unsigned_formatted.ok { return 2; } io.println(unsigned_text);
i64 minimum; status signed_read = text.parse_i64("-9223372036854775808", out minimum);
if !signed_read.ok { return 3; }
text signed_text; status signed_formatted = text.format_i64(minimum, out signed_text);
if !signed_formatted.ok { return 4; } io.println(signed_text);
u64 overflow; status rejected = text.parse_u64("18446744073709551616", out overflow); io.print(rejected.code); io.println("");
i64 underflow; status rejected_signed = text.parse_i64("-9223372036854775809", out underflow); io.print(rejected_signed.code); io.println("");
u64 invalid; status rejected_syntax = text.parse_u64("12x", out invalid); io.print(rejected_syntax.code); io.println("");
return 0;
}
