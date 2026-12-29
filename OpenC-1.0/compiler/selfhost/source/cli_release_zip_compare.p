import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool cli_release_files_equal(text left_path, text right_path) {
    usize bytes; status measured = sh39_file_size(left_path, out bytes);
    return measured.ok && bytes <= 67108864 && cli_release_files_equal_stream(left_path, right_path);
}

unsafe bool cli_release_files_equal_stream(text left_path, text right_path) {
    usize left; usize left_length; status left_opened = sh39_release_stream_open(left_path, out left, out left_length);
    if !left_opened.ok { return false; } scope sh39_release_handle_close(left);
    usize right; usize right_length; status right_opened = sh39_release_stream_open(right_path, out right, out right_length);
    if !right_opened.ok { return false; } scope sh39_release_handle_close(right);
    if left_length != right_length { return false; }
    ptr byte chunks = memory.alloc(131072); if chunks == null { return false; } scope memory.free(chunks);
    usize cursor = 0;
    while cursor < left_length {
        usize count = left_length - cursor; if count > 65536 { count = 65536; }
        if !sh39_release_stream_read(left, chunks, count) || !sh39_release_stream_read(right, chunks + 65536, count) ||
            !cli_zip_bytes_equal(chunks, chunks + 65536, count) { return false; } cursor = cursor + count;
    }
    return true;
}

unsafe bool sh39_package_stream_contracts(text directory) {
    text original_path = sh39_library_join(directory, "stream-original.zip");
    text changed_path = sh39_library_join(directory, "stream-mutated.zip");
    text payload = "hello"; ptr byte payload_data = sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &payload)));
    CliZipWriter writer = cli_zip_writer_create(original_path, "probe", false);
    bool created = cli_zip_add_data(writer, "a.p", payload_data, 5, false) && cli_zip_add_data(writer, "b.p", payload_data, 0, false) && cli_zip_writer_finish(writer);
    cli_zip_writer_destroy(writer); if !created { return false; }
    usize bytes = 0; usize entries = 0; usize peak = 0;
    if !cli_zip_verify_extract_stream(original_path, "probe", "", false, 2, bytes, entries, peak) || entries != 2 || peak != 5 { return false; }
    if cli_zip_verify_extract_stream(original_path, "other", "", false, 2, bytes, entries, peak) ||
        cli_zip_verify_extract_stream(original_path, "probe", "", false, 1, bytes, entries, peak) { return false; }
    DBuffer original = sh39_gate_read(original_path, 4096); ptr byte original_owner = reinterpret(ptr byte, &original); scope d_buffer_destroy_owner(original_owner);
    if !original.ok || original.length < 22 { return false; }
    usize central = sh39_host_number(original.data, original.length - 6, 4);
    usize payload_offset = 30 + sh39_host_number(original.data, 26, 2); usize mutation = 0;
    while mutation < 9 {
        DBuffer changed = d_buffer_create(original.length + 2); d_put_raw(changed, original.data, original.length);
        usize offset = payload_offset;
        if mutation == 1 { offset = 8; }
        if mutation == 2 { offset = central + 16; }
        if mutation == 3 { offset = 6; }
        if mutation == 4 { offset = central + 42; }
        if mutation == 5 { offset = 30; }
        if mutation == 6 { offset = central + 46; }
        if mutation == 7 { offset = original.length - 14; }
        if mutation == 8 { d_put_byte(changed, 0); } else { *(changed.data + offset) = cast(byte, cast(u8, *(changed.data + offset)) ^ cast(u8, 1)); }
        bool written = changed.ok && sh39_library_write(changed_path, changed); d_buffer_destroy(changed);
        if !written || cli_zip_verify_extract_stream(changed_path, "probe", "", false, 2, bytes, entries, peak) ||
            cli_release_files_equal_stream(original_path, changed_path) { return false; } mutation = mutation + 1;
    }
    return cli_release_files_equal_stream(original_path, original_path);
}
