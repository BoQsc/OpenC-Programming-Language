import system.memory;
import system.text;

struct MiOfflineFixture {
    ptr byte document; usize configuration; usize active_queries; usize mask_reads;
    bool exists; bool created; bool removed;
}
unsafe usize mi_fault_number(ref MiOfflineFixture fixture, text name) {
    ref Sh39ReferenceJson document = *reinterpret(ptr Sh39ReferenceJson, fixture.document);
    return sh39_jnumber(document, fixture.configuration, name);
}
unsafe bool mi_fault_flag(ref MiOfflineFixture fixture, text name) {
    ref Sh39ReferenceJson document = *reinterpret(ptr Sh39ReferenceJson, fixture.document);
    return sh39_eval_fixture_bool(document, fixture.configuration, name);
}
unsafe bool mi_fault_property(ptr byte instance, ref Sh39ReferenceJson document, usize row) {
    text name = sh39_jget(document, row, "name"); usize type = sh39_jnumber(document, row, "mi_type");
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return false; } scope memory.free(wide);
    usize scalar = type; if type >= 16 { scalar = type - 16; }
    usize width = mi_probe_integer_width(scalar);
    if scalar == 0 { width = 1; } if scalar == 9 { width = 4; } if scalar == 10 { width = 8; }
    usize slot = 8;
    if type == 13 {
        ptr byte string = sh28_platform_utf16(sh39_jget(document, row, "value"));
        if string == null { return false; } scope memory.free(string); usize pointer = sh28_address(string);
        usize[5] string_arguments = {sh28_address(instance), sh28_address(wide), sh28_address(reinterpret(ptr byte, &pointer)), type, 0};
        return document.ok && mi_probe_method(instance, 0, slot, reinterpret(ptr byte, &string_arguments), 5) == 0;
    }
    if width == 0 { return false; }
    if type < 16 {
        usize value = native_parse_usize(sh39_jget(document, row, "value"));
        usize[5] scalar_arguments = {sh28_address(instance), sh28_address(wide), sh28_address(reinterpret(ptr byte, &value)), type, 0};
        return document.ok && mi_probe_method(instance, 0, slot, reinterpret(ptr byte, &scalar_arguments), 5) == 0;
    }
    usize values = sh39_jfield(document, row, "values"); usize count = sh39_jcount(document, values);
    if count > 4096 { return false; }
    ptr byte data = memory.alloc(count * width + 8); if data == null { return false; } scope memory.free(data);
    sh39_network_clear(data, count * width + 8); usize index = 0;
    while index < count {
        usize element = sh39_jat(document, values, index); text value = sh39_jstr(document, element);
        usize bits = native_parse_usize(value); usize offset = 0;
        while offset < width { *(data + index * width + offset) = cast(byte, (bits >> (offset * 8)) & 255); offset = offset + 1; }
        index = index + 1;
    }
    usize array_pointer = sh28_address(data); if count == 0 { array_pointer = 0; }
    usize[2] array = {array_pointer, count};
    usize[5] arguments = {sh28_address(instance), sh28_address(wide), sh28_address(reinterpret(ptr byte, &array)), type, 0};
    return document.ok && mi_probe_method(instance, 0, slot, reinterpret(ptr byte, &arguments), 5) == 0;
}
unsafe bool mi_fault_query(ref MiOfflineEngine engine, text store, ptr byte owner, ref usize count) {
    ref MiOfflineFixture fixture = *reinterpret(ptr MiOfflineFixture, engine.fixture);
    ref Sh39ReferenceJson document = *reinterpret(ptr Sh39ReferenceJson, fixture.document);
    memory.store_usize(owner, 0); count = 0; engine.outcome = mi_fault_number(fixture, "query_result");
    if engine.outcome != 0 { return false; }
    bool present = fixture.exists || (store == "ActiveStore" && fixture.created && mi_fault_flag(fixture, "active_residue"));
    if store == "ActiveStore" && fixture.exists {
        fixture.active_queries = fixture.active_queries + 1;
        if fixture.active_queries <= mi_fault_number(fixture, "propagation_queries") { present = false; }
    }
    if !present { return document.ok; }
    ptr byte class_name = sh28_platform_utf16("MSFT_NetFirewallRule"); if class_name == null { return false; } scope memory.free(class_name);
    usize[4] create = {sh28_address(engine.state), sh28_address(class_name), 0, sh28_address(owner)};
    if mi_probe_method(engine.state, 16, 3, reinterpret(ptr byte, &create), 4) != 0 { return false; }
    ptr byte instance = sh28_platform_pointer(memory.load_usize(owner));
    if instance == null || !mi_probe_add_string(instance, "InstanceID", engine.request.name, 2097152) { return false; }
    usize properties = sh39_jfield(document, fixture.configuration, "properties"); usize index = 0;
    while index < sh39_jcount(document, properties) {
        usize row = sh39_jat(document, properties, index);
        if store != "PersistentStore" || sh39_jget(document, row, "name") != "EnforcementStatus" {
            if !mi_fault_property(instance, document, row) { return false; }
        }
        index = index + 1;
    }
    if store == "PersistentStore" {
        ptr byte name = sh28_platform_utf16("EnforcementStatus"); if name == null { return false; } scope memory.free(name);
        u16 zero = 0; usize[2] value = {sh28_address(reinterpret(ptr byte, &zero)), 1};
        usize[5] arguments = {sh28_address(instance), sh28_address(name), sh28_address(reinterpret(ptr byte, &value)), 19, 0};
        if mi_probe_method(instance, 0, 8, reinterpret(ptr byte, &arguments), 5) != 0 { return false; }
    }
    count = mi_fault_number(fixture, "rule_count");
    if count > 1 { engine.outcome = 1; return false; } return document.ok;
}
unsafe bool mi_fault_program(ref MiOfflineEngine engine) {
    ref MiOfflineFixture fixture = *reinterpret(ptr MiOfflineFixture, engine.fixture); engine.outcome = 0;
    bool matches = !mi_fault_flag(fixture, "wrong_program");
    if engine.raw.length != 0 { d_put_byte(engine.raw, 44); }
    d_put(engine.raw, "{\"application_filter\":{\"mi_type\":13,\"value\":");
    text value = engine.request.program; if !matches { value = text.concat(value, ".other"); }
    cli_json_text(engine.raw, value); d_put(engine.raw, "}}"); return matches;
}
unsafe bool mi_fault_mutate(ref MiOfflineEngine engine, bool create) {
    ref MiOfflineFixture fixture = *reinterpret(ptr MiOfflineFixture, engine.fixture);
    engine.outcome = 0;
    if create { fixture.exists = true; fixture.created = true; }
    else { fixture.exists = false; fixture.removed = true; }
    return true;
}
unsafe bool mi_fault_profiles(ref MiOfflineEngine engine, ref usize mask) {
    ref MiOfflineFixture fixture = *reinterpret(ptr MiOfflineFixture, engine.fixture);
    ref Sh39ReferenceJson document = *reinterpret(ptr Sh39ReferenceJson, fixture.document);
    fixture.mask_reads = fixture.mask_reads + 1; mask = mi_fault_number(fixture, "mask");
    if mi_fault_number(fixture, "mask_change_at") != 0 && fixture.mask_reads >= mi_fault_number(fixture, "mask_change_at") { mask = mi_fault_number(fixture, "changed_mask"); }
    engine.context_changed = false; engine.outcome = 0;
    usize type = mi_fault_number(fixture, "mask_type");
    bool valid = type == 6 && mask >= 1 && mask <= 7 && mi_fault_flag(fixture, "com_enabled") &&
        mi_fault_number(fixture, "com_enabled_type") == 11 && mi_fault_flag(fixture, "exclusion_empty") && mi_fault_flag(fixture, "exclusion_recognized");
    d_put(engine.raw, "{\"mask_native_type\":"); d_put_usize(engine.raw, type);
    d_put(engine.raw, ",\"mask_raw\":"); d_put_usize(engine.raw, mask); d_put(engine.raw, ",\"profiles\":[");
    usize profiles = sh39_jfield(document, fixture.configuration, "profiles"); usize index = 0; usize seen = 0;
    while index < sh39_jcount(document, profiles) {
        usize row = sh39_jat(document, profiles, index);
        ptr byte owner = memory.alloc(8); if owner == null { valid = false; break; }
        memory.store_usize(owner, 0); ptr byte class_name = sh28_platform_utf16("MSFT_NetFirewallProfile");
        usize[4] arguments = {sh28_address(engine.state), sh28_address(class_name), 0, sh28_address(owner)};
        bool built = class_name != null && mi_probe_method(engine.state, 16, 3, reinterpret(ptr byte, &arguments), 4) == 0;
        memory.free(class_name); ptr byte instance = sh28_platform_pointer(memory.load_usize(owner));
        bool properties_ok = built && instance != null && mi_probe_add_string(instance, "Name", sh39_jget(document, row, "name"), 0) &&
            mi_probe_add_integer(instance, "Enabled", sh39_jnumber(document, row, "enabled"), 3) &&
            mi_probe_add_integer(instance, "AllowLocalFirewallRules", sh39_jnumber(document, row, "local_merge"), 3);
        if index != 0 { d_put_byte(engine.raw, 44); }
        if properties_ok { properties_ok = mi_journal_profile(engine.raw, instance) && mi_probe_profile(instance, mask, seen); }
        else { d_put(engine.raw, "null"); }
        valid = valid && properties_ok;
        mi_probe_instance_close(owner); memory.free(owner); index = index + 1;
    }
    d_put(engine.raw, "]}");
    return valid && document.ok && index == 3 && seen == 7 && engine.raw.ok;
}
