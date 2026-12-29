import system.memory;
import system.text;

struct Sh39ExampleBlocks {
    text source;
    ptr byte data;
    PackedBuffer records;
    bool ok;
}

unsafe TextSpan sh39_examples_line(text source, ref usize cursor) {
    usize start = cursor; usize length = text.byte_length(source);
    while cursor < length && byte_at_or_zero(source, cursor) != 10 { cursor = cursor + 1; }
    usize end = cursor;
    if cursor < length { cursor = cursor + 1; }
    return TextSpan{start = start, length = end - start};
}

unsafe Sh39ExampleBlocks sh39_examples_blocks(text source) {
    usize capacity = text.byte_length(source) / 4 + 1;
    Sh39ExampleBlocks blocks = Sh39ExampleBlocks{source = source, data = memory.alloc(capacity * record_stride()),
        records = PackedBuffer{length = 0, capacity = capacity}, ok = true};
    usize cursor = 0;
    while blocks.ok && cursor < text.byte_length(source) {
        TextSpan opening = sh39_examples_line(source, cursor); u8 marker = byte_at_or_zero(source, opening.start);
        if marker != 96 && marker != 126 { continue; }
        usize count = 0;
        while count < opening.length && byte_at_or_zero(source, opening.start + count) == marker { count = count + 1; }
        if count < 3 { continue; }
        usize language = opening.start + count; usize language_end = opening.start + opening.length;
        while language < language_end && is_space(byte_at_or_zero(source, language)) { language = language + 1; }
        while language_end > language && is_space(byte_at_or_zero(source, language_end - 1)) { language_end = language_end - 1; }
        usize payload = cursor; bool closed = false;
        while cursor < text.byte_length(source) {
            TextSpan closing = sh39_examples_line(source, cursor); usize end = closing.start; usize matched = 0;
            while matched < closing.length && byte_at_or_zero(source, end) == marker { end = end + 1; matched = matched + 1; }
            while end < closing.start + closing.length && (byte_at_or_zero(source, end) == 32 || byte_at_or_zero(source, end) == 9) { end = end + 1; }
            if matched == count && end == closing.start + closing.length {
                usize record = blocks.records.length;
                if record >= capacity { blocks.ok = false; break; }
                write_record_field(blocks.data, record, 0, language); write_record_field(blocks.data, record, 1, language_end - language);
                write_record_field(blocks.data, record, 2, payload); write_record_field(blocks.data, record, 3, closing.start - payload);
                write_record_field(blocks.data, record, 4, 0); blocks.records.length = record + 1; closed = true; break;
            }
        }
        blocks.ok = blocks.ok && closed;
    }
    return blocks;
}

unsafe text sh39_examples_block(ref Sh39ExampleBlocks blocks, usize index, bool language) {
    if index >= blocks.records.length { return ""; }
    usize field = 2; if language { field = 0; }
    return project_slice(blocks.source, read_record_field(blocks.data, index, field), read_record_field(blocks.data, index, field + 1));
}

unsafe bool sh39_examples_whole_block(ref Sh39ExampleBlocks blocks, text source) {
    DBuffer expected = d_buffer_create(text.byte_length(source) + 1); d_put(expected, source);
    if expected.length == 0 || *(expected.data + expected.length - 1) != cast(byte, 10) { d_put(expected, "\n"); }
    usize index = 0; bool found = false;
    while !found && index < blocks.records.length {
        if read_record_field(blocks.data, index, 4) == 0 && sh39_examples_block(blocks, index, false) == d_buffer_text(expected) {
            write_record_field(blocks.data, index, 4, 1); found = true;
        }
        index = index + 1;
    }
    d_buffer_destroy(expected); return found;
}

unsafe bool sh39_examples_json_equal(ref Sh39ReferenceJson document, usize node, text source) {
    Sh39ReferenceJson observed = sh39_jcreate(source);
    DBuffer expected = d_buffer_create(1048576); DBuffer actual = d_buffer_create(1048576);
    if observed.ok { sh39_jemit(document, node, expected, false, true, 0); sh39_jemit(observed, 0, actual, false, true, 0); }
    bool same = document.ok && observed.ok && sh39_gate_bytes_equal(expected, actual);
    sh39_jdestroy(observed); d_buffer_destroy(expected); d_buffer_destroy(actual); return same;
}

unsafe bool sh39_examples_json_block(ref Sh39ExampleBlocks blocks, ref Sh39ReferenceJson document, usize node) {
    usize index = 0; bool found = false;
    while !found && index < blocks.records.length {
        if sh39_examples_block(blocks, index, true) == "json" {
            found = sh39_examples_json_equal(document, node, sh39_examples_block(blocks, index, false));
        }
        index = index + 1;
    }
    return found;
}

unsafe bool sh39_examples_stream_contract(text section, ref Sh39ExampleBlocks blocks, text label, text expected) {
    text prefix = text.concat(label, ":"); usize start = native_find(section, prefix);
    if start >= text.byte_length(section) { return false; }
    start = start + text.byte_length(prefix);
    if expected == "" { return starts_with_ascii(section, start, " empty."); }
    if byte_at_or_zero(section, start) != 10 { return false; }
    usize index = 0;
    while index < blocks.records.length {
        usize payload = read_record_field(blocks.data, index, 2);
        if payload > start {
            DBuffer required = d_buffer_create(text.byte_length(expected) + 1); d_put(required, expected);
            if required.length == 0 || *(required.data + required.length - 1) != cast(byte, 10) { d_put(required, "\n"); }
            bool same = sh39_examples_block(blocks, index, false) == d_buffer_text(required); d_buffer_destroy(required); return same;
        }
        index = index + 1;
    }
    return false;
}

unsafe bool sh39_examples_case_contract(text section, ref Sh39ReferenceJson manifest, usize example, usize entry) {
    usize start = native_find(section, "Arguments: `");
    if start >= text.byte_length(section) { return false; }
    start = start + 12; usize end = start;
    while end < text.byte_length(section) && byte_at_or_zero(section, end) != 96 { end = end + 1; }
    usize args = sh39_jfield(manifest, entry, "args");
    if args == manifest.nodes.length { args = sh39_jfield(manifest, example, "args"); }
    bool arguments = false;
    if args == manifest.nodes.length { arguments = project_slice(section, start, end - start) == "[]"; }
    else { arguments = sh39_examples_json_equal(manifest, args, project_slice(section, start, end - start)); }
    bool ok = arguments && starts_with_ascii(section, end, "`. Exit: `"); start = end + 10; end = start;
    while end < text.byte_length(section) && byte_at_or_zero(section, end) != 96 { end = end + 1; }
    ok = ok && project_slice(section, start, end - start) == sh39_jraw(manifest, sh39_jfield(manifest, entry, "expected_exit")) && starts_with_ascii(section, end, "`.");
    Sh39ExampleBlocks blocks = sh39_examples_blocks(section); ok = ok && blocks.ok &&
        sh39_examples_stream_contract(section, blocks, "Standard output", sh39_jget(manifest, entry, "expected_stdout")) &&
        sh39_examples_stream_contract(section, blocks, "Standard error", sh39_jget(manifest, entry, "expected_stderr"));
    usize index = 0;
    while index < 3 {
        text key = "stdin"; if index == 1 { key = "fixture_files"; } if index == 2 { key = "expected_files"; }
        usize node = sh39_jfield(manifest, entry, key);
        if node < manifest.nodes.length && (index == 0 || sh39_jcount(manifest, node) > 0) { ok = sh39_examples_json_block(blocks, manifest, node) && ok; }
        index = index + 1;
    }
    usize absent = sh39_jfield(manifest, entry, "absent_files");
    if absent < manifest.nodes.length && sh39_jcount(manifest, absent) > 0 {
        usize offset = native_find(section, "Files that must stay absent: `");
        if offset >= text.byte_length(section) { ok = false; }
        else {
            offset = offset + 30; usize finish = offset;
            while finish < text.byte_length(section) && byte_at_or_zero(section, finish) != 96 { finish = finish + 1; }
            ok = sh39_examples_json_equal(manifest, absent, project_slice(section, offset, finish - offset)) && ok;
        }
    }
    memory.free(blocks.data); return ok && manifest.ok;
}

unsafe bool sh39_examples_expected_cases(text source, text identifier, ref Sh39ReferenceJson manifest, usize example) {
    usize cases = sh39_jfield(manifest, example, "cases"); usize index = 0; bool ok = true;
    Sh39ReferenceGateNames ids = sh39_gate_names_create();
    while ok && index < sh39_jcount(manifest, cases) {
        usize entry = sh39_jat(manifest, cases, index); text id = sh39_jget(manifest, entry, "id");
        ok = sh39_examples_id(id) && sh39_gate_name_find(ids, id) == ids.records.length && sh39_gate_name_add(ids, id);
        text heading = text.concat(text.concat(text.concat("**", identifier), "/"), text.concat(id, "**"));
        usize cursor = 0; usize matches = 0;
        while ok && cursor < text.byte_length(source) {
            TextSpan line = sh39_examples_line(source, cursor);
            if project_slice(source, line.start, line.length) != heading { continue; }
            usize start = cursor; usize end = text.byte_length(source); usize probe = cursor;
            while probe < text.byte_length(source) {
                TextSpan next = sh39_examples_line(source, probe);
                if next.length >= 4 && starts_with_ascii(source, next.start, "**") && starts_with_ascii(source, next.start + next.length - 2, "**") {
                    end = next.start; break;
                }
            }
            ok = sh39_examples_case_contract(project_slice(source, start, end - start), manifest, example, entry);
            matches = matches + 1;
        }
        ok = ok && matches > 0; index = index + 1;
    }
    sh39_gate_names_destroy(ids); return ok && manifest.ok;
}

unsafe bool sh39_examples_row_identity(ref Sh39ReferenceJson document, usize row, text name, text expected) {
    return sh39_jfield(document, row, name) < document.nodes.length && sh39_jget(document, row, name) == expected;
}

unsafe bool sh39_examples_provenance_row(ref Sh39ReferenceJson provenance, text document, text identifier, text relative, text source_hash,
    ref Sh39ReferenceGateNames used, bool inclusion, ref Sh39ReferenceJson manifest, usize example, text manifest_sha) {
    text section = "cases"; if inclusion { section = "inclusions"; }
    usize rows = sh39_jfield(provenance, 0, section); usize index = 0; usize matches = 0; bool ok = true;
    while index < sh39_jcount(provenance, rows) {
        usize row = sh39_jat(provenance, rows, index);
        if sh39_examples_row_identity(provenance, row, "document", document) && sh39_examples_row_identity(provenance, row, "example_id", identifier) &&
            (!inclusion || sh39_examples_row_identity(provenance, row, "path", relative)) {
            DBuffer key = d_buffer_create(64); d_put_usize(key, index);
            ok = sh39_gate_name_find(used, d_buffer_text(key)) == used.records.length && sh39_gate_name_add(used, d_buffer_text(key)) && ok;
            d_buffer_destroy(key); matches = matches + 1;
            if inclusion { ok = sh39_examples_row_identity(provenance, row, "sha256", source_hash) && ok; }
            else {
                ok = sh39_examples_row_identity(provenance, row, "manifest_sha256", manifest_sha) && ok;
                usize ids = sh39_jfield(provenance, row, "case_ids"); usize hashes = sh39_jfield(provenance, row, "case_sha256");
                usize cases = sh39_jfield(manifest, example, "cases"); usize case_index = 0;
                ok = sh39_jkind(provenance, ids, 2) && sh39_jkind(provenance, hashes, 1) && sh39_jcount(provenance, ids) == sh39_jcount(manifest, cases) && sh39_jcount(provenance, hashes) == sh39_jcount(manifest, cases) && ok;
                while case_index < sh39_jcount(manifest, cases) {
                    usize entry = sh39_jat(manifest, cases, case_index); text case_id = sh39_jget(manifest, entry, "id");
                    DBuffer canonical = d_buffer_create(1048576); sh39_jemit(manifest, entry, canonical, true, true, 0); d_put(canonical, "\n");
                    DBuffer digest = d_buffer_create(64); sh39_sha_text(d_buffer_text(canonical), digest);
                    ok = sh39_jstr(provenance, sh39_jat(provenance, ids, case_index)) == case_id &&
                        sh39_jget(provenance, hashes, case_id) == d_buffer_text(digest) && canonical.ok && digest.ok && ok;
                    d_buffer_destroy(canonical); d_buffer_destroy(digest); case_index = case_index + 1;
                }
            }
        }
        index = index + 1;
    }
    return ok && matches == 1 && provenance.ok && manifest.ok;
}

unsafe bool sh39_reference_examples_guides(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson manifest) {
    bool ok = sh39_gate_bind(gate, "docs/reference/sh30_guides.json");
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, "docs/reference/sh30_guides.json"), 4194304);
    Sh39ReferenceJson provenance = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    usize order = sh39_jfield(provenance, 0, "reference_first"); usize outputs = sh39_jfield(provenance, 0, "outputs");
    ok = ok && provenance.ok && sh39_jget(provenance, 0, "schema") == "openc.sh30.guides.v1" && sh39_jcount(provenance, order) == 2 &&
        sh39_jstr(provenance, sh39_jat(provenance, order, 0)) == "reference" && sh39_jstr(provenance, sh39_jat(provenance, order, 1)) == "practical-guide" &&
        sh39_jcount(provenance, outputs) == 3 && sh39_examples_publication_rows(gate, provenance, "inputs", true) && sh39_examples_publication_rows(gate, provenance, "outputs", false);
    Sh39ReferenceGateNames used_inclusions = sh39_gate_names_create(); Sh39ReferenceGateNames used_cases = sh39_gate_names_create();
    Sh39ReferenceGateNames practical_paths = sh39_gate_names_create(); Sh39ReferenceGateNames other_paths = sh39_gate_names_create();
    Sh39ReferenceGateNames inputs = sh39_gate_names_create(); usize rows = sh39_jfield(provenance, 0, "inputs"); usize index = 0;
    while index < sh39_jcount(provenance, rows) {
        ok = sh39_gate_name_add(inputs, sh39_jget(provenance, sh39_jat(provenance, rows, index), "path")) && ok; index = index + 1;
    }
    ok = sh39_gate_name_find(inputs, "docs/sh29_examples/manifest.json") < inputs.records.length && ok;
    DBuffer manifest_hash = d_buffer_create(64); sh39_sha_text(d_buffer_text(manifest.source), manifest_hash);
    usize examples = sh39_jfield(manifest, 0, "examples"); usize document_index = 0;
    while ok && document_index < 3 {
        text name = "PRACTICAL_GUIDE"; if document_index == 1 { name = "FOUNDATIONS"; } if document_index == 2 { name = "ENGINEERING_PRACTICES"; }
        text document = text.concat(text.concat("docs/", name), ".md"); text origin = text.concat(text.concat("docs/sh30/authoring/", name), ".md.in");
        ok = sh39_gate_bind(gate, origin) && sh39_gate_name_find(inputs, origin) < inputs.records.length;
        DBuffer authored = sh39_gate_read(sh39_reference_path(gate.root, origin), 4194304); DBuffer template = d_buffer_create(authored.length + 1);
        ok = ok && authored.ok && sh39_ref_normalize(authored, template); d_buffer_destroy(authored);
        DBuffer rendered = sh39_gate_read(sh39_reference_path(gate.root, document), 4194304);
        bool bom = byte_at_or_zero(d_buffer_text(rendered), 0) == 239 && byte_at_or_zero(d_buffer_text(rendered), 1) == 187 && byte_at_or_zero(d_buffer_text(rendered), 2) == 191;
        ok = ok && rendered.ok && native_find(d_buffer_text(rendered), "\r") >= rendered.length && !bom;
        Sh39ExampleBlocks blocks = sh39_examples_blocks(d_buffer_text(rendered)); ok = ok && blocks.ok;
        Sh39ReferenceGateNames included_ids = sh39_gate_names_create(); Sh39ReferenceGateNames cased_ids = sh39_gate_names_create();
        usize cursor = 0; usize shared = 0;
        while ok && cursor < template.length {
            if !starts_with_ascii(d_buffer_text(template), cursor, "{{") {
                if starts_with_ascii(d_buffer_text(template), cursor, "}}") { ok = false; }
                cursor = cursor + 1; continue;
            }
            usize end = cursor + 2;
            while end < template.length && !starts_with_ascii(d_buffer_text(template), end, "}}") && byte_at_or_zero(d_buffer_text(template), end) != 10 { end = end + 1; }
            if end >= template.length || !starts_with_ascii(d_buffer_text(template), end, "}}") { ok = false; break; }
            text token = project_slice(d_buffer_text(template), cursor + 2, end - cursor - 2); bool inclusion = starts_with_ascii(token, 0, "example:");
            usize prefix = 6; if inclusion { prefix = 8; }
            if !inclusion && !starts_with_ascii(token, 0, "cases:") { ok = false; break; }
            usize slash = prefix; while slash < text.byte_length(token) && byte_at_or_zero(token, slash) != 47 { slash = slash + 1; }
            text identifier = project_slice(token, prefix, slash - prefix); usize example = sh39_guide_example(manifest, examples, identifier);
            if example == manifest.nodes.length || !sh39_examples_id(identifier) { ok = false; break; }
            if inclusion {
                text relative = project_slice(token, slash + 1, text.byte_length(token) - slash - 1); usize files = sh39_jfield(manifest, example, "resource_files");
                text logical = sh39_reference_path(text.concat("docs/sh29_examples/", sh39_jget(manifest, example, "directory")), relative);
                ok = slash < text.byte_length(token) && sh39_relative_path(relative) && sh39_guide_allowed(manifest, files, relative) &&
                    sh39_gate_name_find(inputs, logical) < inputs.records.length && sh39_gate_bind(gate, logical) && sh39_gate_name_add(included_ids, identifier);
                DBuffer source_raw = sh39_gate_read(sh39_reference_path(gate.root, logical), 4194304); DBuffer source = d_buffer_create(source_raw.length + 1);
                ok = ok && source_raw.ok && sh39_ref_normalize(source_raw, source) && sh39_examples_whole_block(blocks, d_buffer_text(source));
                DBuffer digest = d_buffer_create(64); sh39_sha_text(d_buffer_text(source), digest);
                ok = sh39_examples_provenance_row(provenance, document, identifier, logical, d_buffer_text(digest), used_inclusions, true, manifest, example, d_buffer_text(manifest_hash)) && ok;
                if document_index == 0 { ok = sh39_gate_name_add(practical_paths, logical) && ok; }
                else { ok = sh39_gate_name_add(other_paths, logical) && ok; if sh39_gate_name_find(practical_paths, logical) < practical_paths.records.length { shared = shared + 1; } }
                d_buffer_destroy(source_raw); d_buffer_destroy(source); d_buffer_destroy(digest);
            } else {
                ok = slash == text.byte_length(token) && sh39_gate_name_add(cased_ids, identifier) && sh39_examples_expected_cases(d_buffer_text(rendered), identifier, manifest, example) &&
                    sh39_examples_provenance_row(provenance, document, identifier, "", "", used_cases, false, manifest, example, d_buffer_text(manifest_hash));
            }
            cursor = end + 2;
        }
        if document_index == 0 { ok = ok && included_ids.records.length == 15 && cased_ids.records.length == 15; }
        else { ok = ok && shared > 0; }
        sh39_gate_assert(gate, text.concat(name, ":whole-fenced-files-and-independent-result-contracts"), ok);
        sh39_gate_names_destroy(included_ids); sh39_gate_names_destroy(cased_ids); memory.free(blocks.data);
        d_buffer_destroy(template); d_buffer_destroy(rendered); document_index = document_index + 1;
    }
    usize shared_paths = sh39_jfield(provenance, 0, "shared_source_paths"); index = 0; usize matches = 0;
    Sh39ReferenceGateNames shared_seen = sh39_gate_names_create();
    while index < practical_paths.records.length {
        text relative = sh39_gate_name(practical_paths, index);
        if sh39_gate_name_find(other_paths, relative) < other_paths.records.length { matches = matches + 1; }
        index = index + 1;
    }
    index = 0;
    while ok && index < sh39_jcount(provenance, shared_paths) {
        text relative = sh39_jstr(provenance, sh39_jat(provenance, shared_paths, index));
        ok = sh39_gate_name_find(practical_paths, relative) < practical_paths.records.length && sh39_gate_name_find(other_paths, relative) < other_paths.records.length &&
            sh39_gate_name_find(shared_seen, relative) == shared_seen.records.length && sh39_gate_name_add(shared_seen, relative); index = index + 1;
    }
    ok = ok && matches > 0 && matches == sh39_jcount(provenance, shared_paths) &&
        used_inclusions.records.length == sh39_jcount(provenance, sh39_jfield(provenance, 0, "inclusions")) &&
        used_cases.records.length == sh39_jcount(provenance, sh39_jfield(provenance, 0, "cases"));
    index = 0;
    while index < sh39_jcount(manifest, examples) {
        usize example = sh39_jat(manifest, examples, index); usize files = sh39_jfield(manifest, example, "resource_files"); usize file_index = 0;
        while file_index < sh39_jcount(manifest, files) {
            text logical = sh39_reference_path(text.concat("docs/sh29_examples/", sh39_jget(manifest, example, "directory")), sh39_jstr(manifest, sh39_jat(manifest, files, file_index)));
            ok = sh39_gate_name_find(inputs, logical) < inputs.records.length && ok; file_index = file_index + 1;
        }
        index = index + 1;
    }
    sh39_gate_names_destroy(inputs); sh39_gate_names_destroy(used_inclusions); sh39_gate_names_destroy(used_cases);
    sh39_gate_names_destroy(practical_paths); sh39_gate_names_destroy(other_paths); sh39_gate_names_destroy(shared_seen);
    d_buffer_destroy(manifest_hash); sh39_jdestroy(provenance); return ok && manifest.ok;
}
