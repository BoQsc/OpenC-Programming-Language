import system.io;
import system.process;

i32 main() {
    usize index = 0;
    while index < process.argument_count() { io.print("["); io.print(process.argument(index)); io.println("]"); index = index + 1; }
    return 7;
}
