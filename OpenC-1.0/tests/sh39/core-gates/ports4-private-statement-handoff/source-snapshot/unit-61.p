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

unsafe usize sh39_inventory_attributes(text filename, ref Sh39DirectoryApi api) {
    ptr byte wide = sh28_platform_utf16(filename); ptr byte data = memory.alloc(592); ptr byte arguments = memory.alloc(16);
    if wide == null || data == null || arguments == null { memory.free(wide); memory.free(data); memory.free(arguments); return ~cast(usize, 0); }
    scope memory.free(wide); scope memory.free(data); scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(wide)); write_usize(arguments, 8, sh28_platform_word(data));
    usize handle = sh28_platform_call(api.first, arguments, 2);
    if handle == ~cast(usize, 0) {
        usize error = sh28_platform_call(api.error, null, 0); if error == 2 || error == 3 { return 0; } return ~cast(usize, 0);
    }
    usize attributes = sh28_read32(data, 0); write_usize(arguments, 0, handle);
    if sh28_platform_call(api.close, arguments, 1) == 0 { return ~cast(usize, 0); } return attributes;
}

unsafe bool sh39_repository_ci_inputs(text repository, ref Sh39DirectoryApi api, ref DBuffer names, ref bool present) {
    text workflow = sh39_workflow_join(repository, ".github/workflows/openc-sh39.yml");
    usize attributes = sh39_inventory_attributes(workflow, api); sh28_platform_release_text(workflow);
    if attributes == 0 { return true; }
    if attributes == ~cast(usize, 0) || (attributes & 1040) != 0 { return false; }
    text[2] parents = {".github", ".github/workflows"}; usize index = 0;
    while index < 2 {
        text parent = sh39_workflow_join(repository, parents[index]); usize flags = sh39_inventory_attributes(parent, api); sh28_platform_release_text(parent);
        if flags == ~cast(usize, 0) || (flags & 16) == 0 || (flags & 1024) != 0 { return false; } index = index + 1;
    }
    present = true; d_put(names, ".github/workflows/openc-sh39.yml\n");
    text bootstrap = sh39_workflow_join(repository, ".github/bootstrap"); usize bootstrap_flags = sh39_inventory_attributes(bootstrap, api); sh28_platform_release_text(bootstrap);
    if bootstrap_flags == 0 { return names.ok; }
    if bootstrap_flags == ~cast(usize, 0) || (bootstrap_flags & 16) == 0 || (bootstrap_flags & 1024) != 0 { return false; }
    return sh39_inventory_walk(repository, ".github/bootstrap", 0, api, names) && names.ok;
}

unsafe bool sh39_inventory_emit(text root, text input_root, text source, ref usize total, ref DBuffer output) {
    ptr byte records = memory.alloc(65536 * record_stride());
    if records == null { return false; }
    PackedBuffer entries = PackedBuffer{length = 0, capacity = 65536};
    NativeCursor cursor = NativeCursor{value = 0};
    bool passed = true;
    while cursor.value < text.byte_length(source) && passed {
        TextSpan line = native_next_line(source, cursor);
        if entries.length >= entries.capacity || line.length == 0 { passed = false; }
        else { project_record_source(records, entries, line); }
    }
    if passed { project_sort_modules(source, records, entries); }
    usize index = 0;
    while passed && index < entries.length {
        text relative = project_slice(source, read_record_field(records, index, 0), read_record_field(records, index, 1));
        ptr byte data;
        usize length;
        text input_path = sh39_workflow_join(root, relative);
        status loaded = file.read_bytes_raw(input_path, out data, out length);
        if !loaded.ok { sh28_platform_release_text(input_path); memory.free(records); return false; }
        sh28_platform_release_text(input_path);
        {
            DBuffer hash = d_buffer_create(65);
            winmd_sha256_hex(data, length, hash);
            memory.free(data);
            if total != 0 { d_put(output, ","); }
            d_put(output, "{\"input_root\":"); cli_json_text(output, input_root);
            d_put(output, ",\"path\":"); cli_json_text(output, relative);
            d_put(output, ",\"bytes\":"); d_put_usize(output, length);
            d_put(output, ",\"sha256\":"); cli_json_text(output, d_buffer_text(hash));
            d_put(output, "}");
            passed = hash.ok && output.ok;
            d_buffer_destroy(hash);
            total = total + 1;
        }
        index = index + 1;
    }
    memory.free(records);
    return passed && output.ok;
}

unsafe bool sh39_source_inventory(text root, ref DBuffer output) {
    text project = sh39_workflow_absolute(root); if project == "" { return false; } scope sh28_platform_release_text(project);
    text repository = sh39_workflow_absolute(path.directory(project)); if repository == "" { return false; } scope sh28_platform_release_text(repository);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { return false; } scope sh28_platform_library_close(api.library);
    DBuffer names = d_buffer_create(4194304); DBuffer ci_names = d_buffer_create(262144); bool ci_present = false;
    bool walked = sh39_inventory_walk(project, "", 0, api, names) && sh39_repository_ci_inputs(repository, api, ci_names, ci_present);
    d_put(output, "{\"schema\":\"openc.sh39.frozen_source.v1\",\"scope\":\"project raw files plus adjacent SH39 workflow/non-binary bootstrap inputs; explicit generated-output exclusions; executable inputs separately hash-bound; no git required\",\"input_roots\":{\"project\":"); cli_json_text(output, project);
    d_put(output, ",\"repository-ci\":"); if ci_present { cli_json_text(output, repository); } else { d_put(output, "null"); }
    d_put(output, "},\"inputs\":["); usize count = 0;
    bool passed = walked && sh39_inventory_emit(project, "project", d_buffer_text(names), count, output) && count != 0;
    if passed && ci_present { passed = sh39_inventory_emit(repository, "repository-ci", d_buffer_text(ci_names), count, output); }
    d_put(output, "]}"); d_buffer_destroy(names); d_buffer_destroy(ci_names); return passed && output.ok;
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
