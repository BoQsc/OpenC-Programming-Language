import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_audit_reference_load(text root, text inventory, text digest, ref DBuffer output) {
    if !sh39_digest_valid(digest) || sh39_library_field(inventory, "schema") != "openc.dependencies.v1" ||
        sh39_library_field(inventory, "reference_blob_encoding") != "source-byte-range-sha256.v1" { return false; }
    text blob = sh39_library_raw(sh39_library_raw(inventory, "reference_blobs"), digest);
    if !sh39_release_object(blob, "\nsource\nsource_sha256\noffset\nbytes\n", 4) { return false; }
    text relative = sh39_decoded_field(blob, "source"); scope sh28_platform_release_text(relative);
    text expected = sh39_library_field(blob, "source_sha256"); usize offset; usize length;
    status offset_parsed = sh39_release_uint(sh39_library_raw(blob, "offset"), out offset); status length_parsed = sh39_release_uint(sh39_library_raw(blob, "bytes"), out length);
    if !sh39_release_relative(relative) || !sh39_digest_valid(expected) || !offset_parsed.ok || !length_parsed.ok { return false; }
    if length <= 1024 || length > 16777216 { return false; }
    text filename = sh39_audit_path(root, relative); scope sh28_platform_release_text(filename);
    DBuffer source = sh39_library_read(filename, 16777216); ptr byte source_owner = reinterpret(ptr byte, &source); scope d_buffer_destroy_owner(source_owner);
    DBuffer hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope d_buffer_destroy_owner(hash_owner);
    if !source.ok || offset > source.length || length > source.length - offset || length > output.capacity - output.length { return false; }
    winmd_sha256_hex(source.data, source.length, hash); if !hash.ok || d_buffer_text(hash) != expected { return false; }
    if offset != 0 && *(source.data + offset - 1) != cast(byte, 10) { return false; }
    usize end = offset + length; if end < source.length && *(source.data + end) != cast(byte, 10) && *(source.data + end) != cast(byte, 13) { return false; }
    if end < source.length && *(source.data + end) == cast(byte, 13) && end + 1 < source.length && *(source.data + end + 1) != cast(byte, 10) { return false; }
    hash.length = 0; winmd_sha256_hex(source.data + offset, length, hash); if !hash.ok || d_buffer_text(hash) != digest { return false; }
    d_put_raw(output, source.data + offset, length); return output.ok;
}

unsafe i32 sh39_audit_reference_command() {
    text root = ""; text inventory = ""; text digest = ""; text output_path = ""; usize index = 2;
    while index < process.argument_count() {
        text option = process.argument(index);
        if cli_has_prefix(option, "--root=") && root == "" { root = cli_remove_prefix(option, "--root="); }
        else if cli_has_prefix(option, "--inventory=") && inventory == "" { inventory = cli_remove_prefix(option, "--inventory="); }
        else if cli_has_prefix(option, "--sha256=") && digest == "" { digest = cli_remove_prefix(option, "--sha256="); }
        else if cli_has_prefix(option, "--output=") && output_path == "" { output_path = cli_remove_prefix(option, "--output="); }
        else { return 64; } index = index + 1;
    }
    if root == "" || inventory == "" || !sh39_digest_valid(digest) { io.error("usage: openc tool audit-reference --root=ROOT --inventory=JSON --sha256=SHA256 [--output=FRESH_FILE]\n"); return 64; }
    if output_path != "" && sh39_library_attributes(output_path) != 4294967295 { return 1; }
    DBuffer record = sh39_library_read(inventory, 16777216); DBuffer output = d_buffer_create(16777216);
    bool passed = record.ok && sh39_audit_reference_load(root, d_buffer_text(record), digest, output);
    if passed { if output_path == "" { io.print(d_buffer_text(output)); } else { passed = sh39_write_new(output_path, d_buffer_text(output)); } }
    if !passed { io.error("audit reference is missing, stale, malformed or over its byte bound\n"); }
    d_buffer_destroy(record); d_buffer_destroy(output); if passed { return 0; } return 1;
}
