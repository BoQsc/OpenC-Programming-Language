import system.file;
import system.io;
import system.memory;
import system.text;

usize sh39_data_gate_count(text gate) {
    if gate == "sh39-ownership-regressions" { return 45; }
    if gate == "sh39-sdk-collections-json-hash" { return 10; }
    return 0;
}

text sh39_data_case_name(bool ownership, usize index) {
    if ownership {
        text[15] names = {"direct_after_bad", "direct_double_bad", "direct_good", "direct_reserved_bad", "out_after_bad", "out_branch_good", "out_double_bad", "out_failure_edge_bad", "out_failure_good", "out_good", "out_reserved_bad", "out_unproven_bad", "out_wrong_guard_bad", "return_double_bad", "return_good"};
        if index < 15 { return names[index]; }
    } else {
        text[10] names = {"collections", "legacy", "negative_after_destroy", "negative_double_destroy", "negative_private_buffer", "negative_reserved_destroy", "sha256", "stream_limits", "stream_scalars", "streaming"};
        if index < 10 { return names[index]; }
    }
    return "";
}

text sh39_data_fixture_digest(bool ownership) {
    if ownership { return "a9c0514f56a928d325f055302a37e3e4b52cfa9ea3d7a1a780c9c6fb4f4faba6"; }
    return "ce3a303deace9218e9ed312ec4b64997f39dda2a8dce8827111870226923a491";
}

text sh39_data_input(bool ownership, usize index) {
    if index == 0 { return "tests/sh39/data/native_verifier/main.p"; }
    if index == 1 { return "tests/sh39/data/ownership/definitions.p"; }
    if index < 12 {
        text paths = "standard_library/system.data/source/data.p\0standard_library/system.data/source/collections.p\0standard_library/system.data/source/stream_json.p\0standard_library/system.utility/source/utility.p\0standard_library/system.memory/source/memory.p\0standard_library/system.text/source/text.p\0standard_library/system.io/source/io.p\0standard_library/system.file/source/file.p\0standard_library/system.process/source/process.p\0standard_library/system.path/source/path.p\0";
        return sh39_ci_table_value(paths, index - 2);
    }
    if ownership {
        if index < 27 { return text.concat("tests/sh39/data/ownership/", text.concat(sh39_data_case_name(true, index - 12), ".p")); }
    } else if index < 32 {
        text suffix = ".p"; if (index - 12) % 2 != 0 { suffix = ".golden"; }
        return text.concat("tests/sh39/data/", text.concat(sh39_data_case_name(false, (index - 12) / 2), suffix));
    }
    return "";
}

unsafe bool sh39_data_bindings(text root, bool ownership, ref DBuffer bindings, ref DBuffer fixtures, ref DBuffer report, bool emit) {
    usize count = 32; if ownership { count = 27; }
    bool okay = true; usize index = 0;
    if emit { d_put(report, "["); }
    while index < count {
        text relative = sh39_data_input(ownership, index);
        DBuffer digest = d_buffer_create(65);
        bool hashed = cli_workflow_sha256(sh39_library_join(root, relative), digest);
        okay = hashed && okay;
        d_put(bindings, relative); d_put_byte(bindings, 10); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10);
        if index < 2 || index >= 12 {
            d_put(fixtures, relative); d_put_byte(fixtures, 10); d_put(fixtures, d_buffer_text(digest)); d_put_byte(fixtures, 10);
        }
        if emit {
            if index != 0 { d_put_byte(report, 44); }
            d_put(report, "{\"path\":"); cli_json_text(report, relative); d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(digest)); d_put(report, "}");
        }
        d_buffer_destroy(digest); index = index + 1;
    }
    if emit { d_put(report, "]"); }
    return okay && bindings.ok && fixtures.ok && report.ok;
}

unsafe bool sh39_data_project(text root, text directory) {
    DBuffer project = d_buffer_create(16384);
    d_put(project, "{\"name\":\"sh39-maintained-data-verifier\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[");
    cli_json_text(project, sh39_library_join(root, sh39_data_input(false, 0))); d_put(project, "]");
    text modules = "data\0utility\0memory\0text\0io\0file\0process\0path\0";
    usize index = 0;
    while index < 8 {
        d_put(project, ",\"system."); d_put(project, sh39_ci_table_value(modules, index)); d_put(project, "\":[");
        text prefix = text.concat(text.concat("standard_library/system.", sh39_ci_table_value(modules, index)), "/source/");
        cli_json_text(project, sh39_library_join(root, text.concat(prefix, text.concat(sh39_ci_table_value(modules, index), ".p"))));
        if index == 0 {
            d_put_byte(project, 44); cli_json_text(project, sh39_library_join(root, text.concat(prefix, "collections.p")));
            d_put_byte(project, 44); cli_json_text(project, sh39_library_join(root, text.concat(prefix, "stream_json.p")));
        }
        d_put(project, "]"); index = index + 1;
    }
    d_put(project, "}}");
    bool written = project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project);
    d_buffer_destroy(project); return written;
}

unsafe bool sh39_data_observations(text json, text compiler, bool ownership) {
    usize required = 10; text group = "sdk";
    if ownership { required = 45; group = "ownership"; }
    if !sh39_json_valid(json) || sh39_library_field(json, "schema") != "openc.sh39.data_observations.v1" ||
        sh39_library_field(json, "compiler") != compiler || sh39_library_field(json, "group") != group ||
        sh39_library_raw(json, "partial") != "false" || sh39_library_field(json, "status") != "PASS" ||
        sh39_json_integer(json, "cases_total") != required || sh39_json_integer(json, "cases_passed") != required { return false; }
    text rows = sh39_library_raw(json, "observations"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        if count >= required { return false; }
        text expected = sh39_data_case_name(false, count);
        if ownership {
            text[3] suffixes = {".0", ".1", ".2"};
            expected = text.concat(sh39_data_case_name(true, count / 3), suffixes[count % 3]);
        }
        if sh39_library_field(row, "name") != expected || sh39_library_raw(row, "passed") != "true" { return false; }
        count = count + 1;
    }
    return !state.failed && count == required && state.cursor == text.byte_length(rows);
}

unsafe bool sh39_data_gate(text compiler, text root, text output, text gate, ref DBuffer report) {
    usize required = sh39_data_gate_count(gate); if required == 0 { return false; }
    bool ownership = required == 45; text group = "sdk"; if ownership { group = "ownership"; }
    bool fresh = sh39_library_mkdir(output);
    DBuffer compiler_hash = d_buffer_create(65); usize compiler_bytes = 0;
    bool identity = sh39_executable_identity(compiler, compiler_hash, compiler_bytes);
    DBuffer bindings = d_buffer_create(16384); DBuffer fixtures = d_buffer_create(16384); DBuffer fixture_hash = d_buffer_create(65);
    d_put(report, "{\"schema\":\"openc.sh39.data_gate.v1\",\"gate\":"); cli_json_text(report, gate);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"powershell_invoked\":false,\"partial\":false,\"compiler\":"); cli_json_text(report, compiler);
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash)); d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes);
    d_put(report, ",\"required_cases\":"); d_put_usize(report, required); d_put(report, ",\"source_bindings\":");
    bool sources = sh39_data_bindings(root, ownership, bindings, fixtures, report, true);
    winmd_sha256_hex(fixtures.data, fixtures.length, fixture_hash);
    bool admitted = fresh && identity && sources && fixture_hash.ok && d_buffer_text(fixture_hash) == sh39_data_fixture_digest(ownership);
    d_put(report, ",\"fixture_inventory_sha256\":"); cli_json_text(report, d_buffer_text(fixture_hash));
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " version");
    Sh39Capture version = sh39_capture_create(16384); ptr byte version_owner = reinterpret(ptr byte, &version); scope sh39_capture_destroy_owner(version_owner);
    bool identified = false;
    if admitted && command.ok { identified = sh39_process_capture(d_buffer_text(command), root, "", 30000, version); }
    DBuffer normalized = d_buffer_create(16384); sh39_library_replace(normalized, d_buffer_text(version.output), "\r\n", "\n");
    identified = identified && sh39_library_capture_ok(version, 268435456, 16384) && version.exit_code == 0 && version.errors.length == 0 && normalized.ok &&
        starts_with_ascii(d_buffer_text(normalized), 0, "OpenC ") && native_contains(d_buffer_text(normalized), "\ncompiler: OpenC self-hosted native\n") &&
        native_contains(d_buffer_text(normalized), text.concat("\nbuild-sha256: ", text.concat(d_buffer_text(compiler_hash), "\n")));
    d_put(report, ",\"identity_measurement\":"); sh39_capture_report(report, version);
    text binary = sh39_library_join(output, "data-verifier.exe");
    bool prepared = admitted && identified && sh39_data_project(root, output);
    command.length = 0; sh39_host_quote(command, compiler); d_put(command, " build");
    sh39_library_arg(command, text.concat("--project=", sh39_library_join(output, "openc.project.json")));
    sh39_library_arg(command, text.concat("--output=", binary)); d_put(command, " --no-cache");
    Sh39Capture build = sh39_capture_create(262144); ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner);
    bool built = false;
    if prepared && command.ok { built = sh39_process_capture(d_buffer_text(command), root, "", 300000, build); }
    built = built && sh39_library_capture_ok(build, 268435456, 262144) && build.exit_code == 0;
    d_put(report, ",\"build_command\":"); cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"build_measurement\":"); sh39_capture_report(report, build);
    DBuffer verifier_hash = d_buffer_create(65); bool verifier_bound = built && cli_workflow_sha256(binary, verifier_hash);
    text results = sh39_library_join(output, "results");
    command.length = 0; sh39_host_quote(command, binary); sh39_library_arg(command, root); sh39_library_arg(command, compiler);
    sh39_library_arg(command, results); sh39_library_arg(command, group);
    Sh39Capture run = sh39_capture_create(262144); ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner);
    bool executed = false;
    if verifier_bound && command.ok { executed = sh39_process_capture(d_buffer_text(command), root, "", 300000, run); }
    executed = executed && sh39_library_capture_ok(run, 268435456, 262144) && run.exit_code == 0 && run.errors.length == 0;
    d_put(report, ",\"run_command\":"); cli_json_text(report, d_buffer_text(command)); d_put(report, ",\"run_measurement\":"); sh39_capture_report(report, run);
    text observations_path = sh39_library_join(results, "observations.json");
    DBuffer observations = sh39_library_read(observations_path, 16384); DBuffer observations_hash = d_buffer_create(65);
    bool observed = executed && observations.ok && sh39_data_observations(d_buffer_text(observations), compiler, ownership) && cli_workflow_sha256(observations_path, observations_hash);
    d_put(report, ",\"observations_report\":"); cli_json_text(report, observations_path);
    d_put(report, ",\"observations_sha256\":"); cli_json_text(report, d_buffer_text(observations_hash)); d_put(report, ",\"observations\":");
    if observations.ok && sh39_json_valid(d_buffer_text(observations)) { d_put(report, d_buffer_text(observations)); } else { d_put(report, "null"); }
    DBuffer after = d_buffer_create(16384); DBuffer after_fixtures = d_buffer_create(16384);
    bool unchanged = sh39_data_bindings(root, ownership, after, after_fixtures, report, false) && sh39_library_same(bindings, after) &&
        sh39_hash_matches(compiler, d_buffer_text(compiler_hash)) && verifier_bound && sh39_hash_matches(binary, d_buffer_text(verifier_hash));
    bool success = admitted && identified && built && observed && unchanged && report.ok;
    d_put(report, ",\"verifier_sha256\":"); cli_json_text(report, d_buffer_text(verifier_hash));
    d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"cases_completed\":"); if observations.ok { d_put_usize(report, sh39_json_integer(d_buffer_text(observations), "cases_total")); } else { d_put_usize(report, 0); }
    d_put(report, ",\"cases_passed\":"); if observations.ok { d_put_usize(report, sh39_json_integer(d_buffer_text(observations), "cases_passed")); } else { d_put_usize(report, 0); }
    d_put(report, ",\"guard_contract\":{\"runner\":\"sh39_process_capture\",\"process_and_job_private_limit\":268435456,\"sampled_verifier_working_set_limit\":67108864,\"capture_limit\":262144,\"timeout_ms\":300000,\"nested_children\":\"system.process.execute: suspended assignment, 256MiB job, bounded timeout and capture\"},\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = fresh && report.ok && sh39_write_new(sh39_library_join(output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(compiler_hash); d_buffer_destroy(bindings); d_buffer_destroy(fixtures); d_buffer_destroy(fixture_hash);
    d_buffer_destroy(command); d_buffer_destroy(normalized); d_buffer_destroy(verifier_hash); d_buffer_destroy(observations); d_buffer_destroy(observations_hash);
    d_buffer_destroy(after); d_buffer_destroy(after_fixtures); return success && written;
}
