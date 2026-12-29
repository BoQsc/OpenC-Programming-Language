import system.host;
import system.io;
import system.memory;
import system.process;
import system.text;

i32 main() {
    bool helper = process.argument_count() == 2 && process.argument(0) == "--helper";
    if process.argument_count() != 0 && !helper {
        usize index = 0;
        while index < process.argument_count() { io.print("["); io.print(process.argument(index)); io.println("]"); index = index + 1; }
        return 7;
    }
    text executable = process.executable_path(); if helper { executable = process.argument(1); }
    text[7] arguments = {"", "two words", "quote\"value", "trailing\\", "世界🙂", "&|<>^%", "slash\\\"quote"};
    host.Measurement measured; memory.Bytes output; memory.Bytes errors;
    status captured = host.measure(executable, arguments, "", 10000, 4096, out measured, out output, out errors);
    if !captured.ok { return 1; } scope memory.bytes_destroy(output); scope memory.bytes_destroy(errors);
    text decoded; status read = text.decode_utf8(output, out decoded); if !read.ok { return 2; }
    if measured.exit_code != 7 || errors.length != 0 || decoded != "[]\n[two words]\n[quote\"value]\n[trailing\\]\n[世界🙂]\n[&|<>^%]\n[slash\\\"quote]\n" { return 3; }
    io.println("host-argv-measure-ok"); return 0;
}
