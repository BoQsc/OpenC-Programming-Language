import system.file;
import system.io;
import system.memory;
import system.text;

struct Sh39ReferenceTopic {
    text id;
    text title;
    text origin;
    text anchor;
    text kind;
    text body;
    text page;
    bool rendered;
}

struct Sh39ReferenceAlias {
    text id;
    text anchor;
    usize topic;
    usize start;
    usize length;
}

struct Sh39ReferenceBuild {
    Sh39ReferenceOutputs inputs;
    Sh39ReferenceOutputs outputs;
    DBuffer hashes;
    DBuffer resources;
    ptr byte topics;
    ptr byte aliases;
    usize topic_count;
    usize alias_count;
    usize resource_count;
    usize resource_bytes;
    usize core_chapters;
    usize core_rules;
    usize api_modules;
    usize api_declarations;
    usize api_fields;
    usize commands;
    usize examples;
    bool ok;
}

unsafe Sh39ReferenceBuild sh39_topics_create() {
    return Sh39ReferenceBuild{inputs = sh39_ref_outputs(), outputs = sh39_ref_outputs(),
        hashes = d_buffer_create(1048576), resources = d_buffer_create(4194304),
        topics = memory.alloc(4096 * size_of(Sh39ReferenceTopic)), aliases = memory.alloc(4096 * size_of(Sh39ReferenceAlias)),
        topic_count = 0, alias_count = 0, resource_count = 0, resource_bytes = 0,
        core_chapters = 0, core_rules = 0, api_modules = 0, api_declarations = 0, api_fields = 0,
        commands = 0, examples = 0, ok = true};
}

unsafe Sh39ReferenceBuild sh39_topics_create_inputs() {
    Sh39ReferenceOutputs unused = Sh39ReferenceOutputs{paths = d_buffer_create(1), bytes = d_buffer_create(1),
        data = memory.alloc(record_stride()), records = PackedBuffer{length = 0, capacity = 1}};
    return Sh39ReferenceBuild{inputs = sh39_ref_outputs(), outputs = unused,
        hashes = d_buffer_create(1048576), resources = d_buffer_create(1), topics = null, aliases = null,
        topic_count = 0, alias_count = 0, resource_count = 0, resource_bytes = 0,
        core_chapters = 0, core_rules = 0, api_modules = 0, api_declarations = 0, api_fields = 0,
        commands = 0, examples = 0, ok = true};
}

unsafe void sh39_topics_destroy(ref Sh39ReferenceBuild build) {
    sh39_ref_outputs_destroy(build.inputs); sh39_ref_outputs_destroy(build.outputs);
    d_buffer_destroy(build.hashes); d_buffer_destroy(build.resources); memory.free(build.topics); memory.free(build.aliases);
}

unsafe text sh39_topics_read(text root, text relative, ref Sh39ReferenceBuild build) {
    usize existing = sh39_ref_lookup(build.inputs, relative);
    if existing < build.inputs.records.length { return sh39_ref_value(build.inputs, existing); }
    DBuffer raw = d_buffer_create(4194304); DBuffer value = d_buffer_create(4194304);
    bool ok = sh39_ref_read(root, relative, 4194303, raw) && sh39_ref_normalize(raw, value);
    if ok {
        ok = sh39_ref_add(build.inputs, relative, value);
        write_record_field(build.inputs.data, existing, 4, build.hashes.length);
        winmd_sha256_hex(raw.data, raw.length, build.hashes);
    }
    build.ok = build.ok && ok && build.hashes.ok;
    d_buffer_destroy(raw); d_buffer_destroy(value);
    if !build.ok { return ""; }
    return sh39_ref_value(build.inputs, existing);
}

unsafe text sh39_topics_input_sha(ref Sh39ReferenceBuild build, text relative) {
    usize record = sh39_ref_lookup(build.inputs, relative);
    if record >= build.inputs.records.length { build.ok = false; return ""; }
    return text.from_utf8(build.hashes.data + read_record_field(build.inputs.data, record, 4), 64);
}

bool sh39_topics_id(text value) {
    usize index = 0;
    if value == "" { return false; }
    while index < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, index);
        if !is_identifier_continue(octet) && octet != 46 && octet != 45 { return false; }
        index = index + 1;
    }
    return true;
}

unsafe usize sh39_topics_find(ref Sh39ReferenceBuild build, text id) {
    usize index = 0;
    while index < build.topic_count {
        ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + index * size_of(Sh39ReferenceTopic)));
        if topic.id == id { return index; } index = index + 1;
    }
    return build.topic_count;
}

unsafe void sh39_topics_add(ref Sh39ReferenceBuild build, text id, text title, text origin, text anchor, text body, text kind, bool rendered) {
    if !sh39_topics_id(id) || build.topic_count >= 4096 || sh39_topics_find(build, id) < build.topic_count {
        build.ok = false; return;
    }
    usize index = 0;
    while index < build.alias_count {
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + index * size_of(Sh39ReferenceAlias)));
        if alias.id == id { build.ok = false; return; } index = index + 1;
    }
    *(reinterpret(ptr Sh39ReferenceTopic, build.topics + build.topic_count * size_of(Sh39ReferenceTopic))) = Sh39ReferenceTopic{
        id = text.concat("", id), title = text.concat("", title), origin = text.concat("", origin), anchor = text.concat("", anchor),
        kind = text.concat("", kind), body = text.concat("", body), page = "", rendered = rendered};
    build.topic_count = build.topic_count + 1;
}

unsafe void sh39_topics_alias(ref Sh39ReferenceBuild build, text id, usize topic, text anchor) {
    if !sh39_topics_id(id) || topic >= build.topic_count || build.alias_count >= 4096 || sh39_topics_find(build, id) < build.topic_count {
        build.ok = false; return;
    }
    usize index = 0;
    while index < build.alias_count {
        ref Sh39ReferenceAlias previous = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + index * size_of(Sh39ReferenceAlias)));
        if previous.id == id {
            if previous.topic != topic || previous.anchor != anchor { build.ok = false; }
            return;
        }
        index = index + 1;
    }
    *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + build.alias_count * size_of(Sh39ReferenceAlias))) = Sh39ReferenceAlias{
        id = text.concat("", id), anchor = text.concat("", anchor), topic = topic, start = 0, length = 0}; build.alias_count = build.alias_count + 1;
}

unsafe void sh39_topics_metadata(ref Sh39ReferenceBuild build, text name, ref DBuffer value) {
    text relative = text.concat(text.concat("docs/reference/sh29_", name), ".json");
    build.ok = build.ok && sh39_ref_add(build.outputs, relative, value);
}

unsafe void sh39_topics_resource(ref Sh39ReferenceBuild build, text relative, text origin, ref DBuffer value) {
    if value.length > 262144 { build.ok = false; return; }
    text output = text.concat("docs/reference/sh29/resources/", relative); text virtual_path = text.concat("@openc/docs/", relative);
    build.ok = build.ok && sh39_ref_add(build.outputs, output, value);
    DBuffer hash = d_buffer_create(64); winmd_sha256_hex(value.data, value.length, hash);
    if build.resource_count != 0 { d_put(build.resources, ",\n"); }
    d_put(build.resources, "{\"path\": "); sh39_json_text(build.resources, output);
    d_put(build.resources, ", \"virtual_path\": "); sh39_json_text(build.resources, virtual_path);
    d_put(build.resources, ", \"origin\": "); sh39_json_text(build.resources, origin);
    d_put(build.resources, ", \"sha256\": "); sh39_json_text(build.resources, d_buffer_text(hash));
    d_put(build.resources, ", \"decoded_bytes\": "); d_put_usize(build.resources, value.length); d_put(build.resources, "}");
    build.resource_count = build.resource_count + 1; build.resource_bytes = build.resource_bytes + value.length;
    d_buffer_destroy(hash);
}

unsafe void sh39_topics_slug(text title, ref DBuffer output) {
    usize index = 0;
    while index < text.byte_length(title) {
        u8 octet = byte_at_or_zero(title, index);
        if octet >= 65 && octet <= 90 { octet = octet + 32; }
        if octet == 32 { octet = 45; }
        if is_identifier_continue(octet) || octet == 45 { d_put_byte(output, octet); }
        index = index + 1;
    }
}

unsafe void sh39_topics_plain(text source, ref DBuffer output) {
    sh39_topics_plain_context(source, "", null, output);
}

unsafe void sh39_topics_plain_context(text source, text origin, ptr byte context, ref DBuffer output) {
    NativeCursor cursor = NativeCursor{value = 0}; u8 fence = 0; usize fence_length = 0;
    while cursor.value < text.byte_length(source) {
        TextSpan line = native_next_line(source, cursor); usize start = line.start; usize end = start + line.length;
        while start < end && (byte_at_or_zero(source, start) == 32 || byte_at_or_zero(source, start) == 9) { start = start + 1; }
        u8 marker = byte_at_or_zero(source, start); usize mark_end = start;
        if marker == 96 || marker == 126 { while mark_end < end && byte_at_or_zero(source, mark_end) == marker { mark_end = mark_end + 1; } }
        if mark_end - start >= 3 {
            if fence == 0 { fence = marker; fence_length = mark_end - start; }
            else if marker == fence && mark_end - start >= fence_length { fence = 0; }
            d_put(output, "\n"); continue;
        }
        if fence != 0 { d_put_slice(output, source, line.start, line.length); d_put(output, "\n"); continue; }
        if starts_with_ascii(source, start, "<!--") { continue; }
        if starts_with_ascii(source, start, "<a ") {
            usize at = start; while at + 4 < end && !starts_with_ascii(source, at, "id=\"") && !starts_with_ascii(source, at, "id='") { at = at + 1; }
            if at + 4 < end {
                u8 quote = byte_at_or_zero(source, at + 3); usize close = at + 4;
                while close < end && byte_at_or_zero(source, close) != quote { close = close + 1; }
                if close < end { d_put(output, "[anchor:"); d_put_slice(output, source, at + 4, close - at - 4); d_put(output, "]\n"); continue; }
            }
        }
        usize hashes = 0;
        while start < end && byte_at_or_zero(source, start) == 35 { start = start + 1; hashes = hashes + 1; }
        if hashes > 0 && hashes <= 6 && is_space(byte_at_or_zero(source, start)) {
            while start < end && is_space(byte_at_or_zero(source, start)) { start = start + 1; }
            if starts_with_ascii(source, start, "OPENC-") {
                usize rule_end = start; while rule_end < end && (is_identifier_continue(byte_at_or_zero(source, rule_end)) || byte_at_or_zero(source, rule_end) == 45) { rule_end = rule_end + 1; }
                d_put(output, "[anchor:"); d_put_slice(output, source, start, rule_end - start); d_put(output, "]\n");
            }
        } else { start = line.start; }
        while start < end {
            usize label = start;
            if byte_at_or_zero(source, label) == 33 { label = label + 1; }
            if context != null && byte_at_or_zero(source, label) == 91 {
                usize label_end = label + 1; while label_end + 1 < end && !starts_with_ascii(source, label_end, "](") { label_end = label_end + 1; }
                if label_end + 1 < end {
                    usize close = label_end + 2; while close < end && byte_at_or_zero(source, close) != 41 { close = close + 1; }
                    if close < end {
                        DBuffer href = d_buffer_create(close - label_end + 1); d_put_slice(href, source, label_end + 2, close - label_end - 2);
                        ref Sh39ReferenceBuild build = *(reinterpret(ptr Sh39ReferenceBuild, context));
                        text target = sh39_topics_link(build, origin, d_buffer_text(href));
                        d_put_slice(output, source, label + 1, label_end - label - 1);
                        if target != "" { d_put(output, " [["); d_put(output, target); d_put(output, "]]"); }
                        else { d_put(output, " ("); d_put(output, d_buffer_text(href)); d_put(output, ")"); }
                        d_buffer_destroy(href); start = close + 1; continue;
                    }
                }
            }
            if byte_at_or_zero(source, start) == 96 { start = start + 1; continue; }
            if starts_with_ascii(source, start, "**") { start = start + 2; continue; }
            d_put_byte(output, byte_at_or_zero(source, start)); start = start + 1;
        }
        d_put(output, "\n");
    }
}

unsafe void sh39_topics_core(text root, ref Sh39ReferenceBuild build) {
    text origin = "standard/core/OpenC_Core_Current.md"; text source = sh39_topics_read(root, origin, build);
    DBuffer copy = d_buffer_create(text.byte_length(source) + 1); d_put(copy, source);
    ptr byte headings = memory.alloc((copy.length + 2) * record_stride());
    PackedBuffer sections = PackedBuffer{length = 0, capacity = copy.length + 2};
    NativeCursor cursor = NativeCursor{value = 0};
    while cursor.value < copy.length {
        TextSpan line = native_next_line(source, cursor);
        if starts_with_ascii(source, line.start, "# ") {
            usize record = sections.length; write_record_field(headings, record, 0, line.start);
            write_record_field(headings, record, 1, line.start + 2); write_record_field(headings, record, 2, line.length - 2);
            sections.length = record + 1;
        }
    }
    DBuffer rule_topics = d_buffer_create(262144); d_put(rule_topics, "{"); usize rules_emitted = 0;
    DBuffer chapters = d_buffer_create(4096); d_put(chapters, "["); usize index = 0; usize chapter_bits = 0;
    while build.ok && index < sections.length {
        usize start = read_record_field(headings, index, 0); usize end = copy.length;
        if index + 1 < sections.length { end = read_record_field(headings, index + 1, 0); }
        text title = text.concat("", text.from_utf8(copy.data + read_record_field(headings, index, 1), read_record_field(headings, index, 2)));
        usize digit = 0; usize chapter = 0;
        while is_digit(byte_at_or_zero(title, digit)) { chapter = chapter * 10 + cast(usize, byte_at_or_zero(title, digit) - 48); digit = digit + 1; }
        DBuffer id = d_buffer_create(512); d_put(id, "core.");
        if digit > 0 && starts_with_ascii(title, digit, ". ") {
            if chapter < 1 || chapter > 21 || (chapter_bits & (cast(usize, 1) << chapter)) != 0 { build.ok = false; }
            chapter_bits = chapter_bits | (cast(usize, 1) << chapter);
            if chapter < 10 { d_put(id, "0"); } d_put_usize(id, chapter);
            if build.core_chapters != 0 { d_put(chapters, ", "); } d_put_usize(chapters, chapter); build.core_chapters = build.core_chapters + 1;
        } else if index == 0 { d_put(id, "about"); } else { sh39_topics_slug(title, id); }
        DBuffer slug = d_buffer_create(512); sh39_topics_slug(title, slug);
        text stable_id = text.concat("", d_buffer_text(id));
        sh39_topics_add(build, stable_id, title, origin, text.concat("", d_buffer_text(slug)), text.concat("", text.from_utf8(copy.data + start, end - start)), "topic", false);
        usize topic_index = build.topic_count - 1;
        NativeCursor rule_cursor = NativeCursor{value = start};
        while build.ok && rule_cursor.value < end {
            TextSpan line = native_next_line(source, rule_cursor);
            if starts_with_ascii(source, line.start, "### OPENC-") {
                usize first = line.start + 4; usize last = first;
                while last < line.start + line.length && (is_identifier_continue(byte_at_or_zero(source, last)) || byte_at_or_zero(source, last) == 45) { last = last + 1; }
                text rule = text.concat("", text.from_utf8(copy.data + first, last - first)); sh39_topics_alias(build, rule, topic_index, rule);
                if rules_emitted != 0 { d_put(rule_topics, ", "); }
                sh39_json_text(rule_topics, rule); d_put(rule_topics, ": "); sh39_json_text(rule_topics, stable_id); rules_emitted = rules_emitted + 1;
            }
        }
        d_buffer_destroy(slug); d_buffer_destroy(id); index = index + 1;
    }
    d_put(rule_topics, "}"); d_put(chapters, "]"); build.core_rules = rules_emitted;
    if build.core_chapters != 21 { build.ok = false; }
    text rules_raw = sh39_topics_read(root, "standard/core/metadata/OpenC_Core_Rule_Index.json", build);
    text diagnostics_raw = sh39_topics_read(root, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json", build);
    text terms_raw = sh39_topics_read(root, "standard/core/metadata/OpenC_Core_Term_Index.json", build);
    Sh39ReferenceJson rules = sh39_jcreate(rules_raw); Sh39ReferenceJson diagnostics = sh39_jcreate(diagnostics_raw); Sh39ReferenceJson terms = sh39_jcreate(terms_raw);
    usize rule_entries = sh39_jfield(rules, 0, "rules"); usize diagnostic_entries = sh39_jfield(diagnostics, 0, "rules");
    build.ok = build.ok && rules.ok && diagnostics.ok && terms.ok && sh39_jcount(rules, rule_entries) == rules_emitted && sh39_jcount(diagnostics, diagnostic_entries) == rules_emitted;
    DBuffer diagnostic_metadata = d_buffer_create(1048576); d_put(diagnostic_metadata, "{\"schema\": \"openc.sh29.diagnostics.v1\", \"entries\": [");
    DBuffer diagnostic_page = d_buffer_create(262144); d_put(diagnostic_page, "Diagnostic identities and default classifications. Human wording is not stable.\n\n"); index = 0;
    while build.ok && index < sh39_jcount(diagnostics, diagnostic_entries) {
        usize entry = sh39_jat(diagnostics, diagnostic_entries, index); text id = sh39_jget(diagnostics, entry, "rule");
        build.ok = build.ok && sh39_guide_allowed(diagnostics, sh39_jfield(diagnostics, 0, "phases"), sh39_jget(diagnostics, entry, "phase")) &&
            sh39_guide_allowed(diagnostics, sh39_jfield(diagnostics, 0, "severities"), sh39_jget(diagnostics, entry, "default_severity"));
        usize matched = rules.nodes.length; usize candidate = 0;
        while candidate < sh39_jcount(rules, rule_entries) {
            usize rule_row = sh39_jat(rules, rule_entries, candidate); if sh39_jget(rules, rule_row, "id") == id { if matched != rules.nodes.length { build.ok = false; } matched = rule_row; }
            candidate = candidate + 1;
        }
        usize alias_index = 0; while alias_index < build.alias_count && (*(reinterpret(ptr Sh39ReferenceAlias, build.aliases + alias_index * size_of(Sh39ReferenceAlias)))).id != id { alias_index = alias_index + 1; }
        if matched >= rules.nodes.length || alias_index >= build.alias_count { build.ok = false; break; }
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + alias_index * size_of(Sh39ReferenceAlias)));
        ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + alias.topic * size_of(Sh39ReferenceTopic)));
        if index != 0 { d_put(diagnostic_metadata, ", "); }
        DBuffer row = d_buffer_create(8192); sh39_jemit(diagnostics, entry, row, false, false, 0); if row.length > 0 { row.length = row.length - 1; }
        d_put(diagnostic_metadata, d_buffer_text(row)); d_put(diagnostic_metadata, ", \"id\": "); sh39_json_text(diagnostic_metadata, id);
        d_put(diagnostic_metadata, ", \"title\": "); sh39_json_text(diagnostic_metadata, sh39_jget(rules, matched, "title"));
        d_put(diagnostic_metadata, ", \"topic_id\": "); sh39_json_text(diagnostic_metadata, topic.id);
        d_put(diagnostic_metadata, ", \"origin\": \"standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json\"}");
        d_put(diagnostic_page, id); d_put(diagnostic_page, " — "); d_put(diagnostic_page, sh39_jget(rules, matched, "title")); d_put(diagnostic_page, "\n  phase: ");
        d_put(diagnostic_page, sh39_jget(diagnostics, entry, "phase")); d_put(diagnostic_page, "; severity: "); d_put(diagnostic_page, sh39_jget(diagnostics, entry, "default_severity"));
        d_put(diagnostic_page, "; category: "); d_put(diagnostic_page, sh39_jget(diagnostics, entry, "category")); d_put(diagnostic_page, "\n  full rule: "); d_put(diagnostic_page, topic.id); d_put(diagnostic_page, "\n\n");
        d_buffer_destroy(row); index = index + 1;
    }
    d_put(diagnostic_metadata, "]}\n"); sh39_topics_metadata(build, "diagnostics", diagnostic_metadata);
    text diagnostic_body = text.concat("", d_buffer_text(diagnostic_page));
    sh39_topics_add(build, "diagnostics", "Diagnostic reference", "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json", "", diagnostic_body, "topic", true);
    text grammar_path = "standard/core/grammar/OpenC_Core_Grammar.ebnf"; text grammar = sh39_topics_read(root, grammar_path, build);
    sh39_topics_add(build, "grammar", "Core grammar", grammar_path, "", grammar, "topic", true);
    DBuffer productions = d_buffer_create(65536); d_put(productions, "["); cursor.value = 0; usize production_count = 0;
    while cursor.value < text.byte_length(grammar) {
        TextSpan line = native_next_line(grammar, cursor); usize last = line.start;
        while last < line.start + line.length && (is_identifier_continue(byte_at_or_zero(grammar, last)) || byte_at_or_zero(grammar, last) == 45) { last = last + 1; }
        usize after = last; while after < line.start + line.length && is_space(byte_at_or_zero(grammar, after)) { after = after + 1; }
        if last > line.start && byte_at_or_zero(grammar, after) == 61 {
            if production_count != 0 { d_put(productions, ", "); }
            DBuffer name = d_buffer_create(last - line.start + 1); d_put_slice(name, grammar, line.start, last - line.start); sh39_json_text(productions, d_buffer_text(name)); d_buffer_destroy(name); production_count = production_count + 1;
        }
    }
    d_put(productions, "]");
    DBuffer language = d_buffer_create(1048576); d_put(language, "{\"schema\": \"openc.sh29.language.v1\", \"chapters\": "); d_put(language, d_buffer_text(chapters));
    d_put(language, ", \"rule_topics\": "); d_put(language, d_buffer_text(rule_topics)); d_put(language, ", \"grammar_productions\": "); d_put(language, d_buffer_text(productions));
    d_put(language, ", \"terms\": "); sh39_jemit(terms, sh39_jfield(terms, 0, "terms"), language, false, false, 0); d_put(language, ", \"execution_evidence\": false}\n"); sh39_topics_metadata(build, "language", language);
    build.ok = build.ok && rules.ok && diagnostics.ok && terms.ok;
    sh39_jdestroy(rules); sh39_jdestroy(diagnostics); sh39_jdestroy(terms);
    d_buffer_destroy(copy); memory.free(headings); d_buffer_destroy(rule_topics); d_buffer_destroy(chapters); d_buffer_destroy(productions);
    d_buffer_destroy(diagnostic_metadata); d_buffer_destroy(diagnostic_page); d_buffer_destroy(language);
}

text sh39_topics_page_id(usize index) {
    if index == 0 { return "reference"; } if index == 1 { return "sh38-api"; }
    if index == 2 { return "practical-guide"; } if index == 3 { return "sh38-scripting"; }
    if index == 4 { return "foundations"; } if index == 5 { return "engineering-practices"; }
    if index == 6 { return "gui-foundations"; } if index == 7 { return "capabilities"; }
    if index == 8 { return "developer-guide"; } if index == 9 { return "workbench"; }
    if index == 10 { return "api-catalog"; } if index == 11 { return "library"; }
    if index == 12 { return "windows-modules"; } if index == 13 { return "hosted"; }
    if index == 14 { return "native"; } if index == 15 { return "tooling-spec"; }
    if index == 16 { return "security"; } return "publication";
}

text sh39_topics_page_title(usize index) {
    if index == 0 { return "Full reference"; } if index == 1 { return "Scripting and automation API reference"; }
    if index == 2 { return "Practical guide"; } if index == 3 { return "Practical scripting and automation"; }
    if index == 4 { return "Language foundations"; } if index == 5 { return "Engineering practices"; }
    if index == 6 { return "GUI foundations and measurement boundaries"; } if index == 7 { return "Capabilities and availability"; }
    if index == 8 { return "Developer guide"; } if index == 9 { return "Workbench reference"; }
    if index == 10 { return "Public declaration inventory"; } if index == 11 { return "Library contracts and boundaries"; }
    if index == 12 { return "Windows module boundaries"; } if index == 13 { return "Hosted specification"; }
    if index == 14 { return "Native specification"; } if index == 15 { return "Tooling specification"; }
    if index == 16 { return "Core security model"; } return "Publication and preview status";
}

text sh39_topics_page_path(usize index) {
    if index == 0 { return "docs/REFERENCE.md"; } if index == 1 { return "docs/sh38/generated/API_REFERENCE.md"; }
    if index == 2 { return "docs/PRACTICAL_GUIDE.md"; } if index == 3 { return "docs/sh38/SCRIPTING.md"; }
    if index == 4 { return "docs/FOUNDATIONS.md"; } if index == 5 { return "docs/ENGINEERING_PRACTICES.md"; }
    if index == 6 { return "docs/GUI_FOUNDATIONS.md"; } if index == 7 { return "docs/CAPABILITIES.md"; }
    if index == 8 { return "docs/DEVELOPER_GUIDE.md"; } if index == 9 { return "docs/WORKBENCH.md"; }
    if index == 10 { return "docs/reference/API_CATALOG.md"; } if index == 11 { return "standard_library/README.md"; }
    if index == 12 { return "standard_library/WINDOWS_MODULES.md"; } if index == 13 { return "standard/hosted/OpenC_Hosted_Current.md"; }
    if index == 14 { return "standard/native/OpenC_Native_Current.md"; } if index == 15 { return "standard/tooling/OpenC_Tooling_Current.md"; }
    if index == 16 { return "standard/core/security/OpenC_Core_Security_Model.md"; } return "release/PUBLICATION_STATUS.md";
}

unsafe void sh39_topics_pages(text root, ref Sh39ReferenceBuild build) {
    usize index = 0;
    while build.ok && index < 18 {
        text path = sh39_topics_page_path(index); text body = sh39_topics_read(root, path, build);
        sh39_topics_add(build, sh39_topics_page_id(index), sh39_topics_page_title(index), path, "", body, "topic", false);
        index = index + 1;
    }
    sh39_topics_read(root, "docs/reference/sh30_guides.json", build);
}

unsafe void sh39_topics_sort_tsv(ref DBuffer source, ref DBuffer output) {
    ptr byte data = memory.alloc((source.length + 2) * record_stride());
    PackedBuffer rows = PackedBuffer{length = 0, capacity = source.length + 2};
    NativeCursor cursor = NativeCursor{value = 0};
    while cursor.value < source.length { project_record_source(data, rows, native_next_line(d_buffer_text(source), cursor)); }
    project_sort_modules(d_buffer_text(source), data, rows); usize index = 0;
    while index < rows.length {
        d_put_raw(output, source.data + read_record_field(data, index, 0), read_record_field(data, index, 1)); d_put(output, "\n"); index = index + 1;
    }
    memory.free(data);
}

unsafe void sh39_topics_examples(text root, ref Sh39ReferenceBuild build) {
    text manifest_path = "docs/sh29_examples/manifest.json";
    Sh39ReferenceJson manifest = sh39_jcreate(sh39_topics_read(root, manifest_path, build));
    build.ok = build.ok && manifest.ok && sh39_jget(manifest, 0, "schema") == "openc.sh29.examples.v1";
    usize examples = sh39_jfield(manifest, 0, "examples"); usize index = 0;
    DBuffer metadata = d_buffer_create(4194304); d_put(metadata, "{\"schema\": \"openc.sh29.examples_index.v1\", \"examples\": [");
    DBuffer index_rows = d_buffer_create(262144); DBuffer file_rows = d_buffer_create(262144);
    while build.ok && index < sh39_jcount(manifest, examples) {
        usize example = sh39_jat(manifest, examples, index); text id = sh39_jget(manifest, example, "id");
        text title = sh39_jget(manifest, example, "title"); text folder = sh39_jget(manifest, example, "directory");
        usize entry_node = sh39_jfield(manifest, example, "entry_relative_path");
        if entry_node == manifest.nodes.length { entry_node = sh39_jfield(manifest, example, "source"); }
        text entry = sh39_jstr(manifest, entry_node); usize files = sh39_jfield(manifest, example, "resource_files");
        build.ok = build.ok && sh39_topics_id(id) && sh39_relative_path(folder) && sh39_relative_path(entry) &&
            cli_release_has_suffix(entry, ".p") && sh39_guide_allowed(manifest, files, entry);
        text virtual_entry = text.concat(text.concat(text.concat("@openc/docs/examples/", id), "/"), entry);
        DBuffer file_metadata = d_buffer_create(1048576); d_put(file_metadata, "["); usize file_index = 0;
        while build.ok && file_index < sh39_jcount(manifest, files) {
            text relative = sh39_jstr(manifest, sh39_jat(manifest, files, file_index));
            if !sh39_relative_path(relative) { build.ok = false; break; }
            text origin = text.concat(text.concat(text.concat("docs/sh29_examples/", folder), "/"), relative);
            text body = sh39_topics_read(root, origin, build);
            text resource_path = text.concat(text.concat(text.concat("examples/", id), "/"), relative);
            text virtual_path = text.concat("@openc/docs/", resource_path);
            DBuffer value = d_buffer_create(text.byte_length(body) + 1); d_put(value, body); sh39_topics_resource(build, resource_path, origin, value);
            DBuffer hash = d_buffer_create(64); sh39_sha_text(body, hash);
            if file_index != 0 { d_put(file_metadata, ", "); }
            d_put(file_metadata, "{\"relative_path\": "); sh39_json_text(file_metadata, relative);
            d_put(file_metadata, ", \"virtual_path\": "); sh39_json_text(file_metadata, virtual_path);
            d_put(file_metadata, ", \"origin\": "); sh39_json_text(file_metadata, origin);
            d_put(file_metadata, ", \"sha256\": "); sh39_json_text(file_metadata, d_buffer_text(hash));
            d_put(file_metadata, ", \"decoded_bytes\": "); d_put_usize(file_metadata, text.byte_length(body)); d_put(file_metadata, "}");
            d_put(file_rows, id); d_put(file_rows, "\t"); d_put(file_rows, relative); d_put(file_rows, "\t"); d_put(file_rows, virtual_path); d_put(file_rows, "\n");
            d_buffer_destroy(hash); d_buffer_destroy(value); file_index = file_index + 1;
        }
        d_put(file_metadata, "]");
        usize project_node = sh39_jfield(manifest, example, "project");
        if project_node < manifest.nodes.length && sh39_jraw(manifest, project_node) != "null" {
            text project_file = sh39_jstr(manifest, project_node);
            if !sh39_guide_allowed(manifest, files, project_file) { build.ok = false; }
            text project_path = text.concat(text.concat(text.concat("docs/sh29_examples/", folder), "/"), project_file);
            Sh39ReferenceJson project = sh39_jcreate(sh39_topics_read(root, project_path, build));
            usize modules = sh39_jfield(project, 0, "modules"); usize module_index = 0;
            while project.ok && module_index < sh39_jcount(project, modules) {
                usize members = sh39_jat(project, modules, module_index) + 1; usize member_index = 0;
                while member_index < sh39_jcount(project, members) {
                    text member = sh39_jstr(project, sh39_jat(project, members, member_index));
                    if !starts_with_ascii(member, 0, "@openc/") && !sh39_guide_allowed(manifest, files, member) { build.ok = false; }
                    member_index = member_index + 1;
                }
                module_index = module_index + 1;
            }
            build.ok = build.ok && project.ok; sh39_jdestroy(project);
        }
        usize cases = sh39_jfield(manifest, example, "cases"); usize case_index = 0;
        while build.ok && case_index < sh39_jcount(manifest, cases) {
            usize row = sh39_jat(manifest, cases, case_index); usize fixtures = sh39_jfield(manifest, row, "fixture_files"); usize fixture_index = 0;
            while fixtures < manifest.nodes.length && fixture_index < sh39_jcount(manifest, fixtures) {
                usize fixture = sh39_jat(manifest, fixtures, fixture_index); bool has_source = sh39_jfield(manifest, fixture, "source") < manifest.nodes.length;
                bool has_text = sh39_jfield(manifest, fixture, "text") < manifest.nodes.length;
                if has_source == has_text || !sh39_relative_path(sh39_jget(manifest, fixture, "path")) { build.ok = false; }
                if has_source && !sh39_guide_allowed(manifest, files, sh39_jget(manifest, fixture, "source")) { build.ok = false; }
                fixture_index = fixture_index + 1;
            }
            case_index = case_index + 1;
        }
        text readme_path = text.concat(text.concat("docs/sh29_examples/", folder), "/README.md");
        DBuffer prose = d_buffer_create(262144); d_put(prose, sh39_topics_read(root, readme_path, build));
        d_put(prose, "\n\nCanonical entry: "); d_put(prose, entry); d_put(prose, "\nMode: "); d_put(prose, sh39_jget(manifest, example, "mode"));
        d_put(prose, "\n\nExpected results (source-authored, not an execution claim):\n"); sh39_jemit(manifest, cases, prose, true, false, 0);
        sh39_topics_add(build, text.concat("example.", id), title, readme_path, "", d_buffer_text(prose), "example", false);
        d_put(index_rows, id); d_put(index_rows, "\t"); d_put(index_rows, title); d_put(index_rows, "\t"); d_put(index_rows, virtual_entry); d_put(index_rows, "\t"); d_put(index_rows, entry); d_put(index_rows, "\n");
        if index != 0 { d_put(metadata, ", "); }
        DBuffer record = d_buffer_create(1048576); sh39_jemit(manifest, example, record, false, false, 0); if record.length > 0 { record.length = record.length - 1; }
        d_put(metadata, d_buffer_text(record)); d_put(metadata, ", \"entry_relative\": "); sh39_json_text(metadata, entry);
        d_put(metadata, ", \"virtual_entry\": "); sh39_json_text(metadata, virtual_entry); d_put(metadata, ", \"files\": "); d_put(metadata, d_buffer_text(file_metadata)); d_put(metadata, ", \"execution_verified\": false}");
        d_buffer_destroy(record); d_buffer_destroy(file_metadata); d_buffer_destroy(prose); index = index + 1;
    }
    d_put(metadata, "]}\n"); sh39_topics_metadata(build, "examples", metadata); build.examples = index;
    DBuffer sorted_index = d_buffer_create(262144); DBuffer sorted_files = d_buffer_create(262144);
    sh39_topics_sort_tsv(index_rows, sorted_index); sh39_topics_sort_tsv(file_rows, sorted_files);
    sh39_topics_resource(build, "examples/index.tsv", manifest_path, sorted_index); sh39_topics_resource(build, "examples/files.tsv", manifest_path, sorted_files);
    build.ok = build.ok && manifest.ok; sh39_jdestroy(manifest); d_buffer_destroy(metadata); d_buffer_destroy(index_rows); d_buffer_destroy(file_rows); d_buffer_destroy(sorted_index); d_buffer_destroy(sorted_files);
}
