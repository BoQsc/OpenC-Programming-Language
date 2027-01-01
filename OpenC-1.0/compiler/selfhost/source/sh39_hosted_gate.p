import system.file;
import system.io;
import system.memory;
import system.text;

struct Sh39HostedCase {
    text name; text declarations; text body; text stdout; text stderr;
    text effects; text input_hex; text stdout_hex; bool extension;
}

Sh39HostedCase sh39_hosted_empty() {
    return Sh39HostedCase{name = "", declarations = "", body = "", stdout = "", stderr = "", effects = "{}", input_hex = "", stdout_hex = "", extension = false};
}

text sh39_hosted_fixture_digest() { return "f4e17277234773f83a62277810c62c1caeac9ba8184e9964311a1ac8c399df61"; }

unsafe Sh39HostedCase sh39_hosted_fixture(ref Sh39ReferenceJson inputs, usize index) {
    usize cases = sh39_jfield(inputs, 0, "cases"); usize entry = sh39_jat(inputs, cases, index);
    if index >= 133 || !sh39_jkind(inputs, entry, 1) || sh39_jcount(inputs, entry) != 9 { inputs.ok = false; return sh39_hosted_empty(); }
    text extension = sh39_jraw(inputs, sh39_jfield(inputs, entry, "extension"));
    if extension != "true" && extension != "false" { inputs.ok = false; return sh39_hosted_empty(); }
    return Sh39HostedCase{name = sh39_jget(inputs, entry, "name"), declarations = sh39_jget(inputs, entry, "declarations"),
        body = sh39_jget(inputs, entry, "body"), stdout = sh39_jget(inputs, entry, "stdout"), stderr = sh39_jget(inputs, entry, "stderr"),
        effects = sh39_jget(inputs, entry, "effects"), input_hex = sh39_jget(inputs, entry, "input_hex"),
        stdout_hex = sh39_jget(inputs, entry, "stdout_hex"), extension = extension == "true"};
}

text sh39_hosted_imports() {
    return "import system.file; import system.memory; import system.path; import system.process; import system.text; import system.io;\n";
}

text sh39_hosted_module(usize index) {
    text[6] modules = {"file", "memory", "path", "process", "text", "io"};
    if index >= 6 { return ""; } return modules[index];
}

unsafe text sh39_hosted_token(ref Sh39MetadataUnit unit, usize index) {
    if index >= unit.tokens.length { return ""; }
    return project_slice(d_buffer_text(unit.source), read_record_field(unit.token_data, index, 1), read_record_field(unit.token_data, index, 2));
}

unsafe bool sh39_hosted_declaration(text root, text alias, ref DBuffer declaration) {
    usize module_index = 0; usize matches = 0;
    while module_index < 8 {
        text module = sh39_hosted_module(module_index); text prefix = "system.";
        if module_index == 6 { module = "foundation"; prefix = "windows."; }
        if module_index == 7 { module = "window"; prefix = "windows."; }
        text relative = text.concat(text.concat("standard_library/", text.concat(prefix, module)), text.concat("/source/", text.concat(module, ".p")));
        DBuffer raw = sh39_gate_read(sh39_reference_path(root, relative), 4194304);
        Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(raw)); d_buffer_destroy(raw);
        usize token = 0;
        while unit.ok && token + 7 < unit.tokens.length {
            if sh39_commands_token(unit, token, "external") && sh39_commands_token(unit, token + 1, "(") &&
                sh39_commands_token(unit, token + 2, "c") && sh39_commands_token(unit, token + 3, ",") && sh39_commands_token(unit, token + 5, ")") {
                DBuffer decoded = d_buffer_create(1024);
                bool selected = sh39_json_string(sh39_hosted_token(unit, token + 4), decoded) && d_buffer_text(decoded) == alias;
                d_buffer_destroy(decoded);
                if selected {
                    usize end = token + 6;
                    while end < unit.tokens.length && !sh39_commands_token(unit, end, ";") { end = end + 1; }
                    usize function_name = token + 6;
                    while function_name + 1 < end && !sh39_commands_token(unit, function_name + 1, "(") { function_name = function_name + 1; }
                    if end == unit.tokens.length || function_name + 1 >= end { unit.ok = false; break; }
                    usize part = token; usize copied = read_record_field(unit.token_data, token, 1);
                    while part <= end {
                        text replacement = "";
                        if part == function_name { replacement = "abi_probe"; }
                        else if sh39_commands_token(unit, part, "Bytes") && (part == 0 || !sh39_commands_token(unit, part - 1, ".")) { replacement = "memory.Bytes"; }
                        else if sh39_commands_token(unit, part, "File") && (part == 0 || !sh39_commands_token(unit, part - 1, ".")) { replacement = "file.File"; }
                        if replacement != "" {
                            usize start = read_record_field(unit.token_data, part, 1);
                            d_put_slice(declaration, d_buffer_text(unit.source), copied, start - copied); d_put(declaration, replacement);
                            copied = start + read_record_field(unit.token_data, part, 2);
                        }
                        part = part + 1;
                    }
                    usize finish = read_record_field(unit.token_data, end, 1) + read_record_field(unit.token_data, end, 2);
                    d_put_slice(declaration, d_buffer_text(unit.source), copied, finish - copied);
                    d_put_byte(declaration, 10); matches = matches + 1; break;
                }
            }
            token = token + 1;
        }
        bool valid = unit.ok; sh39_unit_destroy(unit);
        if !valid { return false; }
        if matches == 1 { return declaration.ok; }
        module_index = module_index + 1;
    }
    return matches == 1 && declaration.ok;
}

unsafe bool sh39_hosted_walk(text directory, text relative, usize depth, ref Sh39DirectoryApi api, ref Sh39ReferenceGateNames files) {
    if depth > 64 { return false; }
    text folder = directory; if relative != "" { folder = sh39_reference_path(directory, relative); }
    ptr byte pattern = sh28_platform_utf16(sh39_reference_path(folder, "*")); ptr byte data = memory.alloc(592);
    if pattern == null || data == null { memory.free(pattern); memory.free(data); return false; }
    scope memory.free(pattern); scope memory.free(data);
    usize[2] arguments = {sh28_address(pattern), sh28_address(data)};
    usize handle = sh28_platform_call(api.first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { return sh28_platform_call(api.error, null, 0) == 2; }
    bool valid = true; bool more = true;
    while valid && more {
        DBuffer name = d_buffer_create(1041); valid = sh39_wide_name(data, name);
        if valid && d_buffer_text(name) != "." && d_buffer_text(name) != ".." {
            text child = d_buffer_text(name); if relative != "" { child = text.concat(text.concat(relative, "/"), child); }
            usize attributes = sh28_read32(data, 0);
            valid = sh39_relative_path(child) && (attributes & 1024) == 0;
            if valid && (attributes & 16) != 0 { valid = sh39_hosted_walk(directory, child, depth + 1, api, files); }
            else if valid { valid = sh39_gate_name_find(files, child) == files.records.length && sh39_gate_name_add(files, child); }
        }
        d_buffer_destroy(name); arguments[0] = handle; arguments[1] = sh28_address(data);
        more = sh28_platform_call(api.next, reinterpret(ptr byte, &arguments), 2) != 0;
        if !more && sh28_platform_call(api.error, null, 0) != 18 { valid = false; }
    }
    arguments[0] = handle; bool closed = sh28_platform_call(api.close, reinterpret(ptr byte, &arguments), 1) != 0;
    return valid && closed;
}

unsafe bool sh39_hosted_effects(text directory, text expected, ref DBuffer report) {
    if expected == "" { expected = "{}"; }
    Sh39ReferenceJson document = sh39_jcreate(expected);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    Sh39ReferenceGateNames files = sh39_gate_names_create();
    bool valid = document.ok && sh39_jkind(document, 0, 1) && sh39_directory_api(api) && sh39_hosted_walk(directory, "", 0, api, files);
    valid = valid && files.records.length == sh39_jcount(document, 0);
    d_put_byte(report, 123); usize index = 0;
    while index < files.records.length {
        text filename = sh39_gate_name(files, index);
        usize node = sh39_jfield(document, 0, filename);
        DBuffer required = d_buffer_create(4194304); bool decoded = node < document.nodes.length && sh39_library_unhex(sh39_jstr(document, node), required);
        DBuffer actual = sh39_gate_read(sh39_reference_path(directory, filename), 4194304);
        valid = decoded && sh39_gate_bytes_equal(actual, required) && valid;
        DBuffer digest = d_buffer_create(64); winmd_sha256_hex(actual.data, actual.length, digest);
        if index != 0 { d_put_byte(report, 44); } sh39_json_text(report, filename);
        d_put(report, ":{\"bytes\":"); d_put_usize(report, actual.length); d_put(report, ",\"sha256\":"); sh39_json_text(report, d_buffer_text(digest)); d_put_byte(report, 125);
        d_buffer_destroy(digest); d_buffer_destroy(actual); d_buffer_destroy(required); index = index + 1;
    }
    d_put_byte(report, 125); sh39_jdestroy(document); sh39_gate_names_destroy(files);
    if api.library != 0 { sh28_platform_library_close(api.library); } return valid && report.ok;
}

unsafe bool sh39_hosted_collect(text source, ref Sh39ReferenceGateNames calls) {
    Sh39MetadataUnit unit = sh39_unit_create(source); usize token = 0; bool valid = unit.ok;
    while valid && token + 3 < unit.tokens.length {
        if sh39_commands_token(unit, token + 1, ".") && sh39_commands_token(unit, token + 3, "(") {
            text module = sh39_hosted_token(unit, token); usize index = 0;
            while index < 6 {
                if module == sh39_hosted_module(index) {
                    valid = sh39_gate_name_add(calls, text.concat(text.concat(module, "."), sh39_hosted_token(unit, token + 2))); break;
                }
                index = index + 1;
            }
        }
        token = token + 1;
    }
    sh39_unit_destroy(unit); return valid;
}

unsafe void sh39_hosted_source(Sh39HostedCase fixture, text root, ref DBuffer source) {
    d_put(source, sh39_hosted_imports());
    if starts_with_ascii(fixture.name, 0, "abi-") {
        if !sh39_hosted_declaration(root, project_slice(fixture.name, 4, text.byte_length(fixture.name) - 4), source) { source.ok = false; }
    }
    d_put(source, fixture.declarations); d_put_byte(source, 10);
    if fixture.extension { d_put(source, "unsafe i32 main(){\n"); }
    else { d_put(source, "unsafe void hosted_case(){\n"); }
    text alias = project_slice(fixture.name, 4, text.byte_length(fixture.name) - 4);
    if alias == "FindFirstFileW" || alias == "GetFileAttributesW" || alias == "CreateDirectoryW" || alias == "DeleteFileW" ||
        alias == "RemoveDirectoryW" || alias == "MoveFileExW" || alias == "GetEnvironmentVariableW" {
        d_put(source, "memory.Bytes encoded; status converted=text.encode_utf16(\"sh37_absent_parent_905731/missing\",true,out encoded); if !converted.ok {return;} scope memory.bytes_destroy(encoded);\n");
    }
    d_put(source, fixture.body);
    if fixture.extension { d_put(source, "\nreturn 0;}\n"); }
    else { d_put(source, "\n}\nunsafe i32 main(){hosted_case();return 0;}\n"); }
}

unsafe bool sh39_hosted_pair(ref Sh39ReferenceGate gate, Sh39HostedCase fixture, ref Sh39ReferenceGateNames calls, ref Sh39ReferenceGateNames aliases) {
    DBuffer source = d_buffer_create(131072); sh39_hosted_source(fixture, gate.root, source);
    DBuffer expected = d_buffer_create(4194304); DBuffer input = d_buffer_create(4194304);
    bool prepared = fixture.name != "" && source.ok && sh39_library_unhex(fixture.input_hex, input);
    if fixture.name == "sh37-line-limit" {
        usize character = 0; while character < 65537 { d_put_byte(input, 120); character = character + 1; } d_put_byte(input, 10);
    }
    if fixture.stdout_hex != "" { prepared = sh39_library_unhex(fixture.stdout_hex, expected) && prepared; }
    else { d_put(expected, fixture.stdout); }
    bool pair = prepared; usize mode = 0;
    while mode < 2 {
        bool script = mode == 1; text suffix = "-native"; if script { suffix = "-script"; }
        text id = text.concat(fixture.name, suffix); DBuffer invocation = d_buffer_create(32768);
        bool built = prepared && sh39_gate_prepare(gate, id, "", d_buffer_text(source), false, false, script, false, invocation);
        text directory = sh39_reference_path(gate.output, text.concat(id, "/effects")); bool created = cli_release_ensure_directory(directory);
        sh39_gate_arg(invocation, "alpha"); sh39_gate_arg(invocation, "🙂");
        DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
        bool ran = built && created && sh39_gate_run(gate, text.concat(id, ":execute"), invocation, directory, d_buffer_text(input), 0, 60000, output, errors);
        DBuffer normalized = d_buffer_create(output.length + 1); DBuffer diagnostic = d_buffer_create(errors.length + 1);
        DBuffer raw_normalized = sh39_module_graph_normalized(output); d_put_raw(normalized, raw_normalized.data, raw_normalized.length); d_buffer_destroy(raw_normalized);
        DBuffer raw_diagnostic = sh39_module_graph_normalized(errors); d_put_raw(diagnostic, raw_diagnostic.data, raw_diagnostic.length); d_buffer_destroy(raw_diagnostic);
        bool streams = normalized.ok && diagnostic.ok &&
            sh39_gate_bytes_equal(normalized, expected) && sh39_gate_text_equal(diagnostic, fixture.stderr);
        bool row = sh39_gate_row_begin(gate, text.concat(id, ":effects"), true);
        d_put(gate.rows, ",\"files\":"); bool effects = sh39_hosted_effects(directory, fixture.effects, gate.rows); d_put_byte(gate.rows, 125);
        sh39_gate_assert(gate, text.concat(id, ":exact-streams-and-effects"), row && ran && streams && effects);
        pair = ran && streams && effects && pair;
        d_buffer_destroy(normalized); d_buffer_destroy(diagnostic); d_buffer_destroy(output); d_buffer_destroy(errors); d_buffer_destroy(invocation); mode = mode + 1;
    }
    if pair {
        pair = sh39_hosted_collect(d_buffer_text(source), calls) && pair;
        if starts_with_ascii(fixture.name, 0, "abi-") {
            pair = native_contains(fixture.body, "abi_probe(") && sh39_gate_name_add(aliases, project_slice(fixture.name, 4, text.byte_length(fixture.name) - 4)) && pair;
        }
    }
    bool passed = sh39_gate_case(gate, fixture.name, pair);
    io.print("SH39 Hosted "); io.print(fixture.name); if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
    d_buffer_destroy(source); d_buffer_destroy(expected); d_buffer_destroy(input); return passed;
}

unsafe bool sh39_hosted_inventory(ref Sh39ReferenceGate gate, ref Sh39ReferenceGateNames calls, ref Sh39ReferenceGateNames aliases) {
    bool valid = true; usize module_index = 0; usize signatures = 0;
    while module_index < 6 {
        text module = sh39_hosted_module(module_index);
        text relative = text.concat(text.concat("standard_library/system.", module), text.concat("/source/", text.concat(module, ".p")));
        valid = sh39_gate_bind(gate, relative) && valid;
        DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304);
        Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(raw)); d_buffer_destroy(raw);
        usize token = 0;
        while unit.ok && token + 3 < unit.tokens.length {
            if sh39_commands_token(unit, token, "export") {
                usize name = token + 2; if sh39_commands_token(unit, token + 1, "unsafe") { name = name + 1; }
                if sh39_commands_token(unit, name + 1, "(") {
                    text identifier = text.concat(text.concat(module, "."), sh39_hosted_token(unit, name)); signatures = signatures + 1;
                    DBuffer identity = d_buffer_create(1024); d_put(identity, "public-export:"); d_put(identity, identifier); d_put_byte(identity, 58); d_put_usize(identity, signatures);
                    valid = sh39_gate_assert(gate, d_buffer_text(identity), sh39_gate_name_find(calls, identifier) < calls.records.length) && valid; d_buffer_destroy(identity);
                }
            }
            if token + 5 < unit.tokens.length && sh39_commands_token(unit, token, "external") && sh39_commands_token(unit, token + 2, "c") && sh39_commands_token(unit, token + 3, ",") {
                DBuffer decoded = d_buffer_create(1024); bool parsed = sh39_json_string(sh39_hosted_token(unit, token + 4), decoded);
                DBuffer id = d_buffer_create(1024); d_put(id, "direct-abi:"); d_put(id, d_buffer_text(decoded));
                d_put_byte(id, 58); d_put_usize(id, module_index); d_put_byte(id, 58); d_put_usize(id, token);
                valid = sh39_gate_assert(gate, d_buffer_text(id), parsed && sh39_gate_name_find(aliases, d_buffer_text(decoded)) < aliases.records.length) && valid;
                d_buffer_destroy(id);
                d_buffer_destroy(decoded);
            }
            token = token + 1;
        }
        valid = unit.ok && valid; sh39_unit_destroy(unit); module_index = module_index + 1;
    }
    text legacy = "text.copy_utf8_slice_unchecked\0text.from_utf8\0text.slice\0text.concat\0memory.alloc\0memory.free\0memory.store_usize\0memory.load_usize\0";
    usize index = 0;
    while index < 8 { valid = sh39_gate_assert(gate, text.concat("legacy-builtin:", sh39_ci_table_value(legacy, index)), sh39_gate_name_find(calls, sh39_ci_table_value(legacy, index)) < calls.records.length) && valid; index = index + 1; }
    return valid && signatures != 0;
}

unsafe bool sh39_hosted_cross_cell(ref Sh39ReferenceGate gate) {
    text cells = "memory.Bytes retained; status allocated=text.encode_utf8(\"persistent 🙂\",out retained);\nif allocated.ok {text loaded; status got=text.decode_utf8(retained,out loaded); if got.ok {io.println(loaded);}}\ni32 rejected=true;\nif allocated.ok {text loaded; status got=text.decode_utf8(retained,out loaded); if got.ok {io.println(loaded);}}\nif allocated.ok {memory.bytes_destroy(retained);}\n:reset\nfile.File held; status opened=file.open_write(\"retained.txt\",true,out held);\nif opened.ok {status written=file.write_all(held,\"persisted 🙂\"); status flushed=file.flush(held); io.print(written.ok && flushed.ok); io.println(\"\");}\n:reset\ntext loaded; status got=file.read_text(\"retained.txt\",out loaded); if got.ok {io.println(loaded);}\n:quit\n";
    text directory = sh39_reference_path(gate.output, "cross-cell-ownership-rollback-reset");
    bool ready = cli_release_ensure_directory(directory) && sh39_gate_write(sh39_reference_path(directory, "cells.txt"), cells);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " repl");
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool ran = ready && sh39_gate_run(gate, "cross-cell:execute", command, directory, cells, 0, 60000, output, errors);
    DBuffer normalized = d_buffer_create(output.length + 1); DBuffer diagnostic = d_buffer_create(errors.length + 1);
    bool streams = sh39_ref_normalize(output, normalized) && sh39_ref_normalize(errors, diagnostic) &&
        sh39_gate_text_equal(normalized, "persistent 🙂\npersistent 🙂\ntrue\npersisted 🙂\n");
    usize error = native_find(d_buffer_text(diagnostic), "error[SH28-CHECK]");
    bool detail = error < diagnostic.length && !native_contains(project_slice(d_buffer_text(diagnostic), error + 17, diagnostic.length - error - 17), "error[SH28-CHECK]") &&
        !native_contains(d_buffer_text(diagnostic), "SH28-RUNTIME") && !native_contains(d_buffer_text(diagnostic), "SH28-CLEANUP");
    bool effect = sh39_gate_file_equals(sh39_reference_path(directory, "retained.txt"), "persisted 🙂");
    bool passed = sh39_gate_case(gate, "cross-cell-ownership-rollback-reset", ran && streams && detail && effect);
    d_buffer_destroy(normalized); d_buffer_destroy(diagnostic); d_buffer_destroy(output); d_buffer_destroy(errors); d_buffer_destroy(command); return passed;
}

unsafe bool sh39_hosted_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "hosted-differential", false);
    sh39_gate_assert(gate, "retained-hosted-authorities-bound", sh39_gate_bind(gate, "compiler/selfhost/verify_sh28_eval_hosted.py") &&
        sh39_gate_bind(gate, "compiler/selfhost/sh37_abi_cases.py") && sh39_gate_bind(gate, "compiler/selfhost/verify_sh37_libraries.py") &&
        sh39_gate_bind(gate, "compiler/selfhost/source/sh38_system.p"));
    Sh39ReferenceGateNames calls = sh39_gate_names_create(); Sh39ReferenceGateNames aliases = sh39_gate_names_create();
    DBuffer helper = d_buffer_create(32768);
    DBuffer helper_source = d_buffer_create(65536);
    bool built = sh39_cases37_environment(root, helper_source) && sh39_gate_prepare(gate, "environment-helper", "", d_buffer_text(helper_source), false, false, false, false, helper);
    d_buffer_destroy(helper_source);
    Sh39FilesHost platform = sh39_files_host(); ptr byte platform_owner = reinterpret(ptr byte, &platform); scope sh39_files_host_destroy(platform_owner);
    Sh39FilesEnvironment environment = Sh39FilesEnvironment{helper = d_buffer_create(65536), value = d_buffer_create(65536), missing = d_buffer_create(65536), had_helper = false, had_value = false, had_missing = false, active = false};
    sh39_gate_assert(gate, "extension-environment-and-native-helper", built && platform.ok &&
        sh39_files_environment_begin(platform, sh39_reference_path(gate.output, "environment-helper/program.exe"), environment));
    text fixture_relative = "tests/sh39/hosted-gates/cases.author.json"; text fixture_path = sh39_reference_path(root, fixture_relative);
    bool fixture_bound = sh39_gate_bind(gate, fixture_relative) &&
        sh39_semantic_bound(fixture_path, sh39_hosted_fixture_digest(), 1048576);
    DBuffer fixture_raw = sh39_gate_read(fixture_path, 1048576); bool fixture_read = fixture_raw.ok;
    Sh39ReferenceJson fixtures = sh39_jcreate(d_buffer_text(fixture_raw)); d_buffer_destroy(fixture_raw);
    bool fixture_ready = fixture_bound && fixture_read && fixtures.ok &&
        sh39_jget(fixtures, 0, "schema") == "openc.sh39.hosted_fixture_inputs.v1" &&
        sh39_jcount(fixtures, sh39_jfield(fixtures, 0, "cases")) == 133;
    sh39_gate_assert(gate, "hosted-fixture-inputs-authenticated", fixture_ready);
    usize index = 0;
    while fixture_ready && fixtures.ok && index < 133 {
        Sh39HostedCase sample = sh39_hosted_fixture(fixtures, index); if !fixtures.ok { break; }
        sh39_hosted_pair(gate, sample, calls, aliases); index = index + 1;
    }
    sh39_gate_assert(gate, "hosted-fixture-inputs-fully-consumed", fixture_ready && fixtures.ok && index == 133);
    sh39_jdestroy(fixtures);
    sh39_hosted_cross_cell(gate); sh39_hosted_inventory(gate, calls, aliases);
    sh39_gate_assert(gate, "extension-process-environment-restored", sh39_files_environment_end(platform, environment)); d_buffer_destroy(helper);
    sh39_gate_assert(gate, "complete-direct-alias-inventory", aliases.records.length == 80);
    sh39_gate_assert(gate, "original-12MiB-image-limit", gate.compiler_bytes <= 12582912);
    bool passed = sh39_gate_finish(gate, 134, report);
    sh39_gate_names_destroy(calls); sh39_gate_names_destroy(aliases); sh39_gate_destroy(gate); return passed;
}
