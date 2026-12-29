import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() == 1 { if !sh39_library_abi_core(process.argument(0)) { return 2; } io.println("actual-copy-abi-64-ok"); return 0; }
    if process.argument_count() != 0 { return 64; }
    usize index = 0;
    while index < 8 { usize mode = 0; while mode < 2 { DBuffer sequence = d_buffer_create(4096);
        bool decoded = sh39_library_unhex(sh39_library_copy_hex(index, mode == 1), sequence); bool passed = decoded && sh39_library_abi_case(sequence, sh39_library_copy_size(index), mode == 1); d_buffer_destroy(sequence);
        if !passed { io.error("copy ABI template failed\n"); return 1; } mode = mode + 1;
    } index = index + 1; }
    io.println("copy-abi-templates-128-ok"); return 0;
}
