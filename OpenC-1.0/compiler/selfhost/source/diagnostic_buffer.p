import system.io;
import system.memory;
import system.process;

external(c, "ExitProcess") void diagnostic_buffer_exit(u32 code);

unsafe ptr byte diagnostic_buffer_create(usize capacity) {
    usize[6] information = {0, 0, 0, 0, 0, 0};
    usize returned = 0;
    usize[1] query = {sh28_address(reinterpret(ptr byte, &information))};
    status queried = sh39_host_call("GetNativeSystemInfo", reinterpret(ptr byte, &query), 1, returned);
    usize page = sh39_host_number(reinterpret(ptr byte, &information), 4, 4);
    if !queried.ok || page < 4096 || page > 65536 || (page & (page - 1)) != 0 || capacity == 0 || capacity > (~cast(usize, 0) - 40 - page) / record_stride() { return null; }
    usize reserved = x64_align_up(40 + capacity * record_stride(), page);
    usize address = 0;
    usize[4] allocate = {0, reserved, 8192, 4};
    status allocated = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &allocate), 4, address);
    if !allocated.ok || address == 0 { return null; }
    usize committed_address = 0;
    usize[4] commit = {address, page, 4096, 4};
    status committed = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &commit), 4, committed_address);
    if !committed.ok || committed_address != address {
        usize[3] release = {address, 0, 32768};
        sh39_host_call("VirtualFree", reinterpret(ptr byte, &release), 3, returned);
        return null;
    }
    ptr byte header = sh28_platform_pointer(address);
    write_usize(header, 0, 4475153893481907027);
    write_usize(header, 8, capacity);
    write_usize(header, 16, reserved);
    write_usize(header, 24, page);
    write_usize(header, 32, page);
    return header + 40;
}

unsafe bool diagnostic_buffer_sparse(ptr byte data) {
    return data != null && sh28_address(data) % 16 == 8;
}

unsafe bool diagnostic_buffer_require(ptr byte data, usize records) {
    if !diagnostic_buffer_sparse(data) { return data != null; }
    ptr byte header = data - 40;
    if read_usize(header, 0) != 4475153893481907027 || records > read_usize(header, 8) { return false; }
    usize page = read_usize(header, 32);
    usize needed = x64_align_up(40 + records * record_stride(), page);
    usize committed = read_usize(header, 24);
    if needed <= committed { return true; }
    if needed > read_usize(header, 16) { return false; }
    usize address = sh28_address(header + committed);
    usize actual = 0;
    usize[4] arguments = {address, needed - committed, 4096, 4};
    status expanded = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &arguments), 4, actual);
    if !expanded.ok || actual != address { return false; }
    write_usize(header, 24, needed);
    return true;
}

unsafe void diagnostic_buffer_prepare(ptr byte data, usize records) {
    if diagnostic_buffer_require(data, records) { return; }
    io.error("error[OPENC-DIAGNOSTIC-STORAGE]: unable to retain compiler diagnostics; compilation stopped\n");
    diagnostic_buffer_exit(70);
}

unsafe usize diagnostic_buffer_bytes(ptr byte data, bool committed) {
    if !diagnostic_buffer_sparse(data) { return 0; }
    usize offset = 16;
    if committed { offset = 24; }
    return read_usize(data - 40, offset);
}

unsafe void diagnostic_buffer_destroy(ptr byte data) {
    if data == null { return; }
    if !diagnostic_buffer_sparse(data) { memory.free(data); return; }
    usize returned = 0;
    usize[3] arguments = {sh28_address(data - 40), 0, 32768};
    status released = sh39_host_call("VirtualFree", reinterpret(ptr byte, &arguments), 3, returned);
    if !released.ok || returned == 0 {
        io.error("error[OPENC-DIAGNOSTIC-STORAGE]: unable to release compiler diagnostic storage\n");
        diagnostic_buffer_exit(70);
    }
}
