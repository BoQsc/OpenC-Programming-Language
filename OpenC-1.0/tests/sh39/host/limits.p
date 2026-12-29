import system.host;
import system.io;
import system.memory;
import system.process;

i32 expect_failure(text executable, text mode, u32 timeout, usize limit, i32 expected) {
    text[1] arguments = {mode}; host.Measurement result; memory.Bytes output; memory.Bytes errors;
    status measured = host.measure(executable, arguments, "", timeout, limit, out result, out output, out errors);
    if measured.ok { memory.bytes_destroy(output); memory.bytes_destroy(errors); return 1; }
    if measured.code != expected { return 2; } return 0;
}

i32 main() {
    text executable = process.executable_path(); bool helper = process.argument_count() == 2 && process.argument(0) == "--helper";
    if helper { executable = process.argument(1); }
    else if process.argument_count() != 0 {
        if process.argument(0) == "hang" { while true {} }
        usize index = 0; while index < 4096 { io.print("abcdefghijklmnopqrstuvwxyz012345"); index = index + 1; } return 0;
    }
    host.Resources invalid; unsafe { status rejected = host.process_resources(0, out invalid); if rejected.code != 2 { return 1; } }
    if expect_failure(executable, "hang", 100, 4096, 4) != 0 { return 2; }
    if expect_failure(executable, "flood", 10000, 64, 5) != 0 { return 3; }
    if expect_failure(executable, "flood", 10000, 0, 2) != 0 { return 4; }
    io.println("host-limits-ok"); return 0;
}
