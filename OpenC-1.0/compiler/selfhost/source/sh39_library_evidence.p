import system.memory;
import system.text;

unsafe bool sh39_library_measurement_valid(text record) {
    return sh39_json_valid(record) && sh39_json_field(record, "launched") == "true" && sh39_json_field(record, "complete") == "true" &&
        sh39_json_field(record, "guarded_before_execution") == "true" && sh39_json_field(record, "timed_out") == "false" &&
        sh39_json_field(record, "memory_limit_exceeded") == "false" && sh39_json_field(record, "output_exceeded") == "false" &&
        sh39_json_integer(record, "peak_private_bytes") <= 268435456 && sh39_json_integer(record, "peak_job_private_bytes") <= 268435456 &&
        sh39_json_integer(record, "peak_working_set_bytes") <= 67108864 && sh39_qualification_observed_exit(sh39_json_field(record, "exit_code"));
}

unsafe bool sh39_library_row_labels(text group, text row, text mode, ref DBuffer identity, ref DBuffer name) {
    text fixture = sh39_library_field(row, "name"); text assertion = sh39_library_field(row, "assertion");
    if group == "sh38-utilities" {
        text operation = sh39_library_field(row, "operation");
        if sh39_library_field(row, "program") == "wide" {
            if assertion == "abi" { operation = "win64-copy-abi"; }
            d_put(identity, mode); d_put_byte(identity, 58); d_put(identity, operation); d_put(name, d_buffer_text(identity));
        } else {
            usize batch = sh39_json_integer(row, "batch"); if batch == ~cast(usize, 0) { return false; }
            d_put(identity, mode); d_put_byte(identity, 58); d_put(identity, operation); d_put_byte(identity, 58); d_put_usize(identity, batch); d_put(name, operation);
        }
    } else {
        d_put(identity, fixture); d_put_byte(identity, 45); d_put(identity, mode);
        if (group == "sh38-binary" && fixture != "child") || (group == "sh38-documents" && assertion != "external") { d_put(name, d_buffer_text(identity)); }
        else { d_put(name, fixture); }
    }
    return fixture != "" && identity.ok && identity.length != 0 && name.ok && name.length != 0;
}

bool sh39_library_binary_api_row(text name) {
    return name == "checked-endian" || name == "pe-import-export" || name == "coff-and-independent-owner" || name == "malformed" || name == "cleanup-stability" || name == "cleanup-return-reuse";
}

unsafe bool sh39_library_rows_valid(text rows, text spec, text group, bool api_only) {
    JsonState actual = JsonState{cursor = 0, failed = false}; JsonState expected = JsonState{cursor = 0, failed = false};
    text descriptors = sh39_json_field(spec, "rows"); usize count = 0; bool valid = true;
    Sh39ReferenceGateNames identities = sh39_gate_names_create(); Sh39ReferenceGateNames programs = sh39_gate_names_create();
    DBuffer identity = d_buffer_create(1024); DBuffer name = d_buffer_create(1024);
    while valid && !expected.failed {
        text descriptor = sh39_scripting_next(descriptors, expected); if descriptor == "" { break; }
        text fixture = sh39_library_field(descriptor, "name");
        if api_only && !sh39_library_binary_api_row(fixture) { continue; }
        text modes = sh39_json_field(descriptor, "modes"); if modes == "" { modes = "[\"native\",\"script\"]"; }
        JsonState mode_state = JsonState{cursor = 0, failed = false};
        while valid && !mode_state.failed {
            text raw_mode = sh39_scripting_next(modes, mode_state); if raw_mode == "" { break; } text mode = sh39_library_decode(raw_mode);
            text row = sh39_scripting_next(rows, actual); identity.length = 0; name.length = 0;
            valid = row != "" && sh39_library_row_labels(group, descriptor, mode, identity, name) &&
                sh39_qualification_text_field(row, "id", d_buffer_text(identity)) && sh39_qualification_text_field(row, "name", d_buffer_text(name)) &&
                sh39_qualification_text_field(row, "fixture_name", fixture) && sh39_qualification_text_field(row, "mode", mode) &&
                sh39_qualification_text_field(row, "assertion", sh39_library_field(descriptor, "assertion")) && sh39_json_field(row, "status") == "\"PASS\"" &&
                sh39_json_field(row, "reused_legacy_report") == "false" && sh39_gate_name_find(identities, d_buffer_text(identity)) == identities.records.length &&
                sh39_gate_name_add(identities, d_buffer_text(identity));
            text assertion = sh39_library_field(descriptor, "assertion"); text program = sh39_library_field(descriptor, "program");
            text key = text.concat(program, text.concat("-", mode)); bool reused = sh39_gate_name_find(programs, key) < programs.records.length;
            bool batch = group == "sh38-utilities" && mode == "script" && (sh39_library_field(descriptor, "operation") == "parse" ||
                sh39_library_field(descriptor, "operation") == "format" || sh39_library_field(descriptor, "operation") == "vectors");
            text reused_value = "false"; if reused { reused_value = "true"; }
            valid = valid && sh39_json_field(row, "reused_current_gate_program") == reused_value;
            if !reused && !batch && assertion != "persistent" {
                valid = valid && sh39_gate_name_add(programs, key);
                if mode != "script" && assertion != "ownership-rejection" {
                    text compile_measurement = sh39_json_field(row, "compiler_measurement");
                    valid = valid && sh39_library_measurement_valid(compile_measurement) && sh39_json_field(compile_measurement, "exit_code") == "0" &&
                        sh39_json_field(compile_measurement, "partial") == "false" && sh39_json_field(compile_measurement, "exit_observed") == "true" &&
                        sh39_json_integer(compile_measurement, "private_limit_bytes") == 268435456 && sh39_json_integer(compile_measurement, "job_private_limit_bytes") == 268435456 &&
                        sh39_json_integer(compile_measurement, "working_set_limit_bytes") == 67108864 && sh39_json_integer(compile_measurement, "sample_interval_ms") == 5 &&
                        sh39_json_field(compile_measurement, "root_only_process_limit") == "false";
                }
            }
            text measured = sh39_json_field(row, "measurement");
            if assertion == "abi" {
                measured = sh39_json_field(row, "actual_emitted_copy_probe");
                valid = valid && sh39_json_integer(row, "abi_cases_required") == 64 &&
                    sh39_library_field(row, "abi_actor") == "same-executable" && sh39_digest_valid(sh39_library_field(row, "abi_actor_sha256")) &&
                    sh39_digest_valid(sh39_library_field(row, "abi_target_sha256")) && sh39_library_field(row, "abi_target") != "" &&
                    sh39_library_field(row, "abi_actor_command") != "" && sh39_json_field(row, "abi_probe_build") == "";
            }
            valid = valid && sh39_library_measurement_valid(measured);
            if assertion == "fault" || assertion == "ownership-rejection" { valid = valid && sh39_json_field(measured, "exit_code") != "0"; }
            else { usize exit_code = sh39_json_integer(descriptor, "exit"); if exit_code == ~cast(usize, 0) { exit_code = 0; } valid = valid && sh39_json_integer(measured, "exit_code") == exit_code; }
            if mode == "internal-native" && !reused { valid = valid && sh39_json_field(row, "runtime_entry_renamed_exactly_once") == "true"; }
            sh28_platform_release_text(key); sh28_platform_release_text(mode); count = count + 1;
        }
        valid = valid && !mode_state.failed;
    }
    usize required = sh39_library_expected_rows(group); if api_only { required = 12; }
    valid = valid && !actual.failed && !expected.failed && count == required && sh39_scripting_next(rows, actual) == "";
    d_buffer_destroy(identity); d_buffer_destroy(name); sh39_gate_names_destroy(identities); sh39_gate_names_destroy(programs); return valid;
}

unsafe bool sh39_library_report_shape(text report, text spec, text group, text compiler_sha, text runtime_project) {
    usize required = sh39_library_expected_rows(group);
    if required == 0 || !sh39_digest_valid(compiler_sha) || !sh39_json_valid(report) || sh39_json_field(report, "schema") != "\"openc.sh39.library_gate.v1\"" ||
        !sh39_qualification_text_field(report, "gate", group) || !sh39_qualification_text_field(report, "compiler_sha256", compiler_sha) ||
        sh39_json_field(report, "status") != "\"PASS\"" || sh39_json_field(report, "partial") != "false" ||
        sh39_json_field(report, "execution") != "\"both\"" || sh39_json_field(report, "libraries") != "\"embedded\"" ||
        sh39_json_field(report, "python_invoked") != "false" || sh39_json_field(report, "reused_legacy_report") != "false" ||
        sh39_json_field(report, "source_and_compiler_unchanged") != "true" || sh39_json_integer(report, "required_observations") != required ||
        sh39_json_integer(report, "observations") != required || sh39_json_integer(report, "passed") != required ||
        !sh39_network_profile_value_equal(sh39_json_field(report, "coverage"), sh39_library_coverage(group)) { return false; }
    if group == "sh38-data" && (runtime_project == "" || !sh39_qualification_text_field(report, "runtime_project", runtime_project) ||
        sh39_json_field(report, "allocator_probe_required") != "true" || sh39_json_field(report, "cache_probe_required") != "true" ||
        sh39_json_integer(report, "cache_hard_limit_bytes") != 16777216) { return false; }
    return sh39_library_rows_valid(sh39_json_field(report, "cases"), spec, group, false);
}

unsafe bool sh39_library_build_evidence(text record, text compiler, text directory, bool coff) {
    text project = sh39_library_join(directory, "openc.project.json"); text program = sh39_library_join(directory, "program.exe");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler);
    if coff { d_put(command, " artifact"); } else { d_put(command, " build"); }
    sh39_library_arg(command, text.concat("--project=", project));
    if coff {
        d_put(command, " --kind=module-coff-set"); sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "objects")));
        sh39_library_arg(command, text.concat("--linked-exe=", program));
    } else { sh39_library_arg(command, text.concat("--output=", program)); d_put(command, " --no-cache"); }
    bool valid = command.ok && sh39_qualification_text_field(record, "build_command", d_buffer_text(command)) &&
        sh39_compiler_observation_bound(sh39_json_field(record, "compiler_measurement"), d_buffer_text(command), compiler, project) &&
        sh39_qualification_text_field(record, "built_program", program) && sh39_hash_matches(program, sh39_library_field(record, "built_program_sha256"));
    d_buffer_destroy(command); return valid;
}

unsafe bool sh39_library_report_bound(text report, text compiler, text root, text directory, text group, text runtime_project) {
    text kind = sh39_library_slice(group, 5, text.byte_length(group) - 5);
    text inventory_path = sh39_library_join(root, text.concat(text.concat("tests/sh39/library-gates/", kind), "/inventory.json"));
    DBuffer spec = sh39_library_read(inventory_path, 2097152); DBuffer compiler_hash = d_buffer_create(64);
    bool valid = spec.ok && sh39_library_hash(inventory_path, sh39_library_inventory_digest(group)) && cli_workflow_sha256(compiler, compiler_hash) &&
        sh39_library_report_shape(report, d_buffer_text(spec), group, d_buffer_text(compiler_hash), runtime_project);
    DBuffer bindings = d_buffer_create(2097152); DBuffer serialized = d_buffer_create(4194304);
    valid = valid && sh39_library_sources(root, group, runtime_project, bindings);
    if valid { sh39_library_bindings_json(serialized, bindings); valid = serialized.ok && sh39_network_profile_value_equal(sh39_json_field(report, "frozen_source_bindings"), d_buffer_text(serialized)); }
    d_buffer_destroy(bindings); d_buffer_destroy(serialized);
    text rows = sh39_json_field(report, "cases"); text descriptors = sh39_json_field(d_buffer_text(spec), "rows");
    JsonState actual = JsonState{cursor = 0, failed = false}; JsonState expected = JsonState{cursor = 0, failed = false};
    while valid && !expected.failed {
        text descriptor = sh39_scripting_next(descriptors, expected); if descriptor == "" { break; }
        text modes = sh39_json_field(descriptor, "modes"); if modes == "" { modes = "[\"native\",\"script\"]"; }
        JsonState mode_state = JsonState{cursor = 0, failed = false};
        while valid && !mode_state.failed {
            text raw_mode = sh39_scripting_next(modes, mode_state); if raw_mode == "" { break; }
            text mode = sh39_library_decode(raw_mode); text row = sh39_scripting_next(rows, actual);
            text key = text.concat(sh39_library_field(descriptor, "program"), text.concat("-", mode));
            if sh39_json_field(row, "compiler_measurement") != "" { valid = sh39_library_build_evidence(row, compiler, sh39_library_join(directory, key), mode == "module-coff"); }
            if sh39_library_field(descriptor, "assertion") == "abi" {
                text target = sh39_library_join(sh39_library_join(directory, key), "program.exe");
                DBuffer actor_command = d_buffer_create(32768); sh39_host_quote(actor_command, compiler);
                d_put(actor_command, " tool library-copy-abi"); sh39_library_arg(actor_command, target);
                valid = valid && actor_command.ok && sh39_qualification_text_field(row, "abi_actor", "same-executable") &&
                    sh39_qualification_text_field(row, "abi_actor_sha256", d_buffer_text(compiler_hash)) &&
                    sh39_qualification_text_field(row, "abi_actor_command", d_buffer_text(actor_command)) &&
                    sh39_qualification_text_field(row, "abi_target", target) && sh39_hash_matches(target, sh39_library_field(row, "abi_target_sha256")) &&
                    sh39_json_field(row, "abi_probe_build") == "";
                d_buffer_destroy(actor_command);
            }
            sh28_platform_release_text(key); sh28_platform_release_text(mode);
        }
        valid = valid && !mode_state.failed;
    }
    valid = valid && !actual.failed && !expected.failed;
    d_buffer_destroy(spec); d_buffer_destroy(compiler_hash); return valid;
}
