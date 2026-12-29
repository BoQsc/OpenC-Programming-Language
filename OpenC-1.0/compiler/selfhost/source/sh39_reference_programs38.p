import system.file;
import system.memory;
import system.process;
import system.text;

// Every retained case owns its directory and program-scoped identity. Commands
// remain in suite storage until the complete matrix and final bindings finish.
struct Sh39Programs38Suite {
    Sh39ReferenceGate gate;
    text[7] commands;
    bool[7] prepared;
    DBuffer command_storage;
}

text sh39_programs38_name(usize index) {
    if index == 0 { return "SH38_INPUT_FILE"; }
    if index == 1 { return "SH38_DATA_REPORT"; }
    if index == 2 { return "SH38_DOWNLOADER"; }
    if index == 3 { return "SH38_TASK_PIPELINE"; }
    if index == 4 { return "SH38_LIVE_DOCUMENT"; }
    if index == 5 { return "SH38_HTTP_SERVICE"; }
    if index == 6 { return "SH38_BINARY_TOOL"; }
    return "";
}

unsafe text sh39_programs38_store(ref Sh39Programs38Suite suite, text value) {
    usize start = suite.command_storage.length; d_put(suite.command_storage, value);
    if !suite.command_storage.ok { suite.gate.ok = false; return ""; }
    return text.from_utf8(suite.command_storage.data + start, text.byte_length(value));
}

unsafe text sh39_programs38_id(usize program, text name) { return text.concat(text.concat(sh39_programs38_name(program), ":"), name); }

unsafe text sh39_programs38_case_directory(ref Sh39Programs38Suite suite, usize program, text name) {
    text directory = sh39_reference_path(suite.gate.output, text.concat(text.concat("case-", sh39_programs38_name(program)), text.concat("-", name)));
    bool ok = program < 7 && sh39_relative_path(name) && sh39_links_attributes(directory) == 4294967295 && cli_release_ensure_directory(directory);
    sh39_gate_assert(suite.gate, sh39_programs38_id(program, text.concat(name, ":directory")), ok); return directory;
}

unsafe text sh39_programs38_command(ref Sh39Programs38Suite suite, usize program, text arguments) {
    if program >= 7 { return ""; } return text.concat(suite.commands[program], arguments);
}

unsafe bool sh39_programs38_effect(ref Sh39Programs38Suite suite, usize program, text name, bool passed) {
    return sh39_gate_assert(suite.gate, sh39_programs38_id(program, name), passed);
}

unsafe bool sh39_programs38_file_equal(text filename, text expected) { return sh39_gate_file_equals(filename, expected); }

unsafe bool sh39_programs38_no_stages(text directory, text pattern) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel); usize first; usize close;
    status found = sh28_platform_symbol(kernel, "FindFirstFileW", out first); status closed = sh28_platform_symbol(kernel, "FindClose", out close);
    if !found.ok || !closed.ok { return false; }
    ptr byte wide = sh28_platform_utf16(sh39_reference_path(directory, pattern)); ptr byte data = memory.alloc(592);
    scope memory.free(wide); scope memory.free(data); if wide == null || data == null { return false; }
    usize[2] arguments = {sh28_platform_word(wide), sh28_platform_word(data)};
    usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { return sh39_capture_error() == 2; }
    usize[1] closing = {handle}; sh28_platform_call(close, reinterpret(ptr byte, &closing), 1); return false;
}

unsafe bool sh39_programs38_main(text authored) {
    Sh39MetadataUnit unit = sh39_unit_create(authored); bool found = false; usize token = 0;
    while unit.ok && token + 3 < unit.tokens.length {
        if sh39_commands_token(unit, token, "i32") && sh39_commands_token(unit, token + 1, "main") &&
            sh39_commands_token(unit, token + 2, "(") && sh39_commands_token(unit, token + 3, ")") { found = true; }
        token = token + 1;
    }
    bool ok = unit.ok && found; sh39_unit_destroy(unit); return ok;
}

// Validate the full transitive source manifest, including the original duplicate,
// missing and escaping-source rejections, before using the shared project writer.
unsafe bool sh39_programs38_manifest(ref Sh39Programs38Suite suite, text authored) {
    bool ok = sh39_gate_bind(suite.gate, "standard_library/openc.project.json");
    DBuffer raw = sh39_gate_read(sh39_reference_path(suite.gate.root, "standard_library/openc.project.json"), 131072);
    Sh39ReferenceJson sdk = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw); usize modules = sh39_jfield(sdk, 0, "modules");
    Sh39ReferenceGateNames pending = sh39_gate_names_create(); Sh39ReferenceGateNames selected = sh39_gate_names_create();
    text[7] base = {"system.io", "system.file", "system.memory", "system.path", "system.process", "system.text", "system.script"}; usize index = 0;
    while index < 7 { ok = sh39_gate_name_add(pending, base[index]) && ok; index = index + 1; }
    ok = ok && sdk.ok && sh39_jkind(sdk, modules, 1) && sh39_gate_imports(authored, pending, true); index = 0;
    while ok && index < pending.records.length {
        text module = sh39_gate_name(pending, index); index = index + 1;
        if sh39_gate_name_find(selected, module) < selected.records.length { continue; }
        ok = sh39_gate_name_add(selected, module); usize files = sh39_jfield(sdk, modules, module);
        ok = ok && sh39_jkind(sdk, files, 2) && sh39_jcount(sdk, files) > 0;
        Sh39ReferenceGateNames paths = sh39_gate_names_create(); usize source = 0;
        while ok && source < sh39_jcount(sdk, files) {
            text relative = sh39_jstr(sdk, sh39_jat(sdk, files, source));
            ok = sh39_relative_path(relative) && sh39_gate_name_find(paths, relative) == paths.records.length && sh39_gate_name_add(paths, relative);
            text logical = text.concat("standard_library/", relative); ok = ok && sh39_gate_bind(suite.gate, logical);
            DBuffer dependency = sh39_gate_read(sh39_reference_path(suite.gate.root, logical), 4194304);
            ok = ok && dependency.ok && sh39_gate_imports(d_buffer_text(dependency), pending, false);
            d_buffer_destroy(dependency); source = source + 1;
        }
        sh39_gate_names_destroy(paths);
    }
    ok = ok && sdk.ok; sh39_jdestroy(sdk); sh39_gate_names_destroy(pending); sh39_gate_names_destroy(selected); return ok;
}

unsafe bool sh39_programs38_prepare(ref Sh39Programs38Suite suite, text name, text authored, bool script, ref text command) {
    bool source_ok = sh39_programs38_main(authored) && sh39_programs38_manifest(suite, authored);
    sh39_gate_assert(suite.gate, text.concat(name, ":safe-main-and-transitive-manifest"), source_ok);
    DBuffer invocation = d_buffer_create(32768);
    bool ok = source_ok && sh39_gate_prepare(suite.gate, name, "", authored, true, true, script, !script, invocation);
    command = sh39_programs38_store(suite, d_buffer_text(invocation)); d_buffer_destroy(invocation); return ok && command != "";
}

unsafe bool sh39_programs38_stderr(text diagnostic, text expected, usize mode) {
    if mode == 0 { return diagnostic == expected; }
    if mode == 2 { return diagnostic == "producer-error\nconsumer-error\n" || diagnostic == "consumer-error\nproducer-error\n"; }
    DBuffer folded = d_buffer_create(text.byte_length(diagnostic) + 1); usize index = 0;
    while index < text.byte_length(diagnostic) { u8 value = byte_at_or_zero(diagnostic, index); if value >= 65 && value <= 90 { value = value + 32; } d_put_byte(folded, value); index = index + 1; }
    bool ok = native_contains(d_buffer_text(folded), expected); if expected == "utf-8|input" { ok = native_contains(d_buffer_text(folded), "utf-8") || native_contains(d_buffer_text(folded), "input"); }
    d_buffer_destroy(folded); return ok;
}

unsafe bool sh39_programs38_run(ref Sh39Programs38Suite suite, usize program, text name, text directory, text arguments,
    text input, text prompt, i32 code, bool nonzero, text expected_output, text expected_errors, usize stderr_mode) {
    text id = sh39_programs38_id(program, name); text command = sh39_programs38_command(suite, program, arguments);
    Sh39Programs38Host host = sh39_programs38_host_create(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_programs38_host_close(host_owner);
    bool interactive = prompt != "" || input != "";
    bool ran = suite.prepared[program] && sh39_programs38_host_start(command, directory, 90000, interactive, host);
    if ran && prompt != "" {
        while ran && !host.child.observed && !native_contains(d_buffer_text(host.child.output), prompt) { ran = sh39_programs38_host_step(host); if ran { sh39_capture_sleep(1); } }
        ran = ran && sh39_programs38_input(host, prompt, input);
    } else if ran && interactive { ran = sh39_programs38_input(host, "", input); }
    bool waited = ran && sh39_programs38_wait(host);
    bool recorded = sh39_programs38_record(suite.gate, id, command, directory, host, code, nonzero);
    bool passed = waited && recorded && sh39_gate_text_equal(host.child.output, expected_output) && sh39_programs38_stderr(d_buffer_text(host.child.errors), expected_errors, stderr_mode);
    return sh39_gate_case(suite.gate, id, passed);
}

unsafe bool sh39_reference_programs38_gate(text compiler, text root, text output, bool script, ref DBuffer report) {
    text name = "sh38-programs-native"; if script { name = "sh38-programs-script"; }
    Sh39Programs38Suite suite = Sh39Programs38Suite{gate = sh39_gate_create(compiler, root, output, name, script),
        commands = {"", "", "", "", "", "", ""}, prepared = {false, false, false, false, false, false, false}, command_storage = d_buffer_create(524288)};
    usize index = 0;
    bool authority = sh39_gate_bind(suite.gate, "compiler/selfhost/verify_sh38_programs.py") && sh39_gate_bind(suite.gate, "proposals/0002-friendly-scripting/qualification.json");
    DBuffer definition = sh39_gate_read(sh39_reference_path(root, "proposals/0002-friendly-scripting/qualification.json"), 262144);
    Sh39ReferenceJson spec = sh39_jcreate(d_buffer_text(definition)); d_buffer_destroy(definition);
    usize programs = sh39_jfield(spec, 0, "acceptance_programs"); bool inventory = spec.ok && sh39_jkind(spec, programs, 2) && sh39_jcount(spec, programs) == 7;
    index = 0; while inventory && index < 7 { inventory = sh39_jstr(spec, sh39_jat(spec, programs, index)) == sh39_programs38_name(index); index = index + 1; }
    bool size = sh39_jnumber(spec, 0, "hard_limit_bytes") == 12582912 && suite.gate.compiler_bytes <= 12582912;
    sh39_gate_assert(suite.gate, "seven-program-inventory-original-12MiB-limit", authority && inventory && spec.ok && size); sh39_jdestroy(spec);
    index = 0;
    while index < 7 {
        text program = sh39_programs38_name(index); text folder = text.concat("programs/", program); bool maintained = true;
        text[3] filenames = {"main.p", "openc.project.json", "README.md"}; usize file_index = 0;
        while file_index < 3 {
            text relative = text.concat(text.concat(folder, "/"), filenames[file_index]);
            DBuffer input = sh39_gate_read(sh39_reference_path(root, relative), 4194304);
            maintained = input.ok && input.length != 0 && sh39_gate_bind(suite.gate, relative) && maintained; d_buffer_destroy(input); file_index = file_index + 1;
        }
        DBuffer authored = d_buffer_create(4194304); bool read = sh39_ref_read_lf(root, text.concat(folder, "/main.p"), 4194303, authored);
        text invocation = ""; bool prepared = maintained && read && sh39_programs38_prepare(suite, program, d_buffer_text(authored), script, invocation);
        suite.commands[index] = invocation; suite.prepared[index] = prepared;
        sh39_gate_assert(suite.gate, text.concat(program, ":required-preparation"), prepared); d_buffer_destroy(authored); index = index + 1;
    }
    sh39_gate_assert(suite.gate, "all-twenty-one-maintained-program-inputs-present", sh39_programs38_missing_inputs(root) == 0);
    sh39_programs38_input_file(suite); sh39_programs38_data_report(suite); sh39_programs38_network(suite);
    sh39_programs38_documents(suite); sh39_programs38_binary(suite); sh39_programs38_pipeline(suite); sh39_programs38_paths(suite);
    // Per-program rows are derived from actual retained observations, never a
    // legacy report. Filesystem assertions remain independently fail-closed.
    index = 0;
    while index < 7 {
        usize observed = 0; usize passed = 0; JsonState state = JsonState{cursor = 0, failed = false};
        DBuffer rows = d_buffer_create(suite.gate.rows.length + 2); d_put(rows, "["); d_put(rows, d_buffer_text(suite.gate.rows)); d_put(rows, "]");
        while !state.failed {
            text row = sh39_scripting_next(d_buffer_text(rows), state); if row == "" { break; }
            text id = sh39_library_field(row, "id");
            if sh39_library_field(row, "kind") == "retained-case" && starts_with_ascii(id, 0, text.concat(sh39_programs38_name(index), ":")) {
                observed = observed + 1; if sh39_library_raw(row, "passed") == "true" { passed = passed + 1; }
            }
        }
        sh39_gate_assert(suite.gate, text.concat(sh39_programs38_name(index), ":complete-program"), suite.prepared[index] && !state.failed && observed == sh39_programs38_required(index) && observed == passed);
        d_buffer_destroy(rows); index = index + 1;
    }
    bool complete = sh39_gate_finish(suite.gate, 60, report); d_buffer_destroy(suite.command_storage); sh39_gate_destroy(suite.gate); return complete;
}

usize sh39_programs38_required(usize index) {
    if index == 0 { return 7; } if index == 1 { return 3; } if index == 2 { return 18; }
    if index == 3 { return 7; } if index == 4 { return 16; } if index == 5 { return 4; } if index == 6 { return 5; } return 0;
}
