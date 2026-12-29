import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39CacheHashWorker { usize function; text directory; bool available; usize calls; }

unsafe bool sh39_cc_hash_query(ref Sh39CacheHashWorker worker, text filename, usize limit, bool succeeds) {
    byte[32] digest = {165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165}; usize index = 0;
    usize path_address = memory.load_usize(reinterpret(ptr byte, &filename));
    usize result = sh39_content_gate_call(worker.function, 4, path_address, text.byte_length(filename), limit, sh28_platform_word(reinterpret(ptr byte, &digest)), 0, 0);
    bool expected = worker.available && succeeds; bool valid = result == 0; if expected { valid = result == 1; }
    if result == 1 {
        DBuffer hash = d_buffer_create(65); valid = valid && sh39_cc_hash(filename, 33554432, hash); index = 0;
        while valid && index < 32 {
            usize octet = lsp_hex_value(byte_at_or_zero(d_buffer_text(hash), index * 2)) * 16 + lsp_hex_value(byte_at_or_zero(d_buffer_text(hash), index * 2 + 1));
            valid = cast(usize, cast(u8, digest[index])) == octet; index = index + 1;
        }
        d_buffer_destroy(hash);
    } else { index = 0; while index < 32 { if digest[index] != cast(byte, 165) { valid = false; } index = index + 1; } }
    worker.calls = worker.calls + 1; return valid;
}

unsafe usize sh39_cc_handle_count(usize kernel) {
    usize current = sh39_content_gate_export(kernel, "GetCurrentProcess"); usize count_api = sh39_content_gate_export(kernel, "GetProcessHandleCount");
    u32 count = 0; usize process = sh39_content_gate_call(current, 0, 0, 0, 0, 0, 0, 0);
    if count_api == 0 || sh39_content_gate_call(count_api, 2, process, sh28_platform_word(reinterpret(ptr byte, &count)), 0, 0, 0, 0) == 0 { return ~cast(usize, 0); }
    return cast(usize, count);
}

unsafe i32 sh39_compiler_cache_hash_worker(text dll, text directory, bool available) {
    DBuffer identity = d_buffer_create(65); bool accepted_image = sh39_cc_image_hash(dll, identity); d_buffer_destroy(identity); if !accepted_image { return 1; }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 1; } scope sh28_platform_library_close(kernel);
    ptr byte wide = sh28_platform_utf16(dll); if wide == null { return 1; }
    usize loader = sh39_content_gate_export(kernel, "LoadLibraryExW"); usize release = sh39_content_gate_export(kernel, "FreeLibrary");
    usize library = sh39_content_gate_call(loader, 3, sh28_platform_word(wide), 0, 2304, 0, 0, 0); memory.free(wide);
    if library == 0 || release == 0 { return 1; } scope sh39_resources_find_close(release, library);
    usize function = sh39_content_gate_export(library, "hash_file"); if function == 0 { return 1; }
    Sh39CacheHashWorker worker = Sh39CacheHashWorker{function = function, directory = directory, available = available, calls = 0};
    bool warm = sh39_cc_hash_query(worker, sh39_resources_join(directory, "small.bin"), 33554432, true); usize before = sh39_cc_handle_count(kernel);
    if !warm || before == ~cast(usize, 0) { return 1; }
    text[10] names = {"empty.bin", "small.bin", "unicode-é-Ж.bin", "missing.bin", "small.bin", "small.bin", "limit.bin", "oversize.bin", "oversize.bin", "small.bin"};
    usize[10] limits = {33554432, 33554432, 33554432, 33554432, 62, 63, 33554432, 33554432, 67108864, 0};
    bool[10] succeeds = {false, true, true, false, false, true, true, false, false, false}; usize index = 0; bool valid = true;
    while index < 10 { bool query = sh39_cc_hash_query(worker, sh39_resources_join(directory, names[index]), limits[index], succeeds[index]); valid = valid && query; index = index + 1; }
    bool directory_rejected = sh39_cc_hash_query(worker, directory, 33554432, false); valid = valid && directory_rejected;
    index = 0; while index < 256 {
        text name = "missing.bin"; bool found = false; if index % 2 == 0 { name = "small.bin"; found = true; }
        bool query = sh39_cc_hash_query(worker, sh39_resources_join(directory, name), 33554432, found); valid = valid && query; index = index + 1;
    }
    ptr byte writer_path = sh28_platform_utf16(sh39_resources_join(directory, "small.bin")); if writer_path == null { return 1; }
    usize writer = sh39_capture_open(writer_path, 1073741824, 7, null, 3, 128, 0); memory.free(writer_path);
    if writer == ~cast(usize, 0) { return 1; }
    bool locked = sh39_cc_hash_query(worker, sh39_resources_join(directory, "small.bin"), 33554432, false); bool closed = sh39_capture_close(writer) != 0;
    usize after = sh39_cc_handle_count(kernel); valid = valid && locked && closed && before == after && worker.calls == 269;
    if !valid { return 1; }
    io.print("{\"passed\":true,\"calls\":269,\"handles_before\":"); DBuffer result = d_buffer_create(256); d_put_usize(result, before); d_put(result, ",\"handles_after\":"); d_put_usize(result, after);
    d_put(result, ",\"mapping_api_available\":"); native_put_bool(result, available); d_put(result, "}\n"); io.print(d_buffer_text(result)); d_buffer_destroy(result); return 0;
}

text sh39_cc_hash_source() {
    return "import system.text;\nunsafe bool cli_cache_file_sha256_runtime(text path, usize limit, ptr byte digest) {\n    return false;\n}\nexport unsafe i32 hash_file(ptr byte path, usize length, usize limit, ptr byte digest) {\n    if cli_cache_file_sha256_runtime(text.from_utf8(path, length), limit, digest) { return 1; }\n    return 0;\n}\ni32 main() { return 0; }\n";
}

unsafe bool sh39_cc_hash_files(text directory) {
    DBuffer bytes = d_buffer_create(8192); bool valid = bytes.data != null;
    status empty = file.write_bytes(sh39_resources_join(directory, "empty.bin"), bytes.data, 0); valid = valid && empty.ok;
    usize index = 0; while index < 63 { d_put_byte(bytes, cast(u8, index)); index = index + 1; }
    status small = file.write_bytes(sh39_resources_join(directory, "small.bin"), bytes.data, bytes.length); valid = valid && small.ok;
    bytes.length = 0; index = 0; while index < 8192 { d_put_byte(bytes, cast(u8, index % 256)); index = index + 1; }
    status unicode = file.write_bytes(sh39_resources_join(directory, "unicode-é-Ж.bin"), bytes.data, bytes.length); valid = valid && unicode.ok; d_buffer_destroy(bytes);
    ptr byte wide = sh28_platform_utf16(sh39_resources_join(directory, "limit.bin")); if wide == null { return false; }
    usize handle = sh39_capture_open(wide, 1073741824, 0, null, 1, 128, 0); memory.free(wide); if handle == ~cast(usize, 0) { return false; }
    ptr byte block = memory.alloc(65536); if block == null { sh39_capture_close(handle); return false; }
    usize ordinal = 0; while valid && ordinal < 512 {
        index = 0; while index < 65536 { *(block + index) = cast(byte, ordinal % 251); index = index + 1; }
        u32 written = 0; valid = sh39_capture_write(handle, block, 65536, &written, null) != 0 && written == 65536; ordinal = ordinal + 1;
    }
    memory.free(block); bool closed = sh39_capture_close(handle) != 0;
    return valid && closed && ordinal == 512 && sh39_cc_sized_file(sh39_resources_join(directory, "oversize.bin"), 33554433);
}

unsafe bool sh39_cc_hash_probe(ref Sh39ContentGate gate, text compiler, text label, bool available) {
    DBuffer filename = d_buffer_create(1024); d_put(filename, label); d_put(filename, ".dll"); text library = sh39_resources_join(gate.output, d_buffer_text(filename));
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, compiler); d_put(command, " artifact --kind=dll --dll-name=file-hash.dll");
    sh39_content_gate_named(command, "--project=", sh39_resources_join(gate.output, "hash.project.json")); sh39_content_gate_named(command, "--output=", library);
    bool built = sh39_cc_execute(gate, command, 0, 120000, "", false); command.length = 0; native_put_quoted(command, process.executable_path()); d_put(command, " tool compiler-cache-hash-worker");
    sh39_content_gate_argument(command, library); sh39_content_gate_argument(command, gate.output); text mode = "unavailable"; if available { mode = "available"; } sh39_content_gate_argument(command, mode);
    DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576);
    bool ran = built && sh39_cc_run(gate, command, 0, 120000, 268435456, stdout, stderr);
    text result = d_buffer_text(stdout); bool reported = ran && stderr.length == 0 && sh39_json_valid(result);
    bool checked = reported && sh39_json_field(result, "passed") == "true" && sh39_json_field(result, "calls") == "269" &&
        sh39_json_field(result, "handles_before") != "" && sh39_json_field(result, "handles_before") == sh39_json_field(result, "handles_after") && sh39_json_field(result, "mapping_api_available") == "false";
    if available { checked = reported && sh39_json_field(result, "passed") == "true" && sh39_json_field(result, "calls") == "269" && sh39_json_field(result, "handles_before") != "" && sh39_json_field(result, "handles_before") == sh39_json_field(result, "handles_after") && sh39_json_field(result, "mapping_api_available") == "true"; }
    sh39_content_gate_assert(gate, checked, "native DLL worker completes all 269 success/failure/sentinel/hash/Unicode/locked-writer queries with exact handle balance");
    d_buffer_destroy(filename); d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr); return checked;
}

unsafe bool sh39_cc_hash_prepare(ref Sh39ContentGate gate) {
    bool prepared = sh39_content_gate_write(sh39_resources_join(gate.output, "hash.p"), sh39_cc_hash_source()) &&
        sh39_content_gate_write(sh39_resources_join(gate.output, "hash.project.json"), "{\"name\":\"file-hash\",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"file_hash\":[\"hash.p\"]}}\n") && sh39_cc_hash_files(gate.output);
    sh39_content_gate_assert(gate, prepared, "exact empty/63-byte/Unicode/32MiB patterned/oversize file-hash fixtures authored natively");
    return prepared;
}

unsafe bool sh39_cc_filehash(ref Sh39ContentGate gate, text source_project) {
    if !sh39_cc_hash_prepare(gate) || !sh39_cc_hash_probe(gate, gate.compiler, "mapped", true) { return false; }
    text directory = sh39_resources_join(gate.output, "compiler-input"); DBuffer project = d_buffer_create(2097152); usize source_count = 0;
    bool copied = sh39_cc_snapshot(gate, source_project, directory, project, source_count); d_buffer_destroy(project);
    text runtime_path = sh39_resources_join(directory, "source/backend_native_cache.p"); DBuffer raw = d_buffer_create(1048576); DBuffer runtime = d_buffer_create(1048576);
    copied = copied && sh39_content_gate_read(runtime_path, 1048576, raw) && sh39_resources_normalize(raw, runtime); d_buffer_destroy(raw);
    text[3] apis = {"CreateFileMappingW", "MapViewOfFile", "UnmapViewOfFile"}; usize index = 0; bool all = copied;
    while all && index < 3 {
        DBuffer old = d_buffer_create(256); DBuffer replacement = d_buffer_create(256); DBuffer changed = d_buffer_create(2097152);
        d_put(old, "\""); d_put(old, apis[index]); d_put(old, "\""); d_put(replacement, "\"OpenC_Missing_"); d_put(replacement, apis[index]); d_put(replacement, "\"");
        bool fault = sh39_cc_replace(d_buffer_text(runtime), d_buffer_text(old), d_buffer_text(replacement), changed) && sh39_content_gate_write(runtime_path, d_buffer_text(changed));
        sh39_content_gate_assert(gate, fault, "exactly one optional file-mapping API anchor replaced for isolated fault closure");
        d_buffer_destroy(old); d_buffer_destroy(replacement); d_buffer_destroy(changed); DBuffer prefix = d_buffer_create(1024); d_put(prefix, apis[index]); d_put(prefix, "-");
        text compiler = ""; DBuffer fixed_hash = d_buffer_create(65); text project_path = sh39_resources_join(directory, "openc.project.json");
        bool closed = fault && sh39_cc_fault_chain(gate, project_path, d_buffer_text(prefix), false, compiler, fixed_hash);
        bool probed = closed && sh39_cc_hash_probe(gate, compiler, apis[index], false); d_put(prefix, "cached.exe"); text output = sh39_resources_join(gate.output, d_buffer_text(prefix));
        usize repeat = 0; DBuffer timings = d_buffer_create(2097152); bool cached = probed;
        while cached && repeat < 2 { DBuffer actual = d_buffer_create(65); timings.length = 0; cached = sh39_cc_compiler_build(gate, compiler, project_path, output, false, timings, actual) && d_buffer_text(actual) == d_buffer_text(fixed_hash); d_buffer_destroy(actual); repeat = repeat + 1; }
        DBuffer expected = d_buffer_create(32); d_put_usize(expected, source_count); text frontend = sh39_json_field(d_buffer_text(timings), "frontend_cache"); text objects = sh39_json_field(d_buffer_text(timings), "object_cache");
        bool hits = cached && repeat == 2 && sh39_json_field(frontend, "predeclare_hits") == d_buffer_text(expected) && sh39_json_field(frontend, "resolution_hits") == d_buffer_text(expected) && sh39_json_field(objects, "hits") == "32";
        sh39_content_gate_assert(gate, hits, "unavailable mapping API retains fixed-point cached images, all frontend hits and exactly 32 native object-cache hits");
        d_buffer_destroy(expected); d_buffer_destroy(prefix); d_buffer_destroy(fixed_hash); d_buffer_destroy(timings); all = all && hits; index = index + 1;
    }
    d_buffer_destroy(runtime); return all && index == 3;
}
