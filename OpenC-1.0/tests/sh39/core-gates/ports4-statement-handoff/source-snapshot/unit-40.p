import system.io;
import system.memory;
import system.text;

bool sh39_ref_heading_title(text prose, usize start, usize end, text title) {
    usize index = 0;
    while start < end {
        u8 value = byte_at_or_zero(prose, start); start = start + 1;
        if value != 96 {
            if index >= text.byte_length(title) || value != byte_at_or_zero(title, index) { return false; }
            index = index + 1;
        }
    }
    return index == text.byte_length(title);
}

bool sh39_ref_heading(text prose, text title) {
    NativeCursor cursor = NativeCursor{value = 0}; usize matches = 0; bool body = false; bool active = false;
    while cursor.value < text.byte_length(prose) {
        TextSpan line = native_next_line(prose, cursor);
        usize start = line.start; usize end = start + line.length; usize hashes = 0;
        while start < end && byte_at_or_zero(prose, start) == 35 { start = start + 1; hashes = hashes + 1; }
        if hashes >= 1 && hashes <= 6 && is_space(byte_at_or_zero(prose, start)) {
            while start < end && is_space(byte_at_or_zero(prose, start)) { start = start + 1; }
            while end > start && is_space(byte_at_or_zero(prose, end - 1)) { end = end - 1; }
            active = sh39_ref_heading_title(prose, start, end, title);
            if active { matches = matches + 1; }
        } else if active {
            while start < end && is_space(byte_at_or_zero(prose, start)) { start = start + 1; }
            if start < end { body = true; }
        }
    }
    return matches == 1 && body;
}

unsafe void sh39_ref_documentation_signature(text value, ref DBuffer output) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        if starts_with_ascii(value, cursor, "export") && is_space(byte_at_or_zero(value, cursor + 6)) {
            cursor = cursor + 6;
        } else if starts_with_ascii(value, cursor, "memory.Bytes") {
            d_put(output, "Bytes"); cursor = cursor + 12;
        } else {
            u8 octet = byte_at_or_zero(value, cursor); if !is_space(octet) { d_put_byte(output, octet); }
            cursor = cursor + 1;
        }
    }
    while output.length > 0 && *(output.data + output.length - 1) == cast(byte, 59) { output.length = output.length - 1; }
}

unsafe bool sh39_ref_group(ref Sh39ReferenceOutputs groups, text identifier, text signature) {
    usize existing = sh39_ref_lookup(groups, identifier);
    DBuffer value = d_buffer_create(262144);
    if existing < groups.records.length {
        d_put(value, sh39_ref_value(groups, existing)); d_put(value, "\n"); d_put(value, signature);
        write_record_field(groups.data, existing, 2, groups.bytes.length);
        write_record_field(groups.data, existing, 3, value.length);
        d_put(groups.bytes, d_buffer_text(value));
    } else { d_put(value, signature); }
    bool ok = value.ok && groups.bytes.ok;
    if existing == groups.records.length { ok = ok && sh39_ref_add(groups, identifier, value); }
    d_buffer_destroy(value); return ok;
}

unsafe usize sh39_ref_sh38_entry(ref Sh39ReferenceJson spec, usize entries, text name, text hash) {
    usize index = 0; usize found = spec.nodes.length;
    while index < sh39_jcount(spec, entries) {
        usize entry = sh39_jat(spec, entries, index);
        if sh39_jget(spec, entry, "name") == name && sh39_jget(spec, entry, "signature_sha256") == hash {
            if found != spec.nodes.length { spec.ok = false; }
            found = entry;
        }
        index = index + 1;
    }
    return found;
}

unsafe void sh39_ref_sh38_anchor(text module, text name, bool function, ref DBuffer output) {
    d_put(output, module); d_put(output, "."); usize cursor = 0;
    while cursor < text.byte_length(name) {
        u8 octet = byte_at_or_zero(name, cursor); if function && octet == 95 { octet = 45; }
        d_put_byte(output, octet); cursor = cursor + 1;
    }
}

unsafe void sh39_ref_sh38_record(ref Sh39ReferenceJson metadata, usize source, usize declaration,
    ref Sh39ReferenceJson spec, usize entry, text module, text readme_path, text readme_sha,
    text identifier, text anchor, text signature, text signature_sha, bool field, bool resource_field,
    ref DBuffer coverage, ref usize rows) {
    DBuffer contract = d_buffer_create(262144); sh39_jemit(spec, entry, contract, false, true, 0);
    DBuffer contract_sha = d_buffer_create(64); winmd_sha256_hex(contract.data, contract.length, contract_sha);
    if rows != 0 { d_put(coverage, ",\n"); }
    d_put(coverage, "{\"api_id\": "); sh39_json_text(coverage, identifier);
    d_put(coverage, ", \"module\": "); sh39_json_text(coverage, module);
    d_put(coverage, ", \"kind\": ");
    if field { sh39_json_text(coverage, "field"); } else { sh39_json_text(coverage, sh39_jget(metadata, declaration, "kind")); }
    d_put(coverage, ", \"signature\": "); sh39_json_text(coverage, signature);
    d_put(coverage, ", \"signature_sha256\": "); sh39_json_text(coverage, signature_sha);
    d_put(coverage, ", \"source\": "); sh39_json_text(coverage, sh39_jget(metadata, source, "source"));
    d_put(coverage, ", \"source_line\": "); d_put_usize(coverage, sh39_jnumber(metadata, declaration, "source_line"));
    d_put(coverage, ", \"source_sha256\": "); sh39_json_text(coverage, sh39_jget(metadata, source, "source_sha256"));
    d_put(coverage, ", \"readme\": "); sh39_json_text(coverage, readme_path);
    d_put(coverage, ", \"readme_sha256\": "); sh39_json_text(coverage, readme_sha);
    d_put(coverage, ", \"readme_anchor\": "); sh39_json_text(coverage, anchor);
    d_put(coverage, ", \"documentation\": "); sh39_jemit(spec, sh39_jfield(spec, entry, "documentation"), coverage, false, false, 0);
    d_put(coverage, ", \"contract_sha256\": "); sh39_json_text(coverage, d_buffer_text(contract_sha));
    d_put(coverage, ", \"execution_verified\": false, \"execution_evidence\": null, \"coverage_kind\": ");
    text name = sh39_jget(metadata, declaration, "name");
    bool adapter = module == "system.script" && (name == "print" || name == "println" || name == "write" || name == "append") && !native_contains(signature, "ref const Bytes");
    if field {
        sh39_json_text(coverage, "stored-field"); d_put(coverage, ", \"field_role\": ");
        if resource_field { sh39_json_text(coverage, "implementation-owned; do not forge"); }
        else { sh39_json_text(coverage, "typed value/metadata; follow the detailed lifetime contract"); }
    } else if adapter {
        sh39_json_text(coverage, "source-adapter-declaration"); d_put(coverage, ", \"frontend_family\": "); sh39_json_text(coverage, name);
    } else { sh39_json_text(coverage, "declaration"); }
    d_put(coverage, "}"); rows = rows + 1;
    d_buffer_destroy(contract); d_buffer_destroy(contract_sha);
}

unsafe bool sh39_ref_sh38_module(text root, text module, ref Sh39ReferenceJson spec, usize contract,
    ref Sh39ReferenceJson metadata, usize sources, ref Sh39ReferenceOutputs outputs,
    ref DBuffer coverage, ref DBuffer reference, ref Sh39ReferenceCounts counts, ref usize rows) {
    text readme_path = sh39_jget(spec, contract, "readme");
    if readme_path != text.concat(text.concat("standard_library/", module), "/README.md") { return false; }
    usize entries = sh39_jfield(spec, contract, "declarations");
    usize authored_sources = sh39_jfield(spec, contract, "sources");
    DBuffer original = d_buffer_create(262144);
    if !sh39_ref_read_lf(root, readme_path, 262143, original) { d_buffer_destroy(original); return false; }
    usize marker = native_find(d_buffer_text(original), "<!-- SH38-CONTRACT-INDEX -->");
    if marker < original.length { original.length = marker; }
    sh39_ref_trim(original); d_put(original, "\n");
    Sh39ReferenceOutputs groups = sh39_ref_outputs();
    Sh39ReferenceJson additions = sh39_ref_additions(root);
    bool ok = additions.ok; usize source_index = 0; usize module_sources = 0; usize actual_count = 0;
    while ok && source_index < sh39_jcount(metadata, sources) {
        usize source = sh39_jat(metadata, sources, source_index);
        if sh39_jget(metadata, source, "module") == module {
            bool legacy_source = false;
            if module_sources < sh39_jcount(spec, authored_sources) {
                legacy_source = sh39_jget(metadata, source, "source") == sh39_jstr(spec, sh39_jat(spec, authored_sources, module_sources));
            }
            if !legacy_source {
                ok = sh39_ref_addition_source(additions, sh39_jget(metadata, source, "source"));
                usize new_declarations = sh39_jfield(metadata, source, "declarations"); usize new_index = 0;
                while ok && new_index < sh39_jcount(metadata, new_declarations) {
                    usize declaration = sh39_jat(metadata, new_declarations, new_index);
                    ok = sh39_ref_owned_addition(additions, module, sh39_jget(metadata, source, "source_sha256"), sh39_jget(metadata, declaration, "signature"));
                    new_index = new_index + 1;
                }
                source_index = source_index + 1; continue;
            }
            module_sources = module_sources + 1;
            usize declarations = sh39_jfield(metadata, source, "declarations"); usize index = 0;
            while ok && index < sh39_jcount(metadata, declarations) {
                usize declaration = sh39_jat(metadata, declarations, index);
                text name = sh39_jget(metadata, declaration, "name"); text kind = sh39_jget(metadata, declaration, "kind");
                text signature = sh39_jget(metadata, declaration, "signature"); text hash = sh39_jget(metadata, declaration, "signature_sha256");
                if sh39_ref_owned_addition(additions, module, sh39_jget(metadata, source, "source_sha256"), signature) { index = index + 1; continue; }
                usize entry = sh39_ref_sh38_entry(spec, entries, name, hash);
                if entry >= spec.nodes.length { io.error("reference: unreviewed SH38 source declaration "); io.error(module); io.error("."); io.error(name); io.error("\n"); ok = false; break; }
                ok = sh39_jget(spec, entry, "signature") == signature && sh39_jget(spec, entry, "kind") == kind;
                DBuffer expected_id = d_buffer_create(512); d_put(expected_id, module); d_put(expected_id, "."); d_put(expected_id, name);
                usize name_count = 0; usize authored_index = 0;
                while authored_index < sh39_jcount(spec, entries) {
                    if sh39_jget(spec, sh39_jat(spec, entries, authored_index), "name") == name { name_count = name_count + 1; }
                    authored_index = authored_index + 1;
                }
                if name_count > 1 { d_put(expected_id, "-"); d_put_slice(expected_id, hash, 0, 12); }
                ok = ok && sh39_jget(spec, entry, "api_id") == d_buffer_text(expected_id);
                d_buffer_destroy(expected_id);
                usize documentation = sh39_jfield(spec, entry, "documentation"); usize doc_index = 0;
                if sh39_jcount(spec, documentation) == 0 { ok = false; }
                while doc_index < sh39_jcount(spec, documentation) {
                    if !sh39_ref_heading(d_buffer_text(original), sh39_jstr(spec, sh39_jat(spec, documentation, doc_index))) { ok = false; }
                    doc_index = doc_index + 1;
                }
                if kind == "function" {
                    DBuffer prose_signature = d_buffer_create(262144); DBuffer source_signature = d_buffer_create(262144);
                    sh39_ref_documentation_signature(d_buffer_text(original), prose_signature); sh39_ref_documentation_signature(signature, source_signature);
                    ok = ok && native_contains(d_buffer_text(prose_signature), d_buffer_text(source_signature));
                    d_buffer_destroy(prose_signature); d_buffer_destroy(source_signature);
                }
                DBuffer anchor = d_buffer_create(512); sh39_ref_sh38_anchor(module, name, kind == "function", anchor);
                ok = ok && sh39_ref_group(groups, d_buffer_text(anchor), signature);
                if kind == "struct" || kind == "resource" {
                    usize members = sh39_jfield(metadata, declaration, "members"); usize fields = sh39_jfield(spec, entry, "fields");
                    if sh39_jcount(metadata, members) != sh39_jcount(spec, fields) { ok = false; }
                    usize member_index = 0;
                    while ok && member_index < sh39_jcount(metadata, members) {
                        usize member = sh39_jat(metadata, members, member_index); usize field = sh39_jat(spec, fields, member_index);
                        text member_signature = sh39_jget(metadata, member, "signature");
                        DBuffer member_hash = d_buffer_create(64); sh39_sha_text(member_signature, member_hash);
                        ok = sh39_jget(metadata, member, "name") == sh39_jget(spec, field, "name") && member_signature == sh39_jget(spec, field, "signature") && d_buffer_text(member_hash) == sh39_jget(spec, field, "signature_sha256");
                        DBuffer field_anchor = d_buffer_create(512); d_put(field_anchor, d_buffer_text(anchor)); d_put(field_anchor, "."); d_put(field_anchor, sh39_jget(metadata, member, "name"));
                        ok = ok && sh39_ref_group(groups, d_buffer_text(field_anchor), member_signature);
                        d_buffer_destroy(field_anchor); d_buffer_destroy(member_hash); member_index = member_index + 1;
                    }
                }
                d_buffer_destroy(anchor); actual_count = actual_count + 1; index = index + 1;
            }
        }
        source_index = source_index + 1;
    }
    ok = ok && actual_count == sh39_jcount(spec, entries) && module_sources == sh39_jcount(spec, authored_sources);
    DBuffer readme = d_buffer_create(262144); d_put(readme, d_buffer_text(original)); sh39_ref_trim(readme);
    d_put(readme, "\n\n<!-- SH38-CONTRACT-INDEX -->\n\n## Generated source contract index\n\nGenerated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.\n\n");
    usize group_index = 0;
    while group_index < groups.records.length {
        text anchor = text.from_utf8(groups.paths.data + read_record_field(groups.data, group_index, 0), read_record_field(groups.data, group_index, 1));
        d_put(readme, "<a id=\""); d_put(readme, anchor); d_put(readme, "\"></a>\n\n### `"); d_put(readme, anchor);
        d_put(readme, "`\n\n```openc\n"); d_put(readme, sh39_ref_value(groups, group_index)); d_put(readme, "\n```\n\nParameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. ");
        usize dots = 0; usize cursor = 0;
        while cursor < text.byte_length(anchor) { if byte_at_or_zero(anchor, cursor) == 46 { dots = dots + 1; } cursor = cursor + 1; }
        if dots > 2 { d_put(readme, "Stored field, not a call. "); }
        d_put(readme, "No execution claim.\n\n"); group_index = group_index + 1;
    }
    sh39_ref_trim(readme); d_put(readme, "\n");
    DBuffer readme_sha = d_buffer_create(64); winmd_sha256_hex(readme.data, readme.length, readme_sha);
    d_put(reference, "## "); d_put(reference, module); d_put(reference, "\n\n[Detailed lifetime, limits and failure contract](../../../"); d_put(reference, readme_path); d_put(reference, ").\n\n");
    source_index = 0;
    while ok && source_index < sh39_jcount(metadata, sources) {
        usize source = sh39_jat(metadata, sources, source_index);
        if sh39_jget(metadata, source, "module") == module {
            usize declarations = sh39_jfield(metadata, source, "declarations"); usize index = 0;
            while ok && index < sh39_jcount(metadata, declarations) {
                usize declaration = sh39_jat(metadata, declarations, index);
                text name = sh39_jget(metadata, declaration, "name"); text kind = sh39_jget(metadata, declaration, "kind");
                text signature = sh39_jget(metadata, declaration, "signature"); text hash = sh39_jget(metadata, declaration, "signature_sha256");
                if sh39_ref_owned_addition(additions, module, sh39_jget(metadata, source, "source_sha256"), signature) { index = index + 1; continue; }
                usize entry = sh39_ref_sh38_entry(spec, entries, name, hash); text identifier = sh39_jget(spec, entry, "api_id");
                DBuffer anchor = d_buffer_create(512); sh39_ref_sh38_anchor(module, name, kind == "function", anchor);
                sh39_ref_sh38_record(metadata, source, declaration, spec, entry, module, readme_path, d_buffer_text(readme_sha), identifier, d_buffer_text(anchor), signature, hash, false, false, coverage, rows);
                if kind == "function" { counts.functions = counts.functions + 1; }
                if kind == "resource" { counts.resources = counts.resources + 1; }
                if kind == "struct" { counts.structs = counts.structs + 1; }
                if kind == "enum" { counts.enums = counts.enums + 1; }
                if kind == "const" { counts.constants = counts.constants + 1; }
                d_put(reference, "### `"); d_put(reference, identifier); d_put(reference, "`\n\n```openc\n"); d_put(reference, signature);
                d_put(reference, "\n```\n\n[Source](../../../"); d_put(reference, sh39_jget(metadata, source, "source")); d_put(reference, "#L");
                d_put_usize(reference, sh39_jnumber(metadata, declaration, "source_line")); d_put(reference, ") · [Detailed contract](../../../"); d_put(reference, readme_path); d_put(reference, ")\n\n");
                if kind == "struct" || kind == "resource" {
                    usize members = sh39_jfield(metadata, declaration, "members"); usize member_index = 0;
                    while member_index < sh39_jcount(metadata, members) {
                        usize member = sh39_jat(metadata, members, member_index); text member_name = sh39_jget(metadata, member, "name");
                        DBuffer field_id = d_buffer_create(512); d_put(field_id, identifier); d_put(field_id, "."); d_put(field_id, member_name);
                        DBuffer field_anchor = d_buffer_create(512); d_put(field_anchor, d_buffer_text(anchor)); d_put(field_anchor, "."); d_put(field_anchor, member_name);
                        text member_signature = sh39_jget(metadata, member, "signature"); DBuffer member_sha = d_buffer_create(64); sh39_sha_text(member_signature, member_sha);
                        sh39_ref_sh38_record(metadata, source, declaration, spec, entry, module, readme_path, d_buffer_text(readme_sha), d_buffer_text(field_id), d_buffer_text(field_anchor), member_signature, d_buffer_text(member_sha), true, kind == "resource", coverage, rows);
                        counts.members = counts.members + 1; d_buffer_destroy(member_sha); d_buffer_destroy(field_id); d_buffer_destroy(field_anchor); member_index = member_index + 1;
                    }
                }
                d_buffer_destroy(anchor); index = index + 1;
            }
        }
        source_index = source_index + 1;
    }
    ok = ok && spec.ok && metadata.ok && additions.ok && sh39_ref_add(outputs, readme_path, readme);
    d_buffer_destroy(readme); d_buffer_destroy(original); d_buffer_destroy(readme_sha); sh39_ref_outputs_destroy(groups); sh39_jdestroy(additions);
    if !ok { io.error("reference: SH38 authored source/signature/field/documentation drift in "); io.error(module); io.error("\n"); }
    return ok;
}

unsafe bool sh39_reference_contracts38(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer raw = d_buffer_create(4194304); bool ok = sh39_ref_read_lf(root, "docs/sh38/library_contracts.json", 4194303, raw);
    Sh39ReferenceJson spec = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    DBuffer metadata_raw = d_buffer_create(16777216); DBuffer catalog = d_buffer_create(16777216);
    ok = ok && sh39_reference_inventory(sh39_reference_path(root, "standard_library/openc.project.json"), metadata_raw, catalog);
    Sh39ReferenceJson metadata = sh39_jcreate(d_buffer_text(metadata_raw)); d_buffer_destroy(metadata_raw); d_buffer_destroy(catalog);
    ok = ok && spec.ok && metadata.ok && sh39_jget(spec, 0, "schema") == "openc.sh38.library_contracts.v1" && sh39_jget(spec, 0, "evidence_state") == "AUTHORED_NOT_QUALIFIED";
    usize order = sh39_jfield(spec, 0, "reading_order");
    ok = ok && sh39_jcount(spec, order) == 3 && sh39_jstr(spec, sh39_jat(spec, order, 0)) == "docs/REFERENCE.md" && sh39_jstr(spec, sh39_jat(spec, order, 1)) == "docs/sh38/generated/API_REFERENCE.md" && sh39_jstr(spec, sh39_jat(spec, order, 2)) == "docs/sh38/SCRIPTING.md";
    usize sources = sh39_jfield(metadata, 0, "sources"); usize modules = sh39_jfield(spec, 0, "modules");
    DBuffer families = d_buffer_create(65536); d_put(families, "[");
    usize family_rows = sh39_jfield(spec, 0, "compiler_families"); usize index = 0;
    DBuffer script_readme = d_buffer_create(262144); ok = ok && sh39_ref_read_lf(root, "standard_library/system.script/README.md", 262143, script_readme);
    DBuffer reference = d_buffer_create(262144);
    d_put(reference, "# SH-38 public API reference\n\n[Full reference](../../REFERENCE.md) first · [Practical scripting](../SCRIPTING.md) · [Contract authoring](../library_contracts.json)\n\nGenerated from actual exported declarations and reviewed README bindings. This is declaration/field coverage, not a blanket claim of execution, ABI support, or final qualification. Private provider externals are not public functions. Compiler convenience families are recorded separately.\n\n## Frontend text constructor and closed families\n\n`text(parts...)` is a public language constructor, including ordinary Core; it is not a guessed source function. Parts are ordered typed text/primitive values, evaluated once left-to-right, without inserted separators. These families do not imply general variadics, dynamic coercion or implicit GC.\n\n| Frontend call | Arguments | Backing source declaration |\n| --- | --- | --- |\n");
    ok = ok && sh39_jcount(spec, family_rows) == 5 && sh39_jcount(spec, modules) == 9;
    while ok && index < 5 {
        text name = "text"; if index == 1 { name = "print"; } if index == 2 { name = "println"; } if index == 3 { name = "write"; } if index == 4 { name = "append"; }
        usize family = sh39_jat(spec, family_rows, index); bool path_argument = index >= 3; usize minimum = 0; usize maximum = 256;
        if path_argument { minimum = 1; maximum = 257; }
        ok = sh39_jget(spec, family, "name") == name && sh39_jraw(spec, sh39_jfield(spec, family, "source_export")) == "false" && sh39_jnumber(spec, family, "minimum_arguments") == minimum && sh39_jnumber(spec, family, "path_arguments") == minimum && sh39_jnumber(spec, family, "maximum_arguments") == maximum && sh39_jnumber(spec, family, "maximum_parts") == 256 && sh39_jnumber(spec, family, "maximum_result_bytes") == 1048576;
        if index == 0 { ok = ok && sh39_jget(spec, family, "kind") == "language-constructor" && sh39_jraw(spec, sh39_jfield(spec, family, "source_adapter")) == "null"; }
        else { ok = ok && sh39_jget(spec, family, "kind") == "frontend-closed-family" && sh39_jget(spec, family, "source_adapter") == text.concat("system.script.", name); }
        usize profiles = sh39_jfield(spec, family, "profiles");
        ok = ok && sh39_jcount(spec, profiles) == 4 && sh39_jstr(spec, sh39_jat(spec, profiles, 0)) == "Core with explicit imports" && sh39_jstr(spec, sh39_jat(spec, profiles, 1)) == "native-script" && sh39_jstr(spec, sh39_jat(spec, profiles, 2)) == "CLI-script" && sh39_jstr(spec, sh39_jat(spec, profiles, 3)) == "interactive";
        usize docs = sh39_jfield(spec, family, "documentation"); usize doc_index = 0;
        if sh39_jcount(spec, docs) == 0 { ok = false; }
        while doc_index < sh39_jcount(spec, docs) { ok = ok && sh39_ref_heading(d_buffer_text(script_readme), sh39_jstr(spec, sh39_jat(spec, docs, doc_index))); doc_index = doc_index + 1; }
        if index != 0 { d_put(families, ", "); }
        DBuffer encoded = d_buffer_create(8192); sh39_jemit(spec, family, encoded, false, false, 0);
        if index == 0 { d_put(families, d_buffer_text(encoded)); }
        else {
            if encoded.length > 0 { encoded.length = encoded.length - 1; } d_put(families, d_buffer_text(encoded));
            usize script_contract = sh39_jfield(spec, modules, "system.script"); usize declarations = sh39_jfield(spec, script_contract, "declarations");
            usize entry_index = 0; usize adapters = 0;
            while entry_index < sh39_jcount(spec, declarations) {
                usize entry = sh39_jat(spec, declarations, entry_index);
                if sh39_jget(spec, entry, "name") == name && !native_contains(sh39_jget(spec, entry, "signature"), "ref const Bytes") {
                    d_put(families, ", \"adapter_api_id\": "); sh39_json_text(families, sh39_jget(spec, entry, "api_id"));
                    d_put(families, ", \"adapter_signature_sha256\": "); sh39_json_text(families, sh39_jget(spec, entry, "signature_sha256")); adapters = adapters + 1;
                }
                entry_index = entry_index + 1;
            }
            ok = ok && adapters == 1; d_put(families, "}");
        }
        d_buffer_destroy(encoded);
        d_put(reference, "| `"); d_put(reference, name); if path_argument { d_put(reference, "(path, parts...)"); } else { d_put(reference, "(parts...)"); }
        d_put(reference, "` | "); d_put_usize(reference, minimum); d_put(reference, ".."); d_put_usize(reference, maximum);
        d_put(reference, " total, 0..256 parts; at most 1 MiB UTF-8 | ");
        if index == 0 { d_put(reference, "Language constructor, not a source export"); } else { d_put(reference, "`system.script."); d_put(reference, name); d_put(reference, "` adapter"); }
        d_put(reference, " |\n"); index = index + 1;
    }
    d_put(families, "]"); d_buffer_destroy(script_readme);
    d_put(reference, "\nFor `write`/`append` the path counts toward the total. The ordinary `write(path, ref const Bytes)` overload remains separate. [Full frontend/ownership contract](../../../standard_library/system.script/README.md).\n\n");
    DBuffer entries = d_buffer_create(4194304); Sh39ReferenceCounts counts = sh39_counts_create(); usize rows = 0; index = 0;
    while ok && index < 9 {
        text module = "system.binary"; if index == 1 { module = "system.data"; } if index == 2 { module = "system.document"; } if index == 3 { module = "system.http"; } if index == 4 { module = "system.net"; } if index == 5 { module = "system.numeric"; } if index == 6 { module = "system.script"; } if index == 7 { module = "system.task"; } if index == 8 { module = "system.utility"; }
        usize contract = sh39_jfield(spec, modules, module);
        if contract >= spec.nodes.length { ok = false; break; }
        ok = sh39_ref_sh38_module(root, module, spec, contract, metadata, sources, outputs, entries, reference, counts, rows); index = index + 1;
    }
    DBuffer coverage = d_buffer_create(4194304);
    d_put(coverage, "{\"schema\": \"openc.sh38.api_contract_coverage.v1\", \"evidence_state\": \"AUTHORED_NOT_QUALIFIED\", \"reading_order\": "); sh39_jemit(spec, order, coverage, false, false, 0);
    d_put(coverage, ", \"counts\": {\"function\": "); d_put_usize(coverage, counts.functions); d_put(coverage, ", \"resource\": "); d_put_usize(coverage, counts.resources);
    d_put(coverage, ", \"struct\": "); d_put_usize(coverage, counts.structs); d_put(coverage, ", \"field\": "); d_put_usize(coverage, counts.members);
    if counts.enums != 0 { d_put(coverage, ", \"enum\": "); d_put_usize(coverage, counts.enums); }
    if counts.constants != 0 { d_put(coverage, ", \"const\": "); d_put_usize(coverage, counts.constants); }
    d_put(coverage, "}, \"compiler_families\": "); d_put(coverage, d_buffer_text(families)); d_put(coverage, ", \"entries\": [\n"); d_put(coverage, d_buffer_text(entries)); d_put(coverage, "], \"execution_verified\": false}\n");
    sh39_ref_trim(reference); d_put(reference, "\n");
    ok = ok && spec.ok && metadata.ok && sh39_ref_add(outputs, "docs/sh38/generated/API_REFERENCE.md", reference) && sh39_ref_add(outputs, "docs/sh38/generated/API_CONTRACT_COVERAGE.json", coverage);
    d_buffer_destroy(coverage); d_buffer_destroy(entries); d_buffer_destroy(reference); d_buffer_destroy(families); sh39_jdestroy(spec); sh39_jdestroy(metadata);
    if !ok { io.error("reference: SH38 requires reviewed contracts for the current source; no outputs published\n"); }
    return ok;
}
