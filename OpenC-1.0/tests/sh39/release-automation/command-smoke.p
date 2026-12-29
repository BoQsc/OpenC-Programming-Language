import system.io;
import system.process;
import system.text;

unsafe bool sh39_release_command_observe(text root, text request, text output, bool duplicate, ref Sh39Capture captured) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.executable_path()); d_put(command, " tool release");
    sh39_library_arg(command, text.concat("--root=", root)); sh39_library_arg(command, text.concat("--request=", request)); sh39_library_arg(command, text.concat("--output=", output));
    if duplicate { sh39_library_arg(command, text.concat("--root=", root)); }
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, captured) && sh39_library_capture_ok(captured, 268435456, 1048576);
    d_buffer_destroy(command); return ran;
}

unsafe i32 main() {
    if process.argument_count() >= 2 && process.argument(0) == "tool" && process.argument(1) == "release" { return sh39_release_command(); }
    if process.argument_count() != 2 { return 64; } text root = process.argument(0); text output = process.argument(1);
    text manifest_path = sh39_library_join(root, "tests/sh39/release-automation/command-inventory.json");
    DBuffer spec = sh39_library_read(manifest_path, 65536); ptr byte spec_owner = reinterpret(ptr byte, &spec); scope d_buffer_destroy_owner(spec_owner);
    bool admitted = spec.ok && sh39_library_hash(manifest_path, "eda80b042106e23e306a0dffd21cde8d9ce0e4a2a22c9b44aeba5212f8495b5f") && sh39_library_mkdir(output);
    DBuffer before = d_buffer_create(65536); ptr byte before_owner = reinterpret(ptr byte, &before); scope d_buffer_destroy_owner(before_owner);
    text[4] sources = {"sh39_release_json.p", "sh39_release_evidence.p", "sh39_release_policy.p", "sh39_release.p"}; usize input_index = 0;
    while input_index < 4 { admitted = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, before) && admitted; input_index = input_index + 1; }
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_command_component.v1\",\"scope\":\"standalone-entry-not-canonical-dispatch-or-complete-release-workflows\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"frozen_sources\":"); sh39_library_bindings_json(report, before); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(d_buffer_text(spec), "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        text request = sh39_library_join(root, sh39_library_field(row, "path")); text directory = sh39_library_join(output, sh39_library_field(row, "name"));
        bool pinned = admitted && sh39_library_hash(request, sh39_library_field(row, "sha256"));
        Sh39Capture captured = sh39_capture_create(1048576); bool ran = false; if pinned { ran = sh39_release_command_observe(root, request, directory, false, captured); }
        DBuffer receipt = sh39_library_read(sh39_library_join(directory, "release-receipt.json"), 65536); text body = d_buffer_text(receipt);
        bool expected = sh39_library_raw(row, "expected") == "true"; i32 exit_code = 1; if expected { exit_code = 0; }
        text status_name = "FAIL"; if expected { status_name = "PASS"; }
        bool okay = ran && receipt.ok && sh39_json_valid(body) && captured.exit_code == exit_code && captured.errors.length == 0 &&
            d_buffer_text(captured.output) == body && sh39_library_field(body, "status") == status_name &&
            sh39_library_raw(body, "publication_attempted") == "false" && sh39_library_raw(body, "release_authorized") == "false" &&
            sh39_library_raw(body, "network_accessed") == "false" && sh39_library_raw(body, "foreign_runtime_invoked") == "false";
        d_put(report, "{\"name\":"); sh39_library_json(report, sh39_library_field(row, "name")); d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured);
        d_put(report, ",\"receipt\":"); if receipt.ok { d_put(report, body); } else { d_put(report, "null"); } d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125);
        d_buffer_destroy(receipt); sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); count = count + 1; if okay { passed = passed + 1; } if count > 13 { state.failed = true; break; }
    }
    text valid_request = sh39_library_join(root, "tests/sh39/release-automation/requests/valid-production.json");
    text existing = sh39_library_join(output, "valid-production"); text prior = sh39_library_join(existing, "release-receipt.json");
    DBuffer prior_hash = d_buffer_create(65); bool prior_exists = cli_workflow_sha256(prior, prior_hash);
    Sh39Capture repeated = sh39_capture_create(1048576); bool repeated_ran = false; if admitted { repeated_ran = sh39_release_command_observe(root, valid_request, existing, false, repeated); }
    bool unchanged = prior_exists && sh39_library_hash(prior, d_buffer_text(prior_hash));
    bool repeated_ok = repeated_ran && repeated.exit_code == 1 && repeated.output.length == 0 && native_contains(d_buffer_text(repeated.errors), "existing evidence not modified") && unchanged;
    d_put(report, ",{\"name\":\"existing-evidence-not-overwritten\",\"measurement\":"); sh39_library_capture_json(report, repeated); d_put(report, ",\"status\":"); sh39_put_status(report, repeated_ok); d_put_byte(report, 125);
    if repeated_ok { passed = passed + 1; } d_buffer_destroy(prior_hash); sh39_capture_destroy_owner(reinterpret(ptr byte, &repeated));
    Sh39Capture duplicated = sh39_capture_create(1048576); text duplicate_output = sh39_library_join(output, "duplicate-arguments"); bool duplicate_ran = false;
    if admitted { duplicate_ran = sh39_release_command_observe(root, valid_request, duplicate_output, true, duplicated); }
    bool duplicate_ok = duplicate_ran && duplicated.exit_code == 64 && sh39_library_attributes(duplicate_output) == 4294967295 && duplicated.output.length == 0;
    d_put(report, ",{\"name\":\"duplicate-cli-option-rejected-before-output\",\"measurement\":"); sh39_library_capture_json(report, duplicated); d_put(report, ",\"status\":"); sh39_put_status(report, duplicate_ok); d_put_byte(report, 125);
    if duplicate_ok { passed = passed + 1; } sh39_capture_destroy_owner(reinterpret(ptr byte, &duplicated));
    DBuffer after = d_buffer_create(65536); bool immutable = true; input_index = 0;
    while input_index < 4 { immutable = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, after) && immutable; input_index = input_index + 1; }
    immutable = sh39_library_same(before, after) && sh39_library_hash(manifest_path, "eda80b042106e23e306a0dffd21cde8d9ce0e4a2a22c9b44aeba5212f8495b5f") && immutable; d_buffer_destroy(after);
    bool complete = admitted && !state.failed && count == 13 && passed == 15 && immutable && report.ok;
    d_put(report, "],\"required\":15,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if complete && written { return 0; } return 1;
}
