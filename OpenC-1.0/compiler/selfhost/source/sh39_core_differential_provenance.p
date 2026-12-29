import system.text;

unsafe void cd_source_coordinates(ref Sh39CD context, ptr Sh39CDNode record, text filename) {
    text canonical = cd_path(context, context.root, filename);
    if sh39_links_attributes(canonical) == 4294967295 { return; }
    cd_puts(context, record, "source_key", canonical);
    if cd_get(record, "byte") == null { return; }
    text source = cd_read(context, canonical); usize offset = 0;
    if byte_at_or_zero(source, 0) == 239 && byte_at_or_zero(source, 1) == 187 && byte_at_or_zero(source, 2) == 191 { offset = 3; }
    usize position = cd_uint(cd_get(record, "byte")); if position > text.byte_length(source) - offset { position = text.byte_length(source) - offset; }
    usize line = 1; usize column = 1; usize end = offset + position;
    while offset < end {
        u8 character = byte_at_or_zero(source, offset);
        if character == 10 { line = line + 1; column = 1; }
        else if character < 128 || character >= 192 { column = column + 1; }
        offset = offset + 1;
    }
    if cd_get(record, "line") == null { cd_putn(context, record, "line", line); }
    if cd_get(record, "column") == null { cd_putn(context, record, "column", column); }
}

unsafe text cd_decode_hex_path(ref Sh39CD context, text source) {
    if text.byte_length(source) % 2 != 0 { return ""; }
    DBuffer decoded = d_buffer_create(text.byte_length(source) / 2 + 1); usize offset = 0;
    while offset < text.byte_length(source) {
        usize value = 0; usize part = 0;
        while part < 2 {
            u8 character = byte_at_or_zero(source, offset + part); usize digit = 16;
            if character >= 48 && character <= 57 { digit = character - 48; }
            else if character >= 65 && character <= 70 { digit = character - 55; }
            else if character >= 97 && character <= 102 { digit = character - 87; }
            if digit == 16 { d_buffer_destroy(decoded); return ""; } value = value * 16 + digit; part = part + 1;
        }
        d_put_byte(decoded, cast(u8, value)); offset = offset + 2;
    }
    text result = "";
    if decoded.ok && sh28_utf8_valid(d_buffer_text(decoded)) { result = cd_slice(context, d_buffer_text(decoded), 0, decoded.length); }
    d_buffer_destroy(decoded); return result;
}

unsafe void cd_locate_native(ref Sh39CD context, ptr Sh39CDNode records, text project_stdout, text native_source, text original_source) {
    ptr Sh39CDNode units = cd_arr(context); ptr Sh39CDNode lines = cd_split(context, project_stdout, 10); usize index = 0;
    while index < cd_len(lines) {
        ptr Sh39CDNode fields = cd_words(context, cd_text(cd_at(lines, index))); index = index + 1;
        if cd_len(fields) != 4 || cd_text(cd_at(fields, 0)) != "UNIT" || !cd_diagnostic_integer(cd_text(cd_at(fields, 1))) || !cd_diagnostic_integer(cd_text(cd_at(fields, 2))) { continue; }
        text filename = cd_decode_hex_path(context, cd_text(cd_at(fields, 3))); if filename == "" { continue; }
        ptr Sh39CDNode unit = cd_obj(context); cd_set(context, unit, "module", cd_new(context, 2, cd_text(cd_at(fields, 1))));
        cd_set(context, unit, "source", cd_new(context, 2, cd_text(cd_at(fields, 2)))); cd_puts(context, unit, "path", cd_path(context, context.root, filename)); cd_add(context, units, unit);
    }
    text native_key = cd_path(context, context.root, native_source); ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        text origin = ""; usize source = cd_uint(cd_get(record, "source"));
        if cd_get(record, "module") == null { origin = cd_s(cd_at(units, source), "path"); }
        else {
            usize unit_index = 0;
            while unit_index < cd_len(units) {
                ptr Sh39CDNode unit = cd_at(units, unit_index); unit_index = unit_index + 1;
                if cd_equal(cd_get(unit, "module"), cd_get(record, "module")) && cd_equal(cd_get(unit, "source"), cd_get(record, "source")) { origin = cd_s(unit, "path"); break; }
            }
        }
        if origin == native_key { origin = original_source; }
        if origin != "" { cd_source_coordinates(context, record, origin); } record = (*record).next;
    }
}

unsafe ptr Sh39CDNode cd_warning_diagnostics(ref Sh39CD context, text stderr, text native_source, text original_source, text script_source) {
    ptr Sh39CDNode records = cd_arr(context); usize offset = 0; text native_key = cd_path(context, context.root, native_source);
    while offset < text.byte_length(stderr) {
        text header = cd_line(context, stderr, offset); offset = cd_line_end(stderr, offset);
        text rule = cd_header_rule(context, header, true); if rule == "" { continue; }
        ptr Sh39CDNode record = cd_obj(context); cd_puts(context, record, "rule", rule); cd_puts(context, record, "phase", cd_diagnostic_phase(context, rule, false));
        text[4] keys = {"byte", "length", "line", "column"}; usize key_index = 0;
        while key_index < 4 {
            text value = cd_diagnostic_tag(context, header, keys[key_index], false);
            if cd_diagnostic_integer(value) { cd_set(context, record, keys[key_index], cd_new(context, 2, value)); } key_index = key_index + 1;
        }
        text origin = cd_diagnostic_tag(context, header, "path", true);
        if origin == "" {
            usize source_at = cd_find(header, "source=", 0); usize byte_at = cd_find(header, " byte=", 0);
            if source_at != ~cast(usize, 0) && byte_at != ~cast(usize, 0) && byte_at > source_at + 7 {
                text source = cd_slice(context, header, source_at + 7, byte_at - source_at - 7);
                if source == "0" { origin = script_source; } else if !cd_diagnostic_integer(source) { origin = source; }
            }
        }
        if origin != "" {
            if cd_path(context, context.root, origin) == native_key { origin = original_source; }
            cd_source_coordinates(context, record, origin);
        }
        cd_putb(context, record, "generated", cd_diagnostic_tag(context, header, "generated", false) == "true"); cd_add(context, records, record);
    }
    return records;
}

unsafe ptr Sh39CDNode cd_cycle_comparison(ref Sh39CD context, ptr Sh39CDNode canonical, ptr Sh39CDNode native, ptr Sh39CDNode script, text adapter, text content, text expected_rule) {
    ptr Sh39CDNode raw = cd_diagnostic_comparison(context, native, script, expected_rule);
    ptr Sh39CDNode original_native = cd_arr(context); ptr Sh39CDNode original_script = cd_arr(context); ptr Sh39CDNode generated = cd_obj(context);
    text adapter_key = cd_path(context, context.root, adapter); ptr Sh39CDNode required = cd_obj(context);
    cd_puts(context, required, "rule", "OPENC-MODULE-CYCLE-001"); cd_puts(context, required, "phase", "name"); cd_puts(context, required, "source_key", adapter_key);
    cd_putn(context, required, "byte", 0); cd_putn(context, required, "length", text.byte_length(content)); cd_putn(context, required, "line", 1); cd_putn(context, required, "column", 1);
    bool shape = content == "import system.io;\n"; usize side = 0;
    while side < 2 {
        ptr Sh39CDNode records = native; ptr Sh39CDNode original = original_native; text label = "native";
        if side == 1 { records = script; original = original_script; label = "script"; }
        ptr Sh39CDNode extracted = cd_arr(context); ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
        while record != null {
            if cd_s(record, "source_key") != adapter_key { cd_add(context, original, record); }
            else {
                cd_add(context, extracted, record); ptr Sh39CDNode field = (*required).child;
                while field != null { shape = cd_equal(field, cd_get(record, (*field).key)) && shape; field = (*field).next; }
            }
            record = (*record).next;
        }
        cd_set(context, generated, label, extracted); side = side + 1;
    }
    ptr Sh39CDNode canonical_result = cd_diagnostic_comparison(context, canonical, original_native, expected_rule);
    ptr Sh39CDNode original_result = cd_diagnostic_comparison(context, original_native, original_script, expected_rule);
    bool passed = shape && cd_s(canonical_result, "status") == "pass" && cd_s(original_result, "status") == "pass";
    ptr Sh39CDNode normalization = cd_obj(context); cd_puts(context, normalization, "contract", "import-only-generated-source-whole-module-cycle-attribution");
    cd_set(context, normalization, "generated_source", cd_artifact(context, adapter)); cd_set(context, normalization, "required_identity_and_span", required);
    cd_set(context, normalization, "generated_records", generated); cd_putb(context, normalization, "generated_record_shape_valid", shape);
    cd_set(context, normalization, "canonical_original_comparison", canonical_result); cd_set(context, normalization, "raw_comparison", raw);
    text status_value = "fail"; if passed { status_value = "pass"; } cd_puts(context, normalization, "status", status_value);
    ptr Sh39CDNode compared = raw;
    if passed { compared = original_result; cd_puts(context, compared, "comparison_contract", "original-fixture-parity-with-explicit-generated-cycle-normalization"); }
    else { cd_puts(context, compared, "status", "fail"); cd_putb(context, compared, "span_and_phase_parity", false); cd_push(context, cd_get(compared, "gaps"), "generated-cycle-normalization-not-proven"); }
    ptr Sh39CDNode result = cd_obj(context); cd_set(context, result, "comparison", compared); cd_set(context, result, "normalization", normalization); return result;
}

unsafe text cd_script_phase(ref Sh39CD context, text stderr, u32 exit_code, bool broken) {
    if broken { return "timeout-or-launch-error"; }
    ptr Sh39CDNode rules = cd_arr(context); usize offset = 0;
    while offset < text.byte_length(stderr) {
        text line = cd_line(context, stderr, offset); offset = cd_line_end(stderr, offset);
        text rule = cd_header_rule(context, line, false); if rule != "" { cd_setadd(context, rules, rule); }
        rule = cd_diagnostic_tag(context, line, "rule", false); if starts_with_ascii(rule, 0, "OPENC-") { cd_setadd(context, rules, rule); }
    }
    if cd_has(rules, "SH28-SYNTAX") || cd_has(rules, "SH28-MODULE-SYNTAX") {
        usize index = 0;
        while index < cd_len(rules) {
            text rule = cd_text(cd_at(rules, index)); index = index + 1;
            if starts_with_ascii(rule, 0, "OPENC-") {
                text phase = cd_diagnostic_phase(context, rule, true); if phase != "source" && phase != "lexical" && phase != "syntax" { return "semantic-rejection"; }
            }
        }
        return "syntax-rejection";
    }
    if cd_has(rules, "SH28-CHECK") || cd_has(rules, "SH28-MODULE-CHECK") { return "semantic-rejection"; }
    if cd_has(rules, "SH28-RUNTIME") { return "runtime-fault"; }
    if cd_has(rules, "SH28-STEPS") { return "step-budget"; }
    if cd_len(rules) != 0 {
        bool syntax = false; usize index = 0;
        while index < cd_len(rules) {
            text rule = cd_text(cd_at(rules, index)); index = index + 1;
            if !starts_with_ascii(rule, 0, "OPENC-") { return "unsupported-or-infrastructure"; }
            syntax = syntax || starts_with_ascii(rule, 0, "OPENC-SYNTAX-") || starts_with_ascii(rule, 0, "OPENC-LEX-") || starts_with_ascii(rule, 0, "OPENC-SOURCE-");
        }
        if syntax { return "syntax-rejection"; } return "semantic-rejection";
    }
    if exit_code == 70 && native_contains(stderr, "OpenC checked failure") { return "executor-checked-runtime-fault"; }
    if (exit_code == 70 || exit_code == 71) && native_contains(stderr, "OpenC target fault") { return "executor-target-fault"; }
    if exit_code == 0 { return "completed"; } return "process-failure";
}
