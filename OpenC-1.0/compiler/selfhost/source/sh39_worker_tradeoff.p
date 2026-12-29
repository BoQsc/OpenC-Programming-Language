import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_worker_tradeoff_case(text two, text four, usize minimum, usize ceiling, bool identities, ref DBuffer row) {
    usize two_peak = 0; usize four_peak = 0; usize observed_two; usize observed_four;
    status read_two = sh39_release_uint(sh39_library_raw(sh39_library_raw(two, "chunked"), "peak_job_private_bytes"), out observed_two);
    status read_four = sh39_release_uint(sh39_library_raw(sh39_library_raw(four, "chunked"), "peak_job_private_bytes"), out observed_four);
    if read_two.ok { two_peak = observed_two; } if read_four.ok { four_peak = observed_four; }
    text first_hash = sh39_library_field(sh39_library_raw(two, "serial"), "output_sha256"); text second_hash = sh39_library_field(sh39_library_raw(four, "serial"), "output_sha256");
    bool exact = sh39_library_raw(two, "byte_exact") == "true" && sh39_library_raw(four, "byte_exact") == "true" && sh39_digest_valid(first_hash) && first_hash == second_hash;
    bool small = read_four.ok && four_peak <= ceiling; usize saving = 0; bool regression = four_peak < two_peak;
    if !regression { saving = four_peak - two_peak; } else { saving = two_peak - four_peak; }
    bool passed = identities && read_two.ok && read_four.ok && exact && !regression && (small || saving >= minimum);
    bool complete = identities && read_two.ok && read_four.ok && exact;
    d_put(row, "{\"two_worker_peak_job_private_bytes\":"); d_put_usize(row, two_peak); d_put(row, ",\"four_worker_peak_job_private_bytes\":"); d_put_usize(row, four_peak);
    d_put(row, ",\"savings_bytes\":"); if regression { d_put_byte(row, 45); } d_put_usize(row, saving); d_put(row, ",\"four_worker_already_small\":"); native_put_bool(row, small);
    d_put(row, ",\"low_memory_ceiling_bytes\":"); d_put_usize(row, ceiling); d_put(row, ",\"output_byte_exact\":"); native_put_bool(row, exact); d_put(row, ",\"comparison_complete\":"); native_put_bool(row, complete); d_put(row, ",\"passed\":"); native_put_bool(row, passed); d_put_byte(row, 125); return passed && row.ok;
}

unsafe bool sh39_worker_tradeoff_shape(text request) {
    usize minimum = sh39_release_positive(request, "minimum_savings_mib"); usize ceiling = sh39_release_positive(request, "low_memory_ceiling_mib");
    text schema = sh39_library_field(request, "schema");
    return sh39_release_object(request, "\nschema\ntwo_proof\nfour_proof\noutput\nminimum_savings_mib\nlow_memory_ceiling_mib\n", 6) && (schema == "openc.sh39.worker_tradeoff_request.v1" || schema == "openc.sh39.worker_tradeoff_request.v2") &&
        sh39_library_field(request, "two_proof") != "" && sh39_library_field(request, "four_proof") != "" && sh39_library_field(request, "output") != "" &&
        minimum != 0 && ceiling != 0 && minimum <= ~cast(usize, 0) / 1048576 && ceiling <= ~cast(usize, 0) / 1048576;
}

unsafe bool sh39_worker_tradeoff_reduce(text two, text four, usize minimum_mib, usize ceiling_mib, ref DBuffer report) {
    text identity = sh39_library_field(two, "compiler_sha256"); bool identities = sh39_release_object(two, "", 0) && sh39_release_object(four, "", 0) &&
        sh39_library_field(two, "status") == "PASS" && sh39_library_field(four, "status") == "PASS" && sh39_library_raw(two, "source_chunks") == "2" && sh39_library_raw(four, "source_chunks") == "4" && sh39_digest_valid(identity) && identity == sh39_library_field(four, "compiler_sha256");
    usize minimum = 0; usize ceiling = 0; bool thresholds = minimum_mib != 0 && ceiling_mib != 0 && minimum_mib <= ~cast(usize, 0) / 1048576 && ceiling_mib <= ~cast(usize, 0) / 1048576;
    if thresholds { minimum = minimum_mib * 1048576; ceiling = ceiling_mib * 1048576; }
    d_put(report, "{\"schema\":\"openc.sh27.native_worker_tradeoff.v1\",\"implementation_language\":\"OpenC\",\"compiler_sha256\":"); cli_json_text(report, identity); d_put(report, ",\"minimum_savings_mib\":"); d_put_usize(report, minimum_mib); d_put(report, ",\"low_memory_ceiling_mib\":"); d_put_usize(report, ceiling_mib); d_put(report, ",\"results\":{");
    text[3] names = {"control_flow", "large_functions", "selfhost"}; usize index = 0; bool passed = identities && thresholds;
    while index < 3 {
        if index != 0 { d_put_byte(report, 44); } cli_json_text(report, names[index]); d_put_byte(report, 58);
        bool accepted = sh39_worker_tradeoff_case(sh39_library_raw(sh39_library_raw(two, "results"), names[index]), sh39_library_raw(sh39_library_raw(four, "results"), names[index]), minimum, ceiling, identities && thresholds, report);
        passed = accepted && passed; index = index + 1;
    }
    d_put_byte(report, 125); return passed && report.ok;
}

unsafe bool sh39_worker_tradeoff_advisory(text two, text four, usize minimum, usize ceiling, ref DBuffer report) {
    DBuffer historical = d_buffer_create(131072);
    bool threshold = sh39_worker_tradeoff_reduce(two, four, minimum, ceiling, historical);
    d_put(historical, ",\"status\":"); sh39_put_status(historical, threshold); d_put_byte(historical, 125);
    text body = d_buffer_text(historical); text rows = sh39_library_raw(body, "results"); text[3] names = {"control_flow", "large_functions", "selfhost"};
    bool complete = historical.ok && sh39_json_valid(body); usize warnings = 0; usize index = 0;
    while index < 3 {
        text row = sh39_library_raw(rows, names[index]); complete = complete && sh39_library_raw(row, "comparison_complete") == "true";
        if sh39_library_raw(row, "passed") == "false" { warnings = warnings + 1; }
        index = index + 1;
    }
    d_put(report, "{\"schema\":\"openc.sh39.native_worker_tradeoff.v2\",\"implementation_language\":\"OpenC\",\"compiler_sha256\":"); cli_json_text(report, sh39_library_field(body, "compiler_sha256")); sh39_assessment_json(report);
    d_put(report, ",\"comparison_complete\":"); native_put_bool(report, complete); d_put(report, ",\"historical_threshold_met\":"); native_put_bool(report, threshold);
    d_put(report, ",\"advisory_warning_count\":"); d_put_usize(report, warnings); d_put(report, ",\"historical_assessment\":"); if historical.ok && sh39_json_valid(body) { d_put(report, body); } else { d_put(report, "null"); }
    d_buffer_destroy(historical); return complete && report.ok;
}

unsafe i32 sh39_worker_tradeoff_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool worker-tradeoff REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); if !request.ok || !sh39_worker_tradeoff_shape(d_buffer_text(request)) { d_buffer_destroy(request); return 64; }
    text two_input = sh39_decoded_field(d_buffer_text(request), "two_proof"); text four_input = sh39_decoded_field(d_buffer_text(request), "four_proof"); text output_input = sh39_decoded_field(d_buffer_text(request), "output");
    text two_path = sh39_workflow_absolute(two_input); text four_path = sh39_workflow_absolute(four_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(two_input); sh28_platform_release_text(four_input); sh28_platform_release_text(output_input);
    if two_path == "" || four_path == "" || output == "" { if two_path != "" { sh28_platform_release_text(two_path); } if four_path != "" { sh28_platform_release_text(four_path); } if output != "" { sh28_platform_release_text(output); } d_buffer_destroy(request); return 64; }
    scope sh28_platform_release_text(two_path); scope sh28_platform_release_text(four_path); scope sh28_platform_release_text(output);
    if sh39_library_attributes(output) != 4294967295 { d_buffer_destroy(request); return 1; }
    DBuffer two = sh39_library_read(two_path, 16777216); DBuffer four = sh39_library_read(four_path, 16777216); DBuffer two_hash = d_buffer_create(65); DBuffer four_hash = d_buffer_create(65); DBuffer executor = d_buffer_create(65); DBuffer report = d_buffer_create(131072);
    bool admitted = two.ok && four.ok && cli_workflow_sha256(process.executable_path(), executor);
    if admitted { winmd_sha256_hex(two.data, two.length, two_hash); winmd_sha256_hex(four.data, four.length, four_hash); admitted = two_hash.ok && four_hash.ok && two_hash.length == 64 && four_hash.length == 64; }
    bool advisory = sh39_library_field(d_buffer_text(request), "schema") == "openc.sh39.worker_tradeoff_request.v2";
    usize minimum = sh39_release_positive(d_buffer_text(request), "minimum_savings_mib"); usize ceiling = sh39_release_positive(d_buffer_text(request), "low_memory_ceiling_mib");
    bool passed = false;
    if admitted { if advisory { passed = sh39_worker_tradeoff_advisory(d_buffer_text(two), d_buffer_text(four), minimum, ceiling, report); } else { passed = sh39_worker_tradeoff_reduce(d_buffer_text(two), d_buffer_text(four), minimum, ceiling, report); } }
    bool unchanged = admitted && sh39_release_file_matches(two_path, two.length, d_buffer_text(two_hash)) && sh39_release_file_matches(four_path, four.length, d_buffer_text(four_hash)) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor));
    if report.length == 0 { d_put(report, "{\"schema\":\"openc.sh27.native_worker_tradeoff.v1\""); }
    d_put(report, ",\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor)); d_put(report, ",\"proof_inputs\":[{\"path\":"); cli_json_text(report, two_path); d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(two_hash)); d_put(report, "},{\"path\":"); cli_json_text(report, four_path); d_put(report, ",\"sha256\":"); cli_json_text(report, d_buffer_text(four_hash)); d_put(report, "}],\"inputs_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"status\":"); sh39_put_status(report, passed && unchanged); d_put(report, "}\n");
    bool written = report.ok && cli_release_ensure_directory(path.directory(output)) && sh39_write_new(output, d_buffer_text(report));
    d_buffer_destroy(request); d_buffer_destroy(two); d_buffer_destroy(four); d_buffer_destroy(two_hash); d_buffer_destroy(four_hash); d_buffer_destroy(executor); d_buffer_destroy(report); if passed && unchanged && written { return 0; } return 1;
}
