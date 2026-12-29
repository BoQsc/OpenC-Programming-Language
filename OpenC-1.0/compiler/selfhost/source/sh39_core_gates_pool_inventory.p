import system.text;
import system.memory;
import system.io;
import system.process;

unsafe usize sh39_native_pool_phase_address(usize index) { return 0; }

unsafe i32 sh39_core_pool_map_command() {
    if process.argument_count() != 2 { return 64; }
    usize base = 0; usize[1] arguments = {0};
    status loaded = sh39_host_call("GetModuleHandleW", reinterpret(ptr byte, &arguments), 1, base);
    if !loaded.ok || base == 0 { return 1; }
    DBuffer digest = d_buffer_create(65); DBuffer report = d_buffer_create(2048);
    bool valid = cli_workflow_sha256(process.executable_path(), digest);
    d_put(report, "{\"schema\":\"openc.sh39.native_worker_pool_map.v1\",\"compiler_sha256\":");
    cli_json_text(report, d_buffer_text(digest)); d_put(report, ",\"phases\":["); usize index = 0;
    while index < 5 && valid {
        usize address = sh39_native_pool_phase_address(index);
        if address < base || address - base > 4294967295 { valid = false; break; }
        if index != 0 { d_put_byte(report, 44); }
        d_put(report, "{\"name\":"); cli_json_text(report, sh39_core_pool_phase(index));
        d_put(report, ",\"rva\":"); d_put_usize(report, address - base); d_put_byte(report, 125); index = index + 1;
    }
    d_put(report, "]}\n"); valid = valid && index == 5 && report.ok;
    if valid { io.print(d_buffer_text(report)); }
    d_buffer_destroy(digest); d_buffer_destroy(report); if valid { return 0; } return 1;
}

unsafe usize sh39_core_pool_call_span(ref DBuffer image, usize offset, usize limit) {
    if offset > image.length || limit > image.length - offset || limit < 10 { return 0; }
    ptr byte code = image.data + offset;
    if *(code) != cast_unchecked(byte, cast(u8, 76)) || *(code + 1) != cast_unchecked(byte, cast(u8, 139)) { return 0; }
    usize tail = 0;
    if *(code + 2) == cast_unchecked(byte, cast(u8, 156)) && *(code + 3) == cast(byte, 36) && limit >= 11 && sh39_host_number(code, 4, 4) == 1472 { tail = 8; }
    if *(code + 2) == cast_unchecked(byte, cast(u8, 157)) {
        usize raw = sh39_host_number(code, 3, 4); i64 displacement = cast(i64, raw);
        if raw >= 2147483648 { displacement = displacement - 4294967296; }
        if displacement + cast(i64, x64_frame_slot_bias()) == 1472 { tail = 7; }
    }
    if tail == 0 || *(code + tail) != cast(byte, 65) || *(code + tail + 1) != cast_unchecked(byte, cast(u8, 255)) || *(code + tail + 2) != cast_unchecked(byte, cast(u8, 211)) { return 0; }
    return tail + 3;
}

unsafe bool sh39_core_pool_call_contract() {
    DBuffer stack = d_buffer_create(16); DBuffer based = d_buffer_create(16);
    bool valid = sh39_library_unhex("4c8b9c24c005000041ffd3", stack) && sh39_library_unhex("4c8b9d40ffffff41ffd3", based);
    valid = valid && sh39_core_pool_call_span(stack, 0, 11) == 11 && sh39_core_pool_call_span(based, 0, 10) == 10 &&
        sh39_core_pool_call_span(stack, 0, 10) == 0 && sh39_core_pool_call_span(based, 0, 9) == 0;
    *(stack.data + 4) = cast(byte, 193); valid = valid && sh39_core_pool_call_span(stack, 0, 11) == 0; *(stack.data + 4) = cast(byte, 192);
    *(based.data + 3) = cast(byte, 65); valid = valid && sh39_core_pool_call_span(based, 0, 10) == 0; *(based.data + 3) = cast(byte, 64);
    *(based.data + 9) = cast(byte, 210); valid = valid && sh39_core_pool_call_span(based, 0, 10) == 0;
    *(stack.data) = cast(byte, 72); valid = valid && sh39_core_pool_call_span(stack, 0, 11) == 0;
    d_buffer_destroy(stack); d_buffer_destroy(based); return valid;
}

text sh39_core_pool_phase(usize index) {
    text[5] names = {"resolution_parse_sources_parallel", "flow_validate_project_parallel", "c_emit_native_sources_chunked", "native_object_cache_write_image", "native_frontend_begin_identity"}; if index < 5 { return names[index]; } return "";
}

unsafe bool sh39_core_pool_identifier(u8 value) { return sh39_platform_word_byte(value) && !(value >= 48 && value <= 57); }

unsafe usize sh39_core_pool_names(text source, ref DBuffer names, usize ordinal, ptr byte phases, ref usize console_offset) {
    usize cursor = 0;
    while cursor < text.byte_length(source) {
        usize start = cursor; while cursor < text.byte_length(source) && byte_at_or_zero(source, cursor) != 10 { cursor = cursor + 1; } usize end = cursor; cursor = cursor + 1;
        usize at = start; if starts_with_ascii(source, at, "unsafe ") { at = at + 7; }
        text[3] words = {"", "", ""}; usize count = 0;
        while at < end && count < 3 {
            if !sh39_core_pool_identifier(byte_at_or_zero(source, at)) { break; } usize word_start = at; while at < end && sh39_platform_word_byte(byte_at_or_zero(source, at)) { at = at + 1; }
            words[count] = sh39_library_slice(source, word_start, at - word_start); count = count + 1;
            while at < end && (byte_at_or_zero(source, at) == 32 || byte_at_or_zero(source, at) == 9) { at = at + 1; }
            if byte_at_or_zero(source, at) == 40 { break; }
        }
        if (count == 2 || count == 3) && byte_at_or_zero(source, at) == 40 {
            text name = words[count - 1]; usize phase = 0;
            while phase < 5 { if name == sh39_core_pool_phase(phase) { if memory.load_usize(phases + phase * 8) != ~cast(usize, 0) { names.ok = false; } memory.store_usize(phases + phase * 8, ordinal); } phase = phase + 1; }
            d_put(names, name); d_put_byte(names, 0); ordinal = ordinal + 1;
        }
        text prefix = "pe32_put_u32(pdata, layout.text_rva + "; usize line_at = start; while line_at < end && byte_at_or_zero(source, line_at) == 32 { line_at = line_at + 1; }
        if starts_with_ascii(source, line_at, prefix) {
            usize number = line_at + text.byte_length(prefix); usize number_end = number; while number_end < end && byte_at_or_zero(source, number_end) >= 48 && byte_at_or_zero(source, number_end) <= 57 { number_end = number_end + 1; }
            if number_end > number && starts_with_ascii(source, number_end, ");") { if console_offset != ~cast(usize, 0) { names.ok = false; } console_offset = native_parse_usize(sh39_library_slice(source, number, number_end - number)); }
        }
    }
    return ordinal;
}

unsafe bool sh39_core_pool_map(text compiler, text source_project, ref DBuffer image_bytes, ref Sh39PlatformPe image, ptr byte sites, ref Sh39CoreRun run) {
    DBuffer project = sh39_library_read(source_project, 262144); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    bool bound = project.ok && sh39_library_hash_input(source_project, 262144, run.bindings); text modules = sh39_library_raw(d_buffer_text(project), "modules"); text files = sh39_library_raw(modules, "openc.selfhost.main");
    JsonState state = JsonState{cursor = 0, failed = false}; DBuffer names = d_buffer_create(1048576); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize[5] phases = {~cast(usize, 0), ~cast(usize, 0), ~cast(usize, 0), ~cast(usize, 0), ~cast(usize, 0)}; usize ordinal = 0; usize console_offset = ~cast(usize, 0);
    while !state.failed {
        text raw = sh39_library_next(files, state); if raw == "" { break; } text input = sh39_core_resolve(sh39_core_parent(source_project), sh39_library_decode(raw));
        DBuffer source = sh39_library_read(input, 16777216); bound = source.ok && sh39_library_hash_input(input, 16777216, run.bindings) && bound;
        ordinal = sh39_core_pool_names(d_buffer_text(source), names, ordinal, reinterpret(ptr byte, &phases), console_offset); d_buffer_destroy(source);
    }
    usize pdata = sh39_platform_section(image_bytes, image, ".pdata"); usize code = sh39_platform_section(image_bytes, image, ".text");
    usize rows = sh39_platform_number(image_bytes, pdata + 8, 4) / 12; usize pdata_rva = sh39_platform_number(image_bytes, pdata + 12, 4);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool native-worker-pool-map");
    Sh39Capture captured = sh39_capture_create(65536);
    bool queried = sh39_core_run(command, run.output, 30000, 268435456, 67108864, 65536, captured, run.observations) && captured.exit_code == 0 && captured.errors.length == 0;
    DBuffer digest = d_buffer_create(65); module_cache_digest(image_bytes.data, image_bytes.length, digest);
    text metadata = d_buffer_text(captured.output); text entries = sh39_json_field(metadata, "phases");
    bool metadata_valid = queried && sh39_json_valid(metadata) && sh39_json_field(metadata, "schema") == "\"openc.sh39.native_worker_pool_map.v1\"" &&
        sh39_qualification_text_field(metadata, "compiler_sha256", d_buffer_text(digest)) && sh39_qualification_array_count(entries) == 5;
    bool mapped = bound && !state.failed && image.valid && pdata != image_bytes.length && code != image_bytes.length && rows != 0 && sh39_platform_number(image_bytes, pdata + 8, 4) % 12 == 0 && names.ok && metadata_valid && sh39_core_pool_call_contract();
    usize previous = 0; usize index = 0;
    while mapped && index < rows {
        usize row = sh39_platform_rva(image_bytes, image, pdata_rva + index * 12, 12); usize begin = sh39_platform_number(image_bytes, row, 4); usize end = sh39_platform_number(image_bytes, row + 4, 4);
        if row == image_bytes.length || begin >= end || (index != 0 && begin < previous) { mapped = false; } previous = end; index = index + 1;
    }
    usize[5] expected = {3, 4, 10, 2, 1}; usize slot = 0; index = 0; JsonState selected = JsonState{cursor = 0, failed = false};
    while mapped && index < 5 {
        if phases[index] == ~cast(usize, 0) { mapped = false; break; }
        text entry = sh39_scripting_next(entries, selected); usize rva = sh39_json_integer(entry, "rva");
        if entry == "" || !sh39_qualification_text_field(entry, "name", sh39_core_pool_phase(index)) { mapped = false; break; }
        usize row = image_bytes.length; usize candidate = 0;
        while candidate < rows {
            usize current = sh39_platform_rva(image_bytes, image, pdata_rva + candidate * 12, 12);
            if current != image_bytes.length && sh39_platform_number(image_bytes, current, 4) == rva { row = current; break; } candidate = candidate + 1;
        }
        usize begin = sh39_platform_number(image_bytes, row, 4); usize end = sh39_platform_number(image_bytes, row + 4, 4); usize code_rva = sh39_platform_number(image_bytes, code + 12, 4); usize code_size = sh39_platform_number(image_bytes, code + 16, 4);
        if row == image_bytes.length || begin < code_rva || end > code_rva + code_size { mapped = false; break; }
        usize at = sh39_platform_rva(image_bytes, image, begin, end - begin); if at == image_bytes.length { mapped = false; break; }
        usize found = 0; usize cursor = 0;
        while cursor < end - begin {
            usize span = sh39_core_pool_call_span(image_bytes, at + cursor, end - begin - cursor);
            if span == 0 { cursor = cursor + 1; continue; }
            if found >= expected[index] || slot >= 20 { mapped = false; break; } memory.store_usize(sites + slot * 8, at + cursor); slot = slot + 1; found = found + 1; cursor = cursor + span;
        }
        if found != expected[index] { mapped = false; } index = index + 1;
    }
    mapped = mapped && !selected.failed && sh39_scripting_next(entries, selected) == "";
    sh39_platform_check(run.checks, "exact_compiler_source_function_and_unwind_map", mapped);
    d_buffer_destroy(command); d_buffer_destroy(digest); sh39_capture_destroy_owner(reinterpret(ptr byte, &captured));
    sh39_platform_check(run.checks, "all_exact_3_4_10_2_1_creation_sites", mapped && slot == 20); return mapped && slot == 20;
}

unsafe bool sh39_core_pool_fixture(text directory, usize profile, bool invalid, ref Sh39CoreRun run) {
    bool prepared = sh39_library_mkdir(directory); usize count = 4; usize padding = 50000; if profile == 1 { count = 32; padding = 33000; }
    DBuffer project = d_buffer_create(8192); d_put(project, "{\"name\":\"pool-fault-oracle\",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"pool.oracle\":["); usize index = 0;
    while index < count {
        DBuffer source = d_buffer_create(padding + 4096);
        if index == 0 { d_put(source, "import system.io;\nstruct Pair { i32 value; i32 spare; }\nunsafe i32 main() { Pair value = Pair{ value = 10, spare = 0 }; if read0(value) + read1(value) + read2(value) + read3(value) != 46 { return 1; } io.println(\"pool-ok\"); return 0; }\n"); }
        d_put(source, "unsafe i32 read"); d_put_usize(source, index); d_put(source, "(ref Pair value) { return value.value + "); if invalid && index == count - 1 { d_put(source, "true"); } else { d_put_usize(source, index); } d_put(source, "; }\n//");
        usize fill = 0; while fill < padding { d_put_byte(source, 120); fill = fill + 1; } d_put_byte(source, 10);
        DBuffer filename = d_buffer_create(64); d_put(filename, "source"); d_put_usize(filename, index); d_put(filename, ".p"); text path = sh39_library_join(directory, d_buffer_text(filename));
        prepared = sh39_library_write(path, source) && sh39_library_hash_input(path, 131072, run.bindings) && prepared;
        if index != 0 { d_put_byte(project, 44); } sh39_library_json(project, d_buffer_text(filename)); d_buffer_destroy(filename); d_buffer_destroy(source); index = index + 1;
    }
    d_put(project, "]},\"output_directory\":\"build\"}"); text manifest = sh39_library_join(directory, "openc.project.json"); prepared = sh39_library_write(manifest, project) && sh39_library_hash_input(manifest, 131072, run.bindings) && prepared; d_buffer_destroy(project); return prepared;
}

text sh39_core_pool_api(usize index) { text[4] names = {"CreateThreadpoolWork", "SubmitThreadpoolWork", "WaitForThreadpoolWorkCallbacks", "CloseThreadpoolWork"}; if index < 4 { return names[index]; } return ""; }

usize sh39_core_pool_site(usize variant) {
    if variant >= 8 && variant <= 14 { return variant - 8; }
    if variant >= 15 && variant <= 17 { return variant - 1; }
    if variant == 18 { return 9; }
    if variant >= 19 && variant <= 22 { return variant - 9; }
    if variant >= 23 && variant <= 24 { return variant - 16; }
    if variant >= 25 && variant <= 27 { return variant - 8; } return 20;
}

text sh39_core_pool_group(usize variant) {
    if variant < 8 { if variant % 2 == 0 { return "missing-"; } return "missing-cold-"; }
    if variant <= 10 { return "parse-create-"; } if variant == 11 { return "flow-two-create-"; } if variant <= 14 { return "flow-four-create-"; }
    if variant <= 17 { return "native-four-create-"; } if variant == 18 { return "native-two-create-"; } if variant <= 22 { return "native-cold-four-create-"; }
    if variant <= 24 { return "native-cold-two-create-"; } if variant <= 26 { return "publication-create-"; } return "identity-create-";
}

usize sh39_core_pool_ordinal(usize variant) {
    if variant <= 10 { return variant - 7; } if variant == 11 || variant == 18 || variant == 27 { return 1; }
    if variant <= 14 { return variant - 11; } if variant <= 17 { return variant - 14; } if variant <= 22 { return variant - 18; }
    if variant <= 24 { return variant - 22; } return variant - 24;
}

bool sh39_core_pool_cached(usize variant) { return (variant < 8 && variant % 2 == 1) || variant >= 19; }
