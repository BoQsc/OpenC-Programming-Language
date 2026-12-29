import system.io;
import system.memory;
import system.text;

unsafe usize sh39_ref_lookup(ref Sh39ReferenceOutputs values, text path) {
    usize index = 0;
    while index < values.records.length {
        if text.from_utf8(values.paths.data + read_record_field(values.data, index, 0), read_record_field(values.data, index, 1)) == path { return index; }
        index = index + 1;
    }
    return values.records.length;
}

unsafe text sh39_ref_value(ref Sh39ReferenceOutputs values, usize index) {
    if index >= values.records.length { values.bytes.ok = false; return ""; }
    return text.from_utf8(values.bytes.data + read_record_field(values.data, index, 2), read_record_field(values.data, index, 3));
}

unsafe text sh39_guide_read(text root, text path, ref Sh39ReferenceOutputs inputs) {
    usize existing = sh39_ref_lookup(inputs, path);
    if existing < inputs.records.length { return sh39_ref_value(inputs, existing); }
    DBuffer value = d_buffer_create(4194304);
    bool ok = sh39_ref_read_lf(root, path, 4194303, value);
    if ok { ok = sh39_ref_add(inputs, path, value); }
    d_buffer_destroy(value);
    if !ok { inputs.bytes.ok = false; return ""; }
    return sh39_ref_value(inputs, inputs.records.length - 1);
}

unsafe void sh39_guide_fence(ref DBuffer output, text value, text language) {
    usize maximum = 2; usize run = 0; usize cursor = 0;
    while cursor < text.byte_length(value) {
        if byte_at_or_zero(value, cursor) == 96 { run = run + 1; } else { run = 0; }
        if run > maximum { maximum = run; }
        cursor = cursor + 1;
    }
    cursor = 0; while cursor <= maximum { d_put_byte(output, 96); cursor = cursor + 1; }
    d_put(output, language); d_put(output, "\n"); d_put(output, value);
    if text.byte_length(value) == 0 || byte_at_or_zero(value, text.byte_length(value) - 1) != 10 { d_put(output, "\n"); }
    cursor = 0; while cursor <= maximum { d_put_byte(output, 96); cursor = cursor + 1; }
}

unsafe bool sh39_guide_allowed(ref Sh39ReferenceJson manifest, usize files, text name) {
    usize index = 0;
    while index < sh39_jcount(manifest, files) {
        if sh39_jstr(manifest, sh39_jat(manifest, files, index)) == name { return true; }
        index = index + 1;
    }
    return false;
}

unsafe usize sh39_guide_example(ref Sh39ReferenceJson manifest, usize examples, text id) {
    usize index = 0; usize found = manifest.nodes.length;
    while index < sh39_jcount(manifest, examples) {
        usize entry = sh39_jat(manifest, examples, index);
        if sh39_jget(manifest, entry, "id") == id {
            if found < manifest.nodes.length { manifest.ok = false; }
            found = entry;
        }
        index = index + 1;
    }
    if found == manifest.nodes.length { manifest.ok = false; }
    return found;
}

unsafe void sh39_guide_case_body(ref Sh39ReferenceJson manifest, usize example, usize entry, text identifier, ref DBuffer output) {
    d_put(output, "\n\n**"); d_put(output, identifier); d_put(output, "/"); d_put(output, sh39_jget(manifest, entry, "id"));
    d_put(output, "**\n\nArguments: `");
    usize args = sh39_jfield(manifest, entry, "args");
    if args == manifest.nodes.length { args = sh39_jfield(manifest, example, "args"); }
    if args == manifest.nodes.length { d_put(output, "[]"); } else { sh39_jemit(manifest, args, output, false, false, 0); }
    d_put(output, "`. Exit: `"); d_put(output, sh39_jraw(manifest, sh39_jfield(manifest, entry, "expected_exit"))); d_put(output, "`.");
    usize section = 0;
    while section < 6 {
        text key = "fixture_files"; text label = "Input fixtures";
        if section == 1 { key = "stdin"; label = "Standard input"; }
        if section == 2 { key = "expected_stdout"; label = "Standard output"; }
        if section == 3 { key = "expected_stderr"; label = "Standard error"; }
        if section == 4 { key = "expected_files"; label = "Expected output files"; }
        if section == 5 { key = "absent_files"; label = "Files that must stay absent"; }
        usize value = sh39_jfield(manifest, entry, key);
        bool present = value < manifest.nodes.length;
        if section == 0 || section == 4 || section == 5 { present = present && sh39_jcount(manifest, value) != 0; }
        if section == 2 || section == 3 { present = true; }
        if present {
            d_put(output, "\n\n"); d_put(output, label);
            if section == 2 || section == 3 {
                text text_value = "";
                if value < manifest.nodes.length { text_value = sh39_jstr(manifest, value); }
                if text_value == "" { d_put(output, ": empty."); }
                else { d_put(output, ":\n"); sh39_guide_fence(output, text_value, "text"); }
            } else {
                DBuffer json = d_buffer_create(1048576);
                sh39_jemit(manifest, value, json, section != 1 && section != 5, false, 0);
                if section == 5 { d_put(output, ": `"); d_put(output, d_buffer_text(json)); d_put(output, "`."); }
                else { d_put(output, ":\n"); sh39_guide_fence(output, d_buffer_text(json), "json"); }
                d_buffer_destroy(json);
            }
        }
        section = section + 1;
    }
}

unsafe bool sh39_reference_guides(text root, ref Sh39ReferenceOutputs outputs) {
    Sh39ReferenceOutputs inputs = sh39_ref_outputs();
    text raw_manifest = sh39_guide_read(root, "docs/sh29_examples/manifest.json", inputs);
    Sh39ReferenceJson manifest = sh39_jcreate(raw_manifest);
    bool ok = inputs.bytes.ok && manifest.ok && sh39_jget(manifest, 0, "schema") == "openc.sh29.examples.v1";
    usize examples = sh39_jfield(manifest, 0, "examples"); usize example_index = 0; usize case_total = 0;
    while ok && example_index < sh39_jcount(manifest, examples) {
        usize example = sh39_jat(manifest, examples, example_index);
        text identifier = sh39_jget(manifest, example, "id");
        if identifier == "" || sh39_guide_example(manifest, examples, identifier) != example { ok = false; break; }
        text folder = sh39_jget(manifest, example, "directory");
        usize files = sh39_jfield(manifest, example, "resource_files");
        ok = sh39_relative_path(folder) && sh39_guide_allowed(manifest, files, sh39_jget(manifest, example, "source"));
        usize file_index = 0;
        while ok && file_index < sh39_jcount(manifest, files) {
            text filename = sh39_jstr(manifest, sh39_jat(manifest, files, file_index));
            DBuffer path = d_buffer_create(4096); d_put(path, "docs/sh29_examples/"); d_put(path, folder); d_put(path, "/"); d_put(path, filename);
            sh39_guide_read(root, d_buffer_text(path), inputs); d_buffer_destroy(path);
            usize previous = 0;
            while previous < file_index {
                if sh39_jstr(manifest, sh39_jat(manifest, files, previous)) == filename { ok = false; }
                previous = previous + 1;
            }
            file_index = file_index + 1;
        }
        usize cases = sh39_jfield(manifest, example, "cases");
        if sh39_jcount(manifest, cases) == 0 { ok = false; }
        usize case_index = 0;
        while ok && case_index < sh39_jcount(manifest, cases) {
            usize entry = sh39_jat(manifest, cases, case_index);
            text id = sh39_jget(manifest, entry, "id");
            if id == "" || sh39_jfield(manifest, entry, "expected_stdout") == manifest.nodes.length ||
                sh39_jfield(manifest, entry, "expected_exit") == manifest.nodes.length { ok = false; }
            usize previous = 0;
            while previous < case_index {
                if sh39_jget(manifest, sh39_jat(manifest, cases, previous), "id") == id { ok = false; }
                previous = previous + 1;
            }
            usize fixture_key = sh39_jfield(manifest, entry, "fixture_files"); usize fixture_index = 0;
            while fixture_key < manifest.nodes.length && fixture_index < sh39_jcount(manifest, fixture_key) {
                usize fixture = sh39_jat(manifest, fixture_key, fixture_index);
                bool has_source = sh39_jfield(manifest, fixture, "source") < manifest.nodes.length;
                bool has_text = sh39_jfield(manifest, fixture, "text") < manifest.nodes.length;
                if !sh39_relative_path(sh39_jget(manifest, fixture, "path")) || has_source == has_text { ok = false; }
                if has_source && !sh39_guide_allowed(manifest, files, sh39_jget(manifest, fixture, "source")) { ok = false; }
                fixture_index = fixture_index + 1;
            }
            case_total = case_total + 1; case_index = case_index + 1;
        }
        example_index = example_index + 1;
    }
    DBuffer inclusions = d_buffer_create(4194304); DBuffer case_records = d_buffer_create(4194304);
    DBuffer manifest_sha = d_buffer_create(64); sh39_sha_text(raw_manifest, manifest_sha);
    ptr byte included = memory.alloc((sh39_jcount(manifest, examples) + 1) * 8);
    ptr byte cased = memory.alloc((sh39_jcount(manifest, examples) + 1) * 8);
    example_index = 0;
    while example_index < sh39_jcount(manifest, examples) { write_usize(included, example_index * 8, 0); write_usize(cased, example_index * 8, 0); example_index = example_index + 1; }
    usize document_index = 0; usize inclusion_count = 0; usize case_record_count = 0;
    while ok && document_index < 3 {
        text name = "PRACTICAL_GUIDE"; if document_index == 1 { name = "FOUNDATIONS"; } if document_index == 2 { name = "ENGINEERING_PRACTICES"; }
        DBuffer origin = d_buffer_create(512); d_put(origin, "docs/sh30/authoring/"); d_put(origin, name); d_put(origin, ".md.in");
        text template = sh39_guide_read(root, d_buffer_text(origin), inputs);
        DBuffer path = d_buffer_create(512); d_put(path, "docs/"); d_put(path, name); d_put(path, ".md");
        DBuffer rendered = d_buffer_create(4194304);
        d_put(rendered, "<!-- Generated by openc tool reference --phase=guides; edit "); d_put(rendered, d_buffer_text(origin)); d_put(rendered, ". -->\n");
        usize cursor = 0; usize length = text.byte_length(template); usize source_count = 0; usize cases_count = 0;
        while ok && cursor < length {
            if !starts_with_ascii(template, cursor, "{{") {
                if starts_with_ascii(template, cursor, "}}") { ok = false; break; }
                d_put_byte(rendered, byte_at_or_zero(template, cursor)); cursor = cursor + 1; continue;
            }
            usize end = cursor + 2;
            while end < length && !starts_with_ascii(template, end, "}}") && byte_at_or_zero(template, end) != 10 { end = end + 1; }
            if end >= length || !starts_with_ascii(template, end, "}}") { ok = false; break; }
            DBuffer token = d_buffer_create(end - cursor + 1); d_put_slice(token, template, cursor + 2, end - cursor - 2);
            bool source_include = starts_with_ascii(d_buffer_text(token), 0, "example:");
            usize prefix = 6; if source_include { prefix = 8; }
            if !source_include && !starts_with_ascii(d_buffer_text(token), 0, "cases:") { ok = false; d_buffer_destroy(token); break; }
            usize slash = prefix;
            while slash < token.length && *(token.data + slash) != cast(byte, 47) { slash = slash + 1; }
            text identifier = text.from_utf8(token.data + prefix, slash - prefix);
            usize example = sh39_guide_example(manifest, examples, identifier);
            text folder = sh39_jget(manifest, example, "directory");
            usize ordinal = 0; while ordinal < sh39_jcount(manifest, examples) && sh39_jat(manifest, examples, ordinal) != example { ordinal = ordinal + 1; }
            if !manifest.ok || ordinal >= sh39_jcount(manifest, examples) { ok = false; d_buffer_destroy(token); break; }
            if source_include {
                if slash >= token.length { ok = false; d_buffer_destroy(token); break; }
                text relative = text.from_utf8(token.data + slash + 1, token.length - slash - 1);
                usize files = sh39_jfield(manifest, example, "resource_files");
                if !sh39_relative_path(relative) || !sh39_guide_allowed(manifest, files, relative) { ok = false; d_buffer_destroy(token); break; }
                DBuffer canonical = d_buffer_create(4096); d_put(canonical, "docs/sh29_examples/"); d_put(canonical, folder); d_put(canonical, "/"); d_put(canonical, relative);
                text data = sh39_guide_read(root, d_buffer_text(canonical), inputs);
                usize input_record = sh39_ref_lookup(inputs, d_buffer_text(canonical));
                if input_record < inputs.records.length {
                    write_record_field(inputs.data, input_record, 4,
                        read_record_field(inputs.data, input_record, 4) | (cast(usize, 1) << document_index));
                }
                DBuffer hash = d_buffer_create(64); sh39_sha_text(data, hash);
                if inclusion_count != 0 { d_put(inclusions, ",\n"); }
                d_put(inclusions, "{\"document\": "); sh39_json_text(inclusions, d_buffer_text(path));
                d_put(inclusions, ", \"example_id\": "); sh39_json_text(inclusions, identifier);
                d_put(inclusions, ", \"path\": "); sh39_json_text(inclusions, d_buffer_text(canonical));
                d_put(inclusions, ", \"relative_path\": "); sh39_json_text(inclusions, relative);
                d_put(inclusions, ", \"sha256\": "); sh39_json_text(inclusions, d_buffer_text(hash)); d_put(inclusions, "}");
                d_put(rendered, "[Canonical source: "); d_put_raw(rendered, token.data + prefix, token.length - prefix);
                d_put(rendered, "](sh29_examples/"); d_put(rendered, folder); d_put(rendered, "/"); d_put(rendered, relative); d_put(rendered, ")\n\n");
                text language = "text";
                if cli_release_has_suffix(relative, ".p") { language = "openc"; }
                if cli_release_has_suffix(relative, ".json") { language = "json"; }
                sh39_guide_fence(rendered, data, language);
                write_usize(included, ordinal * 8, read_usize(included, ordinal * 8) | (cast(usize, 1) << document_index));
                source_count = source_count + 1; inclusion_count = inclusion_count + 1;
                d_buffer_destroy(canonical); d_buffer_destroy(hash);
            } else {
                if slash != token.length { ok = false; d_buffer_destroy(token); break; }
                usize cases = sh39_jfield(manifest, example, "cases");
                if case_record_count != 0 { d_put(case_records, ",\n"); }
                d_put(case_records, "{\"document\": "); sh39_json_text(case_records, d_buffer_text(path));
                d_put(case_records, ", \"example_id\": "); sh39_json_text(case_records, identifier);
                d_put(case_records, ", \"manifest_sha256\": "); sh39_json_text(case_records, d_buffer_text(manifest_sha));
                d_put(case_records, ", \"case_ids\": ["); usize case_index = 0;
                while case_index < sh39_jcount(manifest, cases) {
                    if case_index != 0 { d_put(case_records, ", "); }
                    sh39_json_text(case_records, sh39_jget(manifest, sh39_jat(manifest, cases, case_index), "id")); case_index = case_index + 1;
                }
                d_put(case_records, "], \"case_sha256\": {"); case_index = 0;
                d_put(rendered, "Expected cases from the shared example manifest (execution is verified separately).");
                while case_index < sh39_jcount(manifest, cases) {
                    usize entry = sh39_jat(manifest, cases, case_index);
                    DBuffer encoded = d_buffer_create(1048576); sh39_jemit(manifest, entry, encoded, true, true, 0); d_put(encoded, "\n");
                    DBuffer hash = d_buffer_create(64); winmd_sha256_hex(encoded.data, encoded.length, hash);
                    if case_index != 0 { d_put(case_records, ", "); }
                    sh39_json_text(case_records, sh39_jget(manifest, entry, "id")); d_put(case_records, ": "); sh39_json_text(case_records, d_buffer_text(hash));
                    sh39_guide_case_body(manifest, example, entry, identifier, rendered);
                    d_buffer_destroy(hash); d_buffer_destroy(encoded); case_index = case_index + 1;
                }
                d_put(case_records, "}}");
                write_usize(cased, ordinal * 8, read_usize(cased, ordinal * 8) | (cast(usize, 1) << document_index));
                cases_count = cases_count + 1; case_record_count = case_record_count + 1;
            }
            d_buffer_destroy(token); cursor = end + 2;
        }
        sh39_ref_trim(rendered); d_put(rendered, "\n");
        ok = ok && source_count != 0 && cases_count != 0 && sh39_ref_add(outputs, d_buffer_text(path), rendered);
        d_buffer_destroy(origin); d_buffer_destroy(path); d_buffer_destroy(rendered); document_index = document_index + 1;
    }
    example_index = 0;
    while example_index < sh39_jcount(manifest, examples) {
        if (read_usize(included, example_index * 8) & 1) == 0 || (read_usize(cased, example_index * 8) & 1) == 0 {
            io.error("reference: practical guide omitted a canonical example/case inclusion\n"); ok = false;
        }
        example_index = example_index + 1;
    }
    DBuffer provenance = d_buffer_create(8388608);
    d_put(provenance, "{\"schema\": \"openc.sh30.guides.v1\", \"producer\": \"openc tool reference --phase=guides\", \"normalization\": \"UTF-8 without BOM; LF\", \"reference_first\": [\"reference\", \"practical-guide\"], \"inputs\": [\n");
    usize input_index = 0;
    while input_index < inputs.records.length {
        if input_index != 0 { d_put(provenance, ",\n"); }
        text name = text.from_utf8(inputs.paths.data + read_record_field(inputs.data, input_index, 0), read_record_field(inputs.data, input_index, 1));
        text data = sh39_ref_value(inputs, input_index); DBuffer hash = d_buffer_create(64); sh39_sha_text(data, hash);
        d_put(provenance, "{\"path\": "); sh39_json_text(provenance, name); d_put(provenance, ", \"bytes\": "); d_put_usize(provenance, text.byte_length(data));
        d_put(provenance, ", \"sha256\": "); sh39_json_text(provenance, d_buffer_text(hash)); d_put(provenance, "}");
        d_buffer_destroy(hash); input_index = input_index + 1;
    }
    d_put(provenance, "], \"outputs\": ["); usize output_index = 0;
    while output_index < outputs.records.length {
        if output_index != 0 { d_put(provenance, ", "); }
        text name = text.from_utf8(outputs.paths.data + read_record_field(outputs.data, output_index, 0), read_record_field(outputs.data, output_index, 1));
        text data = sh39_ref_value(outputs, output_index); DBuffer hash = d_buffer_create(64); sh39_sha_text(data, hash);
        d_put(provenance, "{\"path\": "); sh39_json_text(provenance, name); d_put(provenance, ", \"bytes\": "); d_put_usize(provenance, text.byte_length(data));
        d_put(provenance, ", \"sha256\": "); sh39_json_text(provenance, d_buffer_text(hash)); d_put(provenance, "}");
        d_buffer_destroy(hash); output_index = output_index + 1;
    }
    d_put(provenance, "], \"inclusions\": ["); d_put(provenance, d_buffer_text(inclusions));
    d_put(provenance, "], \"cases\": ["); d_put(provenance, d_buffer_text(case_records));
    d_put(provenance, "], \"example_count\": "); d_put_usize(provenance, sh39_jcount(manifest, examples));
    d_put(provenance, ", \"example_case_count\": "); d_put_usize(provenance, case_total);
    d_put(provenance, ", \"shared_source_paths\": [");
    input_index = 0; usize shared = 0;
    while input_index < inputs.records.length {
        usize flags = read_record_field(inputs.data, input_index, 4);
        if (flags & 1) != 0 && (flags & 6) != 0 {
            if shared != 0 { d_put(provenance, ", "); }
            sh39_json_text(provenance, text.from_utf8(inputs.paths.data + read_record_field(inputs.data, input_index, 0), read_record_field(inputs.data, input_index, 1)));
            shared = shared + 1;
        }
        input_index = input_index + 1;
    }
    d_put(provenance, "], \"execution_verified\": false}\n");
    ok = ok && shared != 0;
    ok = ok && inputs.bytes.ok && manifest.ok && inclusions.ok && case_records.ok && sh39_ref_add(outputs, "docs/reference/sh30_guides.json", provenance);
    d_buffer_destroy(provenance); d_buffer_destroy(manifest_sha); d_buffer_destroy(inclusions); d_buffer_destroy(case_records);
    memory.free(included); memory.free(cased); sh39_jdestroy(manifest); sh39_ref_outputs_destroy(inputs);
    if !ok { io.error("reference: invalid SH30 guide inclusion or authoritative example fixture\n"); }
    return ok;
}
