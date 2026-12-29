import system.file;
import system.io;
import system.memory;
import system.text;

bool sh39_examples_id(text value) {
    usize index = 0;
    if text.byte_length(value) == 0 { return false; }
    while index < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, index);
        if !(octet >= 97 && octet <= 122) && !(octet >= 48 && octet <= 57) && octet != 45 { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool sh39_examples_walk(text root, text relative, usize depth, ref Sh39DirectoryApi api, ref Sh39ReferenceGateNames names) {
    if depth > 64 { return false; }
    text directory = root; if relative != "" { directory = sh39_reference_path(root, relative); }
    ptr byte pattern = sh28_platform_utf16(sh39_reference_path(directory, "*"));
    if pattern == null { return false; }
    scope memory.free(pattern);
    ptr byte data = memory.alloc(592); ptr byte arguments = memory.alloc(16);
    scope memory.free(data); scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(pattern)); write_usize(arguments, 8, sh28_platform_word(data));
    usize handle = sh28_platform_call(api.first, arguments, 2);
    if handle == ~cast(usize, 0) { return false; }
    bool ok = true; bool more = true;
    while ok && more {
        DBuffer name = d_buffer_create(1041); ok = sh39_wide_name(data, name);
        text basename = d_buffer_text(name);
        if ok && basename != "." && basename != ".." {
            text child = basename; if relative != "" { child = sh39_reference_path(relative, basename); }
            usize attributes = memory.load_usize(data) & 4294967295;
            ok = sh39_relative_path(child) && (attributes & 1024) == 0;
            if ok && (attributes & 16) != 0 { ok = sh39_examples_walk(root, child, depth + 1, api, names); }
            else if ok { ok = sh39_gate_name_find(names, child) == names.records.length && sh39_gate_name_add(names, child); }
        }
        d_buffer_destroy(name);
        write_usize(arguments, 0, handle); write_usize(arguments, 8, sh28_platform_word(data));
        more = sh28_platform_call(api.next, arguments, 2) != 0;
        if !more && sh28_platform_call(api.error, null, 0) != 18 { ok = false; }
    }
    write_usize(arguments, 0, handle); if sh28_platform_call(api.close, arguments, 1) == 0 { ok = false; }
    return ok;
}

unsafe bool sh39_examples_tree(text root, ref DBuffer facts) {
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    Sh39ReferenceGateNames names = sh39_gate_names_create(); bool ok = sh39_directory_api(api);
    if ok { ok = sh39_examples_walk(root, "", 0, api, names); sh28_platform_library_close(api.library); }
    project_sort_modules(d_buffer_text(names.bytes), names.data, names.records);
    usize index = 0;
    while ok && index < names.records.length {
        text relative = sh39_gate_name(names, index); DBuffer digest = d_buffer_create(64); usize bytes = 0;
        ok = sh39_gate_digest(sh39_reference_path(root, relative), 4194304, digest, bytes);
        sh39_json_text(facts, relative); d_put(facts, "\t"); d_put_usize(facts, bytes); d_put(facts, "\t"); d_put(facts, d_buffer_text(digest)); d_put(facts, "\n");
        d_buffer_destroy(digest); index = index + 1;
    }
    sh39_gate_names_destroy(names); return ok && facts.ok;
}

unsafe bool sh39_examples_attributes(text filename, usize attributes) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(library);
    usize address; status found = sh28_platform_symbol(library, "SetFileAttributesW", out address);
    ptr byte wide = sh28_platform_utf16(filename);
    if wide == null { return false; }
    scope memory.free(wide);
    usize[2] arguments = {sh28_platform_word(wide), attributes};
    return found.ok && sh28_platform_call(address, reinterpret(ptr byte, &arguments), 2) != 0;
}

unsafe bool sh39_examples_remove(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; }
    scope memory.free(wide); return sh39_capture_delete(wide) != 0;
}

unsafe bool sh39_examples_publication_rows(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson document, text section, bool normalized) {
    usize rows = sh39_jfield(document, 0, section); usize index = 0;
    Sh39ReferenceGateNames seen = sh39_gate_names_create();
    bool ok = sh39_jkind(document, rows, 2) && sh39_jcount(document, rows) > 0;
    while ok && index < sh39_jcount(document, rows) {
        usize entry = sh39_jat(document, rows, index); text relative = sh39_jget(document, entry, "path");
        ok = sh39_gate_name_find(seen, relative) == seen.records.length && sh39_gate_name_add(seen, relative) && sh39_gate_bind(gate, relative);
        DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304); DBuffer value = d_buffer_create(raw.length + 1);
        if normalized { ok = ok && sh39_ref_normalize(raw, value); } else { d_put_raw(value, raw.data, raw.length); }
        DBuffer hash = d_buffer_create(64); if value.ok { winmd_sha256_hex(value.data, value.length, hash); }
        ok = ok && raw.ok && value.ok && hash.ok && value.length == sh39_jnumber(document, entry, "bytes") && d_buffer_text(hash) == sh39_jget(document, entry, "sha256");
        if !ok { io.error("error[OPENC-REFERENCE-GATE]: publication identity differs: "); io.error(relative); io.error("\n"); }
        d_buffer_destroy(hash); d_buffer_destroy(value); d_buffer_destroy(raw); index = index + 1;
    }
    sh39_gate_names_destroy(seen); return ok && document.ok;
}

unsafe usize sh39_examples_resource(ref Sh39ReferenceJson publication, text virtual_path) {
    usize resources = sh39_jfield(publication, 0, "resources"); usize index = 0; usize result = publication.nodes.length;
    while index < sh39_jcount(publication, resources) {
        usize entry = sh39_jat(publication, resources, index);
        if sh39_jget(publication, entry, "virtual_path") == virtual_path {
            if result != publication.nodes.length { return publication.nodes.length; }
            result = entry;
        }
        index = index + 1;
    }
    return result;
}

unsafe DBuffer sh39_examples_resource_read(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson publication, text virtual_path) {
    usize entry = sh39_examples_resource(publication, virtual_path); text relative = sh39_jget(publication, entry, "path");
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304); DBuffer hash = d_buffer_create(64);
    if raw.ok { winmd_sha256_hex(raw.data, raw.length, hash); }
    bool ok = entry < publication.nodes.length && sh39_relative_path(relative) && sh39_gate_bind(gate, relative) && raw.ok && hash.ok &&
        raw.length == sh39_jnumber(publication, entry, "decoded_bytes") && d_buffer_text(hash) == sh39_jget(publication, entry, "sha256");
    d_buffer_destroy(hash); raw.ok = raw.ok && ok; return raw;
}

unsafe bool sh39_examples_resources(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson publication) {
    usize rows = sh39_jfield(publication, 0, "resources"); usize outputs = sh39_jfield(publication, 0, "outputs"); usize index = 0;
    bool ok = sh39_jkind(publication, rows, 2) && sh39_jcount(publication, rows) > 0;
    Sh39ReferenceGateNames seen = sh39_gate_names_create();
    while ok && index < sh39_jcount(publication, rows) {
        usize entry = sh39_jat(publication, rows, index); text virtual_path = sh39_jget(publication, entry, "virtual_path");
        text relative = sh39_jget(publication, entry, "path"); usize output = 0; usize matches = 0;
        while output < sh39_jcount(publication, outputs) {
            usize candidate = sh39_jat(publication, outputs, output);
            if sh39_jget(publication, candidate, "path") == relative &&
                sh39_jget(publication, candidate, "sha256") == sh39_jget(publication, entry, "sha256") &&
                sh39_jnumber(publication, candidate, "bytes") == sh39_jnumber(publication, entry, "decoded_bytes") { matches = matches + 1; }
            output = output + 1;
        }
        ok = starts_with_ascii(virtual_path, 0, "@openc/") && sh39_gate_name_find(seen, virtual_path) == seen.records.length &&
            sh39_gate_name_add(seen, virtual_path) && matches == 1;
        index = index + 1;
    }
    sh39_gate_names_destroy(seen); return ok && publication.ok;
}

unsafe bool sh39_examples_command(ref Sh39ReferenceGate gate, text id, text identifier, text destination, i32 expected, ref DBuffer output) {
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " docs --export-example");
    sh39_gate_arg(command, identifier); sh39_gate_arg(command, destination);
    DBuffer errors = d_buffer_create(4194304);
    bool ok = sh39_gate_run(gate, id, command, gate.root, "", expected, 30000, output, errors);
    d_buffer_destroy(command); d_buffer_destroy(errors); return ok;
}

unsafe bool sh39_examples_export(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson manifest, usize example,
    ref Sh39ReferenceJson publication, text files_table, text destination) {
    text identifier = sh39_jget(manifest, example, "id"); text folder = sh39_jget(manifest, example, "directory");
    usize files = sh39_jfield(manifest, example, "resource_files"); usize file_index = 0;
    bool ok = sh39_examples_id(identifier) && sh39_relative_path(folder) && sh39_links_attributes(destination) == 4294967295;
    DBuffer output = d_buffer_create(4194304); ok = ok && sh39_examples_command(gate, text.concat(identifier, ":export"), identifier, destination, 0, output);
    sh39_ref_trim(output); ok = ok && sh39_gate_path_equivalent(d_buffer_text(output), sh39_reference_path(destination, sh39_jget(manifest, example, "entry_relative_path")));
    Sh39ReferenceGateNames names = sh39_gate_names_create();
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    bool opened = sh39_directory_api(api); ok = ok && opened;
    if opened { ok = sh39_examples_walk(destination, "", 0, api, names) && ok; sh28_platform_library_close(api.library); }
    ok = ok && sh39_jkind(manifest, files, 2) && names.records.length == sh39_jcount(manifest, files);
    Sh39ReferenceGateNames listed = sh39_gate_names_create();
    while ok && file_index < sh39_jcount(manifest, files) {
        text relative = sh39_jstr(manifest, sh39_jat(manifest, files, file_index));
        text logical = sh39_reference_path(text.concat("docs/sh29_examples/", folder), relative);
        ok = sh39_relative_path(relative) && sh39_gate_name_find(listed, relative) == listed.records.length && sh39_gate_name_add(listed, relative) &&
            sh39_gate_name_find(names, relative) < names.records.length && sh39_gate_bind(gate, logical);
        DBuffer authored = sh39_gate_read(sh39_reference_path(gate.root, logical), 4194304);
        DBuffer exported = sh39_gate_read(sh39_reference_path(destination, relative), 4194304); usize row = 0; usize matches = 0;
        while sh29_line(files_table, row) != "" {
            text entry = sh29_line(files_table, row);
            if sh29_field(entry, 0) == identifier && sh29_field(entry, 1) == relative {
                DBuffer embedded = sh39_examples_resource_read(gate, publication, sh29_field(entry, 2));
                ok = ok && sh29_field(entry, 3) == "" && sh39_gate_bytes_equal(authored, embedded); matches = matches + 1;
                d_buffer_destroy(embedded);
            }
            row = row + 1;
        }
        ok = ok && matches == 1 && sh39_gate_bytes_equal(authored, exported);
        d_buffer_destroy(authored); d_buffer_destroy(exported); file_index = file_index + 1;
    }
    usize table_rows = 0; usize total_row = 0;
    while sh29_line(files_table, total_row) != "" { if sh29_field(sh29_line(files_table, total_row), 0) == identifier { table_rows = table_rows + 1; } total_row = total_row + 1; }
    ok = ok && table_rows == sh39_jcount(manifest, files);
    DBuffer sentinel = d_buffer_create(17); d_put(sentinel, "owned sentinel"); d_put_byte(sentinel, 0); d_put_byte(sentinel, 255);
    text sentinel_path = sh39_reference_path(destination, "sh29-preserve-existing.txt");
    bool seeded = sh39_gate_write_bytes(sentinel_path, sentinel);
    DBuffer before = d_buffer_create(1048576); DBuffer after = d_buffer_create(1048576); output.length = 0;
    bool snapshot = seeded && sh39_examples_tree(destination, before);
    bool rejected = snapshot && sh39_examples_command(gate, text.concat(identifier, ":reject-overwrite"), identifier, destination, 1, output);
    bool preserved = sh39_examples_tree(destination, after) && sh39_gate_bytes_equal(before, after);
    bool removed = sh39_examples_remove(sentinel_path);
    ok = ok && snapshot && rejected && preserved && removed && sh39_links_attributes(sentinel_path) == 4294967295;
    sh39_gate_assert(gate, text.concat(identifier, ":exact-export-and-owned-overwrite-rejection"), ok);
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(sentinel); d_buffer_destroy(output);
    sh39_gate_names_destroy(names); sh39_gate_names_destroy(listed); return ok;
}

unsafe bool sh39_examples_case(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson manifest, usize example, usize entry, text exported, text executable) {
    text identifier = sh39_jget(manifest, example, "id"); text case_id = sh39_jget(manifest, entry, "id");
    text id = text.concat(text.concat(identifier, "/"), case_id); text working = sh39_reference_path(sh39_reference_path(gate.output, "example-runs"), id);
    bool ok = sh39_examples_id(case_id) && sh39_links_attributes(working) == 4294967295 && cli_release_ensure_directory(working);
    usize files = sh39_jfield(manifest, example, "resource_files"); usize fixtures = sh39_jfield(manifest, entry, "fixture_files"); usize index = 0;
    Sh39ReferenceGateNames fixture_names = sh39_gate_names_create();
    while ok && fixtures < manifest.nodes.length && index < sh39_jcount(manifest, fixtures) {
        usize fixture = sh39_jat(manifest, fixtures, index); text relative = sh39_jget(manifest, fixture, "path");
        bool has_source = sh39_jfield(manifest, fixture, "source") < manifest.nodes.length;
        bool has_text = sh39_jfield(manifest, fixture, "text") < manifest.nodes.length;
        ok = sh39_relative_path(relative) && has_source != has_text && sh39_gate_name_find(fixture_names, relative) == fixture_names.records.length && sh39_gate_name_add(fixture_names, relative);
        if ok && has_source {
            text fixture_source = sh39_jget(manifest, fixture, "source"); DBuffer raw = sh39_gate_read(sh39_reference_path(exported, fixture_source), 4194304);
            ok = sh39_guide_allowed(manifest, files, fixture_source) && raw.ok && sh39_gate_write_bytes(sh39_reference_path(working, relative), raw); d_buffer_destroy(raw);
        } else if ok { ok = sh39_gate_write(sh39_reference_path(working, relative), sh39_jget(manifest, fixture, "text")); }
        index = index + 1;
    }
    text mode = sh39_jget(manifest, example, "mode"); text source = sh39_reference_path(exported, sh39_jget(manifest, example, "source"));
    DBuffer command = d_buffer_create(262144);
    if mode == "native" { native_put_quoted(command, executable); }
    else {
        native_put_quoted(command, gate.compiler);
        if mode == "script" { d_put(command, " script"); sh39_gate_arg(command, source); d_put(command, " --"); }
        else if mode == "eval" {
            DBuffer code = sh39_gate_read(source, 131072);
            while code.length > 0 && *(code.data + code.length - 1) == cast(byte, 10) { code.length = code.length - 1; }
            ok = ok && code.ok; d_put(command, " eval"); sh39_gate_arg(command, d_buffer_text(code)); d_buffer_destroy(code);
        } else { ok = false; }
    }
    usize arguments = sh39_jfield(manifest, entry, "args");
    if arguments == manifest.nodes.length { arguments = sh39_jfield(manifest, example, "args"); }
    index = 0; bool hidden = false;
    while arguments < manifest.nodes.length && index < sh39_jcount(manifest, arguments) {
        text argument = sh39_jstr(manifest, sh39_jat(manifest, arguments, index));
        if argument == "--hidden" { hidden = true; }
        sh39_gate_arg(command, argument); index = index + 1;
    }
    if identifier == "window" || starts_with_ascii(identifier, 0, "gui-") { ok = ok && hidden; }
    usize timeout = sh39_jnumber(manifest, example, "run_timeout_seconds");
    ok = ok && timeout > 0 && timeout <= 120 && sh39_jfield(manifest, entry, "expected_exit") < manifest.nodes.length &&
        sh39_jfield(manifest, entry, "expected_stdout") < manifest.nodes.length;
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    text exit_text = sh39_jraw(manifest, sh39_jfield(manifest, entry, "expected_exit"));
    usize exit_index = 0; bool negative = byte_at_or_zero(exit_text, 0) == 45; if negative { exit_index = 1; }
    usize magnitude = 0; bool parsed = exit_index < text.byte_length(exit_text);
    while parsed && exit_index < text.byte_length(exit_text) {
        u8 digit = byte_at_or_zero(exit_text, exit_index);
        parsed = is_digit(digit) && magnitude <= 214748364;
        if parsed { magnitude = magnitude * 10 + cast(usize, digit - 48); }
        exit_index = exit_index + 1;
    }
    parsed = parsed && magnitude <= 2147483647 + cast(usize, negative);
    i64 expected = cast(i64, magnitude); if negative { expected = -expected; }
    text input = ""; usize input_node = sh39_jfield(manifest, entry, "stdin");
    if input_node < manifest.nodes.length { input = sh39_jstr(manifest, input_node); }
    ok = ok && manifest.ok;
    bool ran = false;
    if ok && parsed && expected >= -2147483648 && expected <= 2147483647 {
        ran = sh39_gate_run(gate, text.concat(id, ":execute"), command, working, input, cast(i32, expected), timeout * 1000, output, errors);
    }
    ok = ok && ran && sh39_gate_text_equal(output, sh39_jget(manifest, entry, "expected_stdout")) && sh39_gate_text_equal(errors, sh39_jget(manifest, entry, "expected_stderr"));
    usize expected_files = sh39_jfield(manifest, entry, "expected_files"); index = 0;
    while expected_files < manifest.nodes.length && index < sh39_jcount(manifest, expected_files) {
        usize file_entry = sh39_jat(manifest, expected_files, index); text relative = sh39_jget(manifest, file_entry, "path");
        ok = sh39_relative_path(relative) && sh39_gate_file_equals(sh39_reference_path(working, relative), sh39_jget(manifest, file_entry, "text")) && ok; index = index + 1;
    }
    usize absent = sh39_jfield(manifest, entry, "absent_files"); index = 0;
    while absent < manifest.nodes.length && index < sh39_jcount(manifest, absent) {
        text relative = sh39_jstr(manifest, sh39_jat(manifest, absent, index));
        ok = sh39_relative_path(relative) && sh39_links_attributes(sh39_reference_path(working, relative)) == 4294967295 && ok; index = index + 1;
    }
    bool result = sh39_gate_case(gate, id, ok && manifest.ok); sh39_gate_names_destroy(fixture_names);
    d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors); return result;
}

unsafe bool sh39_reference_examples_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "reference-examples", false);
    bool bindings = sh39_gate_bind(gate, "docs/sh29_examples/manifest.json") && sh39_gate_bind(gate, "docs/reference/sh29_manifest.json");
    DBuffer raw = sh39_gate_read(sh39_reference_path(root, "docs/sh29_examples/manifest.json"), 1048576);
    Sh39ReferenceJson manifest = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    raw = sh39_gate_read(sh39_reference_path(root, "docs/reference/sh29_manifest.json"), 4194304);
    Sh39ReferenceJson publication = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    bool ready = bindings && manifest.ok && publication.ok && sh39_jget(manifest, 0, "schema") == "openc.sh29.examples.v1" &&
        sh39_jget(publication, 0, "schema") == "openc.sh29.reference_manifest.v1" &&
        sh39_examples_publication_rows(gate, publication, "inputs", false) && sh39_examples_publication_rows(gate, publication, "outputs", false) && sh39_examples_resources(gate, publication);
    sh39_gate_assert(gate, "canonical-publication-raw-input-output-resource-identities", ready);
    DBuffer embedded_index = sh39_examples_resource_read(gate, publication, "@openc/docs/examples/index.tsv");
    DBuffer embedded_files = sh39_examples_resource_read(gate, publication, "@openc/docs/examples/files.tsv");
    usize examples = sh39_jfield(manifest, 0, "examples"); usize index = 0; usize case_total = 0; usize native_total = 0;
    Sh39ReferenceGateNames ids = sh39_gate_names_create();
    bool indexed = ready && embedded_index.ok && embedded_files.ok && sh39_jcount(manifest, examples) == 15;
    while indexed && index < sh39_jcount(manifest, examples) {
        usize example = sh39_jat(manifest, examples, index); text identifier = sh39_jget(manifest, example, "id"); usize row = 0; usize matches = 0;
        while sh29_line(d_buffer_text(embedded_index), row) != "" {
            text line = sh29_line(d_buffer_text(embedded_index), row);
            if sh29_field(line, 0) == identifier && sh29_field(line, 3) == sh39_jget(manifest, example, "entry_relative_path") && sh29_field(line, 4) == "" { matches = matches + 1; }
            row = row + 1;
        }
        indexed = sh39_examples_id(identifier) && sh39_gate_name_find(ids, identifier) == ids.records.length && sh39_gate_name_add(ids, identifier) && matches == 1 && row == 15;
        usize cases = sh39_jfield(manifest, example, "cases"); case_total = case_total + sh39_jcount(manifest, cases);
        indexed = indexed && sh39_jcount(manifest, cases) > 0;
        if sh39_jget(manifest, example, "mode") == "native" { native_total = native_total + 1; }
        index = index + 1;
    }
    indexed = indexed && case_total == 32 && native_total == 5;
    sh39_gate_assert(gate, "exact-fifteen-examples-thirty-two-cases-five-native-projects", indexed);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, compiler); d_put(command, " docs --examples");
    DBuffer listed = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool list_ok = indexed && sh39_gate_run(gate, "embedded-example-index", command, root, "", 0, 30000, listed, errors) && sh39_gate_bytes_equal(listed, embedded_index) && errors.length == 0;
    sh39_gate_assert(gate, "embedded-example-index-exact-bytes", list_ok);
    text first_id = sh39_jget(manifest, sh39_jat(manifest, examples, 0), "id");
    text empty = sh39_reference_path(output, "existing-empty-export"); bool empty_ok = cli_release_ensure_directory(empty); listed.length = 0;
    empty_ok = empty_ok && sh39_examples_command(gate, "reject-existing-empty-destination", first_id, empty, 1, listed);
    DBuffer empty_tree = d_buffer_create(1024); empty_ok = empty_ok && sh39_examples_tree(empty, empty_tree) && empty_tree.length == 0;
    sh39_gate_assert(gate, "rejected-existing-empty-destination-remains-empty", empty_ok); d_buffer_destroy(empty_tree);
    text blocked = sh39_reference_path(output, "readonly-destination");
    bool blocked_ok = sh39_gate_write(blocked, "owned read-only sentinel") && sh39_examples_attributes(blocked, 1); listed.length = 0;
    bool blocked_rejected = blocked_ok && sh39_examples_command(gate, "reject-readonly-destination", first_id, blocked, 1, listed);
    bool blocked_preserved = sh39_gate_file_equals(blocked, "owned read-only sentinel"); bool writable = sh39_examples_attributes(blocked, 128);
    sh39_gate_assert(gate, "rejected-readonly-owned-file-remains-identical", blocked_rejected && blocked_preserved && writable);
    bool export_parent = cli_release_ensure_directory(sh39_reference_path(output, "exported-examples"));
    sh39_gate_assert(gate, "owned-export-parent-created-before-individual-exports", export_parent);
    index = 0;
    while indexed && export_parent && index < sh39_jcount(manifest, examples) {
        usize example = sh39_jat(manifest, examples, index); text identifier = sh39_jget(manifest, example, "id");
        text destination = sh39_reference_path(sh39_reference_path(output, "exported-examples"), identifier);
        bool exported = sh39_examples_export(gate, manifest, example, publication, d_buffer_text(embedded_files), destination);
        text executable = sh39_reference_path(destination, "sh29-example.exe"); bool built = exported;
        if exported && sh39_jget(manifest, example, "mode") == "native" {
            command.length = 0; native_put_quoted(command, compiler); d_put(command, " build");
            sh39_gate_named(command, "--project=", sh39_reference_path(destination, sh39_jget(manifest, example, "project"))); sh39_gate_named(command, "--output=", executable);
            listed.length = 0; errors.length = 0;
            built = sh39_gate_run(gate, text.concat(identifier, ":build-authored-exported-project"), command, destination, "", 0, 180000, listed, errors) && sh39_links_attributes(executable) != 4294967295;
            sh39_gate_assert(gate, text.concat(identifier, ":native-artifact-required"), built);
        }
        usize cases = sh39_jfield(manifest, example, "cases"); usize case_index = 0;
        while case_index < sh39_jcount(manifest, cases) {
            usize entry = sh39_jat(manifest, cases, case_index);
            if built { sh39_examples_case(gate, manifest, example, entry, destination, executable); }
            else { sh39_gate_case(gate, text.concat(text.concat(identifier, "/"), sh39_jget(manifest, entry, "id")), false); }
            case_index = case_index + 1;
        }
        index = index + 1;
    }
    bool guides = sh39_reference_examples_guides(gate, manifest);
    sh39_gate_assert(gate, "independent-whole-source-guide-provenance-and-case-contracts", guides);
    bool passed = sh39_gate_finish(gate, 32, report);
    sh39_jdestroy(publication); sh39_jdestroy(manifest); sh39_gate_names_destroy(ids);
    d_buffer_destroy(command); d_buffer_destroy(listed); d_buffer_destroy(errors); d_buffer_destroy(embedded_index); d_buffer_destroy(embedded_files);
    sh39_gate_destroy(gate); return passed;
}
