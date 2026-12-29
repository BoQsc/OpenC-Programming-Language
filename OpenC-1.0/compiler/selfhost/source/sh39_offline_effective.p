import system.memory;

unsafe bool mi_provider_profiles(ptr byte state, usize mask, ref usize outcome, ref DBuffer raw) {
    outcome = 1; if mask < 1 || mask > 7 { return false; }
    ptr byte options = memory.alloc(24); ptr byte operation = memory.alloc(24); ptr byte received = memory.alloc(40);
    if options == null || operation == null || received == null { memory.free(options); memory.free(operation); memory.free(received); return false; }
    scope memory.free(options); scope memory.free(operation); scope memory.free(received);
    sh39_network_clear(options, 24); sh39_network_clear(operation, 24); scope mi_probe_options_close(options);
    if !mi_provider_options(state, options, "ActiveStore") { return false; }
    ptr byte name_space = sh28_platform_utf16("root/standardcimv2"); ptr byte dialect = sh28_platform_utf16("WQL");
    ptr byte query = sh28_platform_utf16("SELECT * FROM MSFT_NetFirewallProfile");
    if name_space == null || dialect == null || query == null { memory.free(name_space); memory.free(dialect); memory.free(query); return false; }
    scope memory.free(name_space); scope memory.free(dialect); scope memory.free(query); scope mi_probe_operation_close(operation);
    usize[8] arguments = {sh28_address(state + 24), 0, sh28_address(options), sh28_address(name_space), sh28_address(dialect), sh28_address(query), 0, sh28_address(operation)};
    mi_probe_method(state + 24, 16, 8, reinterpret(ptr byte, &arguments), 8);
    if memory.load_usize(operation + 16) == 0 { return false; }
    bool more = true; bool valid = true; usize pulls = 0; usize count = 0; usize seen = 0;
    while more && valid && pulls < 5 {
        valid = mi_provider_pull(operation, received, more, outcome); ptr byte instance = sh28_platform_pointer(memory.load_usize(received));
        if valid && instance != null {
            if count != 0 { d_put_byte(raw, 44); } count = count + 1;
            valid = mi_journal_profile(raw, instance) && count <= 3 && mi_probe_profile(instance, mask, seen);
        }
        pulls = pulls + 1;
    }
    bool finished = mi_provider_finish(operation, more);
    return valid && !more && count == 3 && seen == 7 && finished;
}

unsafe usize mi_provider_rule_status(ptr byte instance, text name, usize mask) {
    if mask < 1 || mask > 7 { return 1; }
    ptr byte value = memory.alloc(160); if value == null { return 1; } scope memory.free(value);
    if !mi_probe_get(instance, "InstanceID", value) || sh39_host_number(value, 128, 4) != 13 ||
        (sh39_host_number(value, 136, 4) & 536870912) != 0 || !mi_probe_wide_ascii(sh28_platform_pointer(memory.load_usize(value)), name) ||
        !mi_probe_get(instance, "Direction", value) || !mi_probe_enum(value, "Outbound", 2) ||
        !mi_probe_get(instance, "Action", value) || !mi_probe_enum(value, "Block", 4) ||
        !mi_probe_get(instance, "Enabled", value) || !mi_probe_enum(value, "True", 1) ||
        !mi_probe_get(instance, "Profiles", value) || !mi_probe_enum(value, "Any", 0) { return 1; }
    usize enforcement = 0;
    if mi_probe_get(instance, "EnforcementStatus", value) { enforcement = mi_probe_enforcement(value, mask); }
    if enforcement == 1 { return 1; }
    bool primary_ok = false; bool primary_unknown = true;
    if mi_probe_get(instance, "PrimaryStatus", value) {
        primary_ok = mi_probe_enum(value, "OK", 1);
        primary_unknown = (sh39_host_number(value, 136, 4) & 536870912) != 0 || mi_probe_enum(value, "Unknown", 0);
        if sh39_host_number(value, 128, 4) == 13 {
            ptr byte wide = sh28_platform_pointer(memory.load_usize(value));
            primary_unknown = primary_unknown || wide == null || sh39_host_number(wide, 0, 2) == 0;
        }
    }
    if !primary_ok && !primary_unknown { return 1; }
    if primary_ok && enforcement == 2 { return 2; } return 0;
}

unsafe bool mi_provider_context(ptr byte state, ref usize mask, ref bool changed, ref usize outcome, ref DBuffer raw) {
    usize observed = 0;
    bool service = mi_probe_service(); d_put(raw, "{\"service_running\":"); native_put_bool(raw, service); d_put(raw, ",\"com\":[");
    bool policy = service && mi_probe_policy(observed, changed, raw); d_put(raw, "],\"profiles\":[");
    bool profiles = policy && mi_provider_profiles(state, observed, outcome, raw); d_put(raw, "]}");
    if !service || !policy || !profiles || !raw.ok { return false; }
    mask = observed; return true;
}
