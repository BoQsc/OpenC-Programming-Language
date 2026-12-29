import system.file;
import system.io;
import system.memory;
import system.text;

usize sh39_native_gate_count(text name) {
    if name == "native-semantics" { return 45; }
    if name == "native-outputs" { return 14; }
    return 0;
}

text sh39_native_gate_digest(text name) {
    if name == "native-semantics" { return "67ccf67201605fcae9cdffad3548fbfc072368e013bc44fe7cefa1766416c744"; }
    if name == "native-outputs" { return "ff8104125a80eea9f24360ed6ffe3c983572b79abe74ea55fc2508b970cc149e"; }
    return "";
}

text sh39_native_authority_digest(text name) {
    if name == "native-semantics" { return "cb5cd12b651161aa296e0a2684f91a80376f7e73f16b97dd59821aba77d3238b"; }
    if name == "native-outputs" { return "0876a1b7405ed90804bbcedfbf6a807b9c3a966e198619461a217ce85d2620e6"; }
    return "";
}

unsafe bool sh39_native_public_project(text directory) {
    DBuffer project = d_buffer_create(4096);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app\":[\"main.p\"]");
    text[6] modules = {"file", "io", "memory", "path", "process", "text"}; usize index = 0;
    while index < 6 {
        d_put(project, ",\"system."); d_put(project, modules[index]); d_put(project, "\":[\"@openc/standard_library/system.");
        d_put(project, modules[index]); d_put(project, "/source/"); d_put(project, modules[index]); d_put(project, ".p\"]");
        index = index + 1;
    }
    d_put(project, "}}"); bool written = project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project);
    d_buffer_destroy(project); return written;
}

unsafe bool sh39_native_inventory(text spec, text gate) {
    usize required = sh39_native_gate_count(gate);
    if required == 0 || !sh39_json_valid(spec) || sh39_library_field(spec, "schema") != "openc.sh39.native_inventory.v1" ||
        sh39_library_field(spec, "gate") != gate || sh39_json_integer(spec, "case_count") != required ||
        sh39_library_raw(spec, "allow_selection") != "false" { return false; }
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false};
    DBuffer names = d_buffer_create(16384); d_put_byte(names, 10); usize count = 0; bool valid = true;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        text name = sh39_library_field(row, "name"); text mode = sh39_library_field(row, "mode");
        DBuffer key = d_buffer_create(128); d_put_byte(key, 10); d_put(key, name); d_put_byte(key, 10);
        valid = valid && sh39_semantic_name(name) && key.ok && !native_contains(d_buffer_text(names), d_buffer_text(key)) &&
            sh39_library_field(row, "source") != "" && (mode == "accept" || mode == "reject" || mode == "checked-failure");
        d_put(names, name); d_put_byte(names, 10); d_buffer_destroy(key);
        count = count + 1; if count > required { valid = false; break; }
    }
    valid = valid && names.ok && !state.failed && count == required; d_buffer_destroy(names); return valid;
}

unsafe bool sh39_native_original(text root, text row) {
    text filename = sh39_library_field(row, "original_source"); if filename == "" { return true; }
    if !sh39_relative_safe(filename) { return false; }
    DBuffer original = sh39_library_read(sh39_library_join(root, filename), 131072);
    bool same = original.ok && d_buffer_text(original) == sh39_library_field(row, "source"); d_buffer_destroy(original); return same;
}

unsafe i32 sh39_native_result(text row) {
    text number = sh39_library_raw(row, "result");
    if byte_at_or_zero(number, 0) == 45 {
        return -cast(i32, native_parse_usize(sh39_library_slice(number, 1, text.byte_length(number) - 1)));
    }
    return cast(i32, native_parse_usize(number));
}

unsafe bool sh39_native_case(text compiler, text root, text output, text gate, text row, bool admitted, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text directory = sh39_library_join(output, name);
    text source = sh39_library_field(row, "source"); text mode = sh39_library_field(row, "mode");
    bool prepared = admitted && sh39_library_mkdir(directory) && sh39_native_original(root, row) &&
        sh39_library_put_file(sh39_library_join(directory, "main.p"), source);
    bool public_wrappers = gate == "native-outputs";
    if public_wrappers { prepared = prepared && sh39_native_public_project(directory); }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build");
    if public_wrappers { sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json"))); }
    else { sh39_library_arg(command, sh39_library_join(directory, "main.p")); }
    text program = sh39_library_join(directory, "program.exe"); sh39_library_arg(command, text.concat("--output=", program)); d_put(command, " --no-cache");
    Sh39Capture build = sh39_capture_create(8388608); ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner);
    bool built = false; usize timeout = 20000; if public_wrappers { timeout = 30000; }
    if prepared && command.ok { built = sh39_process_capture(d_buffer_text(command), directory, "", timeout, build); }
    built = built && sh39_library_capture_ok(build, 268435456, 8388608);
    d_put(report, "{\"name\":"); cli_json_text(report, name); d_put(report, ",\"source_sha256\":");
    DBuffer hash = d_buffer_create(65); winmd_sha256_hex(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))), text.byte_length(source), hash);
    cli_json_text(report, d_buffer_text(hash)); d_buffer_destroy(hash);
    d_put(report, ",\"build_command\":"); cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"build\":"); sh39_capture_report(report, build);
    bool passed = false;
    if mode == "reject" {
        DBuffer diagnostic = d_buffer_create(build.output.length + build.errors.length + 1);
        d_put_raw(diagnostic, build.output.data, build.output.length); d_put_raw(diagnostic, build.errors.data, build.errors.length);
        text message = d_buffer_text(diagnostic);
        passed = built && build.exit_code == 1 && diagnostic.ok && (native_contains(message, "ACCEPTANCE_ERROR") || native_contains(message, "error[OPENC-ACCEPTANCE]") ||
            native_contains(message, "SEMANTIC_ERROR") || native_contains(message, "ERROR ") || native_contains(message, "OPENC-BACKEND-SYNTAX")) &&
            sh39_library_attributes(program) == 4294967295;
        d_buffer_destroy(diagnostic);
    } else {
        command.length = 0; sh39_host_quote(command, program);
        Sh39Capture run = sh39_capture_create(1048576); ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner);
        bool executed = false;
        if built && build.exit_code == 0 && command.ok { executed = sh39_process_capture(d_buffer_text(command), directory, "", 10000, run); }
        passed = executed && sh39_library_capture_ok(run, 268435456, 1048576);
        if mode == "checked-failure" {
            passed = passed && run.exit_code == 70 && run.output.length == 0 &&
                (d_buffer_text(run.errors) == "OpenC checked failure\n" || d_buffer_text(run.errors) == "OpenC checked failure\r\n");
        } else {
            DBuffer normalized = d_buffer_create(run.output.length + 1);
            if public_wrappers { sh39_library_replace(normalized, d_buffer_text(run.output), "\r\n", "\n"); }
            else { d_put_raw(normalized, run.output.data, run.output.length); }
            passed = passed && run.exit_code == sh39_native_result(row) && normalized.ok &&
                d_buffer_text(normalized) == sh39_library_field(row, "stdout") && run.errors.length == 0;
            d_buffer_destroy(normalized);
        }
        d_put(report, ",\"run\":"); sh39_capture_report(report, run);
    }
    passed = passed && sh39_native_original(root, row);
    d_put(report, ",\"passed\":"); native_put_bool(report, passed); d_put(report, "}"); d_buffer_destroy(command);
    io.print(gate); io.print(" "); io.print(name); if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
    return passed && report.ok;
}

unsafe bool sh39_native_gate(text compiler, text root, text output, text gate, ref DBuffer report) {
    usize required = sh39_native_gate_count(gate); text inventory_path = sh39_library_join(root, text.concat("tests/sh39/native-gates/", text.concat(gate, ".json")));
    DBuffer inventory = sh39_library_read(inventory_path, 2097152); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    text spec = d_buffer_text(inventory); DBuffer compiler_hash = d_buffer_create(65);
    bool admitted = required != 0 && inventory.ok && sh39_native_inventory(spec, gate) &&
        sh39_library_hash(inventory_path, sh39_native_gate_digest(gate)) &&
        sh39_library_hash(sh39_library_join(root, sh39_library_field(spec, "authority")), sh39_native_authority_digest(gate)) &&
        cli_workflow_sha256(compiler, compiler_hash);
    bool created = admitted && sh39_library_mkdir(output);
    d_put(report, "{\"schema\":\"openc.sh39.native_gate.v1\",\"gate\":"); cli_json_text(report, gate);
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"required_cases\":"); d_put_usize(report, required); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while created && !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        if sh39_native_case(compiler, root, output, gate, row, true, report) { passed = passed + 1; }
        count = count + 1; if count > required { break; }
    }
    bool unchanged = admitted && sh39_hash_matches(compiler, d_buffer_text(compiler_hash)) && sh39_library_hash(inventory_path, sh39_native_gate_digest(gate)) &&
        sh39_library_hash(sh39_library_join(root, sh39_library_field(spec, "authority")), sh39_native_authority_digest(gate));
    bool success = created && unchanged && !state.failed && count == required && passed == required && report.ok;
    d_put(report, "],\"cases_completed\":"); d_put_usize(report, count); d_put(report, ",\"cases_passed\":"); d_put_usize(report, passed);
    d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"partial\":false,\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = created && report.ok && sh39_write_new(sh39_library_join(output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(compiler_hash); return success && written;
}
