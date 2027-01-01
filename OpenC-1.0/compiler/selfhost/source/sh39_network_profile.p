import system.memory;
import system.text;

unsafe text sh39_network_wide_text(ptr byte data, usize limit) {
    DBuffer result = d_buffer_create(limit * 2 + 1); usize index = 0;
    while index + 1 < limit { usize scalar = sh39_host_number(data, index, 2); index = index + 2; if scalar == 0 { break; }
        if scalar >= 55296 && scalar <= 56319 { if index + 1 >= limit { result.ok = false; break; } usize low = sh39_host_number(data, index, 2); index = index + 2; if low < 56320 || low > 57343 { result.ok = false; break; } scalar = 65536 + (scalar - 55296) * 1024 + low - 56320; }
        else if scalar >= 56320 && scalar <= 57343 { result.ok = false; break; } sh28_platform_put_scalar(result, scalar);
    } if !result.ok { d_buffer_destroy(result); return ""; } text decoded = text.concat(d_buffer_text(result), ""); d_buffer_destroy(result); return decoded;
}

unsafe text sh39_network_registry(text key, text name) {
    ptr byte wide_key = sh28_platform_utf16(key); ptr byte wide_name = sh28_platform_utf16(name); ptr byte data = memory.alloc(1040);
    if wide_key == null || wide_name == null || data == null { memory.free(wide_key); memory.free(wide_name); memory.free(data); return ""; }
    scope memory.free(wide_key); scope memory.free(wide_name); scope memory.free(data); sh39_network_clear(data, 1040); memory.store_usize(data + 1024, 1024);
    usize returned = 0; usize[7] arguments = {~cast(usize, 2147483645), sh28_address(wide_key), sh28_address(wide_name), 2, 0, sh28_address(data), sh28_address(data + 1024)};
    status read = sh39_network_call("advapi32.dll", "RegGetValueW", reinterpret(ptr byte, &arguments), 7, returned);
    if !read.ok || returned != 0 { return ""; } usize length = sh39_host_number(data, 1024, 4); if length < 2 || length > 1024 { return ""; } return sh39_network_wide_text(data, length);
}

unsafe bool sh39_network_hardware(ref DBuffer report) {
    ptr byte data = memory.alloc(400); if data == null { return false; } scope memory.free(data); sh39_network_clear(data, 400);
    usize returned = 0; usize[1] arguments = {sh28_address(data)}; status facts = sh39_host_call("GetNativeSystemInfo", reinterpret(ptr byte, &arguments), 1, returned); if !facts.ok { return false; }
    usize architecture = sh39_host_number(data, 0, 2); usize processors = sh39_host_number(data, 32, 4); sh39_network_clear(data, 400); sh28_u32(data, 0, 64);
    status memory_read = sh39_host_call("GlobalMemoryStatusEx", reinterpret(ptr byte, &arguments), 1, returned); if !memory_read.ok || returned == 0 { return false; } usize memory_bytes = memory.load_usize(data + 8);
    sh39_network_clear(data, 400); sh28_u32(data, 0, 284); status version_read = sh39_network_call("ntdll.dll", "RtlGetVersion", reinterpret(ptr byte, &arguments), 1, returned); if !version_read.ok || returned != 0 { return false; } usize build = sh39_host_number(data, 12, 4);
    text cpu = sh39_network_registry("HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0", "ProcessorNameString"); text windows = sh39_network_registry("SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion", "ProductName"); if cpu == "" || windows == "" { return false; }
    if architecture != 9 || processors < 2 || memory_bytes < 8589934592 || build < 17763 { return false; }
    d_put(report, "{\"architecture\":\"AMD64\",\"cpu\":"); sh39_library_json(report, cpu); d_put(report, ",\"logical_processors\":"); d_put_usize(report, processors); d_put(report, ",\"memory_bytes\":"); d_put_usize(report, memory_bytes);
    d_put(report, ",\"windows\":"); sh39_library_json(report, windows); d_put(report, ",\"build\":\""); d_put_usize(report, build); d_put(report, "\",\"identity_sources\":\"GetNativeSystemInfo; GlobalMemoryStatusEx; RtlGetVersion; registry ProductName/ProcessorNameString\"}"); return report.ok;
}

unsafe bool sh39_network_profile_value_equal(text first, text second) {
    if first == "" || second == "" { return false; }
    Sh39CD context = cd_context("", "", ""); ptr Sh39CDNode left = cd_parse(context, first); ptr Sh39CDNode right = cd_parse(context, second);
    bool equal = context.ok && left != null && right != null && cd_equal(left, right);
    cd_destroy(reinterpret(ptr byte, &context)); return equal;
}

unsafe bool sh39_network_profile_valid(text spec) {
    text schema = sh39_library_field(spec, "schema");
    return sh39_json_valid(spec) && (schema == "openc.sh38.network_load_profile.v1" || schema == "openc.sh38.network_load_resolved.v1" || schema == "openc.sh38.network_host_profile.v1") &&
        sh39_library_field(spec, "status") == "FROZEN" && sh39_library_raw(spec, "independent_of_openc") == "true" &&
        sh39_json_integer(spec, "minimum_simultaneous_connections") >= 2000 && sh39_json_integer(spec, "minimum_simultaneous_connections") <= 2040 &&
        sh39_json_integer(spec, "minimum_completed_requests") >= 20000 && sh39_json_integer(spec, "minimum_duration_seconds") >= 30 && sh39_json_integer(spec, "minimum_duration_seconds") <= 300 &&
        sh39_json_integer(spec, "maximum_p99_latency_ms") > 0 && sh39_json_integer(spec, "maximum_p99_latency_ms") <= 1000 &&
        sh39_json_integer(spec, "maximum_server_private_bytes") > 0 && sh39_json_integer(spec, "maximum_server_private_bytes") <= 268435456 &&
        sh39_library_field(spec, "driver_source") == "compiler/selfhost/verify_sh38_network.py" &&
        sh39_network_profile_value_equal(sh39_library_raw(spec, "required_scenarios"), "[\"active-traffic\", \"slow-readers\", \"disconnects\", \"malformed-input\", \"cancellation\", \"bounded-memory\", \"clean-shutdown\"]");
}

unsafe bool sh39_network_selected_profile(text selected, text spec, text hardware, ref DBuffer record) {
    if selected == "" { d_put(record, "null"); return record.ok; }
    DBuffer input = sh39_library_read(selected, 131072); DBuffer digest = d_buffer_create(64);
    bool valid = input.ok && sh39_network_profile_valid(d_buffer_text(input)) &&
        sh39_network_profile_value_equal(sh39_library_raw(d_buffer_text(input), "hardware"), hardware) && cli_workflow_sha256(selected, digest);
    text fields = "hardware_requirements\0host_profile_schema\0driver_source\0driver_sha256\0independent_of_openc\0transport\0minimum_simultaneous_connections\0minimum_completed_requests\0minimum_duration_seconds\0maximum_p99_latency_ms\0maximum_server_private_bytes\0required_scenarios\0";
    usize index = 0;
    while valid && index < 12 { valid = sh39_network_profile_value_equal(sh39_library_raw(d_buffer_text(input), sh39_ci_table_value(fields, index)), sh39_library_raw(spec, sh39_ci_table_value(fields, index))); index = index + 1; }
    valid = valid && sh39_library_hash(selected, d_buffer_text(digest));
    d_put(record, "{\"path\":"); sh39_library_json(record, selected); d_put(record, ",\"sha256\":"); sh39_library_json(record, d_buffer_text(digest)); d_put_byte(record, 125);
    d_buffer_destroy(input); d_buffer_destroy(digest); return valid && record.ok;
}

unsafe bool sh39_network_profile(text root, text output, ref DBuffer frozen) {
    return sh39_network_profile_from(root, output, "", frozen);
}

unsafe bool sh39_network_profile_from(text root, text output, text selected, ref DBuffer frozen) {
    text base_path = "proposals/0002-friendly-scripting/fixtures/network-load-profile.json"; DBuffer base = sh39_library_read(sh39_library_join(root, base_path), 131072); ptr byte base_owner = reinterpret(ptr byte, &base); scope d_buffer_destroy_owner(base_owner);
    text spec = d_buffer_text(base); if !base.ok || !sh39_network_profile_valid(spec) || !sh39_library_hash(sh39_library_join(root, sh39_library_field(spec, "driver_source")), sh39_library_field(spec, "driver_sha256")) { return false; }
    DBuffer hardware = d_buffer_create(4096); bool observed = sh39_network_hardware(hardware); if !observed { d_buffer_destroy(hardware); return false; }
    DBuffer selection = d_buffer_create(131072); ptr byte selection_owner = reinterpret(ptr byte, &selection); scope d_buffer_destroy_owner(selection_owner);
    if !sh39_network_selected_profile(selected, spec, d_buffer_text(hardware), selection) { d_buffer_destroy(hardware); return false; }
    DBuffer base_hash = d_buffer_create(65); bool hashed = cli_workflow_sha256(sh39_library_join(root, base_path), base_hash); if !hashed { d_buffer_destroy(hardware); d_buffer_destroy(base_hash); return false; }
    d_put(frozen, "{\"schema\":\"openc.sh38.network_load_resolved.v1\",\"status\":\"FROZEN\",\"hardware\":"); d_put(frozen, d_buffer_text(hardware)); d_buffer_destroy(hardware);
    text fields = "hardware_requirements\0host_profile_schema\0driver_source\0driver_sha256\0independent_of_openc\0transport\0minimum_simultaneous_connections\0minimum_completed_requests\0minimum_duration_seconds\0maximum_p99_latency_ms\0maximum_server_private_bytes\0required_scenarios\0";
    usize index = 0; while index < 12 { text raw = sh39_library_raw(spec, sh39_ci_table_value(fields, index)); if raw == "" { frozen.ok = false; break; } d_put_byte(frozen, 44); sh39_library_json(frozen, sh39_ci_table_value(fields, index)); d_put_byte(frozen, 58); d_put(frozen, raw); index = index + 1; }
    d_put(frozen, ",\"selected_profile\":"); d_put(frozen, d_buffer_text(selection));
    d_put(frozen, ",\"base_profile\":{\"path\":"); sh39_library_json(frozen, base_path); d_put(frozen, ",\"sha256\":"); sh39_library_json(frozen, d_buffer_text(base_hash)); d_buffer_destroy(base_hash);
    usize ticks; usize frequency; status timed = sh39_host_ticks(out ticks, out frequency); if !timed.ok { return false; }
    d_put(frozen, "},\"frozen_monotonic_ticks\":"); d_put_usize(frozen, ticks); d_put(frozen, ",\"ticks_per_second\":"); d_put_usize(frozen, frequency);
    d_put(frozen, ",\"native_controller_language\":\"OpenC\",\"independent_crosscheck\":{\"driver_source\":"); sh39_library_json(frozen, sh39_library_field(spec, "driver_source")); d_put(frozen, ",\"driver_sha256\":"); sh39_library_json(frozen, sh39_library_field(spec, "driver_sha256"));
    d_put(frozen, ",\"invoked\":false,\"role\":\"optional separately requested comparison, never production controller\"}}");
    return frozen.ok && sh39_library_write(sh39_library_join(output, "network-load-profile.json"), frozen);
}

unsafe bool sh39_network_profile_bound(text root, text output, ref DBuffer profile) {
    return sh39_network_profile_bound_from(root, output, "", profile);
}

unsafe bool sh39_network_profile_bound_from(text root, text output, text selected, ref DBuffer profile) {
    DBuffer source = d_buffer_create(8388608); ptr byte source_owner = reinterpret(ptr byte, &source); scope d_buffer_destroy_owner(source_owner);
    DBuffer digest = d_buffer_create(65); ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    if !sh39_source_inventory(root, source) || !source.ok { return false; } winmd_sha256_hex(source.data, source.length, digest);
    text filename = sh39_library_join(output, "network-source-freeze.json"); if !digest.ok || digest.length != 64 || !sh39_library_write(filename, source) || !sh39_network_profile_from(root, output, selected, profile) || profile.length == 0 { return false; }
    profile.length = profile.length - 1; d_put(profile, ",\"source_freeze\":"); sh39_library_json(profile, filename); d_put(profile, ",\"source_fingerprint\":"); sh39_library_json(profile, d_buffer_text(digest));
    d_put(profile, ",\"source_fingerprint_schema\":\"SHA256 of complete openc.sh39.frozen_source.v1 checkout inventory\",\"frozen_at_utc\":");
    ptr byte utc = memory.alloc(16); if utc == null { return false; } scope memory.free(utc); usize returned = 0; usize[1] arguments = {sh28_address(utc)}; status timed = sh39_host_call("GetSystemTime", reinterpret(ptr byte, &arguments), 1, returned); if !timed.ok { return false; }
    DBuffer timestamp = d_buffer_create(32); d_put_usize(timestamp, sh39_host_number(utc, 0, 2)); usize[5] values = {sh39_host_number(utc, 2, 2), sh39_host_number(utc, 6, 2), sh39_host_number(utc, 8, 2), sh39_host_number(utc, 10, 2), sh39_host_number(utc, 12, 2)};
    usize index = 0; while index < 5 { if index < 2 { d_put_byte(timestamp, 45); } else if index == 2 { d_put_byte(timestamp, 84); } else { d_put_byte(timestamp, 58); } if values[index] < 10 { d_put_byte(timestamp, 48); } d_put_usize(timestamp, values[index]); index = index + 1; } d_put_byte(timestamp, 90); sh39_library_json(profile, d_buffer_text(timestamp)); d_buffer_destroy(timestamp); d_put_byte(profile, 125);
    return profile.ok && sh39_library_write(sh39_library_join(output, "network-load-profile.json"), profile);
}
