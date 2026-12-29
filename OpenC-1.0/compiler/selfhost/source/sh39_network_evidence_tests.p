import system.memory;
import system.io;
import system.path;
import system.text;

unsafe bool sh39_network_metrics_contract(text root) {
    DBuffer profile = sh39_library_read(sh39_library_join(root, "proposals/0002-friendly-scripting/fixtures/network-load-profile.json"), 131072);
    ptr byte profile_owner = reinterpret(ptr byte, &profile); scope d_buffer_destroy_owner(profile_owner);
    text specification = d_buffer_text(profile);
    text raw = "{\"implementation_language\":\"OpenC\",\"foreign_driver_invoked\":false,\"status\":\"PASS\",\"simultaneous_connections\":2000,\"completed_requests\":20000,\"minimum_requests_per_connection\":10,\"duration_ms\":30000,\"median_ms\":1.0,\"p95_ms\":2.0,\"p99_latency_ms\":3.0,\"max_ms\":5.0,\"latency_samples\":{\"path\":\"unit-fixture-not-load-evidence.f64le\",\"sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}}";
    Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
    ptr Sh39CDNode original = cd_parse(context, raw);
    cd_set(context, original, "native_driver", cd_parse(context, raw));
    cd_putn(context, original, "peak_server_private_bytes", 33554432);
    cd_set(context, original, "scenarios", cd_parse(context, "{\"active-traffic\":\"PASS\",\"slow-readers\":\"PASS\",\"disconnects\":\"PASS\",\"malformed-input\":\"PASS\",\"cancellation\":\"PASS\",\"bounded-memory\":\"PASS\",\"clean-shutdown\":\"PASS\"}"));
    DBuffer encoded = d_buffer_create(65536); ptr byte encoded_owner = reinterpret(ptr byte, &encoded); scope d_buffer_destroy_owner(encoded_owner);
    cd_emit(original, encoded);
    if !profile.ok || !encoded.ok || !sh39_network_metrics_valid(d_buffer_text(encoded), specification) { return false; }
    text[17] fields = {"simultaneous_connections", "simultaneous_connections", "completed_requests", "minimum_requests_per_connection", "duration_ms", "median_ms", "p95_ms", "p99_latency_ms", "p99_latency_ms", "p99_latency_ms", "max_ms", "peak_server_private_bytes", "peak_server_private_bytes", "status", "foreign_driver_invoked", "implementation_language", "native_driver"};
    text[17] values = {"1999", "2041", "19999", "9", "29999", "-1", "null", "1001", "-1", "null", "1e9999", "268435457", "0", "\"FAIL\"", "true", "\"Python\"", "null"};
    usize index = 0;
    while index < 17 {
        ptr Sh39CDNode changed = cd_copy(context, original); ptr Sh39CDNode value = cd_parse(context, values[index]);
        cd_set(context, changed, fields[index], value);
        if fields[index] != "native_driver" && fields[index] != "peak_server_private_bytes" { cd_set(context, cd_get(changed, "native_driver"), fields[index], cd_copy(context, value)); }
        encoded.length = 0; cd_emit(changed, encoded);
        if !context.ok || !encoded.ok || sh39_network_metrics_valid(d_buffer_text(encoded), specification) { return false; }
        index = index + 1;
    }
    text[9] mirrored = {"simultaneous_connections", "completed_requests", "minimum_requests_per_connection", "duration_ms", "median_ms", "p95_ms", "p99_latency_ms", "max_ms", "latency_samples"}; index = 0;
    while index < 9 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, mirrored[index], cd_new(context, 0, ""));
        encoded.length = 0; cd_emit(changed, encoded);
        if !context.ok || !encoded.ok || sh39_network_metrics_valid(d_buffer_text(encoded), specification) { return false; } index = index + 1;
    }
    text[7] scenarios = {"active-traffic", "slow-readers", "disconnects", "malformed-input", "cancellation", "bounded-memory", "clean-shutdown"}; index = 0;
    while index < 7 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_puts(context, cd_get(changed, "scenarios"), scenarios[index], "FAIL");
        encoded.length = 0; cd_emit(changed, encoded);
        if !context.ok || !encoded.ok || sh39_network_metrics_valid(d_buffer_text(encoded), specification) { return false; } index = index + 1;
    }
    ptr Sh39CDNode changed_profile = cd_parse(context, specification); cd_puts(context, changed_profile, "status", "NOT_FROZEN");
    DBuffer invalid_profile = d_buffer_create(131072); cd_emit(changed_profile, invalid_profile); encoded.length = 0; cd_emit(original, encoded);
    bool rejected = context.ok && invalid_profile.ok && !sh39_network_metrics_valid(d_buffer_text(encoded), d_buffer_text(invalid_profile));
    d_buffer_destroy(invalid_profile); return rejected;
}

unsafe bool sh39_network_selected_contract(text root, text output) {
    DBuffer profile = sh39_library_read(sh39_library_join(root, "proposals/0002-friendly-scripting/fixtures/network-load-profile.json"), 131072);
    ptr byte profile_owner = reinterpret(ptr byte, &profile); scope d_buffer_destroy_owner(profile_owner);
    Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
    ptr Sh39CDNode original = cd_parse(context, d_buffer_text(profile)); text hardware = "{\"machine\":\"unit fixture, never load evidence\"}";
    cd_set(context, original, "hardware", cd_parse(context, hardware));
    DBuffer raw = d_buffer_create(131072); ptr byte raw_owner = reinterpret(ptr byte, &raw); scope d_buffer_destroy_owner(raw_owner);
    DBuffer receipt = d_buffer_create(131072); ptr byte receipt_owner = reinterpret(ptr byte, &receipt); scope d_buffer_destroy_owner(receipt_owner);
    cd_emit(original, raw); text filename = sh39_library_join(output, "selected-profile.json");
    if !profile.ok || !context.ok || !raw.ok || !sh39_library_write(filename, raw) ||
        !sh39_network_selected_profile(filename, d_buffer_text(profile), hardware, receipt) { return false; }
    text[12] names = {"hardware_requirements", "host_profile_schema", "driver_source", "driver_sha256", "independent_of_openc", "transport", "minimum_simultaneous_connections", "minimum_completed_requests", "minimum_duration_seconds", "maximum_p99_latency_ms", "maximum_server_private_bytes", "required_scenarios"};
    usize index = 0;
    while index < 12 {
        ptr Sh39CDNode changed = cd_copy(context, original); cd_set(context, changed, names[index], cd_new(context, 0, ""));
        raw.length = 0; cd_emit(changed, raw); receipt.length = 0;
        if !context.ok || !raw.ok || !sh39_library_write(filename, raw) || sh39_network_selected_profile(filename, d_buffer_text(profile), hardware, receipt) { return false; }
        index = index + 1;
    }
    raw.length = 0; cd_emit(original, raw); receipt.length = 0;
    if !sh39_library_write(filename, raw) || sh39_network_selected_profile(filename, d_buffer_text(profile), "{\"machine\":\"different\"}", receipt) { return false; }
    receipt.length = 0;
    if !sh39_network_selected_profile(filename, d_buffer_text(profile), hardware, receipt) { return false; }
    text expected = sh39_library_field(d_buffer_text(receipt), "sha256");
    if !sh39_library_put_file(filename, "{}") || sh39_hash_matches(filename, expected) { return false; }
    return !sh39_network_selected_profile(filename, d_buffer_text(profile), hardware, receipt) && context.ok;
}

unsafe bool sh39_ci_profile_contracts() {
    usize index = 0;
    while index < 6 {
        DBuffer source = d_buffer_create(4096);
        d_put(source, "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"gate\",\"root\":\".\",\"output\":\"build-output/unit-profile\",\"source_freeze\":\"build-output/unit-freeze.json\",\"compiler\":\"unit.exe\",\"compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"gate\":");
        text gate = "sh38-network"; if index == 1 { gate = "sh39-compiler-runtime"; } cli_json_text(source, gate); d_put(source, ",\"load_profile\":");
        text value = "\"machine-profile.json\""; if index == 2 { value = "\"\""; } if index == 3 { value = "null"; } if index == 4 { value = "\"bad*profile.json\""; }
        d_put(source, value); if index == 5 { d_put(source, ",\"load_profile\":\"duplicate.json\""); } d_put_byte(source, 125);
        Sh39CiRequest request = sh39_ci_request(); ptr byte request_owner = reinterpret(ptr byte, &request); scope sh39_ci_request_destroy_owner(request_owner);
        bool accepted = source.ok && sh39_ci_parse(d_buffer_text(source), request);
        bool valid = accepted == (index == 0) && (!accepted || request.options.network_profile != "");
        d_buffer_destroy(source); if !valid { return false; } index = index + 1;
    }
    return true;
}

unsafe i32 sh39_network_evidence_command() {
    Sh39Options options = sh39_options();
    if !sh39_parse_options(options) || options.gate != "" || options.freeze != "" || options.bootstrap != "" || options.inventory_only || options.freeze_only { return 64; }
    cli_release_ensure_directory(path.directory(options.output)); status created = sh28_template_create_directory(options.output);
    if !created.ok { io.error("Network contracts require a fresh directory\n"); return 1; }
    if !sh39_network_metrics_contract(options.root) { io.error("Network metric contracts failed\n"); return 1; }
    if !sh39_network_selected_contract(options.root, options.output) { io.error("Network selected-profile contracts failed\n"); return 1; }
    if !sh39_ci_profile_contracts() { io.error("CI machine-profile request contracts failed\n"); return 1; }
    io.println("network-metrics-profile-and-ci-contracts-ok"); return 0;
}
