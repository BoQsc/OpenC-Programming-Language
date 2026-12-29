import system.text;

unsafe text cd_diagnostic_tag(ref Sh39CD context, text source, text key, bool remainder) {
    text marker = cd_join(context, key, "="); usize offset = 0;
    while offset + text.byte_length(marker) <= text.byte_length(source) {
        if (offset == 0 || cd_space(byte_at_or_zero(source, offset - 1))) && starts_with_ascii(source, offset, marker) {
            usize start = offset + text.byte_length(marker); usize end = start;
            if remainder {
                end = text.byte_length(source); text[6] fields = {"phase", "source", "byte", "length", "line", "column"}; usize field = 0;
                while field < 6 {
                    usize next = cd_find(source, cd_join(context, cd_join(context, " ", fields[field]), "="), start);
                    if next < end { end = next; } field = field + 1;
                }
            } else { while end < text.byte_length(source) && !cd_space(byte_at_or_zero(source, end)) { end = end + 1; } }
            return cd_trim(context, cd_slice(context, source, start, end - start));
        }
        offset = offset + 1;
    }
    return "";
}

bool cd_diagnostic_identifier(text value) {
    if value == "" { return false; } usize offset = 0;
    while offset < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, offset);
        bool letter = (character >= 65 && character <= 90) || (character >= 97 && character <= 122);
        if offset == 0 && !letter { return false; }
        if !letter && character != 95 && character != 45 && !(character >= 48 && character <= 57) { return false; }
        offset = offset + 1;
    }
    return true;
}

unsafe bool cd_diagnostic_carrier(ref Sh39CD context, text header, ptr Sh39CDNode record) {
    usize position = cd_find(header, " source=", 0); if position == ~cast(usize, 0) { position = text.byte_length(header); }
    text carrier = cd_trim(context, cd_slice(context, header, 0, position)); usize length = text.byte_length(carrier);
    if length < 5 || byte_at_or_zero(carrier, length - 1) != 41 { return false; }
    usize start = length - 1;
    while start != 0 && byte_at_or_zero(carrier, start) != 40 { start = start - 1; }
    if start == 0 || byte_at_or_zero(carrier, start - 1) != 32 { return false; }
    text contents = cd_slice(context, carrier, start + 1, length - start - 2); usize slash = cd_find(contents, "/", 0);
    if slash == ~cast(usize, 0) { return false; }
    text category = cd_slice(context, contents, 0, slash); text reason = cd_slice(context, contents, slash + 1, text.byte_length(contents) - slash - 1);
    if !cd_diagnostic_identifier(category) || !cd_diagnostic_identifier(reason) { return false; }
    cd_puts(context, record, "kind", "acceptance"); cd_puts(context, record, "category", category); cd_puts(context, record, "reason", reason);
    cd_puts(context, record, "public_rule", "OPENC-NAME-UNKNOWN-001"); cd_puts(context, record, "explicit_carrier", contents); return context.ok;
}

unsafe ptr Sh39CDNode cd_script_diagnostics(ref Sh39CD context, text stderr) {
    ptr Sh39CDNode records = cd_arr(context); ptr Sh39CDNode lines = cd_split(context, stderr, 10); usize index = 0;
    while index < cd_len(lines) && context.ok {
        text header = cd_text(cd_at(lines, index)); index = index + 1;
        if !starts_with_ascii(header, 0, "error[") { continue; }
        usize close = cd_find(header, "]", 6); if close == ~cast(usize, 0) { continue; }
        text rule = cd_slice(context, header, 6, close - 6);
        if !starts_with_ascii(rule, 0, "OPENC-") && !starts_with_ascii(rule, 0, "SH28-") { continue; }
        text details = header; usize after = index;
        text help = cd_text(cd_at(lines, after));
        if rule == "SH28-ACCEPTANCE" && starts_with_ascii(help, 0, "help: ") &&
            (cd_wire_location(context, help) || cd_cell_location(context, cd_text(cd_at(lines, after + 1)))) {
            details = cd_join(context, cd_join(context, details, " "), cd_text(cd_at(lines, after))); after = after + 1;
        }
        text location = cd_text(cd_at(lines, after));
        if cd_cell_location(context, location) {
            details = cd_join(context, cd_join(context, details, " "), location); after = after + 1;
        }
        text excerpt = cd_text(cd_at(lines, after)); text caret = cd_text(cd_at(lines, after + 1));
        if starts_with_ascii(excerpt, 0, "  | ") && starts_with_ascii(caret, 0, "  | ") && native_contains(caret, "^") && cd_diagnostic_tag(context, details, "phase", false) == "" {
            text phase = cd_diagnostic_tag(context, caret, "phase", false);
            if cd_diagnostic_integer(phase) { details = cd_join(context, details, cd_join(context, " phase=", phase)); }
        }
        ptr Sh39CDNode record = cd_obj(context); bool parser = rule == "SH28-MODULE-SYNTAX";
        if parser {
            text core_rule = cd_diagnostic_tag(context, details, "rule", false);
            if !starts_with_ascii(core_rule, 0, "OPENC-") { continue; }
            cd_puts(context, record, "rule", core_rule); rule = core_rule;
            usize path_start = close + 2; if byte_at_or_zero(header, path_start) == 32 { path_start = path_start + 1; }
            usize path_end = cd_find(header, " rule=", path_start);
            if path_end != ~cast(usize, 0) && path_start <= path_end { cd_puts(context, record, "path", cd_slice(context, header, path_start, path_end - path_start)); }
        } else if rule == "SH28-ACCEPTANCE" {
            text category = cd_diagnostic_tag(context, details, "category", false); text reason = cd_diagnostic_tag(context, details, "reason", false);
            if category != "" && reason != "" {
                cd_puts(context, record, "kind", "acceptance"); cd_puts(context, record, "category", category); cd_puts(context, record, "reason", reason);
            } else {
                text count = cd_diagnostic_tag(context, details, "count", false); ptr Sh39CDNode words = cd_words(context, header);
                if cd_len(words) < 3 || !cd_diagnostic_integer(count) { continue; }
                cd_puts(context, record, "kind", "acceptance-count"); cd_puts(context, record, "category", cd_text(cd_at(words, 1)));
                cd_set(context, record, "count", cd_new(context, 2, count)); cd_add(context, records, record); continue;
            }
        } else if starts_with_ascii(rule, 0, "OPENC-") {
            bool carrier = false; if rule == "OPENC-NAME-UNKNOWN-001" { carrier = cd_diagnostic_carrier(context, header, record); }
            if !carrier { cd_puts(context, record, "rule", rule); }
        } else { continue; }
        text[6] coordinates = {"source", "byte", "length", "line", "column", "phase"}; usize coordinate = 0;
        while coordinate < 6 {
            text value = cd_diagnostic_tag(context, details, coordinates[coordinate], false);
            if cd_diagnostic_integer(value) {
                if coordinate == 5 { cd_puts(context, record, "phase", cd_diagnostic_phase_number(value)); }
                else { cd_set(context, record, coordinates[coordinate], cd_new(context, 2, value)); }
            }
            coordinate = coordinate + 1;
        }
        if cd_get(record, "phase") == null && cd_get(record, "rule") != null {
            cd_puts(context, record, "phase", cd_diagnostic_phase(context, rule, parser));
            if parser { cd_puts(context, record, "phase_basis", "SH28-MODULE-SYNTAX-parser-protocol"); }
        }
        cd_putb(context, record, "generated", cd_diagnostic_tag(context, details, "generated", false) == "true");
        text path = cd_diagnostic_tag(context, details, "path", true); if path != "" { cd_puts(context, record, "path", path); }
        cd_add(context, records, record);
    }
    return records;
}
