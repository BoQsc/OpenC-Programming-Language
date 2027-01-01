import system.memory;
import system.text;

unsafe bool mi_journal_value(ref DBuffer target, usize type, ptr byte value) {
    if value == null { d_put(target, "null"); return target.ok; }
    if type == 13 {
        ptr byte wide = sh28_platform_pointer(memory.load_usize(value));
        if wide == null { d_put(target, "null"); return target.ok; }
        DBuffer decoded = d_buffer_create(65536);
        bool ok = mi_probe_string(wide, decoded);
        if ok { cli_json_text(target, d_buffer_text(decoded)); }
        d_buffer_destroy(decoded); return ok && target.ok;
    }
    usize width = mi_probe_integer_width(type);
    if type == 0 { width = 1; }
    if type == 9 { width = 4; }
    if type == 10 { width = 8; }
    if type == 11 { width = 2; }
    if width == 0 { d_put(target, "null"); return target.ok; }
    d_put_usize(target, sh39_host_number(value, 0, width)); return target.ok;
}

unsafe bool mi_journal_property(ref DBuffer target, ptr byte instance, text name) {
    ptr byte property = memory.alloc(160); if property == null { return false; } scope memory.free(property);
    bool present = mi_probe_get(instance, name, property);
    d_put(target, "{\"property_name\":"); cli_json_text(target, name);
    d_put(target, ",\"source\":\"MI_Instance.GetElement\",\"present\":"); native_put_bool(target, present);
    if !present { d_put_byte(target, 125); return target.ok; }
    usize type = sh39_host_number(property, 128, 4); usize flags = sh39_host_number(property, 136, 4);
    d_put(target, ",\"mi_type\":"); d_put_usize(target, type); d_put(target, ",\"mi_flags\":"); d_put_usize(target, flags);
    bool null_value = (flags & 536870912) != 0;
    d_put(target, ",\"null\":"); native_put_bool(target, null_value);
    d_put(target, ",\"numeric_encoding\":\"unsigned raw bits; interpret signed/float values using mi_type\",\"values\":[");
    bool valid = true;
    if !null_value {
        if type < 16 { valid = mi_journal_value(target, type, property); }
        else {
            usize scalar = type - 16; usize width = mi_probe_integer_width(scalar);
            if scalar == 0 { width = 1; } if scalar == 9 { width = 4; } if scalar == 10 || scalar == 13 { width = 8; }
            if scalar == 11 { width = 2; }
            usize count = sh39_host_number(property, 8, 4);
            ptr byte values = sh28_platform_pointer(memory.load_usize(property));
            valid = width != 0 && count <= 4096 && (count == 0 || values != null);
            usize index = 0;
            while valid && index < count {
                if index != 0 { d_put_byte(target, 44); }
                valid = mi_journal_value(target, scalar, values + index * width); index = index + 1;
            }
        }
    }
    d_put(target, "]}"); return valid && target.ok;
}

unsafe bool mi_journal_rule(ref DBuffer target, ptr byte instance) {
    text names = "Name\0InstanceID\0Direction\0Action\0Enabled\0Profiles\0Profile\0PrimaryStatus\0EnforcementStatus\0Status\0StatusCode\0PolicyStoreSource\0PolicyStoreSourceType\0";
    if target.length != 0 { d_put_byte(target, 44); }
    d_put(target, "{\"rule\":{"); usize index = 0; bool valid = true;
    while valid && index < 13 {
        if index != 0 { d_put_byte(target, 44); } cli_json_text(target, sh39_ci_table_value(names, index)); d_put_byte(target, 58);
        valid = mi_journal_property(target, instance, sh39_ci_table_value(names, index)); index = index + 1;
    }
    d_put(target, "}}"); return valid && target.ok;
}

unsafe bool mi_engine_save(ref MiOfflineEngine engine, bool finished, bool passed) {
    if engine.response_path == "" { return true; }
    DBuffer report = d_buffer_create(engine.rows.length + 16384);
    d_put(report, "{\"schema\":\"openc.sh39.native_offline_rule.v1\",\"implementation_language\":\"OpenC\",\"provider\":\"Windows MI/NetSecurity + SCM + FwPolicy2\",\"foreign_runtime_invoked\":false,\"operation\":");
    cli_json_text(report, engine.operation); d_put(report, ",\"test_fault_backend\":"); native_put_bool(report, engine.fixture != null); d_put(report, ",\"rule_name\":"); cli_json_text(report, engine.request.name);
    d_put(report, ",\"program\":"); cli_json_text(report, engine.request.program); d_put(report, ",\"sha256\":"); cli_json_text(report, engine.request.digest);
    d_put(report, ",\"mutation_attempted\":"); native_put_bool(report, engine.mutation_attempted);
    d_put(report, ",\"rollback_attempted\":"); native_put_bool(report, engine.rollback_attempted);
    d_put(report, ",\"rollback_verified\":"); native_put_bool(report, engine.rollback_verified);
    d_put(report, ",\"absence_verified\":"); native_put_bool(report, engine.absence_verified);
    d_put(report, ",\"finished\":"); native_put_bool(report, finished); d_put(report, ",\"error\":"); cli_json_text(report, d_buffer_text(engine.error));
    d_put(report, ",\"observations\":["); d_put(report, d_buffer_text(engine.rows)); d_put(report, "],\"status\":");
    if finished { sh39_put_status(report, passed); } else { cli_json_text(report, "RUNNING"); }
    d_put(report, "}\n");
    bool written = report.ok && sh39_gate_write(engine.response_path, d_buffer_text(report));
    d_buffer_destroy(report); return written;
}

unsafe bool mi_journal_profile(ref DBuffer target, ptr byte instance) {
    text[5] names = {"Name", "Enabled", "AllowLocalFirewallRules", "DisabledInterfaceAliases", "PolicyStoreSource"};
    d_put_byte(target, 123); usize index = 0; bool valid = true;
    while valid && index < 5 {
        if index != 0 { d_put_byte(target, 44); } cli_json_text(target, names[index]); d_put_byte(target, 58);
        valid = mi_journal_property(target, instance, names[index]); index = index + 1;
    }
    d_put_byte(target, 125); return valid && target.ok;
}

unsafe void mi_policy_observe(ref DBuffer target, text property, text type, usize bits, usize outcome) {
    if target.length != 0 && *(target.data + target.length - 1) != cast(byte, 91) { d_put_byte(target, 44); }
    d_put(target, "{\"property_name\":"); cli_json_text(target, property);
    d_put(target, ",\"native_type\":"); cli_json_text(target, type);
    d_put(target, ",\"raw_bits\":"); d_put_usize(target, bits);
    d_put(target, ",\"hresult\":"); d_put_usize(target, outcome); d_put_byte(target, 125);
}

unsafe bool mi_engine_authorize(ref MiOfflineEngine engine) {
    if engine.response_path == "" { return false; }
    text filename = text.concat(engine.response_path, ".creation-authorized.json");
    DBuffer record = d_buffer_create(32768);
    d_put(record, "{\"schema\":\"openc.sh39.offline_creation_authorized.v1\",\"both_stores_proven_absent\":true,\"test_fault_backend\":");
    native_put_bool(record, engine.fixture != null);
    d_put(record, ",\"rule_name\":"); cli_json_text(record, engine.request.name);
    d_put(record, ",\"program\":"); cli_json_text(record, engine.request.program);
    d_put(record, ",\"owned_directory\":"); cli_json_text(record, engine.request.directory);
    d_put(record, ",\"sha256\":"); cli_json_text(record, engine.request.digest); d_put(record, "}\n");
    bool written = record.ok && sh39_write_new(filename, d_buffer_text(record));
    d_buffer_destroy(record); return written;
}
