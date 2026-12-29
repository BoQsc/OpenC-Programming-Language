import system.file;
import system.memory;
import system.path;
import system.text;

struct Sh39DirectoryApi {
    usize library;
    usize first;
    usize next;
    usize close;
    usize error;
}

unsafe bool sh39_directory_api(ref Sh39DirectoryApi api) {
    usize library;
    status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return false; }
    api.library = library;
    usize address;
    status found = sh28_platform_symbol(library, "FindFirstFileW", out address);
    if !found.ok { return false; } api.first = address;
    usize next_address;
    status next_found = sh28_platform_symbol(library, "FindNextFileW", out next_address);
    if !next_found.ok { return false; } api.next = next_address;
    usize close_address;
    status close_found = sh28_platform_symbol(library, "FindClose", out close_address);
    if !close_found.ok { return false; } api.close = close_address;
    usize error_address;
    status error_found = sh28_platform_symbol(library, "GetLastError", out error_address);
    if !error_found.ok { return false; } api.error = error_address;
    return true;
}

unsafe bool sh39_wide_name(ptr byte data, ref DBuffer name) {
    usize index = 0;
    while index < 260 {
        usize scalar = cast(usize, cast(u8, *(data + 44 + index * 2))) |
            (cast(usize, cast(u8, *(data + 45 + index * 2))) << 8);
        if scalar == 0 { return name.ok; }
        index = index + 1;
        if scalar >= 55296 && scalar <= 56319 {
            if index >= 260 { return false; }
            usize low = cast(usize, cast(u8, *(data + 44 + index * 2))) |
                (cast(usize, cast(u8, *(data + 45 + index * 2))) << 8);
            if low < 56320 || low > 57343 { return false; }
            scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
            index = index + 1;
        } else if scalar >= 56320 && scalar <= 57343 { return false; }
        sh28_platform_put_scalar(name, scalar);
    }
    return false;
}

unsafe bool sh39_freeze_excluded(text relative, text name, bool directory) {
    if directory {
        return name == ".git" || name == "build-output" || name == ".dub" ||
            name == "__pycache__" || name == ".pytest_cache" ||
            relative == "build/generated" ||
            (cli_has_prefix(relative, "programs/") && name == "build");
    }
    return cli_release_has_suffix(name, ".exe") || cli_release_has_suffix(name, ".dll") ||
        cli_release_has_suffix(name, ".pdb") || cli_release_has_suffix(name, ".lib") ||
        cli_release_has_suffix(name, ".obj") || cli_release_has_suffix(name, ".exp") ||
        cli_release_has_suffix(name, ".pyc") || cli_release_has_suffix(name, ".pyo") ||
        relative == "build/fixture_main.d" || relative == "build/openc-build-record.json" ||
        relative == "build/test-report.json";
}

unsafe bool sh39_inventory_walk(text root, text relative, usize depth, ref Sh39DirectoryApi api, ref DBuffer names) {
    if depth > 64 { return false; }
    text directory = root;
    if relative != "" { directory = sh39_workflow_join(root, relative); }
    text pattern_path = sh39_workflow_join(directory, "*");
    ptr byte pattern = sh28_platform_utf16(pattern_path);
    sh28_platform_release_text(pattern_path);
    sh39_workflow_release_owned(directory, relative != "");
    if pattern == null { return false; }
    scope memory.free(pattern);
    ptr byte data = memory.alloc(592);
    ptr byte arguments = memory.alloc(16);
    if data == null || arguments == null { memory.free(data); memory.free(arguments); return false; }
    scope memory.free(data);
    scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(pattern));
    write_usize(arguments, 8, sh28_platform_word(data));
    usize handle = sh28_platform_call(api.first, arguments, 2);
    if handle == ~cast(usize, 0) { return false; }
    bool passed = true;
    bool more = true;
    while passed && more {
        DBuffer name = d_buffer_create(1041);
        passed = sh39_wide_name(data, name);
        text basename = d_buffer_text(name);
        if passed && basename != "." && basename != ".." {
            DBuffer joined = d_buffer_create(text.byte_length(relative) + name.length + 2);
            if relative != "" { d_put(joined, relative); d_put(joined, "/"); }
            d_put(joined, basename);
            text child = d_buffer_text(joined);
            usize attributes = memory.load_usize(data) & 4294967295;
            bool is_directory = (attributes & 16) != 0;
            if !sh39_freeze_excluded(child, basename, is_directory) {
                passed = joined.ok && sh39_relative_safe(child) && (attributes & 1024) == 0;
                if passed {
                    if is_directory { passed = sh39_inventory_walk(root, child, depth + 1, api, names); }
                    else { d_put(names, child); d_put(names, "\n"); passed = names.ok; }
                }
            }
            d_buffer_destroy(joined);
        }
        d_buffer_destroy(name);
        write_usize(arguments, 0, handle);
        write_usize(arguments, 8, sh28_platform_word(data));
        more = sh28_platform_call(api.next, arguments, 2) != 0;
        if !more && sh28_platform_call(api.error, null, 0) != 18 { passed = false; }
    }
    write_usize(arguments, 0, handle);
    if sh28_platform_call(api.close, arguments, 1) == 0 { passed = false; }
    return passed;
}

unsafe bool sh39_source_inventory(text root, ref DBuffer output) {
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { return false; }
    scope sh28_platform_library_close(api.library);
    DBuffer names = d_buffer_create(4194304);
    bool walked = sh39_inventory_walk(root, "", 0, api, names);
    if !walked { d_buffer_destroy(names); return false; }
    text source = d_buffer_text(names);
    ptr byte records = memory.alloc(65536 * record_stride());
    if records == null { d_buffer_destroy(names); return false; }
    PackedBuffer entries = PackedBuffer{length = 0, capacity = 65536};
    NativeCursor cursor = NativeCursor{value = 0};
    bool passed = true;
    while cursor.value < names.length && passed {
        TextSpan line = native_next_line(source, cursor);
        if entries.length >= entries.capacity || line.length == 0 { passed = false; }
        else { project_record_source(records, entries, line); }
    }
    if passed { project_sort_modules(source, records, entries); }
    d_put(output, "{\"schema\":\"openc.sh39.frozen_source.v1\",\"scope\":\"checkout raw files; explicit generated-output exclusions; no git required\",\"inputs\":[");
    usize index = 0;
    while passed && index < entries.length {
        text relative = project_slice(source, read_record_field(records, index, 0), read_record_field(records, index, 1));
        ptr byte data;
        usize length;
        text input_path = sh39_workflow_join(root, relative);
        status loaded = file.read_bytes_raw(input_path, out data, out length);
        if !loaded.ok { sh28_platform_release_text(input_path); memory.free(records); d_buffer_destroy(names); return false; }
        sh28_platform_release_text(input_path);
        {
            DBuffer hash = d_buffer_create(65);
            winmd_sha256_hex(data, length, hash);
            memory.free(data);
            if index != 0 { d_put(output, ","); }
            d_put(output, "{\"path\":"); cli_json_text(output, relative);
            d_put(output, ",\"bytes\":"); d_put_usize(output, length);
            d_put(output, ",\"sha256\":"); cli_json_text(output, d_buffer_text(hash));
            d_put(output, "}");
            passed = hash.ok && output.ok;
            d_buffer_destroy(hash);
        }
        index = index + 1;
    }
    d_put(output, "]}");
    memory.free(records);
    d_buffer_destroy(names);
    return passed && output.ok && entries.length != 0;
}

unsafe bool sh39_frozen_matches(text root, text filename) {
    text expected;
    status loaded = file.read_text(filename, out expected);
    if !loaded.ok { return false; }
    DBuffer actual = d_buffer_create(8388608);
    bool passed = sh39_source_inventory(root, actual) && d_buffer_text(actual) == expected;
    d_buffer_destroy(actual);
    sh28_platform_release_text(expected);
    return passed;
}

unsafe bool sh39_freeze_source(text root, text output) {
    DBuffer first = d_buffer_create(8388608);
    DBuffer second = d_buffer_create(8388608);
    bool passed = sh39_source_inventory(root, first) && sh39_source_inventory(root, second) &&
        d_buffer_text(first) == d_buffer_text(second) && sh39_write_new(output, d_buffer_text(first));
    d_buffer_destroy(first);
    d_buffer_destroy(second);
    return passed;
}
