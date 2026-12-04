import system.io;
import system.process;

i32 main() {
    if process.argument_count() != 1 {
        io.println("usage: greet NAME");
        return 2;
    }
    io.print("Hello, ");
    io.print(process.argument(0));
    io.println("!");
    return 0;
}
