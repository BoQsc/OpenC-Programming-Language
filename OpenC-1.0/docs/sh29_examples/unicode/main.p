import system.io;
import system.text;

i32 main() {
    text greeting = "世界🙂";
    io.println(greeting);
    io.print("scalars=");
    io.print(text.length(greeting));
    io.print(" bytes=");
    io.print(text.byte_length(greeting));
    io.println("");

    // This spelling contains e followed by a combining acute accent.
    text accented = "é";
    io.print("combining scalars=");
    io.print(text.length(accented));
    io.print(" bytes=");
    io.print(text.byte_length(accented));
    io.println("");

    u32 scalar;
    status beyond_end = text.scalar_at(greeting, 3, out scalar);
    if beyond_end.ok { return 1; }
    // scalar is not read: the failing out operation did not produce it.
    io.println("out-of-range handled");
    return 0;
}
