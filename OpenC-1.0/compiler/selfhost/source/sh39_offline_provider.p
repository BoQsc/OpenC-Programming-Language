import system.io;
import system.memory;
import system.text;

text mi_provider_application_class() { return "MSFT_NetApplicationFilter"; }
text mi_provider_application_property() { return "AppPath"; }

bool mi_provider_rule_name(text value) {
    text prefix = "OpenC-SH28-Offline-";
    if text.byte_length(value) != text.byte_length(prefix) + 32 { return false; }
    usize index = 0;
    while index < text.byte_length(prefix) { if byte_at_or_zero(value, index) != byte_at_or_zero(prefix, index) { return false; } index = index + 1; }
    while index < text.byte_length(value) {
        u8 digit = byte_at_or_zero(value, index); if !(digit >= 48 && digit <= 57) && !(digit >= 97 && digit <= 102) { return false; } index = index + 1;
    }
    return true;
}

unsafe ptr byte mi_provider_path_wide(text value) {
    usize length = text.byte_length(value); if length == 0 || length > 131068 { return null; }
    usize checked = 0;
    while checked < length { if byte_at_or_zero(value, checked) == 0 { return null; } checked = checked + 1; }
    ptr byte wide = sh28_platform_utf16(value); if wide == null { return null; }
    usize cursor = 0;
    while cursor < 32768 && sh39_host_number(wide, cursor * 2, 2) != 0 {
        if sh39_host_number(wide, cursor * 2, 2) == 47 { *(wide + cursor * 2) = cast(byte, 92); }
        cursor = cursor + 1;
    }
    if cursor == 32768 { memory.free(wide); return null; } return wide;
}

unsafe bool mi_provider_path_equal(text first, text second) {
    ptr byte left = mi_provider_path_wide(first); ptr byte right = mi_provider_path_wide(second);
    if left == null || right == null { memory.free(left); memory.free(right); return false; }
    scope memory.free(left); scope memory.free(right);
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return false; } scope sh28_platform_library_close(library);
    usize compare; status found = sh28_platform_symbol(library, "CompareStringOrdinal", out compare); if !found.ok { return false; }
    usize[5] arguments = {sh28_address(left), ~cast(usize, 0), sh28_address(right), ~cast(usize, 0), 1};
    return (sh28_platform_call(compare, reinterpret(ptr byte, &arguments), 5) & 4294967295) == 2;
}

unsafe bool mi_provider_program_option(ptr byte options, text program) {
    DBuffer normalized = d_buffer_create(text.byte_length(program) + 1);
    d_put(normalized, program); usize cursor = 0;
    while cursor < normalized.length { if *(normalized.data + cursor) == cast(byte, 47) { *(normalized.data + cursor) = cast(byte, 92); } cursor = cursor + 1; }
    bool configured = normalized.ok && mi_probe_option(options, "Program", d_buffer_text(normalized));
    d_buffer_destroy(normalized); return configured;
}

unsafe bool mi_provider_begin(ptr byte state) {
    sh39_network_clear(state, 104);
    usize library; status loaded = sh28_platform_library_open("mi.dll", out library); if !loaded.ok { return false; }
    memory.store_usize(state + 96, library); usize initialize; status found = sh28_platform_symbol(library, "MI_Application_InitializeV1", out initialize);
    if !found.ok { return false; }
    usize[7] arguments = {0, 0, 0, sh28_address(state), 0, 0, 0};
    if (sh28_platform_call(initialize, reinterpret(ptr byte, &arguments), 4) & 4294967295) != 0 { return false; }
    ptr byte protocol = sh28_platform_utf16("WMIDCOM"); if protocol == null { return false; } scope memory.free(protocol);
    arguments[0] = sh28_address(state); arguments[1] = sh28_address(protocol); arguments[2] = 0; arguments[3] = 0;
    arguments[4] = 0; arguments[5] = 0; arguments[6] = sh28_address(state + 24);
    return mi_probe_method(state, 16, 1, reinterpret(ptr byte, &arguments), 7) == 0;
}

unsafe bool mi_provider_options(ptr byte application, ptr byte options, text store) {
    if store != "ActiveStore" && store != "PersistentStore" { return false; }
    sh39_network_clear(options, 24);
    usize[3] arguments = {sh28_address(application), 1, sh28_address(options)};
    return mi_probe_method(application, 16, 5, reinterpret(ptr byte, &arguments), 3) == 0 && mi_probe_option(options, "PolicyStore", store);
}

unsafe bool mi_provider_finish(ptr byte operation, bool more) {
    if memory.load_usize(operation + 16) == 0 { return false; }
    if more {
        usize[2] cancel = {sh28_address(operation), 0};
        mi_probe_method(operation, 16, 1, reinterpret(ptr byte, &cancel), 2);
    }
    usize[1] arguments = {sh28_address(operation)};
    usize result = mi_probe_method(operation, 16, 0, reinterpret(ptr byte, &arguments), 1);
    if result == 0 { sh39_network_clear(operation, 24); return true; } return false;
}

unsafe bool mi_provider_pull(ptr byte operation, ptr byte result, ref bool more, ref usize outcome) {
    sh39_network_clear(result, 40);
    usize[6] arguments = {sh28_address(operation), sh28_address(result), sh28_address(result + 8),
        sh28_address(result + 16), sh28_address(result + 24), sh28_address(result + 32)};
    usize status_value = mi_probe_method(operation, 16, 3, reinterpret(ptr byte, &arguments), 6);
    more = *(result + 8) != cast(byte, 0); outcome = sh39_host_number(result, 16, 4);
    return status_value == 0 && outcome == 0;
}

unsafe bool mi_provider_rule(ptr byte state, text store, text name, ptr byte owner, ref usize count, ref usize outcome) {
    count = 0; outcome = 1; memory.store_usize(owner, 0);
    if !mi_provider_rule_name(name) { return false; }
    ptr byte options = memory.alloc(24); ptr byte operation = memory.alloc(24); ptr byte received = memory.alloc(40);
    if options == null || operation == null || received == null { memory.free(options); memory.free(operation); memory.free(received); return false; }
    scope memory.free(options); scope memory.free(operation); scope memory.free(received);
    sh39_network_clear(options, 24); sh39_network_clear(operation, 24); scope mi_probe_options_close(options);
    if !mi_provider_options(state, options, store) { return false; }
    DBuffer expression = d_buffer_create(512); d_put(expression, "SELECT * FROM MSFT_NetFirewallRule WHERE InstanceID = \""); d_put(expression, name); d_put(expression, "\"");
    ptr byte query = sh28_platform_utf16(d_buffer_text(expression)); d_buffer_destroy(expression);
    ptr byte name_space = sh28_platform_utf16("root/standardcimv2"); ptr byte dialect = sh28_platform_utf16("WQL");
    if query == null || name_space == null || dialect == null { memory.free(query); memory.free(name_space); memory.free(dialect); return false; }
    scope memory.free(query); scope memory.free(name_space); scope memory.free(dialect);
    scope mi_probe_operation_close(operation);
    usize[8] arguments = {sh28_address(state + 24), 0, sh28_address(options), sh28_address(name_space), sh28_address(dialect), sh28_address(query), 0, sh28_address(operation)};
    mi_probe_method(state + 24, 16, 8, reinterpret(ptr byte, &arguments), 8);
    if memory.load_usize(operation + 16) == 0 { return false; }
    bool more = true; bool valid = true; usize pulls = 0;
    while more && valid && pulls < 4 {
        valid = mi_provider_pull(operation, received, more, outcome); ptr byte instance = sh28_platform_pointer(memory.load_usize(received));
        if valid && instance != null {
            count = count + 1;
            if count != 1 { valid = false; }
            else {
                usize[2] clone = {sh28_address(instance), sh28_address(owner)};
                valid = mi_probe_method(instance, 0, 0, reinterpret(ptr byte, &clone), 2) == 0 && memory.load_usize(owner) != 0;
            }
        }
        pulls = pulls + 1;
    }
    bool finished = mi_provider_finish(operation, more);
    return valid && !more && finished;
}

unsafe bool mi_provider_program(ptr byte state, ptr byte rule, text store, text program, ref usize outcome, ref DBuffer raw) {
    outcome = 1;
    ptr byte options = memory.alloc(24); ptr byte operation = memory.alloc(24); ptr byte received = memory.alloc(40); ptr byte property = memory.alloc(160);
    if options == null || operation == null || received == null || property == null { memory.free(options); memory.free(operation); memory.free(received); memory.free(property); return false; }
    scope memory.free(options); scope memory.free(operation); scope memory.free(received); scope memory.free(property);
    sh39_network_clear(options, 24); sh39_network_clear(operation, 24); scope mi_probe_options_close(options);
    if !mi_provider_options(state, options, store) { return false; }
    ptr byte name_space = sh28_platform_utf16("root/standardcimv2"); ptr byte association = sh28_platform_utf16("MSFT_NetFirewallRuleFilterByApplication");
    ptr byte result_class = sh28_platform_utf16(mi_provider_application_class()); ptr byte role = sh28_platform_utf16("GroupComponent"); ptr byte result_role = sh28_platform_utf16("PartComponent");
    ptr byte expected = mi_provider_path_wide(program);
    if name_space == null || association == null || result_class == null || role == null || result_role == null || expected == null {
        memory.free(name_space); memory.free(association); memory.free(result_class); memory.free(role); memory.free(result_role); memory.free(expected); return false;
    }
    scope memory.free(name_space); scope memory.free(association); scope memory.free(result_class); scope memory.free(role); scope memory.free(result_role); scope memory.free(expected);
    scope mi_probe_operation_close(operation);
    usize[12] arguments = {sh28_address(state + 24), 0, sh28_address(options), sh28_address(name_space), sh28_address(rule), sh28_address(association),
        sh28_address(result_class), sh28_address(role), sh28_address(result_role), 0, 0, sh28_address(operation)};
    mi_probe_method(state + 24, 16, 9, reinterpret(ptr byte, &arguments), 12);
    if memory.load_usize(operation + 16) == 0 { return false; }
    usize kernel; status loaded = sh28_platform_library_open("kernel32.dll", out kernel); if !loaded.ok { return false; } scope sh28_platform_library_close(kernel);
    usize compare; status found = sh28_platform_symbol(kernel, "CompareStringOrdinal", out compare); if !found.ok { return false; }
    bool more = true; bool valid = true; usize pulls = 0; usize count = 0;
    while more && valid && pulls < 4 {
        valid = mi_provider_pull(operation, received, more, outcome); ptr byte instance = sh28_platform_pointer(memory.load_usize(received));
        if valid && instance != null {
            count = count + 1;
            if raw.length != 0 { d_put_byte(raw, 44); }
            d_put(raw, "{\"application_filter\":"); bool retained = mi_journal_property(raw, instance, mi_provider_application_property()); d_put_byte(raw, 125);
            if !retained { raw.ok = false; }
            valid = count == 1 && mi_probe_get(instance, mi_provider_application_property(), property) && sh39_host_number(property, 128, 4) == 13 &&
                (sh39_host_number(property, 136, 4) & 536870912) == 0 && memory.load_usize(property) != 0;
            if valid {
                usize[5] comparison = {memory.load_usize(property), ~cast(usize, 0), sh28_address(expected), ~cast(usize, 0), 1};
                valid = (sh28_platform_call(compare, reinterpret(ptr byte, &comparison), 5) & 4294967295) == 2;
            }
        }
        pulls = pulls + 1;
    }
    bool finished = mi_provider_finish(operation, more);
    return valid && !more && count == 1 && finished;
}

unsafe bool mi_provider_mutate(ptr byte state, ptr byte instance, text program, bool create, ref usize outcome) {
    outcome = 1;
    ptr byte options = memory.alloc(24); ptr byte operation = memory.alloc(24); ptr byte received = memory.alloc(40);
    if options == null || operation == null || received == null { memory.free(options); memory.free(operation); memory.free(received); return false; }
    scope memory.free(options); scope memory.free(operation); scope memory.free(received);
    sh39_network_clear(options, 24); sh39_network_clear(operation, 24); scope mi_probe_options_close(options);
    if !mi_provider_options(state, options, "PersistentStore") { return false; }
    if create && (!mi_provider_program_option(options, program) || !mi_probe_option(options, "Protocol", "Any")) { return false; }
    ptr byte name_space = sh28_platform_utf16("root/standardcimv2"); if name_space == null { return false; } scope memory.free(name_space);
    scope mi_probe_operation_close(operation);
    usize[7] arguments = {sh28_address(state + 24), 0, sh28_address(options), sh28_address(name_space), sh28_address(instance), 0, sh28_address(operation)};
    usize slot = 5; if create { slot = 4; }
    mi_probe_method(state + 24, 16, slot, reinterpret(ptr byte, &arguments), 7);
    if memory.load_usize(operation + 16) == 0 { return false; }
    bool more = true; bool valid = true; usize pulls = 0;
    while more && valid && pulls < 4 { valid = mi_provider_pull(operation, received, more, outcome); pulls = pulls + 1; }
    bool finished = mi_provider_finish(operation, more);
    return valid && !more && finished;
}

unsafe bool mi_provider_new_rule(ptr byte application, ptr byte owner, text name) {
    memory.store_usize(owner, 0); if !mi_provider_rule_name(name) { return false; }
    ptr byte class_name = sh28_platform_utf16("MSFT_NetFirewallRule"); if class_name == null { return false; } scope memory.free(class_name);
    usize[4] arguments = {sh28_address(application), sh28_address(class_name), 0, sh28_address(owner)};
    if mi_probe_method(application, 16, 3, reinterpret(ptr byte, &arguments), 4) != 0 { return false; }
    ptr byte instance = sh28_platform_pointer(memory.load_usize(owner)); if instance == null { return false; }
    return mi_probe_add_string(instance, "InstanceID", name, 2097152) && mi_probe_add_string(instance, "ElementName", name, 0) &&
        mi_probe_add_string(instance, "Description", "Temporary OpenC SH28 qualification; exact owned copied executable only", 0) &&
        mi_probe_add_integer(instance, "Enabled", 1, 3) && mi_probe_add_integer(instance, "Profiles", 0, 3) &&
        mi_probe_add_integer(instance, "Direction", 2, 3) && mi_probe_add_integer(instance, "Action", 4, 3);
}

bool mi_provider_ordinary_path(text value) {
    u8 first = byte_at_or_zero(value, 0); u8 second = byte_at_or_zero(value, 1);
    u8 marker = byte_at_or_zero(value, 2); u8 fourth = byte_at_or_zero(value, 3);
    return !((first == 47 || first == 92) && (second == 47 || second == 92) &&
        (marker == 63 || marker == 46) && (fourth == 47 || fourth == 92));
}
