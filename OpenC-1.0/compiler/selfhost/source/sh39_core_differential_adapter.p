import system.memory;
import system.text;

unsafe bool cd_report_measurement(ptr Sh39CDNode row) {
    ptr Sh39CDNode measurement = cd_get(row, "measurement");
    if cd_get(measurement, "private_limit_bytes") == null {
        return cd_s(row, "id") == "environment-helper:build" && cd_truth(cd_get(measurement, "launched")) && cd_truth(cd_get(measurement, "supervision_complete")) &&
            cd_truth(cd_get(measurement, "guarded_before_execution")) && !cd_truth(cd_get(measurement, "timed_out")) &&
            !cd_truth(cd_get(measurement, "memory_limit_exceeded")) && !cd_truth(cd_get(measurement, "output_limit_exceeded")) &&
            cd_get(measurement, "exit_code") != null && (*cd_get(measurement, "exit_code")).kind == 2 &&
            cd_uint(cd_get(measurement, "peak_private_bytes")) <= 268435456 && cd_uint(cd_get(measurement, "peak_job_private_bytes")) <= 268435456 &&
            cd_uint(cd_get(measurement, "peak_working_set_bytes")) <= 67108864 && !cd_truth(cd_get(row, "explicit_native_budget_probe"));
    }
    bool budget = cd_s(row, "id") == "core/infinite-budget-boundary:native-run" && cd_truth(cd_get(row, "explicit_native_budget_probe"));
    bool complete = cd_truth(cd_get(measurement, "supervision_complete")) && !cd_truth(cd_get(measurement, "timed_out"));
    if budget {
        complete = !cd_truth(cd_get(measurement, "supervision_complete")) && cd_truth(cd_get(measurement, "timed_out")) &&
            cd_truth(cd_get(row, "expected_timeout_observed")) && cd_uint(cd_get(measurement, "elapsed_ms")) >= 10000 &&
            cd_uint(cd_get(cd_get(row, "stdout"), "bytes")) == 0 && cd_uint(cd_get(cd_get(row, "stderr"), "bytes")) == 0;
    }
    return complete && cd_truth(cd_get(measurement, "launched")) && cd_truth(cd_get(measurement, "guarded_before_execution")) &&
        cd_truth(cd_get(measurement, "exit_observed")) && cd_get(measurement, "exit_code") != null && (*cd_get(measurement, "exit_code")).kind == 2 &&
        !cd_truth(cd_get(measurement, "memory_limit_exceeded")) && !cd_truth(cd_get(measurement, "output_limit_exceeded")) &&
        cd_uint(cd_get(measurement, "launch_error")) == 0 && !cd_truth(cd_get(measurement, "root_only_process_limit")) &&
        cd_uint(cd_get(measurement, "private_limit_bytes")) == 268435456 && cd_uint(cd_get(measurement, "job_private_limit_bytes")) == 268435456 &&
        cd_uint(cd_get(measurement, "working_set_limit_bytes")) == 67108864 && cd_uint(cd_get(measurement, "sampled_peak_private_bytes")) <= 268435456 &&
        cd_uint(cd_get(measurement, "peak_job_private_bytes")) <= 268435456 && cd_uint(cd_get(measurement, "peak_working_set_bytes")) <= 67108864 &&
        cd_uint(cd_get(measurement, "sample_interval_ms")) == 5 && (!cd_truth(cd_get(row, "explicit_native_budget_probe")) || budget);
}

unsafe bool sh39_qualification_core_differential_report(ref Sh39Options options, text directory, text report) {
    Sh39CD context = cd_context(options.compiler, options.root, directory);
    ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
    ptr Sh39CDNode document = cd_parse(context, report);
    if !context.ok || cd_s(document, "schema") != "openc.sh39.reference_gate.v1" || cd_s(document, "gate") != "core-differential" ||
        cd_s(document, "implementation_language") != "OpenC" || cd_s(document, "status") != "PASS" || cd_s(document, "execution") != "native" ||
        cd_s(document, "partial") != "false" || cd_s(document, "python_invoked") != "false" || cd_s(document, "reused_legacy_report") != "false" ||
        cd_uint(cd_get(document, "cases_total")) != 359 || cd_uint(cd_get(document, "cases_passed")) != 359 ||
        cd_uint(cd_get(document, "required_cases")) != 359 || cd_uint(cd_get(document, "failures")) != 0 ||
        !sh39_hash_matches(options.compiler, cd_s(document, "compiler_sha256")) { return false; }
    usize image_bytes; status sized = sh39_file_size(options.compiler, out image_bytes);
    if !sized.ok || cd_uint(cd_get(document, "compiler_bytes")) != image_bytes { return false; }
    ptr Sh39CDNode bindings = cd_get(document, "source_bindings"); usize binding_index = 0;
    if cd_len(bindings) == 0 { return false; }
    while context.ok && binding_index < cd_len(bindings) {
        ptr Sh39CDNode binding = cd_at(bindings, binding_index); binding_index = binding_index + 1;
        if !sh39_qualification_bound_record(options.root, cd_json(context, binding), "path", 4194304) { return false; }
    }
    ptr Sh39CDNode expected = cd_load_cases(context); ptr Sh39CDNode cases = cd_get(expected, "cases"); ptr Sh39CDNode sessions = cd_get(expected, "sessions");
    ptr Sh39CDNode rows = cd_get(document, "rows"); ptr Sh39CDNode ids = cd_arr(context); usize case_index = 0; usize evidence_count = 0;
    usize commands = 0; usize budget_commands = 0; bool inventory_recorded = false; bool unchanged = false; usize row_index = 0;
    while context.ok && row_index < cd_len(rows) {
        ptr Sh39CDNode row = cd_at(rows, row_index); row_index = row_index + 1; text id = cd_s(row, "id");
        if id == "" || cd_has(ids, id) || cd_s(row, "passed") != "true" { return false; } cd_push(context, ids, id);
        if id == "complete-source-and-compiler-identities-unchanged" { unchanged = true; }
        if cd_s(row, "kind") == "retained-case" {
            text expected_id = "";
            if case_index < cd_len(cases) { expected_id = cd_s(cd_at(cases, case_index), "id"); }
            else { expected_id = cd_join(context, "session/", cd_s(cd_at(sessions, case_index - cd_len(cases)), "id")); }
            if id != expected_id { return false; } case_index = case_index + 1;
        }
        if cd_get(row, "measurement") != null {
            if !cd_report_measurement(row) { return false; }
            text[2] streams = {"stdout", "stderr"}; usize stream = 0; usize stream_bytes = 0;
            while stream < 2 {
                ptr Sh39CDNode record = cd_get(row, streams[stream]); stream = stream + 1;
                usize count = cd_uint(cd_get(record, "bytes")); if count > 4194304 || stream_bytes > 4194304 - count { return false; }
                stream_bytes = stream_bytes + count;
                if !sh39_qualification_bound_record(directory, cd_json(context, record), "artifact", 4194304) { return false; }
            }
            commands = commands + 1; if cd_truth(cd_get(row, "explicit_native_budget_probe")) { budget_commands = budget_commands + 1; }
        }
        ptr Sh39CDNode artifact = cd_get(row, "evidence");
        if id == "support-inventory" { artifact = cd_get(row, "artifact"); inventory_recorded = artifact != null; }
        if artifact != null {
            if !sh39_qualification_bound_record(directory, cd_json(context, artifact), "artifact", 4194304) { return false; }
            Sh39CD evidence_context = cd_context(options.compiler, options.root, directory);
            ptr Sh39CDNode evidence = cd_parse(evidence_context, cd_read(evidence_context, cd_path(evidence_context, directory, cd_s(artifact, "artifact"))));
            bool valid = evidence_context.ok;
            if id == "support-inventory" {
                ptr Sh39CDNode checks = cd_get(evidence, "gate_checks"); ptr Sh39CDNode check = null; if checks != null { check = (*checks).child; }
                while check != null { valid = valid && cd_truth(check); check = (*check).next; }
                valid = valid && cd_len(checks) == 9 && cd_uint(cd_get(evidence, "core_rule_count")) == 466 &&
                    cd_s(evidence, "compiler_sha256") == cd_s(document, "compiler_sha256") && cd_uint(cd_get(evidence, "compiler_bytes")) == image_bytes;
            } else {
                evidence_count = evidence_count + 1;
                text state = cd_s(evidence, "status");
                valid = valid && id == cd_join(evidence_context, cd_s(evidence, "id"), ":evidence") &&
                    (state == "pass" || state == "frontend-pass" || state == "budget-observed" || state == "not-a-program");
                text[2] artifacts = {"native_generated_artifact", "script_project"}; usize artifact_index = 0;
                while artifact_index < 2 {
                    ptr Sh39CDNode record = cd_get(evidence, artifacts[artifact_index]); artifact_index = artifact_index + 1;
                    if record != null {
                        text filename = cd_s(record, "path"); text prefix = cd_join(evidence_context, cd_path(evidence_context, directory, ""), "/");
                        bool local = starts_with_ascii(filename, 0, prefix);
                        if local { local = sh39_relative_safe(cd_slice(evidence_context, filename, text.byte_length(prefix), text.byte_length(filename) - text.byte_length(prefix))); }
                        valid = valid && local && cd_equal(record, cd_artifact(evidence_context, filename));
                    }
                }
            }
            valid = valid && evidence_context.ok; cd_destroy(reinterpret(ptr byte, &evidence_context)); if !valid { return false; }
        }
    }
    return context.ok && case_index == 359 && evidence_count == 359 && commands >= 1000 && budget_commands == 1 && inventory_recorded && unchanged &&
        row_index == cd_uint(cd_get(document, "observations"));
}
