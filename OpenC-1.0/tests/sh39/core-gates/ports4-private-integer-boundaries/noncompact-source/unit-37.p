import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

struct Sh39ReferenceOutputs {
    DBuffer paths;
    DBuffer bytes;
    ptr byte data;
    PackedBuffer records;
}

unsafe Sh39ReferenceOutputs sh39_ref_outputs() {
    return Sh39ReferenceOutputs{paths = d_buffer_create(1048576), bytes = d_buffer_create(33554432),
        data = memory.alloc(16384 * record_stride()), records = PackedBuffer{length = 0, capacity = 16384}};
}

unsafe void sh39_ref_outputs_destroy(ref Sh39ReferenceOutputs outputs) {
    d_buffer_destroy(outputs.paths); d_buffer_destroy(outputs.bytes); memory.free(outputs.data);
}

unsafe bool sh39_ref_add(ref Sh39ReferenceOutputs outputs, text relative, ref DBuffer value) {
    if !sh39_relative_path(relative) || !value.ok || outputs.records.length >= outputs.records.capacity { return false; }
    usize record = outputs.records.length;
    usize prior = 0;
    while prior < record {
        if text.from_utf8(outputs.paths.data + read_record_field(outputs.data, prior, 0), read_record_field(outputs.data, prior, 1)) == relative { return false; }
        prior = prior + 1;
    }
    write_record_field(outputs.data, record, 0, outputs.paths.length);
    write_record_field(outputs.data, record, 1, text.byte_length(relative));
    write_record_field(outputs.data, record, 2, outputs.bytes.length);
    write_record_field(outputs.data, record, 3, value.length);
    write_record_field(outputs.data, record, 4, 0);
    d_put(outputs.paths, relative); d_put_raw(outputs.bytes, value.data, value.length);
    outputs.records.length = record + 1;
    return outputs.paths.ok && outputs.bytes.ok;
}

unsafe bool sh39_ref_publish(text root, ref Sh39ReferenceOutputs outputs, bool check) {
    bool ok = true; usize record = 0;
    while record < outputs.records.length {
        text relative = text.from_utf8(outputs.paths.data + read_record_field(outputs.data, record, 0), read_record_field(outputs.data, record, 1));
        DBuffer value = DBuffer{data = outputs.bytes.data + read_record_field(outputs.data, record, 2),
            length = read_record_field(outputs.data, record, 3), capacity = read_record_field(outputs.data, record, 3), ok = true};
        text filename = sh39_reference_path(root, relative);
        if !check && !cli_release_ensure_directory(path.directory(filename)) { ok = false; }
        else if !sh39_reference_output(filename, value, check) { ok = false; }
        if !check && !ok { return false; }
        record = record + 1;
    }
    return ok;
}

unsafe bool sh39_ref_read(text root, text relative, usize limit, ref DBuffer output) {
    if !sh39_relative_path(relative) { return false; }
    ptr byte data; usize length;
    status read = cli_coff_read_bounded_object(sh39_reference_path(root, relative), limit, out data, out length);
    if !read.ok { io.error("reference: missing/oversized input "); io.error(relative); io.error("\n"); return false; }
    d_put_raw(output, data, length); memory.free(data); return output.ok;
}

unsafe bool sh39_ref_read_lf(text root, text relative, usize limit, ref DBuffer output) {
    DBuffer raw = d_buffer_create(limit + 1);
    bool ok = sh39_ref_read(root, relative, limit, raw);
    if ok { ok = sh39_ref_normalize(raw, output); }
    d_buffer_destroy(raw); return ok;
}

unsafe bool sh39_ref_normalize(ref DBuffer raw, ref DBuffer output) {
        usize cursor = 0;
        if raw.length >= 3 && *raw.data == cast(byte, 239) && *(raw.data + 1) == cast(byte, 187) && *(raw.data + 2) == cast(byte, 191) { cursor = 3; }
        while cursor < raw.length {
            u8 value = cast(u8, *(raw.data + cursor));
            if value == 0 { output.ok = false; break; }
            if value == 13 {
                value = 10;
                if cursor + 1 < raw.length && *(raw.data + cursor + 1) == cast(byte, 10) { cursor = cursor + 1; }
            }
            d_put_byte(output, value); cursor = cursor + 1;
        }
        if !sh28_utf8_valid(d_buffer_text(output)) { output.ok = false; }
        return output.ok;
}

unsafe void sh39_ref_trim(ref DBuffer output) {
    while output.length > 0 && is_space(cast(u8, *(output.data + output.length - 1))) { output.length = output.length - 1; }
}

unsafe void sh39_ref_compact(text value, ref DBuffer output) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, cursor);
        if !is_space(octet) { d_put_byte(output, octet); }
        cursor = cursor + 1;
    }
    while output.length > 0 && *(output.data + output.length - 1) == cast(byte, 59) { output.length = output.length - 1; }
}

unsafe void sh39_ref_anchor(ref Sh39MetadataUnit unit, usize node, text module, ref DBuffer output) {
    d_put(output, module); d_put(output, ".");
    text name = sh39_node_name(unit, node);
    bool function = read_record_field(unit.syntax_data, node, 0) == 2;
    usize cursor = 0;
    while cursor < text.byte_length(name) {
        u8 octet = byte_at_or_zero(name, cursor);
        if function && octet == 95 { octet = 45; }
        d_put_byte(output, octet); cursor = cursor + 1;
    }
    if module == "system.io" && name == "print" {
        usize child = 0;
        while child < unit.syntax.length {
            if read_record_field(unit.syntax_data, child, 0) == 10 && sh39_node_inside(unit, node, child) {
                usize start = read_record_field(unit.syntax_data, child, 1);
                usize end = start;
                while is_identifier_continue(byte_at_or_zero(d_buffer_text(unit.source), end)) { end = end + 1; }
                d_put(output, "-"); d_put_raw(output, unit.source.data + start, end - start); break;
            }
            child = child + 1;
        }
    }
}

unsafe void sh39_ref_contract_block(ref Sh39ReferenceJson spec, usize entry, text identifier, text signature, ref DBuffer readme) {
    d_put(readme, "<a id=\""); d_put(readme, identifier); d_put(readme, "\"></a>\n\n## `");
    d_put(readme, identifier); d_put(readme, "`\n\n```openc\n"); d_put(readme, signature); d_put(readme, "\n```\n\n");
    usize index = 0;
    while index < 5 {
        text title = "Parameters"; text key = "parameters";
        if index == 1 { title = "Results and failures"; key = "results_failures"; }
        if index == 2 { title = "Ownership and encoding"; key = "ownership_encoding"; }
        if index == 3 { title = "Target and execution modes"; key = "target_execution_modes"; }
        if index == 4 { title = "Example"; key = "example"; }
        d_put(readme, "### "); d_put(readme, title); d_put(readme, "\n\n"); d_put(readme, sh39_jget(spec, entry, key)); d_put(readme, "\n\n");
        index = index + 1;
    }
}

unsafe usize sh39_ref_find_entry(ref Sh39ReferenceJson spec, usize entries, text identifier) {
    usize index = 0; usize found = spec.nodes.length;
    while index < sh39_jcount(spec, entries) {
        usize entry = sh39_jat(spec, entries, index);
        if sh39_jget(spec, entry, "api_id") == identifier {
            if found != spec.nodes.length { spec.ok = false; }
            found = entry;
        }
        index = index + 1;
    }
    return found;
}

unsafe bool sh39_ref_same_signature(text actual, text authored) {
    DBuffer left = d_buffer_create(text.byte_length(actual) + 1); DBuffer right = d_buffer_create(text.byte_length(authored) + 1);
    sh39_ref_compact(actual, left); sh39_ref_compact(authored, right);
    bool equal = left.ok && right.ok && d_buffer_text(left) == d_buffer_text(right);
    d_buffer_destroy(left); d_buffer_destroy(right); return equal;
}

unsafe void sh39_ref_coverage37(ref Sh39MetadataUnit unit, usize node, text module, text source, text readme_path,
    text identifier, text kind, text signature, ref DBuffer readme, ref DBuffer coverage, ref usize rows) {
    DBuffer anchor = d_buffer_create(text.byte_length(identifier) + 32);
    d_put(anchor, "<a id=\""); d_put(anchor, identifier); d_put(anchor, "\"></a>");
    usize start = native_find(d_buffer_text(readme), d_buffer_text(anchor)) + anchor.length;
    DBuffer digest = d_buffer_create(64);
    if start <= readme.length {
        usize count = native_find(text.from_utf8(readme.data + start, readme.length - start), "<a id=\"");
        if count > readme.length - start { count = readme.length - start; }
        winmd_sha256_hex(readme.data + start, count, digest);
    } else {
        io.error("reference: missing authored contract anchor "); io.error(identifier); io.error("\n"); coverage.ok = false;
    }
    if rows != 0 { d_put(coverage, ",\n"); }
    d_put(coverage, "    {\"api_id\": "); sh39_json_text(coverage, identifier);
    d_put(coverage, ", \"module\": "); sh39_json_text(coverage, module);
    d_put(coverage, ", \"kind\": "); sh39_json_text(coverage, kind);
    d_put(coverage, ", \"signature\": "); sh39_json_text(coverage, signature);
    d_put(coverage, ", \"source\": "); sh39_json_text(coverage, source);
    d_put(coverage, ", \"source_sha256\": "); sh39_json_text(coverage, d_buffer_text(unit.source_sha256));
    SourcePosition position = position_at(d_buffer_text(unit.source), read_record_field(unit.syntax_data, node, 1));
    d_put(coverage, ", \"source_line\": "); d_put_usize(coverage, position.line);
    d_put(coverage, ", \"readme\": "); sh39_json_text(coverage, readme_path);
    d_put(coverage, ", \"anchor\": "); sh39_json_text(coverage, identifier);
    d_put(coverage, ", \"contract_sha256\": "); sh39_json_text(coverage, d_buffer_text(digest));
    d_put(coverage, ", \"sections\": [\"parameters\", \"results_failures\", \"ownership_encoding\", \"target_execution_modes\", \"example\"], \"example_status\": \"illustrative\", \"execution_verified\": false}");
    rows = rows + 1;
    d_buffer_destroy(digest); d_buffer_destroy(anchor);
}

unsafe bool sh39_reference_contracts37(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer raw = d_buffer_create(4194304);
    if !sh39_ref_read_lf(root, "docs/sh37/library_contracts.json", 4194304, raw) { d_buffer_destroy(raw); return false; }
    Sh39ReferenceJson spec = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    DBuffer project_raw = d_buffer_create(131073);
    if !sh39_ref_read_lf(root, "standard_library/openc.project.json", 131072, project_raw) { sh39_jdestroy(spec); d_buffer_destroy(project_raw); return false; }
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(project_raw)); d_buffer_destroy(project_raw);
    Sh39ReferenceJson additions = sh39_ref_additions(root);
    usize modules = sh39_jfield(project, 0, "modules");
    DBuffer coverage = d_buffer_create(4194304);
    DBuffer rows_buffer = d_buffer_create(4194304);
    Sh39ReferenceCounts counts = sh39_counts_create(); usize rows = 0;
    bool ok = spec.ok && project.ok && additions.ok && sh39_jcount(spec, 0) == 5;
    usize module_index = 0;
    while ok && module_index < 6 {
        text module = "system.file";
        if module_index == 1 { module = "system.io"; }
        if module_index == 2 { module = "system.memory"; }
        if module_index == 3 { module = "system.path"; }
        if module_index == 4 { module = "system.process"; }
        if module_index == 5 { module = "system.text"; }
        usize entries = sh39_jfield(spec, 0, module);
        usize files = sh39_jfield(project, modules, module);
        if files >= project.nodes.length || sh39_jcount(project, files) == 0 { ok = false; break; }
        DBuffer readme_path = d_buffer_create(256); d_put(readme_path, "standard_library/"); d_put(readme_path, module); d_put(readme_path, "/README.md");
        DBuffer original = d_buffer_create(4194304); DBuffer readme = d_buffer_create(4194304);
        ok = sh39_ref_read_lf(root, d_buffer_text(readme_path), 4194304, original);
        usize marker = native_find(d_buffer_text(original), "<!-- SH37-CONTRACTS -->");
        if marker > original.length { marker = original.length; }
        d_put_raw(readme, original.data, marker); sh39_ref_trim(readme);
        if entries < spec.nodes.length {
            d_put(readme, "\n\n<!-- SH37-CONTRACTS -->\n\n## SH-37 public APIs\n\nGenerated from `docs/sh37/library_contracts.json`. These contracts describe\nsource behavior; execution qualification is recorded separately.\n\n");
        }
        usize index = 0;
        while ok && entries < spec.nodes.length && index < sh39_jcount(spec, entries) {
            usize entry = sh39_jat(spec, entries, index);
            text identifier = sh39_jget(spec, entry, "api_id");
            sh39_ref_contract_block(spec, entry, identifier, sh39_jget(spec, entry, "signature"), readme);
            usize fields = sh39_jfield(spec, entry, "fields");
            if fields < spec.nodes.length {
                usize field_index = 0;
                while field_index < sh39_jcount(spec, fields) {
                    usize key = sh39_jat(spec, fields, field_index); usize field = key + 1;
                    DBuffer id = d_buffer_create(512); d_put(id, identifier); d_put(id, "."); d_put(id, sh39_jstr(spec, key));
                    d_put(readme, "<a id=\""); d_put(readme, d_buffer_text(id)); d_put(readme, "\"></a>\n\n## `");
                    d_put(readme, d_buffer_text(id)); d_put(readme, "`\n\n```openc\n"); d_put(readme, sh39_jget(spec, field, "signature"));
                    d_put(readme, "\n```\n\n### Parameters\n\nThis is a stored field, not a callable operation.\n\n### Results and failures\n\n");
                    d_put(readme, sh39_jget(spec, field, "description")); d_put(readme, "\n\n### Ownership and encoding\n\n");
                    d_put(readme, sh39_jget(spec, entry, "ownership_encoding")); d_put(readme, "\n\n### Target and execution modes\n\n");
                    d_put(readme, sh39_jget(spec, entry, "target_execution_modes"));
                    d_put(readme, "\n\n### Example\n\nUse the public operations for this type; its fields are not an invitation to forge or mutate provider state.\n\n");
                    d_buffer_destroy(id); field_index = field_index + 1;
                }
            }
            index = index + 1;
        }
        sh39_ref_trim(readme); d_put(readme, "\n");
        usize source_index = 0; usize matched = 0;
        while ok && source_index < sh39_jcount(project, files) {
            text filename = sh39_jstr(project, sh39_jat(project, files, source_index));
            DBuffer source_path = d_buffer_create(1024); d_put(source_path, "standard_library/"); d_put(source_path, filename);
            DBuffer source = d_buffer_create(4194304); ok = sh39_ref_read(root, d_buffer_text(source_path), 4194304, source);
            Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(source)); d_buffer_destroy(source);
            ok = ok && unit.ok;
            usize node = 0;
            while ok && node < unit.syntax.length {
                if sh39_unit_exported(unit, node) {
                    DBuffer id = d_buffer_create(512); sh39_ref_anchor(unit, node, module, id);
                    usize entry = sh39_ref_find_entry(spec, entries, d_buffer_text(id));
                    DBuffer signature = d_buffer_create(131072); sh39_unit_signature(unit, node, signature);
                    if sh39_ref_owned_addition(additions, module, d_buffer_text(unit.source_sha256), d_buffer_text(signature)) {
                        d_buffer_destroy(id); d_buffer_destroy(signature); node = node + 1; continue;
                    }
                    if entry < spec.nodes.length {
                        ok = spec.ok && sh39_ref_same_signature(d_buffer_text(signature), sh39_jget(spec, entry, "signature"));
                        matched = matched + 1;
                    }
                    if ok { sh39_ref_coverage37(unit, node, module, d_buffer_text(source_path), d_buffer_text(readme_path), d_buffer_text(id), sh39_kind_name(read_record_field(unit.syntax_data, node, 0)), d_buffer_text(signature), readme, rows_buffer, rows); }
                    usize kind = read_record_field(unit.syntax_data, node, 0);
                    if kind == 2 { counts.functions = counts.functions + 1; }
                    if kind == 3 { counts.structs = counts.structs + 1; }
                    if kind == 4 { counts.resources = counts.resources + 1; }
                    usize fields = spec.nodes.length;
                    if entry < spec.nodes.length { fields = sh39_jfield(spec, entry, "fields"); }
                    if kind == 3 || kind == 4 {
                        if entry < spec.nodes.length && (fields >= spec.nodes.length || sh39_jcount(spec, fields) != sh39_unit_children(unit, node)) { ok = false; }
                        usize child = 0;
                        while ok && child < unit.syntax.length {
                            if read_record_field(unit.syntax_data, child, 0) == 9 && sh39_node_inside(unit, node, child) {
                                text name = sh39_node_name(unit, child);
                                usize field = spec.nodes.length;
                                if fields < spec.nodes.length { field = sh39_jfield(spec, fields, name); }
                                usize start = read_record_field(unit.syntax_data, child, 1);
                                text field_signature = text.from_utf8(unit.source.data + start, read_record_field(unit.syntax_data, child, 2));
                                if fields < spec.nodes.length { ok = field < spec.nodes.length && sh39_ref_same_signature(field_signature, sh39_jget(spec, field, "signature")); }
                                DBuffer field_id = d_buffer_create(512); d_put(field_id, d_buffer_text(id)); d_put(field_id, "."); d_put(field_id, name);
                                if ok { sh39_ref_coverage37(unit, node, module, d_buffer_text(source_path), d_buffer_text(readme_path), d_buffer_text(field_id), "field", field_signature, readme, rows_buffer, rows); }
                                counts.members = counts.members + 1;
                                d_buffer_destroy(field_id);
                            }
                            child = child + 1;
                        }
                    }
                    d_buffer_destroy(id); d_buffer_destroy(signature);
                }
                node = node + 1;
            }
            sh39_unit_destroy(unit); d_buffer_destroy(source_path); source_index = source_index + 1;
        }
        if entries < spec.nodes.length { ok = ok && matched == sh39_jcount(spec, entries) && sh39_ref_add(outputs, d_buffer_text(readme_path), readme); }
        ok = ok && rows_buffer.ok;
        d_buffer_destroy(readme_path); d_buffer_destroy(readme); d_buffer_destroy(original);
        module_index = module_index + 1;
    }
    d_put(coverage, "{\n  \"schema\": \"openc.sh29.hosted_contract_coverage.v1\",\n  \"authority\": \"Source exports define declaration inventory; README prose is authored explanatory coverage, not execution evidence.\",\n  \"counts\": {\"functions\": ");
    d_put_usize(coverage, counts.functions); d_put(coverage, ", \"resources\": "); d_put_usize(coverage, counts.resources);
    d_put(coverage, ", \"structs\": "); d_put_usize(coverage, counts.structs); d_put(coverage, ", \"fields\": "); d_put_usize(coverage, counts.members);
    d_put(coverage, "},\n  \"entries\": [\n"); d_put(coverage, d_buffer_text(rows_buffer)); d_put(coverage, "\n  ]\n}\n");
    ok = ok && spec.ok && project.ok && additions.ok && sh39_ref_add(outputs, "docs/reference/HOSTED_CONTRACT_COVERAGE.json", coverage);
    d_buffer_destroy(coverage); d_buffer_destroy(rows_buffer); sh39_jdestroy(spec); sh39_jdestroy(project); sh39_jdestroy(additions);
    if !ok { io.error("reference: SH37 authored contracts differ from the native frontend inventory\n"); }
    return ok;
}
