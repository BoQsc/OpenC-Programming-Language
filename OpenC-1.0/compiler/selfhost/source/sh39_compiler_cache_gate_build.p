import system.file;
import system.memory;
import system.text;

struct Sh39CacheBuild { DBuffer timings; DBuffer hash; }
unsafe Sh39CacheBuild sh39_cc_build_result() { return Sh39CacheBuild{timings = d_buffer_create(2097152), hash = d_buffer_create(65)}; }
unsafe void sh39_cc_build_destroy(ptr byte owner) { ref Sh39CacheBuild result = *reinterpret(ptr Sh39CacheBuild, owner); d_buffer_destroy(result.timings); d_buffer_destroy(result.hash); }

unsafe bool sh39_cc_counter(ref Sh39CacheBuild result, text group, text name, text expected) {
    text value = d_buffer_text(result.timings); if group != "" { value = sh39_json_field(value, group); }
    return sh39_json_field(value, name) == expected;
}

unsafe bool sh39_cc_artifact(ref Sh39ContentGate gate, text tool, text project, text name, bool cached, usize partitions, text prefix, ref Sh39CacheBuild result) {
    result.timings.length = 0; result.hash.length = 0; DBuffer document = d_buffer_create(2097152); bool prepared = sh39_content_gate_read(project, 2097152, document);
    DBuffer filename = d_buffer_create(1024); d_put(filename, name); d_put(filename, ".exe"); text output = sh39_resources_join(gate.output, d_buffer_text(filename));
    filename.length = 0; d_put(filename, name); d_put(filename, ".json"); text timing = sh39_resources_join(gate.output, d_buffer_text(filename));
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, tool); d_put(command, " artifact --source-chunks=4");
    text kind = "exe"; if cached { kind = "cached-exe"; } sh39_content_gate_named(command, "--kind=", kind);
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", timing);
    text subsystem = sh39_decoded_field(d_buffer_text(document), "subsystem"); if subsystem == "" { subsystem = "console"; }
    sh39_content_gate_named(command, "--subsystem=", subsystem); text manifest = sh39_decoded_field(d_buffer_text(document), "windows_manifest");
    if manifest != "" { sh39_content_gate_named(command, "--manifest=", manifest); }
    if cached { DBuffer number = d_buffer_create(32); d_put_usize(number, partitions); sh39_content_gate_named(command, "--source-partitions=", d_buffer_text(number)); d_buffer_destroy(number); sh39_content_gate_named(command, "--cache-prefix=", prefix); }
    bool built = prepared && sh39_cc_execute(gate, command, 0, 120000, "", false) && sh39_cc_hash(output, 33554432, result.hash) && sh39_content_gate_read(timing, 2097152, result.timings);
    if gate.assertions != 0 { d_put(gate.observations, ","); } d_put(gate.observations, "{\"build\":"); cli_json_text(gate.observations, name);
    d_put(gate.observations, ",\"passed\":"); native_put_bool(gate.observations, built); d_put(gate.observations, ",\"sha256\":"); cli_json_text(gate.observations, d_buffer_text(result.hash));
    d_put(gate.observations, ",\"timings\":"); if result.timings.length != 0 { d_put(gate.observations, d_buffer_text(result.timings)); } else { d_put(gate.observations, "null"); } d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1; if !built { gate.failures = gate.failures + 1; }
    d_buffer_destroy(filename); d_buffer_destroy(document); d_buffer_destroy(command); return built;
}

unsafe bool sh39_cc_cache_expected(ref Sh39ContentGate gate, ref Sh39CacheBuild result, text hits, text misses, text hash) {
    bool valid = sh39_cc_counter(result, "object_cache", "hits", hits) && sh39_cc_counter(result, "object_cache", "misses", misses) && d_buffer_text(result.hash) == hash;
    sh39_content_gate_assert(gate, valid, "exact retained object-cache hit/miss counts and byte-identical complete output image"); return valid;
}

unsafe bool sh39_cc_file_map(text directory, ref DBuffer mapping) {
    DBuffer files = d_buffer_create(65536); DBuffer dirs = d_buffer_create(65536); bool valid = sh39_content_gate_listing(directory, files, dirs);
    Sh39ContentSet names = sh39_content_gate_set(); ptr byte owner = reinterpret(ptr byte, &names); scope sh39_content_gate_set_destroy(owner); usize cursor = 0;
    while valid && cursor < files.length { usize start = cursor; while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; } valid = sh39_content_gate_add(names, project_slice(d_buffer_text(files), start, cursor - start)); cursor = cursor + 1; }
    sh39_content_gate_set_sort(names); usize index = 0;
    while valid && index < names.count {
        text name = sh39_content_gate_set_at(names, index); DBuffer hash = d_buffer_create(65); valid = sh39_cc_hash(sh39_resources_join(directory, name), 33554432, hash);
        d_put(mapping, name); d_put_byte(mapping, 9); d_put(mapping, d_buffer_text(hash)); d_put_byte(mapping, 10); d_buffer_destroy(hash); index = index + 1;
    }
    d_buffer_destroy(files); d_buffer_destroy(dirs); return valid && mapping.ok;
}

unsafe bool sh39_cc_rehash_tail(ref DBuffer bytes) {
    if bytes.length < 64 { return false; } DBuffer digest = d_buffer_create(65); winmd_sha256_hex(bytes.data, bytes.length - 64, digest);
    bool valid = digest.ok && digest.length == 64; usize index = 0; while valid && index < 64 { *(bytes.data + bytes.length - 64 + index) = *(digest.data + index); index = index + 1; }
    d_buffer_destroy(digest); return valid;
}

unsafe bool sh39_cc_bundle_forge(ref DBuffer original, usize selected, ref DBuffer damaged, ref DBuffer output) {
    bool valid = original.length >= 4368; d_put_raw(output, original.data, 4368); usize partition = 0;
    while valid && partition < 32 {
        usize slot = 16 + partition * 136; usize offset = cli_zip_read_u32(original.data, original.length, slot + 128, valid); usize length = cli_zip_read_u32(original.data, original.length, slot + 132, valid);
        if !valid || offset > original.length || length > original.length - offset { return false; }
        ptr byte data = original.data + offset; if partition == selected { data = damaged.data; length = damaged.length; }
        DBuffer digest = d_buffer_create(65); winmd_sha256_hex(data, length, digest); valid = digest.ok && digest.length == 64;
        sh28_u32(output.data, slot + 128, output.length); sh28_u32(output.data, slot + 132, length); usize character = 0;
        while valid && character < 64 { *(output.data + slot + 64 + character) = *(digest.data + character); character = character + 1; }
        d_put_raw(output, data, length); d_buffer_destroy(digest); partition = partition + 1;
    }
    return valid && output.ok;
}

unsafe bool sh39_cc_preserve_times_write(text filename, ref DBuffer content) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; }
    usize handle = sh39_capture_open(wide, 384, 7, null, 3, 128, 0); memory.free(wide); if handle == ~cast(usize, 0) { return false; }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { sh39_capture_close(handle); return false; }
    scope sh28_platform_library_close(kernel); usize get_time = sh39_content_gate_export(kernel, "GetFileTime"); usize set_time = sh39_content_gate_export(kernel, "SetFileTime");
    usize[3] times = {0,0,0}; bool got = sh39_content_gate_call(get_time, 4, handle, sh28_platform_word(reinterpret(ptr byte, &times)), sh28_platform_word(reinterpret(ptr byte, &times) + 8), sh28_platform_word(reinterpret(ptr byte, &times) + 16), 0, 0) != 0;
    bool closed = sh39_capture_close(handle) != 0; if !got || !closed { return false; }
    status written = file.write_bytes(filename, content.data, content.length); wide = sh28_platform_utf16(filename); if wide == null || !written.ok { memory.free(wide); return false; }
    handle = sh39_capture_open(wide, 256, 7, null, 3, 128, 0); memory.free(wide); if handle == ~cast(usize, 0) { return false; }
    bool restored = sh39_content_gate_call(set_time, 4, handle, sh28_platform_word(reinterpret(ptr byte, &times)), sh28_platform_word(reinterpret(ptr byte, &times) + 8), sh28_platform_word(reinterpret(ptr byte, &times) + 16), 0, 0) != 0;
    return sh39_capture_close(handle) != 0 && restored;
}
