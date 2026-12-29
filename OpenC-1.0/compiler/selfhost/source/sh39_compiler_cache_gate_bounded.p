import system.memory;
import system.text;

unsafe bool sh39_cc_sized_file(text filename, usize length) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; }
    usize handle = sh39_capture_open(wide, 1073741824, 0, null, 2, 128, 0); memory.free(wide);
    if handle == ~cast(usize, 0) { return false; } scope sh39_capture_close_handle(handle);
    if sh39_capture_seek(handle, cast(i64, length), null, 0) == 0 { return false; }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; }
    usize address = sh39_content_gate_export(kernel, "SetEndOfFile");
    bool written = sh39_content_gate_call(address, 1, handle, 0, 0, 0, 0, 0) != 0; sh28_platform_library_close(kernel); return written;
}

unsafe bool sh39_cc_bounded(ref Sh39ContentGate gate) {
    text[3] names = {"oversized", "boundary_plus_one", "exact_boundary"}; usize[3] sizes = {134217728, 16777213, 16777212};
    bool all = true; usize index = 0;
    while index < 3 {
        text base = sh39_resources_join(gate.output, names[index]); DBuffer object_name = d_buffer_create(32768); DBuffer output_name = d_buffer_create(32768);
        d_put(object_name, base); d_put(object_name, ".obj"); d_put(output_name, base); d_put(output_name, ".exe");
        bool prepared = sh39_cc_sized_file(d_buffer_text(object_name), sizes[index]); DBuffer digest = d_buffer_create(65);
        if index == 2 { prepared = prepared && sh39_cc_hash(d_buffer_text(object_name), 16777212, digest); }
        else { d_put(digest, "0000000000000000000000000000000000000000000000000000000000000000"); }
        sh39_content_gate_assert(gate, prepared, "exact retained sparse zero file length and accepted-boundary full-byte authentication");
        DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " module-coff-link --entry=$openc$0000000000000000000000000000000000000000000000000000000000000000");
        sh39_content_gate_named(command, "--output=", d_buffer_text(output_name)); sh39_content_gate_named(command, "--object=", d_buffer_text(object_name)); sh39_content_gate_named(command, "--sha256=", d_buffer_text(digest));
        DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576);
        bool ran = false; if prepared { ran = sh39_cc_run(gate, command, 1, 20000, 67108864, stdout, stderr); }
        text rejection = "OPENC-COFF-LINK-SAVED"; if index == 2 { rejection = "OPENC-COFF-LINK-PARSE"; }
        bool rejected = prepared && native_contains(d_buffer_text(stderr), rejection) && sh39_cc_attributes(d_buffer_text(output_name)) == 4294967295;
        sh39_content_gate_assert(gate, rejected, "exact retained SAVED/PARSE diagnostic and no published executable");
        all = all && ran && rejected; d_buffer_destroy(stdout); d_buffer_destroy(stderr); d_buffer_destroy(command); d_buffer_destroy(digest); d_buffer_destroy(object_name); d_buffer_destroy(output_name); index = index + 1;
    }
    return all;
}
