import system.io;
import system.memory;

i32 main() {
    unsafe {
        if actual_process_identifier() == 0 { return 1; }
        usize output = actual_standard_handle(-11);
        byte[4] bytes = {111, 107, 33, 10};
        u32 written = 0;
        if actual_write(output, reinterpret(ptr byte, &bytes), 4, &written, null) == 0 { return 2; }
        if written != 4 { return 3; }
    }
    io.println("cross-source-external-ok");
    return 0;
}
