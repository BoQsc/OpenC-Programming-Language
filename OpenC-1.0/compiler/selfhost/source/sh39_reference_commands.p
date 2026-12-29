import system.io;
import system.memory;
import system.text;

struct Sh39ReferenceStrings {
    DBuffer bytes;
    ptr byte data;
    PackedBuffer records;
}

struct Sh39ReferenceCommandGuard {
    DBuffer facts;
    DBuffer descriptor_sha;
    bool ok;
}

unsafe Sh39ReferenceStrings sh39_strings_create() {
    return Sh39ReferenceStrings{bytes = d_buffer_create(8388608), data = memory.alloc(16384 * record_stride()), records = PackedBuffer{length = 0, capacity = 16384}};
}

unsafe void sh39_strings_destroy(ref Sh39ReferenceStrings values) { d_buffer_destroy(values.bytes); memory.free(values.data); }

unsafe text sh39_strings_get(ref Sh39ReferenceStrings values, usize index) {
    return text.from_utf8(values.bytes.data + read_record_field(values.data, index, 0), read_record_field(values.data, index, 1));
}

unsafe bool sh39_strings_add(ref Sh39ReferenceStrings values, text value) {
    usize index = 0;
    while index < values.records.length { if sh39_strings_get(values, index) == value { return true; } index = index + 1; }
    if index >= values.records.capacity { values.bytes.ok = false; return false; }
    write_record_field(values.data, index, 0, values.bytes.length); write_record_field(values.data, index, 1, text.byte_length(value));
    write_record_field(values.data, index, 2, 0); write_record_field(values.data, index, 3, 0); write_record_field(values.data, index, 4, 0);
    d_put(values.bytes, value); values.records.length = index + 1; return values.bytes.ok;
}

unsafe void sh39_strings_json(ref Sh39ReferenceStrings values, ref DBuffer output) {
    project_sort_modules(d_buffer_text(values.bytes), values.data, values.records); d_put(output, "["); usize index = 0;
    while index < values.records.length { if index != 0 { d_put(output, ", "); } sh39_json_text(output, sh39_strings_get(values, index)); index = index + 1; }
    d_put(output, "]");
}

unsafe bool sh39_commands_source(text path) {
    if !starts_with_ascii(path, 0, "source/") || !cli_release_has_suffix(path, ".p") { return false; }
    return starts_with_ascii(path, 7, "cli") || starts_with_ascii(path, 7, "sh39") ||
        starts_with_ascii(path, 7, "sh29_docs") || path == "source/main_driver.p" ||
        path == "source/sh28_script.p" || path == "source/sh28_eval.p" || path == "source/sh28_new.p" ||
        path == "source/sh28_templates.p" || path == "source/sh28_driver.p" || path == "source/sh28_session.p" || path == "source/backend_coff_link.p";
}

bool sh39_commands_option(text value) {
    usize cursor = 0; usize length = text.byte_length(value);
    if byte_at_or_zero(value, cursor) != 45 { return false; } cursor = cursor + 1;
    if byte_at_or_zero(value, cursor) == 45 { cursor = cursor + 1; }
    if byte_at_or_zero(value, cursor) < 97 || byte_at_or_zero(value, cursor) > 122 { return false; }
    cursor = cursor + 1;
    while cursor < length {
        u8 octet = byte_at_or_zero(value, cursor);
        if octet == 61 { return cursor + 1 == length; }
        if !(octet >= 97 && octet <= 122) && !is_digit(octet) && octet != 45 { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_commands_token(ref Sh39MetadataUnit unit, usize index, text spelling) {
    if index >= unit.tokens.length { return false; }
    return span_equals_ascii(d_buffer_text(unit.source), read_record_field(unit.token_data, index, 1), read_record_field(unit.token_data, index, 2), spelling);
}

unsafe void sh39_commands_token_hash(ref Sh39MetadataUnit unit, usize first, usize end, ref DBuffer output) {
    DBuffer encoded = d_buffer_create(unit.source.length * 8 + 128); d_put(encoded, "["); usize index = first;
    while index < end {
        if index != first { d_put(encoded, ","); }
        d_put(encoded, "\n  ");
        sh39_json_text(encoded, text.from_utf8(unit.source.data + read_record_field(unit.token_data, index, 1), read_record_field(unit.token_data, index, 2)));
        index = index + 1;
    }
    if end > first { d_put(encoded, "\n"); } d_put(encoded, "]\n");
    if encoded.ok { winmd_sha256_hex(encoded.data, encoded.length, output); } else { output.ok = false; }
    d_buffer_destroy(encoded);
}

text sh39_commands_binding_name(usize index) {
    if index == 0 { return "sh28_gui_key"; } if index == 1 { return "sh28_gui_action"; }
    if index == 2 { return "sh31_key"; } if index == 3 { return "sh31_editor_menu"; }
    if index == 4 { return "sh31_tab_menu"; } if index == 5 { return "sh31_tab_file_tick"; }
    if index == 6 { return "sh31_tooltip_text"; } if index == 7 { return "sh31_popup"; }
    if index == 8 { return "sh29_gui_key"; } if index == 9 { return "sh29_gui_action"; }
    if index == 10 { return "sh32_command"; } if index == 11 { return "sh32_menu"; }
    if index == 12 { return "sh32_reference_open"; } if index == 13 { return "sh32_reference_receive"; }
    if index == 14 { return "sh33_tools_command"; } if index == 15 { return "sh33_tools_menu"; }
    if index == 16 { return "sh28_default_command"; } if index == 17 { return "sh28_tui_key"; }
    return "sh28_workbench_command";
}

text sh39_commands_binding_file(usize index) {
    if index < 2 { return "sh28_gui.p"; } if index == 2 || index == 3 || index == 7 { return "sh31_events.p"; }
    if index == 4 || index == 5 { return "sh31_tabs.p"; } if index == 6 { return "sh31_window.p"; }
    if index == 8 || index == 9 { return "sh29_docs_gui.p"; } if index == 10 || index == 11 { return "sh32_reference_window.p"; }
    if index == 12 || index == 13 { return "sh32_reference_instance.p"; } if index == 14 || index == 15 { return "sh33_console.p"; }
    if index == 16 { return "main_driver.p"; } if index == 17 { return "sh28_terminal_tui.p"; } return "sh28_workbench.p";
}

unsafe void sh39_commands_codes(ref Sh39MetadataUnit unit, usize first, usize end, text variable, ref DBuffer output) {
    ptr byte values = memory.alloc((end - first + 1) * size_of(usize)); usize count = 0; usize index = first;
    while index + 2 < end {
        if sh39_commands_token(unit, index, variable) && sh39_commands_token(unit, index + 1, "==") {
            usize start = read_record_field(unit.token_data, index + 2, 1); usize length = read_record_field(unit.token_data, index + 2, 2);
            usize position = 0; usize value = 0; usize base = 10;
            if starts_with_ascii(d_buffer_text(unit.source), start, "0x") { base = 16; position = 2; }
            else if starts_with_ascii(d_buffer_text(unit.source), start, "0b") { base = 2; position = 2; }
            usize digits = 0;
            while position < length {
                u8 octet = byte_at_or_zero(d_buffer_text(unit.source), start + position);
                if octet == 95 { position = position + 1; continue; }
                if !is_hex_digit(octet) { break; }
                usize digit = cast(usize, hex_value(octet)); if digit >= base || value > (~cast(usize, 0) - digit) / base { break; }
                value = value * base + digit; digits = digits + 1; position = position + 1;
            }
            if digits > 0 {
                usize prior = 0; while prior < count && read_usize(values, prior * size_of(usize)) != value { prior = prior + 1; }
                if prior == count { write_usize(values, count * size_of(usize), value); count = count + 1; }
            }
        }
        index = index + 1;
    }
    index = 1;
    while index < count {
        usize current = index;
        while current > 0 && read_usize(values, (current - 1) * size_of(usize)) > read_usize(values, current * size_of(usize)) {
            usize value = read_usize(values, current * size_of(usize)); write_usize(values, current * size_of(usize), read_usize(values, (current - 1) * size_of(usize))); write_usize(values, (current - 1) * size_of(usize), value); current = current - 1;
        }
        index = index + 1;
    }
    d_put(output, "["); index = 0;
    while index < count { if index != 0 { d_put(output, ", "); } d_put_usize(output, read_usize(values, index * size_of(usize))); index = index + 1; }
    d_put(output, "]"); memory.free(values);
}

unsafe void sh39_commands_bindings(text root, ref Sh39ReferenceBuild build, ref DBuffer output) {
    d_put(output, "["); usize index = 0;
    while build.ok && index < 19 {
        text name = sh39_commands_binding_name(index); text path = text.concat("compiler/selfhost/source/", sh39_commands_binding_file(index));
        Sh39MetadataUnit unit = sh39_unit_create(sh39_topics_read(root, path, build));
        usize found = unit.syntax.length; usize node = 0;
        while node < unit.syntax.length {
            if read_record_field(unit.syntax_data, node, 0) == 2 && sh39_node_name(unit, node) == name {
                if found != unit.syntax.length { build.ok = false; } found = node;
            }
            node = node + 1;
        }
        if !unit.ok || found == unit.syntax.length {
            io.error("reference: cannot observe unique command binding "); io.error(path); io.error(":"); io.error(name); io.error("\n");
            build.ok = false; sh39_unit_destroy(unit); break;
        }
        usize begin = unit.source.length; usize finish = 0; node = 0;
        while node < unit.syntax.length {
            if read_record_field(unit.syntax_data, node, 0) == 11 && sh39_node_inside(unit, found, node) {
                usize start = read_record_field(unit.syntax_data, node, 1); usize length = read_record_field(unit.syntax_data, node, 2);
                if start < begin { begin = start; finish = start + length; }
            }
            node = node + 1;
        }
        if begin >= finish { build.ok = false; sh39_unit_destroy(unit); break; }
        usize first = 0; while first < unit.tokens.length && read_record_field(unit.token_data, first, 1) < begin { first = first + 1; }
        usize end = first; while end < unit.tokens.length && read_record_field(unit.token_data, end, 1) < finish { end = end + 1; }
        DBuffer hash = d_buffer_create(64); sh39_commands_token_hash(unit, first, end, hash);
        build.ok = build.ok && hash.ok;
        if index != 0 { d_put(output, ", "); }
        d_put(output, "{\"function\": "); sh39_json_text(output, name); d_put(output, ", \"source\": "); sh39_json_text(output, path);
        d_put(output, ", \"tokens_sha256\": "); sh39_json_text(output, d_buffer_text(hash));
        d_put(output, ", \"key_codes\": "); sh39_commands_codes(unit, first, end, "key", output);
        d_put(output, ", \"actions\": "); sh39_commands_codes(unit, first, end, "action", output); d_put(output, "}");
        d_buffer_destroy(hash); sh39_unit_destroy(unit); index = index + 1;
    }
    d_put(output, "]");
}

unsafe void sh39_commands_observe(text root, ref Sh39ReferenceBuild build, ref DBuffer output) {
    Sh39ReferenceJson project = sh39_jcreate(sh39_topics_read(root, "compiler/selfhost/openc.project.json", build));
    usize modules = sh39_jfield(project, 0, "modules"); usize module_index = 0;
    Sh39ReferenceStrings sources = sh39_strings_create(); Sh39ReferenceStrings options = sh39_strings_create();
    Sh39ReferenceStrings names = sh39_strings_create(); Sh39ReferenceStrings usages = sh39_strings_create();
    while project.ok && module_index < sh39_jcount(project, modules) {
        usize files = sh39_jat(project, modules, module_index) + 1; usize index = 0;
        while index < sh39_jcount(project, files) {
            text path = sh39_jstr(project, sh39_jat(project, files, index));
            if sh39_commands_source(path) { sh39_strings_add(sources, text.concat("compiler/selfhost/", path)); } index = index + 1;
        }
        module_index = module_index + 1;
    }
    project_sort_modules(d_buffer_text(sources.bytes), sources.data, sources.records);
    DBuffer parser_sources = d_buffer_create(1048576); DBuffer sites = d_buffer_create(262144); d_put(parser_sources, "["); d_put(sites, "["); usize site_count = 0; usize source_index = 0;
    while build.ok && source_index < sources.records.length {
        text path = sh39_strings_get(sources, source_index); Sh39MetadataUnit unit = sh39_unit_create(sh39_topics_read(root, path, build));
        if !unit.ok { io.error("reference: CLI frontend observation failed for "); io.error(path); io.error("\n"); build.ok = false; sh39_unit_destroy(unit); break; }
        DBuffer hash = d_buffer_create(64); usize token_end = unit.tokens.length; if token_end > 0 { token_end = token_end - 1; }
        sh39_commands_token_hash(unit, 0, token_end, hash);
        build.ok = build.ok && hash.ok;
        if source_index != 0 { d_put(parser_sources, ", "); }
        d_put(parser_sources, "{\"path\": "); sh39_json_text(parser_sources, path); d_put(parser_sources, ", \"tokens_sha256\": "); sh39_json_text(parser_sources, d_buffer_text(hash)); d_put(parser_sources, "}");
        usize token = 0;
        while token < token_end {
            if read_record_field(unit.token_data, token, 0) == 4 {
                usize start = read_record_field(unit.token_data, token, 1); usize length = read_record_field(unit.token_data, token, 2);
                DBuffer decoded = d_buffer_create(length + 8); bool decoded_ok = native_decode_text(decoded, text.from_utf8(unit.source.data + start, length));
                if !decoded_ok { build.ok = false; }
                text value = d_buffer_text(decoded);
                if sh39_commands_option(value) { sh39_strings_add(options, value); }
                NativeCursor cursor = NativeCursor{value = 0};
                while cursor.value < decoded.length {
                    TextSpan line = native_next_line(value, cursor); usize first = line.start; usize end = first + line.length;
                    while first < end && is_space(byte_at_or_zero(value, first)) { first = first + 1; }
                    while end > first && is_space(byte_at_or_zero(value, end - 1)) { end = end - 1; }
                    if starts_with_ascii(value, first, "usage: ") { first = first + 7; }
                    if starts_with_ascii(value, first, "openc ") {
                        sh39_strings_add(usages, text.from_utf8(decoded.data + first, end - first));
                    }
                }
                bool dispatch = false;
                if path == "compiler/selfhost/source/main_driver.p" && token >= 2 && sh39_commands_token(unit, token - 1, "==") {
                    dispatch = sh39_commands_token(unit, token - 2, "primary_argument");
                    if token >= 7 && sh39_commands_token(unit, token - 7, "process") && sh39_commands_token(unit, token - 6, ".") && sh39_commands_token(unit, token - 5, "argument") && sh39_commands_token(unit, token - 4, "(") && sh39_commands_token(unit, token - 3, "0") && sh39_commands_token(unit, token - 2, ")") { dispatch = true; }
                }
                if dispatch {
                    sh39_strings_add(names, value); if site_count != 0 { d_put(sites, ", "); }
                    d_put(sites, "{\"name\": "); sh39_json_text(sites, value); d_put(sites, ", \"source\": "); sh39_json_text(sites, path);
                    SourcePosition position = position_at(d_buffer_text(unit.source), start); d_put(sites, ", \"line\": "); d_put_usize(sites, position.line); d_put(sites, "}"); site_count = site_count + 1;
                }
                d_buffer_destroy(decoded);
            }
            token = token + 1;
        }
        d_buffer_destroy(hash); sh39_unit_destroy(unit); source_index = source_index + 1;
    }
    d_put(parser_sources, "]"); d_put(sites, "]");
    d_put(output, "{\"dispatch_names\": "); sh39_strings_json(names, output);
    d_put(output, ", \"option_inventory\": "); sh39_strings_json(options, output);
    d_put(output, ", \"bindings\": "); sh39_commands_bindings(root, build, output);
    d_put(output, ", \"parser_sources\": "); d_put(output, d_buffer_text(parser_sources));
    d_put(output, ", \"dispatch_sites\": "); d_put(output, d_buffer_text(sites));
    d_put(output, ", \"observed_usage\": "); sh39_strings_json(usages, output); d_put(output, "}");
    build.ok = build.ok && project.ok && sources.bytes.ok && options.bytes.ok && names.bytes.ok && usages.bytes.ok && output.ok;
    sh39_jdestroy(project); sh39_strings_destroy(sources); sh39_strings_destroy(options); sh39_strings_destroy(names); sh39_strings_destroy(usages); d_buffer_destroy(parser_sources); d_buffer_destroy(sites);
}

text sh39_commands_canonical(text name) { if name == "--help" || name == "-h" { return "help"; } if name == "--version" { return "version"; } return name; }

unsafe void sh39_commands_refresh(text root, ref Sh39ReferenceBuild build, ref DBuffer descriptor) {
    DBuffer observed = d_buffer_create(4194304); sh39_commands_observe(root, build, observed); Sh39ReferenceJson facts = sh39_jcreate(d_buffer_text(observed));
    d_put(descriptor, "{\"schema\": \"openc.sh29.commands.v1\", \"authority\": \"explicit native frontend source registration; ordinary generation never refreshes this descriptor\", ");
    if observed.length >= 2 { d_put_raw(descriptor, observed.data + 1, observed.length - 2); }
    d_put(descriptor, ", \"commands\": ["); usize names = sh39_jfield(facts, 0, "dispatch_names"); usize usage = sh39_jfield(facts, 0, "observed_usage"); usize index = 0;
    while index < sh39_jcount(facts, names) {
        text name = sh39_jstr(facts, sh39_jat(facts, names, index)); text canonical = sh39_commands_canonical(name); text exposure = "public";
        if starts_with_ascii(name, 0, "-") && canonical == name && name != "--open" { exposure = "internal"; }
        if name == "tool" || name == "artifact" || name == "module-coff-link" || name == "workflow" || name == "release" || name == "benchmark" || name == "hash" || name == "interface-fingerprint" || cli_release_has_suffix(name, "audit") { exposure = "maintainer"; }
        if index != 0 { d_put(descriptor, ", "); }
        d_put(descriptor, "{\"name\": "); sh39_json_text(descriptor, name); d_put(descriptor, ", \"canonical\": "); sh39_json_text(descriptor, canonical);
        d_put(descriptor, ", \"exposure\": "); sh39_json_text(descriptor, exposure); d_put(descriptor, ", \"synopses\": [");
        text prefix = text.concat("openc ", name); usize form_index = 0; usize emitted = 0;
        while form_index < sh39_jcount(facts, usage) {
            text form = sh39_jstr(facts, sh39_jat(facts, usage, form_index));
            if form == prefix || starts_with_ascii(form, 0, text.concat(prefix, " ")) {
                if emitted != 0 { d_put(descriptor, ", "); } sh39_json_text(descriptor, form); emitted = emitted + 1;
            }
            form_index = form_index + 1;
        }
        d_put(descriptor, "], \"reference\": \"docs/reference/TOOL_REFERENCE.md\", \"topic_id\": \"tooling\"}"); index = index + 1;
    }
    d_put(descriptor, "]}\n"); build.ok = build.ok && facts.ok; sh39_jdestroy(facts); d_buffer_destroy(observed);
}

unsafe bool sh39_commands_equal_field(ref Sh39ReferenceJson left, ref Sh39ReferenceJson right, text name) {
    DBuffer first = d_buffer_create(4194304); DBuffer second = d_buffer_create(4194304);
    sh39_jemit(left, sh39_jfield(left, 0, name), first, false, true, 0); sh39_jemit(right, sh39_jfield(right, 0, name), second, false, true, 0);
    bool same = first.ok && second.ok && d_buffer_text(first) == d_buffer_text(second); d_buffer_destroy(first); d_buffer_destroy(second); return same;
}

unsafe usize sh39_commands_find_row(ref Sh39ReferenceJson document, usize rows, text key, text value) {
    usize index = 0; usize found = document.nodes.length;
    while index < sh39_jcount(document, rows) {
        usize entry = sh39_jat(document, rows, index);
        if sh39_jget(document, entry, key) == value {
            if found != document.nodes.length { document.ok = false; return document.nodes.length; } found = entry;
        }
        index = index + 1;
    }
    return found;
}

unsafe bool sh39_commands_rows_equal(ref Sh39ReferenceJson left, usize first, ref Sh39ReferenceJson right, usize second) {
    DBuffer expected = d_buffer_create(262144); DBuffer observed = d_buffer_create(262144);
    sh39_jemit(left, first, expected, false, true, 0); sh39_jemit(right, second, observed, false, true, 0);
    bool same = expected.ok && observed.ok && d_buffer_text(expected) == d_buffer_text(observed);
    d_buffer_destroy(expected); d_buffer_destroy(observed); return same;
}

unsafe void sh39_commands_row_diagnostic(text section, text change, text identity,
    ref Sh39ReferenceJson expected, usize first, ref Sh39ReferenceJson observed, usize second) {
    DBuffer line = d_buffer_create(524288); d_put(line, "reference: command binding drift "); d_put(line, section); d_put(line, " "); d_put(line, change); d_put(line, " ");
    sh39_json_text(line, identity); d_put(line, "\n  expected=");
    if first < expected.nodes.length { sh39_jemit(expected, first, line, false, true, 0); } else { d_put(line, "<absent>"); }
    d_put(line, "\n  observed=");
    if second < observed.nodes.length { sh39_jemit(observed, second, line, false, true, 0); } else { d_put(line, "<absent>"); }
    d_put(line, "\n"); io.error(d_buffer_text(line)); d_buffer_destroy(line);
}

unsafe void sh39_commands_record_differences(ref Sh39ReferenceJson expected, ref Sh39ReferenceJson observed, text section, text key) {
    usize first_rows = sh39_jfield(expected, 0, section); usize second_rows = sh39_jfield(observed, 0, section); usize index = 0; usize differences = 0;
    while index < sh39_jcount(expected, first_rows) {
        usize first = sh39_jat(expected, first_rows, index); text identity = sh39_jget(expected, first, key);
        usize second = sh39_commands_find_row(observed, second_rows, key, identity);
        if second == observed.nodes.length || !sh39_commands_rows_equal(expected, first, observed, second) {
            text change = "changed"; if second == observed.nodes.length { change = "removed"; }
            sh39_commands_row_diagnostic(section, change, identity, expected, first, observed, second); differences = differences + 1;
        }
        index = index + 1;
    }
    index = 0;
    while index < sh39_jcount(observed, second_rows) {
        usize second = sh39_jat(observed, second_rows, index); text identity = sh39_jget(observed, second, key);
        usize first = sh39_commands_find_row(expected, first_rows, key, identity);
        if first == expected.nodes.length { sh39_commands_row_diagnostic(section, "added", identity, expected, first, observed, second); differences = differences + 1; }
        index = index + 1;
    }
    if differences == 0 { io.error("reference: command binding drift "); io.error(section); io.error(" order or array shape changed\n"); }
}

unsafe void sh39_commands_string_differences(ref Sh39ReferenceJson expected, ref Sh39ReferenceJson observed, text section) {
    usize first_rows = sh39_jfield(expected, 0, section); usize second_rows = sh39_jfield(observed, 0, section); usize index = 0; usize differences = 0;
    while index < sh39_jcount(expected, first_rows) {
        usize first = sh39_jat(expected, first_rows, index); text value = sh39_jstr(expected, first);
        if !sh39_guide_allowed(observed, second_rows, value) { sh39_commands_row_diagnostic(section, "removed", value, expected, first, observed, observed.nodes.length); differences = differences + 1; }
        index = index + 1;
    }
    index = 0;
    while index < sh39_jcount(observed, second_rows) {
        usize second = sh39_jat(observed, second_rows, index); text value = sh39_jstr(observed, second);
        if !sh39_guide_allowed(expected, first_rows, value) { sh39_commands_row_diagnostic(section, "added", value, expected, expected.nodes.length, observed, second); differences = differences + 1; }
        index = index + 1;
    }
    if differences == 0 { io.error("reference: command binding drift "); io.error(section); io.error(" order or array shape changed\n"); }
}

unsafe bool sh39_commands_compare(ref Sh39ReferenceJson expected, ref Sh39ReferenceJson observed) {
    bool ok = expected.ok && observed.ok; usize index = 0;
    while index < 4 {
        text section = "dispatch_names"; if index == 1 { section = "option_inventory"; } if index == 2 { section = "bindings"; } if index == 3 { section = "parser_sources"; }
        bool same = sh39_commands_equal_field(expected, observed, section);
        if !same {
            if index < 2 { sh39_commands_string_differences(expected, observed, section); }
            else { text key = "function"; if index == 3 { key = "path"; } sh39_commands_record_differences(expected, observed, section, key); }
            ok = false;
        }
        index = index + 1;
    }
    return ok && expected.ok && observed.ok;
}

unsafe bool sh39_commands_probe(text root, ref DBuffer observed, ref DBuffer descriptor_sha) {
    Sh39ReferenceBuild inputs = sh39_topics_create_inputs();
    Sh39ReferenceJson descriptor = sh39_jcreate(sh39_topics_read(root, "docs/reference/sh29_commands.json", inputs));
    sh39_commands_observe(root, inputs, observed); Sh39ReferenceJson facts = sh39_jcreate(d_buffer_text(observed));
    bool parsed = inputs.ok && descriptor.ok && facts.ok; bool schema = parsed && sh39_jget(descriptor, 0, "schema") == "openc.sh29.commands.v1";
    bool ok = schema;
    if !parsed { io.error("reference: command descriptor/frontend observation failed; not a successful drift comparison\n"); }
    else if !schema { io.error("reference: command descriptor schema is missing or unsupported\n"); }
    else { ok = sh39_commands_compare(descriptor, facts); }
    if ok { d_put(descriptor_sha, sh39_topics_input_sha(inputs, "docs/reference/sh29_commands.json")); }
    else { io.error("reference: command preflight failed; review the reported bindings and explicitly run --refresh-commands after sources stop changing\n"); }
    ok = ok && inputs.ok && descriptor_sha.ok && descriptor_sha.length == 64;
    sh39_jdestroy(descriptor); sh39_jdestroy(facts); sh39_topics_destroy(inputs); return ok;
}

unsafe Sh39ReferenceCommandGuard sh39_commands_guard_create(text root) {
    Sh39ReferenceCommandGuard guard = Sh39ReferenceCommandGuard{facts = d_buffer_create(4194304), descriptor_sha = d_buffer_create(64), ok = false};
    guard.ok = sh39_commands_probe(root, guard.facts, guard.descriptor_sha); return guard;
}

unsafe void sh39_commands_guard_destroy(ref Sh39ReferenceCommandGuard guard) {
    d_buffer_destroy(guard.facts); d_buffer_destroy(guard.descriptor_sha);
}

unsafe bool sh39_commands_guard_check(text root, ref Sh39ReferenceCommandGuard guard, text checkpoint) {
    if !guard.ok { return false; }
    DBuffer observed = d_buffer_create(4194304); DBuffer descriptor_sha = d_buffer_create(64);
    bool ok = sh39_commands_probe(root, observed, descriptor_sha);
    if ok {
        Sh39ReferenceJson expected = sh39_jcreate(d_buffer_text(guard.facts)); Sh39ReferenceJson facts = sh39_jcreate(d_buffer_text(observed));
        ok = sh39_commands_compare(expected, facts);
        if d_buffer_text(descriptor_sha) != d_buffer_text(guard.descriptor_sha) {
            io.error("reference: approved command descriptor changed during this run\n  expected_sha256="); io.error(d_buffer_text(guard.descriptor_sha));
            io.error("\n  observed_sha256="); io.error(d_buffer_text(descriptor_sha)); io.error("\n"); ok = false;
        }
        sh39_jdestroy(expected); sh39_jdestroy(facts);
    }
    if !ok { io.error("reference: command/source guard failed before publishing "); io.error(checkpoint); io.error("; restart only after source review and explicit descriptor refresh\n"); }
    d_buffer_destroy(observed); d_buffer_destroy(descriptor_sha); return ok;
}

unsafe void sh39_topics_commands(text root, ref Sh39ReferenceBuild build) {
    Sh39ReferenceJson descriptor = sh39_jcreate(sh39_topics_read(root, "docs/reference/sh29_commands.json", build));
    DBuffer observed = d_buffer_create(4194304); sh39_commands_observe(root, build, observed); Sh39ReferenceJson facts = sh39_jcreate(d_buffer_text(observed));
    bool parsed = build.ok && descriptor.ok && facts.ok;
    build.ok = parsed && sh39_jget(descriptor, 0, "schema") == "openc.sh29.commands.v1";
    if build.ok { build.ok = sh39_commands_compare(descriptor, facts); }
    if !build.ok {
        if !parsed { io.error("reference: CLI frontend observation failed; descriptor was not successfully compared\n"); }
        io.error("reference: unregistered command-source/options/bindings change; review and explicitly run --refresh-commands\n");
    }
    text tool_path = "docs/reference/TOOL_REFERENCE.md"; text prose = sh39_topics_read(root, tool_path, build);
    sh39_topics_add(build, "tooling", "Compiler and workbench command reference", tool_path, "", prose, "topic", false);
    DBuffer help = d_buffer_create(262144); d_put(help, "import system.io;\n\nvoid sh29_print_reference_help() {\n");
    DBuffer version = d_buffer_create(128); d_put(version, sh39_topics_read(root, "VERSION", build)); sh39_ref_trim(version);
    d_put(help, "    io.println("); sh39_json_text(help, text.concat(text.concat("OpenC ", d_buffer_text(version)), " - compiler, scripting and editor")); d_put(help, ");\n    io.println(\"\");\n    io.println(\"Usage: openc COMMAND [arguments]\");\n");
    usize commands = sh39_jfield(descriptor, 0, "commands"); usize index = 0;
    Sh39ReferenceStrings command_names = sh39_strings_create();
    usize dispatch_names = sh39_jfield(facts, 0, "dispatch_names");
    build.ok = build.ok && sh39_jcount(descriptor, commands) == sh39_jcount(facts, dispatch_names);
    while build.ok && index < sh39_jcount(descriptor, commands) {
        usize command = sh39_jat(descriptor, commands, index); text name = sh39_jget(descriptor, command, "name"); text exposure = sh39_jget(descriptor, command, "exposure");
        usize previous = command_names.records.length; sh39_strings_add(command_names, name);
        build.ok = build.ok && previous != command_names.records.length && sh39_guide_allowed(facts, dispatch_names, name) &&
            sh39_jget(descriptor, command, "canonical") == sh39_commands_canonical(name);
        if exposure != "internal" && !native_contains(prose, name) { build.ok = false; io.error("reference: public command lacks authored tooling prose\n"); }
        if exposure != "internal" && name == sh39_jget(descriptor, command, "canonical") {
            usize forms = sh39_jfield(descriptor, command, "synopses"); usize form_index = 0;
            if sh39_jcount(descriptor, forms) == 0 { d_put(help, "    io.println("); sh39_json_text(help, text.concat("  openc ", name)); d_put(help, ");\n"); }
            while form_index < sh39_jcount(descriptor, forms) {
                d_put(help, "    io.println("); sh39_json_text(help, text.concat("  ", sh39_jstr(descriptor, sh39_jat(descriptor, forms, form_index)))); d_put(help, ");\n"); form_index = form_index + 1;
            }
        }
        index = index + 1;
    }
    d_put(help, "    io.println(\"\");\n    io.println(\"Use openc docs --list for the complete offline reference.\");\n}\n");
    build.commands = index; build.ok = build.ok && sh39_ref_add(build.outputs, "compiler/selfhost/source/sh29_reference_data.p", help);
    DBuffer validation = d_buffer_create(observed.length + 128); d_put(validation, "{\"schema\": \"openc.sh29.command_validation.v1\", ");
    if observed.length >= 2 { d_put_raw(validation, observed.data + 1, observed.length - 2); } d_put(validation, "}\n"); sh39_topics_metadata(build, "command_validation", validation);
    build.ok = build.ok && descriptor.ok && facts.ok; sh39_jdestroy(descriptor); sh39_jdestroy(facts); sh39_strings_destroy(command_names); d_buffer_destroy(observed); d_buffer_destroy(help); d_buffer_destroy(version); d_buffer_destroy(validation);
}
