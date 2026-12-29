import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    if !host.ok { return 1; } usize index = 2; usize checks = 0;
    while index <= 4 {
        DBuffer source = sh39_files_read(host, sh39_files_join(process.argument(0), sh39_files_fixture(false, index)), 131072);
        if !source.ok || !sh39_files_fixture_migration(false, index, source) { d_buffer_destroy(source); return 2; } checks = checks + 1;
        text bytes = d_buffer_text(source); text insertion = sh39_files_cleanup_insertion(index, 0); usize cursor = 0;
        while cursor < source.length && !starts_with_ascii(bytes, cursor, insertion) { cursor = cursor + 1; }
        if cursor == source.length { d_buffer_destroy(source); return 3; }
        DBuffer missing = d_buffer_create(source.length + 1); d_put_slice(missing, bytes, 0, cursor);
        d_put_slice(missing, bytes, cursor + text.byte_length(insertion), source.length - cursor - text.byte_length(insertion));
        bool rejected_missing = !sh39_files_fixture_migration(false, index, missing); d_buffer_destroy(missing);
        if !rejected_missing { d_buffer_destroy(source); return 4; } checks = checks + 1;
        DBuffer duplicate = d_buffer_create(source.length + text.byte_length(insertion) + 1); d_put_slice(duplicate, bytes, 0, cursor); d_put(duplicate, insertion); d_put_slice(duplicate, bytes, cursor, source.length - cursor);
        bool rejected_duplicate = !sh39_files_fixture_migration(false, index, duplicate); d_buffer_destroy(duplicate);
        if !rejected_duplicate { d_buffer_destroy(source); return 5; } checks = checks + 1;
        text assertion = "if rejected.code != "; if index == 4 { assertion = "if empty_status.code != "; }
        cursor = 0; while cursor < source.length && !starts_with_ascii(bytes, cursor, assertion) { cursor = cursor + 1; }
        if cursor == source.length { d_buffer_destroy(source); return 6; }
        usize offset = cursor + text.byte_length(assertion); *(source.data + offset) = cast(byte, 57);
        bool rejected_assertion = !sh39_files_fixture_migration(false, index, source); d_buffer_destroy(source);
        if !rejected_assertion { return 7; } checks = checks + 1; index = index + 1;
    }
    io.print("filesystem fixture migration proof PASS checks="); io.println(checks); return 0;
}
