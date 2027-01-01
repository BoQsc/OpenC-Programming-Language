import system.memory;
import system.path;
import system.text;

unsafe Sh39Capture sh39_contract38_capture_fixture() {
    Sh39Capture sample = sh39_capture_create(65536);
    sample.launched = true; sample.complete = true; sample.guarded_before_execution = true; sample.exit_observed = true;
    sample.exit_code = 0; sample.elapsed_ms = 1; sample.elapsed_ticks = 10000; sample.ticks_per_second = 10000000;
    sample.peak_private = 4194304; sample.peak_job_private = 4194304; sample.peak_working_set = 4194304; return sample;
}

unsafe bool sh39_contract38_receipt_fixture(text compiler, text directory, ref DBuffer receipt) {
    text project = sh39_library_join(directory, "openc.project.json"); text program = sh39_library_join(directory, "program.exe");
    bool ready = cli_release_ensure_directory(directory) && sh39_library_put_file(project, "{}\n") && sh39_library_put_file(program, "unit artifact bytes, never executed\n");
    DBuffer image_hash = d_buffer_create(64); DBuffer project_hash = d_buffer_create(64); DBuffer program_hash = d_buffer_create(64);
    ready = ready && cli_workflow_sha256(compiler, image_hash) && cli_workflow_sha256(project, project_hash) && cli_workflow_sha256(program, program_hash);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, compiler); d_put(command, " build");
    sh39_library_arg(command, text.concat("--project=", project)); sh39_library_arg(command, text.concat("--output=", program)); d_put(command, " --no-cache");
    Sh39Capture sample = sh39_contract38_capture_fixture();
    d_put(receipt, "{\"unit_fixture_not_qualification\":true,\"build_command\":"); cli_json_text(receipt, d_buffer_text(command)); d_put(receipt, ",\"compiler_measurement\":");
    sh39_compiler_observation_json(receipt, d_buffer_text(command), d_buffer_text(image_hash), project, d_buffer_text(project_hash), sample);
    d_put(receipt, ",\"built_program\":"); cli_json_text(receipt, program); d_put(receipt, ",\"built_program_sha256\":"); cli_json_text(receipt, d_buffer_text(program_hash)); d_put_byte(receipt, 125);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &sample)); d_buffer_destroy(command); d_buffer_destroy(image_hash); d_buffer_destroy(project_hash); d_buffer_destroy(program_hash); return ready && receipt.ok;
}

unsafe bool sh39_contract38_artifact_binding(text output) {
    text directory = sh39_library_join(output, "receipt-unit"); text compiler = sh39_library_join(directory, "compiler with spaces.unit");
    bool ready = cli_release_ensure_directory(directory) && sh39_library_put_file(compiler, "unit compiler identity, never executed\n");
    DBuffer record = d_buffer_create(65536); ready = ready && sh39_contract38_receipt_fixture(compiler, directory, record);
    bool valid = ready && sh39_library_build_evidence(d_buffer_text(record), compiler, directory, false);
    text program = sh39_library_join(directory, "program.exe"); text project = sh39_library_join(directory, "openc.project.json");
    valid = valid && sh39_library_put_file(program, "changed after observation\n") && !sh39_library_build_evidence(d_buffer_text(record), compiler, directory, false);
    valid = valid && sh39_library_put_file(program, "unit artifact bytes, never executed\n") && sh39_library_put_file(project, "{\"changed\":true}\n") &&
        !sh39_library_build_evidence(d_buffer_text(record), compiler, directory, false);
    valid = valid && sh39_library_put_file(project, "{}\n") && sh39_library_put_file(compiler, "changed compiler identity\n") &&
        !sh39_library_build_evidence(d_buffer_text(record), compiler, directory, false);
    valid = valid && sh39_library_put_file(compiler, "unit compiler identity, never executed\n") && sh39_library_build_evidence(d_buffer_text(record), compiler, directory, false);
    d_buffer_destroy(record); return valid;
}

unsafe bool sh39_contract38_preparation_fixture(text compiler, text directory, bool script, ref DBuffer report) {
    text project = sh39_library_join(directory, "openc.project.json"); bool ready = cli_release_ensure_directory(directory) && sh39_library_put_file(project, "{}\n");
    DBuffer image_hash = d_buffer_create(64); DBuffer project_hash = d_buffer_create(64); ready = ready && cli_workflow_sha256(compiler, image_hash) && cli_workflow_sha256(project, project_hash);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, compiler); d_put(command, " check"); sh39_library_arg(command, text.concat("--project=", project));
    Sh39Capture sample = sh39_contract38_capture_fixture(); d_put(report, "{\"unit_fixture_not_qualification\":true,\"check\":");
    sh39_compiler_observation_json(report, d_buffer_text(command), d_buffer_text(image_hash), project, d_buffer_text(project_hash), sample);
    if !script { d_put(report, ",\"build\":"); ready = sh39_contract38_receipt_fixture(compiler, directory, report) && ready; }
    d_put_byte(report, 125); sh39_capture_destroy_owner(reinterpret(ptr byte, &sample)); d_buffer_destroy(image_hash); d_buffer_destroy(project_hash); d_buffer_destroy(command); return ready && report.ok;
}

unsafe bool sh39_contract38_eight_compilers(text output) {
    text directory = sh39_library_join(output, "network-eight-unit"); text compiler = sh39_library_join(directory, "compiler with spaces.unit");
    bool ready = cli_release_ensure_directory(directory) && sh39_library_put_file(compiler, "unit compiler identity, never executed\n");
    DBuffer report = d_buffer_create(262144); d_put(report, "{\"unit_fixture_not_qualification\":true,\"preparations\":["); usize mode = 0;
    while mode < 2 {
        if mode != 0 { d_put_byte(report, 44); } text spelling = "native"; if mode == 1 { spelling = "script"; }
        d_put(report, "{\"mode\":"); cli_json_text(report, spelling); d_put(report, ",\"client\":");
        ready = sh39_contract38_preparation_fixture(compiler, sh39_library_join(directory, text.concat("client-", spelling)), mode == 1, report) && ready;
        d_put(report, ",\"server\":"); ready = sh39_contract38_preparation_fixture(compiler, sh39_library_join(directory, text.concat("server-", spelling)), mode == 1, report) && ready;
        d_put_byte(report, 125); mode = mode + 1;
    }
    d_put(report, "],\"load\":{\"server_build\":"); ready = sh39_contract38_preparation_fixture(compiler, sh39_library_join(directory, "server-load"), false, report) && ready; d_put(report, "}}");
    bool valid = ready && report.ok && sh39_network_compiler_evidence(d_buffer_text(report), compiler, directory); usize mutation = 0;
    while valid && mutation < 8 {
        Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
        ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report)); ptr Sh39CDNode preparation = null;
        if mutation < 6 {
            usize ordinal = 0; if mutation >= 4 { ordinal = 1; }
            text role = "client"; if mutation == 2 || mutation == 3 || mutation == 5 { role = "server"; }
            preparation = cd_get(cd_at(cd_get(changed, "preparations"), ordinal), role);
        } else { preparation = cd_get(cd_get(changed, "load"), "server_build"); }
        bool build = mutation == 1 || mutation == 3 || mutation == 7;
        if build { cd_set(context, cd_get(preparation, "build"), "compiler_measurement", cd_new(context, 0, "")); }
        else { cd_set(context, preparation, "check", cd_new(context, 0, "")); }
        DBuffer raw = d_buffer_create(262144); cd_emit(changed, raw); valid = context.ok && raw.ok && !sh39_network_compiler_evidence(d_buffer_text(raw), compiler, directory); d_buffer_destroy(raw); mutation = mutation + 1;
    }
    d_buffer_destroy(report); return valid;
}

unsafe bool sh39_contract38_real_compiler(ref Sh39ReferenceGate gate) {
    text directory = sh39_reference_path(gate.output, "real-compiler-receipt"); bool ready = cli_release_ensure_directory(directory) &&
        sh39_library_put_file(sh39_library_join(directory, "main.p"), "i32 main() { return 0; }\n") &&
        sh39_library_put_file(sh39_library_join(directory, "openc.project.json"), "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"unit.main\":[\"main.p\"]}}");
    DBuffer receipt = d_buffer_create(65536); d_put_byte(receipt, 123); bool built = ready && sh39_library_build(gate.compiler, gate.root, directory, false, receipt); d_put_byte(receipt, 125);
    bool valid = built && receipt.ok && sh39_library_build_evidence(d_buffer_text(receipt), gate.compiler, directory, false);
    sh39_gate_row_begin(gate, "contract-real-compiler-proof", valid); d_put(gate.rows, ",\"compiler_receipt\":");
    if receipt.ok { d_put(gate.rows, d_buffer_text(receipt)); } else { d_put(gate.rows, "null"); } d_put_byte(gate.rows, 125); d_buffer_destroy(receipt); return valid;
}

unsafe bool sh39_contract38_runtime_bindings(text output) {
    text directory = sh39_library_join(output, "binding-unit"); text project = sh39_library_join(directory, "openc.project.json");
    text source = sh39_library_join(directory, "runtime.p"); text profile = sh39_library_join(directory, "profile.json");
    bool ready = cli_release_ensure_directory(directory) && sh39_library_put_file(project, "{\"modules\":{\"runtime\":[\"runtime.p\"]}}\n") &&
        sh39_library_put_file(source, "i32 unit_runtime() { return 0; }\n") && sh39_library_put_file(profile, "{\"unit_profile\":true}\n");
    DBuffer before = d_buffer_create(4096); DBuffer after = d_buffer_create(4096); DBuffer profile_hash = d_buffer_create(64);
    bool valid = ready && sh39_library_runtime_sources(project, before) && sh39_library_runtime_sources(project, after) && sh39_library_same(before, after) && cli_workflow_sha256(profile, profile_hash);
    valid = valid && sh39_library_put_file(source, "i32 unit_runtime() { return 1; }\n"); after.length = 0;
    valid = valid && sh39_library_runtime_sources(project, after) && !sh39_library_same(before, after) && sh39_hash_matches(profile, d_buffer_text(profile_hash));
    valid = valid && sh39_library_put_file(source, "i32 unit_runtime() { return 0; }\n") && sh39_library_put_file(profile, "{\"unit_profile\":false}\n") && !sh39_hash_matches(profile, d_buffer_text(profile_hash));
    valid = valid && sh39_library_put_file(project, "{\"modules\":{\"changed\":[\"runtime.p\"]}}\n"); after.length = 0;
    valid = valid && sh39_library_runtime_sources(project, after) && !sh39_library_same(before, after);
    d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(profile_hash); return valid;
}

unsafe bool sh39_contract38_missing_provider(ref Sh39ReferenceGate gate) {
    Sh28Host host = sh39_scripting_host(); bool valid = true; usize mode = 0;
    while mode < 2 {
        text name = "provider-failed-native"; if mode == 1 { name = "provider-failed-coff"; }
        DBuffer observations = d_buffer_create(65536);
        bool succeeded = sh39_scripting_provider(sh39_reference_path(gate.output, "not-a-compiler.exe"), sh39_reference_path(gate.output, name), mode == 1, host, observations);
        valid = valid && !succeeded && observations.ok && sh39_json_valid(d_buffer_text(observations)) &&
            sh39_json_field(d_buffer_text(observations), "guard_succeeded") == "false" && sh39_json_field(d_buffer_text(observations), "exit_observed") == "false" &&
            sh39_json_field(d_buffer_text(observations), "exit_code") == "null";
        d_buffer_destroy(observations); mode = mode + 1;
    }
    sh28_host_free(host); return valid;
}

unsafe bool sh39_contract38_driver_binding(text root, text output) {
    text directory = sh39_library_join(output, "driver-binding-unit"); text resolved = sh39_library_join(directory, "resolved");
    text base_relative = "proposals/0002-friendly-scripting/fixtures/network-load-profile.json";
    text driver_relative = "compiler/selfhost/verify_sh38_network.py";
    DBuffer base = sh39_library_read(sh39_library_join(root, base_relative), 131072); DBuffer driver = sh39_library_read(sh39_library_join(root, driver_relative), 131072);
    text base_path = sh39_library_join(directory, base_relative); text driver_path = sh39_library_join(directory, driver_relative);
    bool ready = base.ok && driver.ok && cli_release_ensure_directory(path.directory(base_path)) && cli_release_ensure_directory(path.directory(driver_path)) &&
        cli_release_ensure_directory(resolved) && sh39_library_write(base_path, base) && sh39_library_write(driver_path, driver);
    DBuffer profile = d_buffer_create(131072); bool valid = ready && sh39_network_profile_from(directory, resolved, "", profile);
    text fields = "hardware_requirements\0host_profile_schema\0driver_source\0driver_sha256\0independent_of_openc\0transport\0minimum_simultaneous_connections\0minimum_completed_requests\0minimum_duration_seconds\0maximum_p99_latency_ms\0maximum_server_private_bytes\0required_scenarios\0";
    usize index = 0;
    while valid && index < 12 { valid = sh39_network_profile_value_equal(sh39_json_field(d_buffer_text(profile), sh39_ci_table_value(fields, index)), sh39_json_field(d_buffer_text(base), sh39_ci_table_value(fields, index))); index = index + 1; }
    DBuffer before = d_buffer_create(64); text profile_path = sh39_library_join(resolved, "network-load-profile.json"); valid = valid && cli_workflow_sha256(profile_path, before);
    valid = valid && sh39_library_put_file(driver_path, "unit modified driver authority, never executed\n");
    DBuffer rejected = d_buffer_create(131072);
    valid = valid && !sh39_network_profile_from(directory, resolved, "", rejected) && sh39_hash_matches(profile_path, d_buffer_text(before)) && sh39_library_write(driver_path, driver);
    Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
    ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(base)); cd_puts(context, changed, "status", "NOT_FROZEN"); DBuffer invalid = d_buffer_create(131072); cd_emit(changed, invalid);
    valid = valid && context.ok && invalid.ok && sh39_library_write(base_path, invalid) && !sh39_network_profile_from(directory, resolved, "", rejected) &&
        sh39_hash_matches(profile_path, d_buffer_text(before)) && sh39_library_write(base_path, base);
    d_buffer_destroy(base); d_buffer_destroy(driver); d_buffer_destroy(profile); d_buffer_destroy(before); d_buffer_destroy(rejected); d_buffer_destroy(invalid); return valid;
}

unsafe bool sh39_contract38_files_inventory() {
    DBuffer report = d_buffer_create(262144); d_put(report, "{\"schema\":\"openc.sh39.filesystem_gate.v1\",\"unit_fixture_not_qualification\":true,\"status\":\"PASS\",\"partial\":false,\"libraries\":\"embedded\",\"execution\":\"both\",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"gui\":false,\"environment_restored\":true,\"source_and_compiler_unchanged\":true,\"cases_total\":42,\"cases_passed\":42,\"cases_completed\":42,\"cases\":[");
    Sh39Capture sample = sh39_contract38_capture_fixture(); usize index = 0;
    text digest = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    while index < 42 {
        if index != 0 { d_put_byte(report, 44); } text mode = "native"; if index % 2 == 1 { mode = "script"; }
        text name = sh39_files_name(false, index / 2); text id = text.concat(name, text.concat("-", mode));
        d_put(report, "{\"id\":"); cli_json_text(report, id); d_put(report, ",\"name\":"); cli_json_text(report, id); d_put(report, ",\"case_name\":"); cli_json_text(report, name);
        d_put(report, ",\"mode\":"); cli_json_text(report, mode); d_put(report, ",\"status\":\"PASS\",\"security_restored\":true,\"executed\":true,\"source_and_compiler_unchanged\":true,\"measurement\":"); sh39_files_capture_json(report, sample);
        if index % 2 == 0 { d_put(report, ",\"compiler_measurement\":"); sh39_compiler_observation_json(report, "unit fixture, never executed", digest, "unit-project.json", digest, sample); }
        d_put_byte(report, 125); sh28_platform_release_text(id); index = index + 1;
    }
    d_put(report, "]}"); sh39_capture_destroy_owner(reinterpret(ptr byte, &sample));
    bool valid = report.ok && sh39_files_report_shape(d_buffer_text(report), false); usize mutation = 0;
    while valid && mutation < 14 {
        Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
        ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report)); ptr Sh39CDNode rows = cd_get(changed, "cases"); ptr Sh39CDNode first = cd_at(rows, 0);
        if mutation == 0 { cd_set(context, changed, "cases", cd_arr(context)); }
        if mutation == 1 { (*rows).child = (*(*rows).child).next; }
        if mutation == 2 { cd_puts(context, cd_at(rows, 1), "id", cd_s(first, "id")); }
        if mutation == 3 { cd_puts(context, first, "mode", "script"); }
        if mutation == 4 { cd_set(context, first, "compiler_measurement", cd_new(context, 0, "")); }
        if mutation == 5 { cd_putb(context, cd_get(first, "compiler_measurement"), "guarded_before_execution", false); }
        if mutation == 6 { cd_putn(context, cd_get(first, "compiler_measurement"), "private_limit_bytes", 536870912); }
        if mutation == 7 { cd_putn(context, cd_get(first, "compiler_measurement"), "peak_job_private_bytes", 268435457); }
        if mutation == 8 { cd_putb(context, cd_get(first, "measurement"), "timed_out", true); }
        if mutation == 9 { cd_putb(context, first, "security_restored", false); }
        if mutation == 10 { cd_putb(context, first, "executed", false); }
        if mutation == 11 { cd_putb(context, changed, "environment_restored", false); }
        if mutation == 12 { cd_puts(context, first, "status", "FAIL"); }
        if mutation == 13 { cd_putb(context, changed, "partial", true); }
        DBuffer raw = d_buffer_create(262144); cd_emit(changed, raw); valid = context.ok && raw.ok && !sh39_files_report_shape(d_buffer_text(raw), false); d_buffer_destroy(raw); mutation = mutation + 1;
    }
    d_buffer_destroy(report); return valid;
}
