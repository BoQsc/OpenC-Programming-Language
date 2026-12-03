import system.io;
import system.process;
i32 main() {
    io.print(process.argument_count()); io.print(":");
    io.print(process.argument(0)); io.print(":");
    io.print(process.argument(1)); io.print(":");
    io.println(process.argument(2)); io.error("user stderr\n");
    return 23;
}
