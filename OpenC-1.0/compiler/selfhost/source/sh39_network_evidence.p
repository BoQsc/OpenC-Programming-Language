import system.memory;
import system.numeric;
import system.text;

unsafe bool sh39_network_preparation_valid(text record, text compiler, text directory, bool script) {
    text project = sh39_library_join(directory, "openc.project.json");
    DBuffer command = d_buffer_create(32768);
    sh39_host_quote(command, compiler); d_put(command, " check");
    sh39_library_arg(command, text.concat("--project=", project));
    bool valid = command.ok && sh39_compiler_observation_bound(sh39_json_field(record, "check"), d_buffer_text(command), compiler, project);
    text build = sh39_json_field(record, "build");
    if script { valid = valid && build == ""; }
    else {
        valid = valid && sh39_library_build_evidence(build, compiler, directory, false);
    }
    d_buffer_destroy(command); return valid;
}

unsafe bool sh39_network_compiler_evidence(text report, text compiler, text directory) {
    text preparations = sh39_json_field(report, "preparations");
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text row = sh39_scripting_next(preparations, state); if row == "" { break; }
        if count >= 2 { return false; } text mode = "native"; if count == 1 { mode = "script"; }
        if !sh39_qualification_text_field(row, "mode", mode) ||
            !sh39_network_preparation_valid(sh39_json_field(row, "client"), compiler, sh39_library_join(directory, text.concat("client-", mode)), count == 1) ||
            !sh39_network_preparation_valid(sh39_json_field(row, "server"), compiler, sh39_library_join(directory, text.concat("server-", mode)), count == 1) { return false; }
        count = count + 1;
    }
    return !state.failed && count == 2 &&
        sh39_network_preparation_valid(sh39_json_field(sh39_json_field(report, "load"), "server_build"), compiler, sh39_library_join(directory, "server-load"), false);
}

unsafe bool sh39_network_metric_number(text record, text name, f64 maximum) {
    f64 value; status parsed = numeric.parse_f64(sh39_json_field(record, name), out value);
    return parsed.ok && value >= 0.0 && value <= maximum;
}

unsafe bool sh39_network_metrics_valid(text load, text profile) {
    if !sh39_json_valid(load) || !sh39_network_profile_valid(profile) || sh39_json_field(load, "status") != "\"PASS\"" { return false; }
    text actor = sh39_json_field(load, "native_driver");
    if sh39_json_field(actor, "implementation_language") != "\"OpenC\"" || sh39_json_field(actor, "foreign_driver_invoked") != "false" ||
        sh39_json_field(actor, "status") != "\"PASS\"" { return false; }
    text fields = "simultaneous_connections\0completed_requests\0minimum_requests_per_connection\0duration_ms\0median_ms\0p95_ms\0p99_latency_ms\0max_ms\0latency_samples\0";
    usize index = 0;
    while index < 9 {
        text value = sh39_json_field(load, sh39_ci_table_value(fields, index));
        if value == "" || value != sh39_json_field(actor, sh39_ci_table_value(fields, index)) { return false; }
        index = index + 1;
    }
    usize connections = sh39_json_integer(load, "simultaneous_connections"); usize requests = sh39_json_integer(load, "completed_requests");
    usize duration = sh39_json_integer(load, "duration_ms"); usize minimum = sh39_json_integer(load, "minimum_requests_per_connection");
    usize peak = sh39_json_integer(load, "peak_server_private_bytes");
    if connections < sh39_json_integer(profile, "minimum_simultaneous_connections") || connections > 2040 ||
        requests < sh39_json_integer(profile, "minimum_completed_requests") || requests == ~cast(usize, 0) || minimum < 10 || minimum == ~cast(usize, 0) ||
        duration < sh39_json_integer(profile, "minimum_duration_seconds") * 1000 || duration == ~cast(usize, 0) ||
        peak == 0 || peak > sh39_json_integer(profile, "maximum_server_private_bytes") { return false; }
    usize p99_limit = sh39_json_integer(profile, "maximum_p99_latency_ms");
    if !sh39_network_metric_number(load, "median_ms", 1.7976931348623157e308) || !sh39_network_metric_number(load, "p95_ms", 1.7976931348623157e308) ||
        !sh39_network_metric_number(load, "max_ms", 1.7976931348623157e308) || !sh39_network_metric_number(load, "p99_latency_ms", cast(f64, p99_limit)) { return false; }
    text scenarios = sh39_json_field(load, "scenarios");
    text[7] names = {"active-traffic", "slow-readers", "disconnects", "malformed-input", "cancellation", "bounded-memory", "clean-shutdown"}; index = 0;
    while index < 7 { if sh39_json_field(scenarios, names[index]) != "\"PASS\"" { return false; } index = index + 1; }
    return true;
}

unsafe bool sh39_network_bound_evidence(text report, text compiler, text root, text directory) {
    text profile_record = sh39_json_field(report, "profile"); text profile_path = sh39_library_join(directory, "network-load-profile.json");
    if !sh39_qualification_text_field(profile_record, "path", profile_path) ||
        !sh39_hash_matches(profile_path, sh39_library_field(profile_record, "sha256")) ||
        !sh39_network_compiler_evidence(report, compiler, directory) { return false; }
    DBuffer profile = sh39_library_read(profile_path, 131072); ptr byte profile_owner = reinterpret(ptr byte, &profile); scope d_buffer_destroy_owner(profile_owner);
    text specification = d_buffer_text(profile); text base_path = "proposals/0002-friendly-scripting/fixtures/network-load-profile.json";
    text base = sh39_json_field(specification, "base_profile"); text freeze_path = sh39_library_field(specification, "source_freeze");
    DBuffer hardware = d_buffer_create(4096);
    bool valid = profile.ok && sh39_network_metrics_valid(sh39_json_field(report, "load"), specification) &&
        sh39_qualification_text_field(base, "path", base_path) && sh39_hash_matches(sh39_library_join(root, base_path), sh39_library_field(base, "sha256")) &&
        sh39_hash_matches(sh39_library_join(root, sh39_library_field(specification, "driver_source")), sh39_library_field(specification, "driver_sha256")) &&
        sh39_hash_matches(freeze_path, sh39_library_field(specification, "source_fingerprint")) && sh39_frozen_matches(root, freeze_path) &&
        sh39_network_hardware(hardware) && sh39_json_field(specification, "hardware") == d_buffer_text(hardware);
    text selection = sh39_json_field(specification, "selected_profile");
    if selection != "null" {
        DBuffer selected = d_buffer_create(131072);
        valid = valid && selection != "" && sh39_network_selected_profile(sh39_library_field(selection, "path"), specification, d_buffer_text(hardware), selected) &&
            selection == d_buffer_text(selected);
        d_buffer_destroy(selected);
    }
    d_buffer_destroy(hardware);
    text load = sh39_json_field(report, "load"); text samples = sh39_json_field(load, "latency_samples");
    text samples_path = sh39_library_join(directory, "load-latencies.f64le");
    if !valid || !sh39_qualification_text_field(samples, "path", samples_path) ||
        !sh39_qualification_text_field(samples, "encoding", "binary64 little-endian milliseconds, every QPC observation") { return false; }
    Sh39FileStream stream = sh39_stream_open(samples_path, false); ptr byte stream_owner = reinterpret(ptr byte, &stream); scope sh39_stream_close(stream_owner);
    usize count = sh39_json_integer(load, "completed_requests"); DBuffer digest = d_buffer_create(64);
    usize maximum_count = 1152921504606846975;
    valid = stream.open && stream.okay && count <= maximum_count && stream.length == count * 8 &&
        sh39_stream_hash(stream, digest) && sh39_qualification_text_field(samples, "sha256", d_buffer_text(digest));
    d_buffer_destroy(digest); return valid;
}
