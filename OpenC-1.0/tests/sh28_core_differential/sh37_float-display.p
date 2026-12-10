import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
io.print(1.25); io.println(""); io.print(cast(f32, 1.25)); io.println("");
text negative_zero; status formatted = text.format_f64(-0.0, out negative_zero);
if !formatted.ok { return 1; } io.println(negative_zero);
return 0;
}
