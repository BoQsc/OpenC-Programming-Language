import system.memory;
import system.text;

struct Sh39ContentSet {
    DBuffer names;
    ptr byte spans;
    usize count;
}

unsafe Sh39ContentSet sh39_content_gate_set() {
    return Sh39ContentSet{names = d_buffer_create(2097152), spans = memory.alloc(16384 * 16), count = 0};
}

unsafe void sh39_content_gate_set_destroy(ptr byte owner) {
    ref Sh39ContentSet value = *reinterpret(ptr Sh39ContentSet, owner);
    d_buffer_destroy(value.names); memory.free(value.spans);
}

unsafe text sh39_content_gate_set_at(ref Sh39ContentSet set, usize index) {
    return project_slice(d_buffer_text(set.names), read_usize(set.spans, index * 16), read_usize(set.spans, index * 16 + 8));
}

unsafe bool sh39_content_gate_has(ref Sh39ContentSet set, text name) {
    usize index = 0;
    while index < set.count { if sh39_content_gate_set_at(set, index) == name { return true; } index = index + 1; }
    return false;
}

unsafe bool sh39_content_gate_add(ref Sh39ContentSet set, text name) {
    if sh39_content_gate_has(set, name) { return true; }
    if set.count >= 16384 || set.spans == null || set.names.data == null || name == "" { return false; }
    write_usize(set.spans, set.count * 16, set.names.length); write_usize(set.spans, set.count * 16 + 8, text.byte_length(name));
    d_put(set.names, name); d_put(set.names, "\n"); set.count = set.count + 1; return set.names.ok;
}

unsafe void sh39_content_gate_set_sort(ref Sh39ContentSet set) {
    usize index = 1;
    while index < set.count {
        usize cursor = index;
        while cursor > 0 && sh39_resources_less(sh39_content_gate_set_at(set, cursor), sh39_content_gate_set_at(set, cursor - 1)) {
            usize start = read_usize(set.spans, cursor * 16); usize length = read_usize(set.spans, cursor * 16 + 8);
            write_usize(set.spans, cursor * 16, read_usize(set.spans, (cursor - 1) * 16));
            write_usize(set.spans, cursor * 16 + 8, read_usize(set.spans, (cursor - 1) * 16 + 8));
            write_usize(set.spans, (cursor - 1) * 16, start); write_usize(set.spans, (cursor - 1) * 16 + 8, length); cursor = cursor - 1;
        }
        index = index + 1;
    }
}

unsafe bool sh39_content_gate_listing(text directory, ref DBuffer files, ref DBuffer directories) {
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if !sh39_directory_api(api) { return false; } scope sh28_platform_library_close(api.library);
    ptr byte wide = sh28_platform_utf16(sh39_resources_join(directory, "*")); ptr byte data = memory.alloc(592);
    if wide == null || data == null { memory.free(wide); memory.free(data); return false; }
    scope memory.free(wide); scope memory.free(data);
    usize handle = sh39_resources_os(api.first, 2, sh28_platform_word(wide), sh28_platform_word(data));
    if handle == ~cast(usize, 0) { return false; }
    scope sh39_resources_find_close(api.close, handle);
    while true {
        DBuffer name = d_buffer_create(1041);
        bool valid = sh39_wide_name(data, name);
        if valid && d_buffer_text(name) != "." && d_buffer_text(name) != ".." {
            usize attributes = read_usize(data, 0) & 4294967295;
            valid = (attributes & 1024) == 0;
            if valid {
                if (attributes & 16) != 0 { d_put(directories, d_buffer_text(name)); d_put(directories, "\n"); }
                else { d_put(files, d_buffer_text(name)); d_put(files, "\n"); }
            }
        }
        d_buffer_destroy(name);
        if !valid || !files.ok || !directories.ok { return false; }
        if sh39_resources_os(api.next, 2, handle, sh28_platform_word(data)) == 0 {
            return sh39_resources_os(api.error, 0, 0, 0) == 18;
        }
    }
    return false;
}

unsafe bool sh39_content_gate_only(text directory, text expected) {
    DBuffer files = d_buffer_create(65536); DBuffer dirs = d_buffer_create(65536);
    bool valid = sh39_content_gate_listing(directory, files, dirs) && dirs.length == 0;
    Sh39ContentSet actual = sh39_content_gate_set(); ptr byte owner = reinterpret(ptr byte, &actual); scope sh39_content_gate_set_destroy(owner);
    usize cursor = 0;
    while valid && cursor < files.length {
        usize start = cursor; while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        valid = sh39_content_gate_add(actual, project_slice(d_buffer_text(files), start, cursor - start)); cursor = cursor + 1;
    }
    sh39_content_gate_set_sort(actual); DBuffer sorted = d_buffer_create(65536);
    usize index = 0; while index < actual.count { d_put(sorted, sh39_content_gate_set_at(actual, index)); d_put(sorted, "\n"); index = index + 1; }
    valid = valid && sorted.ok && d_buffer_text(sorted) == expected;
    d_buffer_destroy(files); d_buffer_destroy(dirs); d_buffer_destroy(sorted); return valid;
}

unsafe bool sh39_content_gate_array(text array, ref Sh39ContentSet set, text prefix) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(array, state, 91) { return false; }
    while !state.failed {
        project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { return true; }
        TextSpan span = project_json_string(array, state); DBuffer decoded = d_buffer_create(span.length + text.byte_length(prefix) + 1);
        DBuffer member = d_buffer_create(span.length + 1);
        bool valid = !state.failed && lsp_decode_json_string(array, TextSpan{start = span.start - 1, length = span.length + 2}, member);
        if prefix == "" { d_put(decoded, d_buffer_text(member)); }
        else { valid = valid && sh39_discovery_project_member(prefix, d_buffer_text(member), decoded); }
        valid = valid && decoded.ok && sh39_content_gate_add(set, d_buffer_text(decoded));
        d_buffer_destroy(decoded); d_buffer_destroy(member); if !valid { return false; }
        project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { return true; }
        if !project_json_take(array, state, 44) { return false; }
    }
    return false;
}

unsafe bool sh39_content_gate_groups(text groups, ref Sh39ContentSet set, text prefix) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(groups, state, 123) { return false; }
    while !state.failed {
        project_json_skip_space(groups, state); if byte_at_or_zero(groups, state.cursor) == 125 { return true; }
        project_json_string(groups, state); if !project_json_take(groups, state, 58) { return false; }
        project_json_skip_space(groups, state); usize start = state.cursor; project_json_skip_value(groups, state);
        if state.failed || !sh39_content_gate_array(project_slice(groups, start, state.cursor - start), set, prefix) { return false; }
        project_json_skip_space(groups, state); if byte_at_or_zero(groups, state.cursor) == 125 { return true; }
        if !project_json_take(groups, state, 44) { return false; }
    }
    return false;
}

unsafe bool sh39_content_gate_walk_tests(text root, text relative, usize depth, ref Sh39ContentSet source, ref Sh39ContentSet other) {
    if depth > 64 { return false; }
    DBuffer files = d_buffer_create(1048576); DBuffer directories = d_buffer_create(1048576);
    bool valid = sh39_content_gate_listing(sh39_resources_join(root, relative), files, directories);
    usize cursor = 0;
    while valid && cursor < files.length {
        usize start = cursor; while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(files), start, cursor - start); cursor = cursor + 1;
        text child = sh39_resources_join(relative, name);
        if sh39_freeze_excluded(child, name, false) || sh39_discovery_excluded(child, false) { sh28_platform_release_text(child); continue; }
        if sh39_register_group(child) != "" { valid = sh39_content_gate_add(source, child); }
        else { valid = sh39_content_gate_add(other, child); }
        sh28_platform_release_text(child);
    }
    cursor = 0;
    while valid && cursor < directories.length {
        usize start = cursor; while cursor < directories.length && *(directories.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(directories), start, cursor - start); cursor = cursor + 1;
        text child = sh39_resources_join(relative, name);
        if !sh39_freeze_excluded(child, name, true) && !sh39_discovery_excluded(child, true) { valid = sh39_content_gate_walk_tests(root, child, depth + 1, source, other); }
        sh28_platform_release_text(child);
    }
    d_buffer_destroy(files); d_buffer_destroy(directories); return valid;
}

unsafe bool sh39_content_gate_required(text root, ref Sh39ContentSet source, ref Sh39ContentSet other, ref Sh39ContentSet canonical) {
    DBuffer project = d_buffer_create(1048576); bool valid = sh39_content_gate_read(sh39_resources_join(root, "compiler/selfhost/openc.project.json"), 1048575, project);
    text modules = sh39_json_field(d_buffer_text(project), "modules");
    valid = valid && sh39_content_gate_groups(modules, canonical, "compiler/selfhost"); d_buffer_destroy(project);
    usize index = 0; while valid && index < canonical.count { valid = sh39_content_gate_add(source, sh39_content_gate_set_at(canonical, index)); index = index + 1; }
    DBuffer names = d_buffer_create(1048576);
    valid = valid && sh39_resources_files(root, "compiler/selfhost/source", "sh28*.p", names);
    valid = valid && sh39_resources_files(root, "compiler/selfhost/source", "sh39*.p", names);
    usize cursor = 0;
    while valid && cursor < names.length {
        usize start = cursor; while cursor < names.length && *(names.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        valid = sh39_content_gate_add(source, sh39_resources_join("compiler/selfhost/source", project_slice(d_buffer_text(names), start, cursor - start))); cursor = cursor + 1;
    }
    d_buffer_destroy(names);
    text[6] patterns = {"build_sh28.py", "bootstrap_sh28.py", "register_sh28_sources.py", "sh28_*.py", "test_sh28*.py", "verify_sh28*.py"};
    index = 0;
    while valid && index < 6 {
        DBuffer found = d_buffer_create(1048576); valid = sh39_resources_files(root, "compiler/selfhost", patterns[index], found); cursor = 0;
        while valid && cursor < found.length { usize start = cursor; while cursor < found.length && *(found.data + cursor) != cast(byte, 10) { cursor = cursor + 1; } valid = sh39_content_gate_add(source, sh39_resources_join("compiler/selfhost", project_slice(d_buffer_text(found), start, cursor - start))); cursor = cursor + 1; }
        d_buffer_destroy(found); index = index + 1;
    }
    text[5] retained = {"test_frontend_publication.py", "test_coff_hash_fallback.py", "verify_sh27_argument_snapshot.py", "verify_sh27_worker_pool.py", "test_verify_sh27_worker_pool.py"};
    index = 0; while valid && index < 5 { valid = sh39_content_gate_add(source, sh39_resources_join("compiler/selfhost", retained[index])); index = index + 1; }
    text[11] non_source = {"compiler/selfhost/sh28_content_manifest.json", "compiler/selfhost/SH28_CONTENT_INTEGRATION.md", "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv", "compiler/selfhost/SH28_SHARED_CONSOLE_LAYOUT.md", "docs/WORKBENCH.md", "docs/SH28_QUALIFICATION.md", "maintenance/SH28_SCRIPT_SESSION_PROPOSAL.md", "release/SH28_RELEASE_DRAFT.md", "release/SH28_CANDIDATE.json", "compiler/selfhost/sh28_offline_rule.ps1", "conformance/fixtures/NATIVE_PLAN.tsv"};
    index = 0; while valid && index < 11 { valid = sh39_content_gate_add(other, non_source[index]); index = index + 1; }
    DBuffer test_files = d_buffer_create(1048576); DBuffer test_dirs = d_buffer_create(1048576);
    valid = valid && sh39_content_gate_listing(sh39_resources_join(root, "tests"), test_files, test_dirs); cursor = 0;
    while valid && cursor < test_dirs.length { usize start = cursor; while cursor < test_dirs.length && *(test_dirs.data + cursor) != cast(byte, 10) { cursor = cursor + 1; } text name = project_slice(d_buffer_text(test_dirs), start, cursor - start); cursor = cursor + 1; if starts_with_ascii(name, 0, "sh28") || name == "sh39" { valid = sh39_content_gate_walk_tests(root, sh39_resources_join("tests", name), 0, source, other); } }
    d_buffer_destroy(test_files); d_buffer_destroy(test_dirs);
    valid = valid && sh39_content_gate_walk_tests(root, "docs/sh39", 0, source, other);
    DBuffer python = d_buffer_create(1048576); valid = valid && sh39_resources_files(root, "tests/python", "test_sh28*.py", python); cursor = 0;
    while valid && cursor < python.length { usize start = cursor; while cursor < python.length && *(python.data + cursor) != cast(byte, 10) { cursor = cursor + 1; } valid = sh39_content_gate_add(source, sh39_resources_join("tests/python", project_slice(d_buffer_text(python), start, cursor - start))); cursor = cursor + 1; } d_buffer_destroy(python);
    Sh39ResourceBundle sdk = Sh39ResourceBundle{entries = memory.alloc(sh39_resources_max_count() * size_of(Sh39Resource)), count = 0, decoded = 0, packed = 0, literals = 0, sdk = d_buffer_create(32768), modules = 0};
    valid = valid && sh39_resources_sdk_load(sdk, root);
    index = 0; while valid && index < sdk.count { ref Sh39Resource entry = *reinterpret(ptr Sh39Resource, sdk.entries + index * size_of(Sh39Resource)); valid = sh39_content_gate_add(source, d_buffer_text(entry.origin)); index = index + 1; }
    sh39_resources_destroy(sdk);
    valid = valid && sh39_content_gate_add(other, "standard/core/metadata/OpenC_Core_Rule_Index.json") && sh39_content_gate_add(other, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json");
    return valid;
}

unsafe void sh39_content_gate_fragment(ref Sh39ContentSet required, ref DBuffer output) {
    sh39_content_gate_set_sort(required);
    d_put(output, "openc.sh28.release_source_additions.v1\t1\t"); d_put_usize(output, required.count); d_put(output, "\n");
    usize index = 0;
    while index < required.count { d_put(output, sh39_content_gate_set_at(required, index)); d_put(output, "\n"); index = index + 1; }
}

unsafe bool sh39_content_gate_additions(text root, ref DBuffer output) {
    Sh39ContentSet source = sh39_content_gate_set(); Sh39ContentSet other = sh39_content_gate_set();
    Sh39ContentSet canonical = sh39_content_gate_set(); Sh39ContentSet required = sh39_content_gate_set();
    ptr byte source_owner = reinterpret(ptr byte, &source); scope sh39_content_gate_set_destroy(source_owner);
    ptr byte other_owner = reinterpret(ptr byte, &other); scope sh39_content_gate_set_destroy(other_owner);
    ptr byte canonical_owner = reinterpret(ptr byte, &canonical); scope sh39_content_gate_set_destroy(canonical_owner);
    ptr byte required_owner = reinterpret(ptr byte, &required); scope sh39_content_gate_set_destroy(required_owner);
    bool valid = sh39_content_gate_required(root, source, other, canonical); usize index = 0;
    while valid && index < source.count { valid = sh39_content_gate_add(required, sh39_content_gate_set_at(source, index)); index = index + 1; }
    index = 0;
    while valid && index < other.count { valid = sh39_content_gate_add(required, sh39_content_gate_set_at(other, index)); index = index + 1; }
    if valid { sh39_content_gate_fragment(required, output); }
    return valid && output.ok;
}
