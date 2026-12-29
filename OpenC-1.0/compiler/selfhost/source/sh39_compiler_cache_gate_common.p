import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

external(c, "WideCharToMultiByte") unsafe i32 sh39_cc_utf8(u32 page, u32 flags, ptr const byte source, i32 count, ptr byte target, i32 capacity, ptr byte replacement, ptr i32 replaced);

unsafe text sh39_cc_wide(ptr byte source, usize count) {
    DBuffer result = d_buffer_create(count * 4 + 1);
    if source == null || result.data == null || count > 32767 { return ""; }
    i32 written = sh39_cc_utf8(65001, 128, source, cast(i32, count), result.data, cast(i32, result.capacity), null, null);
    if written <= 0 { d_buffer_destroy(result); return ""; }
    result.length = cast(usize, written); return d_buffer_text(result);
}

unsafe usize sh39_cc_attributes(text filename) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 4294967295; }
    scope sh28_platform_library_close(kernel);
    usize address = sh39_content_gate_export(kernel, "GetFileAttributesW"); ptr byte wide = sh28_platform_utf16(filename);
    if wide == null || address == 0 { memory.free(wide); return 4294967295; }
    usize result = sh39_content_gate_call(address, 1, sh28_platform_word(wide), 0, 0, 0, 0, 0) & 4294967295;
    memory.free(wide); return result;
}

unsafe bool sh39_cc_delete(text filename, bool directory) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    text name = "DeleteFileW"; if directory { name = "RemoveDirectoryW"; }
    usize address = sh39_content_gate_export(kernel, name); ptr byte wide = sh28_platform_utf16(filename);
    bool removed = wide != null && sh39_content_gate_call(address, 1, sh28_platform_word(wide), 0, 0, 0, 0, 0) != 0;
    memory.free(wide); return removed;
}

unsafe bool sh39_cc_rename(text source, text target) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    ptr byte from = sh28_platform_utf16(source); ptr byte to = sh28_platform_utf16(target);
    usize address = sh39_content_gate_export(kernel, "MoveFileW");
    bool moved = from != null && to != null && sh39_content_gate_call(address, 2, sh28_platform_word(from), sh28_platform_word(to), 0, 0, 0, 0) != 0;
    memory.free(from); memory.free(to); return moved;
}

unsafe bool sh39_cc_hash(text filename, usize limit, ref DBuffer digest) {
    ptr byte data; usize length; status loaded = cli_coff_read_bounded_object(filename, limit, out data, out length);
    if !loaded.ok { return false; } winmd_sha256_hex(data, length, digest); memory.free(data); return digest.ok && digest.length == 64;
}

unsafe bool sh39_cc_image_hash(text filename, ref DBuffer digest) {
    DBuffer image = d_buffer_create(33554432);
    bool valid = sh39_content_gate_read(filename, 33554432, image) && sh39_content_gate_pe(image);
    if valid { winmd_sha256_hex(image.data, image.length, digest); }
    d_buffer_destroy(image); return valid && digest.ok && digest.length == 64;
}

unsafe bool sh39_cc_same(ref DBuffer first, ref DBuffer second) {
    return first.ok && second.ok && first.length == second.length && cli_zip_bytes_equal(first.data, second.data, first.length);
}

unsafe bool sh39_cc_run_observed_at(ref Sh39ContentGate gate, ref DBuffer command, i32 expected, usize timeout, usize private_limit, text working_directory, ref DBuffer stdout, ref DBuffer stderr, ref i32 actual) {
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(owner);
    bool completed = command.ok && sh39_process_capture_budget(d_buffer_text(command), working_directory, "", timeout, private_limit, 67108864, captured);
    bool guarded = completed && captured.launched && captured.complete && captured.exit_observed && captured.guarded_before_execution &&
        !captured.timed_out && !captured.memory_exceeded && !captured.output_exceeded && captured.output.ok && captured.errors.ok &&
        captured.peak_private <= private_limit && captured.peak_job_private <= private_limit && captured.peak_working_set <= 67108864 &&
        captured.output.length + captured.errors.length <= 1048576;
    bool exit_matches = captured.exit_code == expected;
    if expected == -2147483647 { exit_matches = captured.exit_code != 0; }
    bool policy_exact = captured.private_limit == private_limit && captured.job_private_limit == private_limit && captured.working_set_limit == 67108864;
    bool passed = guarded && exit_matches && policy_exact;
    actual = captured.exit_code;
    if gate.assertions != 0 { d_put(gate.observations, ","); }
    d_put(gate.observations, "{\"command\":"); cli_json_text(gate.observations, d_buffer_text(command));
    d_put(gate.observations, ",\"working_directory\":"); cli_json_text(gate.observations, working_directory);
    d_put(gate.observations, ",\"passed\":"); native_put_bool(gate.observations, passed);
    d_put(gate.observations, ",\"requested_private_limit_bytes\":"); d_put_usize(gate.observations, private_limit);
    d_put(gate.observations, ",\"preexecution_limit_policy_exact\":"); native_put_bool(gate.observations, policy_exact);
    d_put(gate.observations, ",\"measurement\":"); sh39_capture_report(gate.observations, captured); d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1; gate.commands = gate.commands + 1; if !passed { gate.failures = gate.failures + 1; }
    d_put_raw(stdout, captured.output.data, captured.output.length); d_put_raw(stderr, captured.errors.data, captured.errors.length);
    return passed && stdout.ok && stderr.ok;
}

unsafe bool sh39_cc_run_observed(ref Sh39ContentGate gate, ref DBuffer command, i32 expected, usize timeout, usize private_limit, ref DBuffer stdout, ref DBuffer stderr, ref i32 actual) {
    return sh39_cc_run_observed_at(gate, command, expected, timeout, private_limit, gate.output, stdout, stderr, actual);
}

unsafe bool sh39_cc_run(ref Sh39ContentGate gate, ref DBuffer command, i32 expected, usize timeout, usize private_limit, ref DBuffer stdout, ref DBuffer stderr) {
    i32 actual = 0;
    return sh39_cc_run_observed(gate, command, expected, timeout, private_limit, stdout, stderr, actual);
}

unsafe bool sh39_cc_execute(ref Sh39ContentGate gate, ref DBuffer command, i32 expected, usize timeout, text diagnostic, bool empty) {
    DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576);
    bool passed = sh39_cc_run(gate, command, expected, timeout, 268435456, stdout, stderr);
    if diagnostic != "" { passed = passed && native_contains(d_buffer_text(stderr), diagnostic); }
    if empty { passed = passed && stdout.length == 0 && stderr.length == 0; }
    if diagnostic != "" || empty { sh39_content_gate_assert(gate, passed, "exact retained child stream assertions"); }
    d_buffer_destroy(stdout); d_buffer_destroy(stderr); return passed;
}

unsafe text sh39_cc_search(text name) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return ""; }
    scope sh28_platform_library_close(kernel);
    ptr byte wide = sh28_platform_utf16(name); ptr byte result = memory.alloc(65536);
    if wide == null || result == null { memory.free(wide); memory.free(result); return ""; }
    usize address = sh39_content_gate_export(kernel, "SearchPathW");
    usize length = sh39_content_gate_call(address, 6, 0, sh28_platform_word(wide), 0, 32768, sh28_platform_word(result), 0);
    text path = ""; if length != 0 && length < 32768 { path = sh39_cc_wide(result, length); }
    memory.free(wide); memory.free(result); return path;
}

unsafe text sh39_cc_environment(text name) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return ""; }
    ptr byte wide = sh39_content_gate_env_get(kernel, name); text value = "";
    if wide != null { usize count = 0; while count < 32768 && (*(wide + count * 2) != cast(byte, 0) || *(wide + count * 2 + 1) != cast(byte, 0)) { count = count + 1; } if count != 0 && count < 32768 { value = sh39_cc_wide(wide, count); } }
    memory.free(wide); sh28_platform_library_close(kernel); return value;
}

unsafe text sh39_cc_import_library() {
    text configured = sh39_cc_environment("OPENC_TEST_KERNEL32_LIB"); if configured != "" { return configured; }
    text base = "C:/Program Files (x86)/Windows Kits/10/Lib"; text selected = "";
    if sh39_cc_attributes(base) != 4294967295 {
        DBuffer files = d_buffer_create(65536); DBuffer directories = d_buffer_create(65536);
        bool listed = sh39_content_gate_listing(base, files, directories); usize cursor = 0;
        while listed && cursor < directories.length {
            usize start = cursor; while cursor < directories.length && *(directories.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
            text candidate = sh39_resources_join(sh39_resources_join(base, project_slice(d_buffer_text(directories), start, cursor - start)), "um/x64/kernel32.lib");
            if sh39_cc_attributes(candidate) != 4294967295 && (selected == "" || sh39_resources_less(selected, candidate)) { selected = candidate; }
            cursor = cursor + 1;
        }
        d_buffer_destroy(files); d_buffer_destroy(directories);
    }
    if selected == "" { selected = "C:/D/dmd2/windows/lib64/mingw/kernel32.lib"; }
    return selected;
}

unsafe bool sh39_cc_replace(text source, text old, text replacement, ref DBuffer output) {
    if old == "" { return false; } usize cursor = 0; usize count = 0;
    while cursor < text.byte_length(source) {
        if starts_with_ascii(source, cursor, old) { count = count + 1; d_put(output, replacement); cursor = cursor + text.byte_length(old); }
        else { d_put_byte(output, byte_at_or_zero(source, cursor)); cursor = cursor + 1; }
    }
    return output.ok && count == 1;
}

bool sh39_cc_number(text source, ref usize result) {
    result = 0; if text.byte_length(source) == 0 { return false; } usize cursor = 0;
    while cursor < text.byte_length(source) { u8 value = byte_at_or_zero(source, cursor); if value < 48 || value > 57 || result > 107374181 { return false; } result = result * 10 + cast(usize, value - 48); cursor = cursor + 1; }
    return true;
}

text sh39_cc_authority_digest(text name) {
    if name == "test_module_coff_set" { return "06b886ba23e719bfb801111e8935a6bd707d65182eb253c0e7911eb872344456"; }
    if name == "test_coff_relocation_targets" { return "a6a60352701e9436f48940c0f5d43cb6d950ee0830620f728803c98845ef44b4"; }
    if name == "test_coff_bounded_reader" { return "8e9f87a494b63c18145a3a966ea7b0b50af581bcd62b8c9f3547504e21ca1b18"; }
    if name == "test_native_object_cache_retry" { return "49596d625494452a02e6aa327160755447737c5f0831f057b174902e41c79b84"; }
    if name == "test_coff_hash_fallback" { return "b57c7bda32478050552bc2ad9176f336e96edcce5d6847f3fa5a93792b2ac3f7"; }
    if name == "test_cache_file_hash" { return "21572aa934ad98d8266144bba1fb76ffab84b74f201db40f547944e2c55881eb"; }
    if name == "test_native_object_cache" { return "1fd02ddbbfeccb37d2c31f48bf12deb348c49df70a0e0fd636ab76295f99e0c6"; }
    if name == "verify_sh27_hash_context" { return "2afc1c7f880f7b1cbb369fdf5bc792cb2359ceb6b003b249e998897dd81f423c"; }
    if name == "test_native_frontend_edges" { return "595497f53411cd7b127946b94ddb5cbb1eefd5132d7d281f349c670340e03274"; }
    if name == "test_frontend_publication" { return "91e0d16b7679b5857378485e22f3c7a5fa4d6b443fb69a70331587971858eda6"; }
    return "";
}

unsafe bool sh39_cc_authority(ref Sh39ContentGate gate, text name) {
    text expected = sh39_cc_authority_digest(name); DBuffer actual = d_buffer_create(65);
    text filename = sh39_resources_join(gate.root, text.concat("compiler/selfhost/", text.concat(name, ".py")));
    bool valid = expected != "" && sh39_cc_hash(filename, 1048576, actual) && d_buffer_text(actual) == expected;
    if gate.assertions != 0 { d_put(gate.observations, ","); }
    d_put(gate.observations, "{\"assertion\":\"retained legacy authority bound as data only, never executed\",\"path\":"); cli_json_text(gate.observations, filename);
    d_put(gate.observations, ",\"sha256\":"); cli_json_text(gate.observations, d_buffer_text(actual)); d_put(gate.observations, ",\"passed\":"); native_put_bool(gate.observations, valid); d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1; if !valid { gate.failures = gate.failures + 1; } d_buffer_destroy(actual); return valid;
}
