import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
unsafe {
text nan; status nan_formatted = text.format_f64(reinterpret(f64, cast(u64, 9221120237041090560)), out nan); if !nan_formatted.ok { return 1; } io.println(nan);
text infinity; status infinity_formatted = text.format_f64(reinterpret(f64, cast(u64, 9218868437227405312)), out infinity); if !infinity_formatted.ok { return 2; } io.println(infinity);
text negative; status negative_formatted = text.format_f64(-reinterpret(f64, cast(u64, 9218868437227405312)), out negative); if !negative_formatted.ok { return 3; } io.println(negative);
}
return 0;
}
