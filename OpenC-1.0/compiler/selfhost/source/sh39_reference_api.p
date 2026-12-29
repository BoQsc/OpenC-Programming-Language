import system.file;
import system.io;
import system.memory;
import system.text;

unsafe void sh39_contract39_record(ref Sh39ReferenceJson spec, usize entry, text id, text kind, text signature,
    text hash, text anchor, text contract_sha, usize line, text description, ref DBuffer coverage, ref usize emitted) {
    if emitted != 0 { d_put(coverage, ",\n"); }
    d_put(coverage, "{\"api_id\": "); sh39_json_text(coverage, id); d_put(coverage, ", \"module\": "); sh39_json_text(coverage, sh39_jget(spec, entry, "module"));
    d_put(coverage, ", \"kind\": "); sh39_json_text(coverage, kind); d_put(coverage, ", \"signature\": "); sh39_json_text(coverage, signature);
    d_put(coverage, ", \"signature_sha256\": "); sh39_json_text(coverage, hash); d_put(coverage, ", \"source\": "); sh39_json_text(coverage, sh39_jget(spec, entry, "source"));
    d_put(coverage, ", \"source_sha256\": "); sh39_json_text(coverage, sh39_jget(spec, entry, "source_sha256")); d_put(coverage, ", \"source_line\": "); d_put_usize(coverage, line);
    d_put(coverage, ", \"readme\": "); sh39_json_text(coverage, sh39_jget(spec, entry, "readme")); d_put(coverage, ", \"readme_sha256\": "); sh39_json_text(coverage, sh39_jget(spec, entry, "readme_sha256"));
    d_put(coverage, ", \"readme_anchor\": "); sh39_json_text(coverage, anchor); d_put(coverage, ", \"documentation\": "); sh39_jemit(spec, sh39_jfield(spec, entry, "documentation"), coverage, false, false, 0);
    d_put(coverage, ", \"fixtures\": "); sh39_jemit(spec, sh39_jfield(spec, entry, "fixtures"), coverage, false, false, 0);
    d_put(coverage, ", \"contract_sha256\": "); sh39_json_text(coverage, contract_sha); d_put(coverage, ", \"coverage_kind\": ");
    if kind == "field" { sh39_json_text(coverage, "stored-field"); d_put(coverage, ", \"description\": "); sh39_json_text(coverage, description); }
    else { sh39_json_text(coverage, "declaration"); }
    d_put(coverage, ", \"execution_verified\": false, \"execution_evidence\": null}"); emitted = emitted + 1;
}

unsafe Sh39ReferenceJson sh39_contract39_prior(text root, text path) {
    ptr byte data; usize length;
    status read = file.read_bytes_raw(sh39_reference_path(root, path), out data, out length);
    if !read.ok { return sh39_jcreate("{\"entries\": []}"); }
    DBuffer raw = DBuffer{data = data, length = length, capacity = length, ok = true};
    DBuffer normalized = d_buffer_create(length + 1);
    bool ok = length <= 4194304 && sh39_ref_normalize(raw, normalized);
    Sh39ReferenceJson result = sh39_jcreate(d_buffer_text(normalized)); result.ok = result.ok && ok;
    d_buffer_destroy(normalized); memory.free(data); return result;
}

unsafe bool sh39_contract39_complete(text root, ref Sh39ReferenceJson spec, ref Sh39ReferenceJson metadata) {
    Sh39ReferenceJson hosted = sh39_contract39_prior(root, "docs/reference/HOSTED_CONTRACT_COVERAGE.json");
    Sh39ReferenceJson retained = sh39_contract39_prior(root, "docs/sh38/generated/API_CONTRACT_COVERAGE.json");
    usize sources = sh39_jfield(metadata, 0, "sources"); usize source_index = 0;
    bool ok = hosted.ok && retained.ok;
    while ok && source_index < sh39_jcount(metadata, sources) {
        usize source = sh39_jat(metadata, sources, source_index); text module = sh39_jget(metadata, source, "module");
        if starts_with_ascii(module, 0, "system.") {
            usize declarations = sh39_jfield(metadata, source, "declarations"); usize declaration_index = 0;
            while ok && declaration_index < sh39_jcount(metadata, declarations) {
                usize declaration = sh39_jat(metadata, declarations, declaration_index);
                text signature = sh39_jget(metadata, declaration, "signature"); text kind = sh39_jget(metadata, declaration, "kind");
                bool addition = sh39_ref_owned_addition(spec, module, sh39_jget(metadata, source, "source_sha256"), signature);
                usize old_hosted = sh39_topics_contract_match(hosted, module, kind, signature);
                usize old_retained = sh39_topics_contract_match(retained, module, kind, signature);
                bool previous = old_hosted < hosted.nodes.length || old_retained < retained.nodes.length;
                if addition == previous {
                    io.error("reference: missing or multiply owned SH39 declaration contract "); io.error(module); io.error(".");
                    io.error(sh39_jget(metadata, declaration, "name")); io.error("\n"); ok = false;
                }
                declaration_index = declaration_index + 1;
            }
        }
        source_index = source_index + 1;
    }
    ok = ok && hosted.ok && retained.ok && spec.ok;
    sh39_jdestroy(hosted); sh39_jdestroy(retained); return ok;
}

unsafe bool sh39_reference_contracts39(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer raw = d_buffer_create(4194304);
    if !sh39_ref_read_lf(root, "docs/sh39/library_contracts.json", 4194303, raw) {
        d_buffer_destroy(raw); io.error("reference: reviewed SH39 contract input is required for new SDK APIs\n"); return false;
    }
    Sh39ReferenceJson spec = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    bool ok = spec.ok && sh39_jget(spec, 0, "schema") == "openc.sh39.library_contracts.v1" && sh39_jget(spec, 0, "evidence_state") == "AUTHORED_NOT_QUALIFIED";
    usize order = sh39_jfield(spec, 0, "reading_order");
    ok = ok && sh39_jkind(spec, order, 2) && sh39_jcount(spec, order) > 0 && sh39_jstr(spec, sh39_jat(spec, order, 0)) == "docs/REFERENCE.md";
    DBuffer inventory = d_buffer_create(16777216); DBuffer catalog = d_buffer_create(16777216);
    ok = ok && sh39_reference_inventory(sh39_reference_path(root, "standard_library/openc.project.json"), inventory, catalog);
    Sh39ReferenceJson metadata = sh39_jcreate(d_buffer_text(inventory)); d_buffer_destroy(inventory); d_buffer_destroy(catalog);
    Sh39ReferenceBuild bindings = sh39_topics_create_inputs(); Sh39ReferenceStrings ids = sh39_strings_create();
    DBuffer coverage = d_buffer_create(8388608); DBuffer reference = d_buffer_create(262144);
    d_put(coverage, "{\"schema\": \"openc.sh39.api_contract_coverage.v1\", \"evidence_state\": \"AUTHORED_NOT_QUALIFIED\", \"reading_order\": "); sh39_jemit(spec, order, coverage, false, false, 0);
    d_put(coverage, ", \"entries\": [\n");
    d_put(reference, "# SH-39 public API additions\n\n[Full Reference](../../REFERENCE.md) first.\n\nSource declarations and explicitly reviewed contracts/fixture identities; not execution qualification. Retained SH-37/38 contracts are not silently extended to these additions.\n\n");
    usize sources = sh39_jfield(metadata, 0, "sources"); usize entries = sh39_jfield(spec, 0, "entries"); usize index = 0; usize emitted = 0;
    usize claimed_sources = sh39_jfield(spec, 0, "sources");
    ok = ok && sh39_jkind(spec, entries, 2) && sh39_jcount(spec, entries) != 0 && sh39_jkind(spec, claimed_sources, 2);
    usize claimed_index = 0;
    while ok && claimed_index < sh39_jcount(spec, claimed_sources) {
        text claimed = sh39_jstr(spec, sh39_jat(spec, claimed_sources, claimed_index)); bool registered = false; usize metadata_index = 0;
        while metadata_index < sh39_jcount(metadata, sources) {
            if sh39_jget(metadata, sh39_jat(metadata, sources, metadata_index), "source") == claimed { registered = true; }
            metadata_index = metadata_index + 1;
        }
        usize previous_index = 0;
        while previous_index < claimed_index {
            if sh39_jstr(spec, sh39_jat(spec, claimed_sources, previous_index)) == claimed { ok = false; }
            previous_index = previous_index + 1;
        }
        ok = ok && registered && sh39_relative_path(claimed); claimed_index = claimed_index + 1;
    }
    while ok && index < sh39_jcount(spec, entries) {
        usize entry = sh39_jat(spec, entries, index); text id = sh39_jget(spec, entry, "api_id"); text module = sh39_jget(spec, entry, "module");
        text path = sh39_jget(spec, entry, "source"); text kind = sh39_jget(spec, entry, "kind"); text signature = sh39_jget(spec, entry, "signature");
        ok = ok && sh39_relative_path(path) && sh39_guide_allowed(spec, claimed_sources, path);
        text hash = sh39_jget(spec, entry, "signature_sha256"); usize source_index = 0; usize actual_source = metadata.nodes.length; usize actual = metadata.nodes.length;
        usize previous = ids.records.length; sh39_strings_add(ids, id); ok = ok && sh39_topics_id(id) && previous != ids.records.length;
        while ok && source_index < sh39_jcount(metadata, sources) {
            usize source = sh39_jat(metadata, sources, source_index);
            if sh39_jget(metadata, source, "module") == module && sh39_jget(metadata, source, "source") == path {
                usize declarations = sh39_jfield(metadata, source, "declarations"); usize declaration_index = 0;
                while declaration_index < sh39_jcount(metadata, declarations) {
                    usize declaration = sh39_jat(metadata, declarations, declaration_index);
                    if sh39_jget(metadata, declaration, "kind") == kind && sh39_jget(metadata, declaration, "signature_sha256") == hash && sh39_jget(metadata, declaration, "signature") == signature {
                        if actual != metadata.nodes.length { ok = false; } actual = declaration; actual_source = source;
                    }
                    declaration_index = declaration_index + 1;
                }
            }
            source_index = source_index + 1;
        }
        if actual >= metadata.nodes.length { io.error("reference: SH39 contract has no matching frontend declaration "); io.error(id); io.error("\n"); ok = false; break; }
        text readme_path = sh39_jget(spec, entry, "readme"); text anchor = sh39_jget(spec, entry, "readme_anchor");
        text prose = sh39_topics_read(root, readme_path, bindings); sh39_topics_read(root, path, bindings);
        text source_sha = sh39_jget(metadata, actual_source, "source_sha256");
        ok = ok && source_sha == sh39_topics_input_sha(bindings, path) && sh39_topics_contract_valid(root, bindings, spec, entry, module, path, source_sha, readme_path, prose, anchor, true);
        DBuffer marker = d_buffer_create(1024); d_put(marker, "<a id=\""); d_put(marker, anchor); d_put(marker, "\"></a>");
        ok = ok && native_contains(prose, d_buffer_text(marker));
        DBuffer authored = d_buffer_create(262144); sh39_jemit(spec, entry, authored, false, true, 0); DBuffer authored_sha = d_buffer_create(64); winmd_sha256_hex(authored.data, authored.length, authored_sha);
        usize line = sh39_jnumber(metadata, actual, "source_line");
        if ok { sh39_contract39_record(spec, entry, id, kind, signature, hash, anchor, d_buffer_text(authored_sha), line, "", coverage, emitted); }
        d_put(reference, "## `"); d_put(reference, id); d_put(reference, "`\n\n"); sh39_fence(reference, signature);
        d_put(reference, "[Reviewed lifetime, limits, failure and safety contract](../../../"); d_put(reference, readme_path); d_put(reference, "#"); d_put(reference, anchor); d_put(reference, ")\n\n");
        if kind == "struct" || kind == "resource" {
            usize members = sh39_jfield(metadata, actual, "members"); usize fields = sh39_jfield(spec, entry, "fields"); usize field_index = 0;
            ok = ok && sh39_jkind(spec, fields, 2) && sh39_jcount(metadata, members) == sh39_jcount(spec, fields);
            while ok && field_index < sh39_jcount(metadata, members) {
                usize member = sh39_jat(metadata, members, field_index); usize field = sh39_jat(spec, fields, field_index);
                text name = sh39_jget(metadata, member, "name"); text field_id = text.concat(text.concat(id, "."), name); text field_anchor = text.concat(text.concat(anchor, "."), name);
                text field_signature = sh39_jget(metadata, member, "signature"); text field_sha = sh39_jget(metadata, member, "signature_sha256");
                ok = sh39_jget(spec, field, "name") == name && sh39_jget(spec, field, "signature") == field_signature && sh39_jget(spec, field, "signature_sha256") == field_sha && text.byte_length(sh39_jget(spec, field, "description")) >= 8;
                previous = ids.records.length; sh39_strings_add(ids, field_id); ok = ok && previous != ids.records.length;
                marker.length = 0; d_put(marker, "<a id=\""); d_put(marker, field_anchor); d_put(marker, "\"></a>"); ok = ok && native_contains(prose, d_buffer_text(marker));
                if ok { sh39_contract39_record(spec, entry, field_id, "field", field_signature, field_sha, field_anchor, d_buffer_text(authored_sha), line, sh39_jget(spec, field, "description"), coverage, emitted); }
                field_index = field_index + 1;
            }
        }
        d_buffer_destroy(marker); d_buffer_destroy(authored); d_buffer_destroy(authored_sha); index = index + 1;
    }
    if ok { ok = sh39_contract39_complete(root, spec, metadata); }
    d_put(coverage, "], \"execution_verified\": false}\n"); sh39_ref_trim(reference); d_put(reference, "\n");
    ok = ok && spec.ok && metadata.ok && bindings.ok && coverage.ok && reference.ok &&
        sh39_ref_add(outputs, "docs/sh39/generated/API_CONTRACT_COVERAGE.json", coverage) && sh39_ref_add(outputs, "docs/sh39/generated/API_REFERENCE.md", reference);
    if !ok { io.error("reference: reviewed SH39 contract/field/README/fixture drift; no SH39 contract outputs published\n"); }
    sh39_strings_destroy(ids); sh39_topics_destroy(bindings); sh39_jdestroy(spec); sh39_jdestroy(metadata); d_buffer_destroy(coverage); d_buffer_destroy(reference); return ok;
}

unsafe void sh39_topics_canonical(text source, ref DBuffer output) {
    usize length = text.byte_length(source);
    PackedBuffer tokens = PackedBuffer{length = 0, capacity = length + 2};
    PackedBuffer diagnostics = PackedBuffer{length = 0, capacity = length + 2};
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride()); ptr byte errors = memory.alloc(diagnostics.capacity * record_stride());
    lex_source(source, token_data, tokens, errors, diagnostics);
    if diagnostics.length != 0 { output.ok = false; }
    usize index = 0; usize count = tokens.length;
    if count > 0 { count = count - 1; }
    if count > 0 && span_equals_ascii(source, read_record_field(token_data, count - 1, 1), read_record_field(token_data, count - 1, 2), ";") { count = count - 1; }
    while index < count {
        if index != 0 { d_put(output, " "); }
        d_put_slice(output, source, read_record_field(token_data, index, 1), read_record_field(token_data, index, 2)); index = index + 1;
    }
    memory.free(token_data); memory.free(errors);
}

unsafe text sh39_topics_contract_canonical(ref Sh39ReferenceJson document, usize node) {
    if node >= document.nodes.length { document.ok = false; return ""; }
    if document.canonical_index == null {
        document.canonical_index = memory.alloc(document.nodes.length * size_of(usize));
        usize index = 0;
        while index < document.nodes.length { memory.store_usize(document.canonical_index + index * size_of(usize), 0); index = index + 1; }
    }
    usize stored = memory.load_usize(document.canonical_index + node * size_of(usize));
    if stored == 0 {
        text signature = sh39_jstr(document, node); DBuffer canonical = d_buffer_create(text.byte_length(signature) * 2 + 32);
        sh39_topics_canonical(signature, canonical);
        stored = lsp_json_span(document.strings.length, canonical.length) + 1;
        d_put(document.strings, d_buffer_text(canonical)); document.ok = document.ok && canonical.ok && document.strings.ok;
        memory.store_usize(document.canonical_index + node * size_of(usize), stored); d_buffer_destroy(canonical);
    }
    usize span = stored - 1;
    return text.from_utf8(document.strings.data + lsp_json_span_start(span), lsp_json_span_length(span));
}

unsafe usize sh39_topics_contract_match_scoped(ref Sh39ReferenceJson document, text module, text kind, text signature, text parent_id) {
    usize entries = sh39_jfield(document, 0, "entries"); usize index = 0; usize found = document.nodes.length;
    DBuffer canonical = d_buffer_create(text.byte_length(signature) + 32); sh39_topics_canonical(signature, canonical);
    while index < sh39_jcount(document, entries) {
        usize entry = sh39_jat(document, entries, index);
        bool scope_matches = kind != "field" || (parent_id != "" && starts_with_ascii(sh39_jget(document, entry, "api_id"), 0, text.concat(parent_id, ".")));
        if scope_matches && sh39_jget(document, entry, "module") == module && sh39_jget(document, entry, "kind") == kind {
            text candidate = sh39_topics_contract_canonical(document, sh39_jfield(document, entry, "signature"));
            if candidate == d_buffer_text(canonical) { if found != document.nodes.length { document.ok = false; } found = entry; }
        }
        index = index + 1;
    }
    d_buffer_destroy(canonical); return found;
}

unsafe usize sh39_topics_contract_match(ref Sh39ReferenceJson document, text module, text kind, text signature) {
    return sh39_topics_contract_match_scoped(document, module, kind, signature, "");
}

unsafe bool sh39_topics_has_alias(ref Sh39ReferenceBuild build, text id) {
    usize index = 0;
    while index < build.alias_count {
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + index * size_of(Sh39ReferenceAlias)));
        if alias.id == id { return true; } index = index + 1;
    }
    return false;
}

unsafe bool sh39_topics_contract_valid(text root, ref Sh39ReferenceBuild build, ref Sh39ReferenceJson document,
    usize entry, text module, text source, text source_sha, text readme_path, text prose, text anchor, bool sh39) {
    if sh39 && (!cli_release_has_suffix(readme_path, ".md") || readme_path == "docs/reference/API_CATALOG.md" ||
        starts_with_ascii(readme_path, 0, "docs/reference/sh29/") || starts_with_ascii(readme_path, 0, "docs/sh38/generated/") ||
        starts_with_ascii(readme_path, 0, "docs/sh39/generated/")) { return false; }
    if sh39_jget(document, entry, "module") != module || sh39_jget(document, entry, "source") != source ||
        sh39_jget(document, entry, "source_sha256") != source_sha || sh39_jget(document, entry, "readme") != readme_path ||
        sh39_jraw(document, sh39_jfield(document, entry, "execution_verified")) != "false" { return false; }
    usize coverage = sh39_jfield(document, entry, "coverage_kind");
    if sh39 || coverage < document.nodes.length {
        DBuffer authored = d_buffer_create(text.byte_length(prose) + 1); d_put(authored, prose);
        if sh39 {
            usize tail_marker = native_find(d_buffer_text(authored), "<!-- SH37-CONTRACTS -->");
            if tail_marker < authored.length { authored.length = tail_marker; }
            tail_marker = native_find(d_buffer_text(authored), "<!-- SH38-CONTRACT-INDEX -->");
            if tail_marker < authored.length { authored.length = tail_marker; }
        }
        usize references = sh39_jfield(document, entry, "documentation"); usize index = 0;
        if !sh39_jkind(document, references, 2) || sh39_jcount(document, references) == 0 { d_buffer_destroy(authored); return false; }
        while index < sh39_jcount(document, references) {
            if !sh39_ref_heading(d_buffer_text(authored), sh39_jstr(document, sh39_jat(document, references, index))) { d_buffer_destroy(authored); return false; }
            index = index + 1;
        }
        d_buffer_destroy(authored);
        if sh39_jget(document, entry, "readme_sha256") != sh39_topics_input_sha(build, readme_path) { return false; }
        if sh39 {
            usize fixtures = sh39_jfield(document, entry, "fixtures"); index = 0;
            if !sh39_jkind(document, fixtures, 2) || sh39_jcount(document, fixtures) == 0 { return false; }
            while index < sh39_jcount(document, fixtures) {
                usize fixture = sh39_jat(document, fixtures, index); text path = sh39_jget(document, fixture, "path");
                if !sh39_topics_id(sh39_jget(document, fixture, "id")) || !sh39_relative_path(path) { return false; }
                if !starts_with_ascii(path, 0, "tests/") && !starts_with_ascii(path, 0, "conformance/") &&
                    !starts_with_ascii(path, 0, "programs/") && !starts_with_ascii(path, 0, "docs/sh29_examples/") &&
                    !starts_with_ascii(path, 0, "compiler/selfhost/source/") { return false; }
                sh39_topics_read(root, path, build);
                if sh39_topics_input_sha(build, path) != sh39_jget(document, fixture, "sha256") { return false; }
                index = index + 1;
            }
        }
        return document.ok && build.ok;
    }
    DBuffer marker = d_buffer_create(text.byte_length(anchor) + 32); d_put(marker, "<a id=\""); d_put(marker, anchor); d_put(marker, "\"></a>");
    usize at = native_find(prose, d_buffer_text(marker));
    if at > text.byte_length(prose) { d_buffer_destroy(marker); return false; }
    usize start = at + marker.length; if readme_path == "standard_library/WINDOWS_API_REFERENCE.md" { start = at; }
    usize search_start = at + marker.length;
    DBuffer tail = d_buffer_create(text.byte_length(prose) - search_start + 1); d_put_slice(tail, prose, search_start, text.byte_length(prose) - search_start);
    usize next = native_find(d_buffer_text(tail), "<a id=\""); usize end = text.byte_length(prose);
    if next <= tail.length { end = search_start + next; }
    DBuffer section = d_buffer_create(end - start + 1); d_put_slice(section, prose, start, end - start);
    DBuffer hash = d_buffer_create(64); winmd_sha256_hex(section.data, section.length, hash);
    bool ok = d_buffer_text(hash) == sh39_jget(document, entry, "contract_sha256") && section.length >= 35 &&
        sh39_jcount(document, sh39_jfield(document, entry, "sections")) != 0;
    d_buffer_destroy(marker); d_buffer_destroy(tail); d_buffer_destroy(section); d_buffer_destroy(hash); return ok;
}

unsafe void sh39_topics_api_row(text root, ref Sh39ReferenceBuild build, ref Sh39ReferenceJson declarations,
    usize source, usize declaration, text module, text kind, text signature, text name, text parent_id,
    ptr byte contracts, usize documents, ref DBuffer api, ref usize emitted) {
    usize selected = documents; usize matched = 0; usize document_index = 0;
    while document_index < documents {
        ref Sh39ReferenceJson document = *(reinterpret(ptr Sh39ReferenceJson, contracts + document_index * size_of(Sh39ReferenceJson)));
        usize entry = sh39_topics_contract_match_scoped(document, module, kind, signature, parent_id);
        if entry < document.nodes.length {
            if selected != documents { build.ok = false; }
            selected = document_index; matched = entry;
        }
        build.ok = build.ok && document.ok; document_index = document_index + 1;
    }
    if selected == documents {
        io.error("reference: missing reviewed declaration/field contract "); io.error(module); io.error("."); io.error(name); io.error("\n"); build.ok = false; return;
    }
    ref Sh39ReferenceJson contract = *(reinterpret(ptr Sh39ReferenceJson, contracts + selected * size_of(Sh39ReferenceJson)));
    text id = sh39_jget(contract, matched, "api_id"); text readme_path = sh39_jget(contract, matched, "readme");
    text anchor = ""; usize anchor_field = sh39_jfield(contract, matched, "readme_anchor");
    if anchor_field == contract.nodes.length { anchor_field = sh39_jfield(contract, matched, "anchor"); }
    anchor = sh39_jstr(contract, anchor_field);
    text source_path = sh39_jget(declarations, source, "source"); text source_sha = sh39_jget(declarations, source, "source_sha256");
    text prose = sh39_topics_read(root, readme_path, build);
    bool hosted = starts_with_ascii(module, 0, "system."); text topic_id = "api.windows";
    if hosted { topic_id = text.concat("api.", module); }
    usize topic = sh39_topics_find(build, topic_id);
    if topic < build.topic_count {
        ref Sh39ReferenceTopic existing = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + topic * size_of(Sh39ReferenceTopic)));
        if existing.origin != readme_path {
            DBuffer path_sha = d_buffer_create(64); sh39_sha_text(readme_path, path_sha);
            DBuffer qualified = d_buffer_create(512); d_put(qualified, topic_id); d_put(qualified, ".contract-"); d_put_raw(qualified, path_sha.data, 12);
            topic_id = text.concat("", d_buffer_text(qualified)); topic = sh39_topics_find(build, topic_id);
            d_buffer_destroy(path_sha); d_buffer_destroy(qualified);
        }
    }
    if topic == build.topic_count { sh39_topics_add(build, topic_id, text.concat(module, " API contracts"), readme_path, "", prose, "topic", false); topic = build.topic_count - 1; }
    if !sh39_topics_has_alias(build, module) { sh39_topics_alias(build, module, topic, module); }
    if !hosted && !sh39_topics_has_alias(build, text.concat("api.", module)) { sh39_topics_alias(build, text.concat("api.", module), topic, ""); }
    DBuffer marker = d_buffer_create(text.byte_length(anchor) + 32); d_put(marker, "<a id=\""); d_put(marker, anchor); d_put(marker, "\"></a>");
    bool valid = native_contains(prose, d_buffer_text(marker)) && sh39_topics_contract_valid(root, build, contract, matched, module, source_path, source_sha, readme_path, prose, anchor, selected == 3);
    d_buffer_destroy(marker);
    if !valid { io.error("reference: stale or incomplete reviewed contract "); io.error(id); io.error("\n"); build.ok = false; return; }
    sh39_topics_alias(build, id, topic, anchor);
    if anchor != id && !sh39_topics_has_alias(build, anchor) { sh39_topics_alias(build, anchor, topic, anchor); }
    if kind == "function" {
        text spelling = text.concat(text.concat(module, "."), name);
        if spelling != id && !sh39_topics_has_alias(build, spelling) { sh39_topics_alias(build, spelling, topic, anchor); }
    }
    DBuffer canonical = d_buffer_create(text.byte_length(signature) + 64); sh39_topics_canonical(signature, canonical);
    DBuffer identity = d_buffer_create(canonical.length + text.byte_length(module) + text.byte_length(parent_id) + 16);
    d_put(identity, module); d_put(identity, "\n");
    if kind == "field" { d_put(identity, parent_id); d_put(identity, "\n"); }
    d_put(identity, d_buffer_text(canonical)); DBuffer digest = d_buffer_create(64); winmd_sha256_hex(identity.data, identity.length, digest);
    if emitted != 0 { d_put(api, ",\n"); }
    d_put(api, "{\"api_id\": "); sh39_json_text(api, id); d_put(api, ", \"source_declaration_id\": \"");
    if kind == "field" { d_put(api, "field-"); } else { d_put(api, "decl-"); }
    d_put_raw(api, digest.data, 24); d_put(api, "\", \"module\": "); sh39_json_text(api, module); d_put(api, ", \"kind\": "); sh39_json_text(api, kind);
    d_put(api, ", \"signature\": "); sh39_json_text(api, signature); d_put(api, ", \"source\": "); sh39_json_text(api, source_path);
    d_put(api, ", \"line\": "); d_put_usize(api, sh39_jnumber(declarations, declaration, "source_line"));
    d_put(api, ", \"source_sha256\": "); sh39_json_text(api, source_sha); d_put(api, ", \"readme\": "); sh39_json_text(api, readme_path);
    d_put(api, ", \"anchor\": "); sh39_json_text(api, anchor); d_put(api, ", \"topic_id\": "); sh39_json_text(api, topic_id);
    d_put(api, ", \"support\": \"source_declaration_and_authored_contract\", \"execution_verified\": false, \"contract_sha256\": ");
    sh39_json_text(api, sh39_jget(contract, matched, "contract_sha256"));
    d_put(api, ", \"contract_sections\": "); usize sections = sh39_jfield(contract, matched, "documentation");
    if sections == contract.nodes.length { sections = sh39_jfield(contract, matched, "sections"); }
    sh39_jemit(contract, sections, api, false, false, 0); d_put(api, ", \"example_status\": \"authored_contract_execution_separate\"}");
    if kind == "field" { build.api_fields = build.api_fields + 1; } else { build.api_declarations = build.api_declarations + 1; }
    emitted = emitted + 1; d_buffer_destroy(canonical); d_buffer_destroy(identity); d_buffer_destroy(digest);
}

unsafe void sh39_topics_api(text root, ref Sh39ReferenceBuild build) {
    DBuffer metadata_raw = d_buffer_create(16777216); DBuffer catalog = d_buffer_create(16777216);
    build.ok = build.ok && sh39_reference_inventory(sh39_reference_path(root, "standard_library/openc.project.json"), metadata_raw, catalog);
    Sh39ReferenceJson declarations = sh39_jcreate(d_buffer_text(metadata_raw)); d_buffer_destroy(metadata_raw); d_buffer_destroy(catalog);
    ptr byte contracts = memory.alloc(4 * size_of(Sh39ReferenceJson)); usize index = 0;
    while index < 3 {
        text path = "docs/reference/HOSTED_CONTRACT_COVERAGE.json";
        if index == 1 { path = "docs/reference/WINDOWS_CONTRACT_COVERAGE.json"; }
        if index == 2 { path = "docs/sh38/generated/API_CONTRACT_COVERAGE.json"; }
        *(reinterpret(ptr Sh39ReferenceJson, contracts + index * size_of(Sh39ReferenceJson))) = sh39_jcreate(sh39_topics_read(root, path, build)); index = index + 1;
    }
    ptr byte optional_data; usize optional_length;
    status loaded_optional = file.read_bytes_raw(sh39_reference_path(root, "docs/sh39/library_contracts.json"), out optional_data, out optional_length);
    if loaded_optional.ok {
        memory.free(optional_data);
        sh39_topics_read(root, "docs/sh39/library_contracts.json", build);
        Sh39ReferenceOutputs current = sh39_ref_outputs();
        build.ok = build.ok && sh39_reference_contracts39(root, current);
        text stored = sh39_topics_read(root, "docs/sh39/generated/API_CONTRACT_COVERAGE.json", build);
        usize record = sh39_ref_lookup(current, "docs/sh39/generated/API_CONTRACT_COVERAGE.json");
        if record >= current.records.length || sh39_ref_value(current, record) != stored { build.ok = false; }
        *(reinterpret(ptr Sh39ReferenceJson, contracts + 3 * size_of(Sh39ReferenceJson))) = sh39_jcreate(stored);
        ref Sh39ReferenceJson additions = *(reinterpret(ptr Sh39ReferenceJson, contracts + 3 * size_of(Sh39ReferenceJson)));
        build.ok = build.ok && additions.ok && sh39_jget(additions, 0, "schema") == "openc.sh39.api_contract_coverage.v1" && sh39_jget(additions, 0, "evidence_state") == "AUTHORED_NOT_QUALIFIED";
        sh39_ref_outputs_destroy(current);
    } else { *(reinterpret(ptr Sh39ReferenceJson, contracts + 3 * size_of(Sh39ReferenceJson))) = sh39_jcreate("{\"entries\": []}"); }
    text windows = sh39_topics_read(root, "standard_library/WINDOWS_API_REFERENCE.md", build);
    sh39_topics_add(build, "api.windows", "Windows, COM, WinRT and raw API contracts", "standard_library/WINDOWS_API_REFERENCE.md", "", windows, "topic", false);
    usize sources = sh39_jfield(declarations, 0, "sources"); usize source_index = 0; usize emitted = 0;
    DBuffer api = d_buffer_create(8388608); d_put(api, "{\"schema\": \"openc.sh29.api.v1\", \"entries\": [\n"); text previous_module = "";
    while build.ok && source_index < sh39_jcount(declarations, sources) {
        usize source = sh39_jat(declarations, sources, source_index); text module = sh39_jget(declarations, source, "module");
        if module != previous_module { build.api_modules = build.api_modules + 1; previous_module = module; }
        sh39_topics_read(root, sh39_jget(declarations, source, "source"), build);
        if sh39_topics_input_sha(build, sh39_jget(declarations, source, "source")) != sh39_jget(declarations, source, "source_sha256") { build.ok = false; }
        usize entries = sh39_jfield(declarations, source, "declarations"); index = 0;
        while build.ok && index < sh39_jcount(declarations, entries) {
            usize declaration = sh39_jat(declarations, entries, index); text kind = sh39_jget(declarations, declaration, "kind"); text name = sh39_jget(declarations, declaration, "name");
            text signature = sh39_jget(declarations, declaration, "signature");
            sh39_topics_api_row(root, build, declarations, source, declaration, module, kind, signature, name, "", contracts, 4, api, emitted);
            if kind == "struct" || kind == "resource" {
                usize members = sh39_jfield(declarations, declaration, "members"); usize member_index = 0;
                while build.ok && member_index < sh39_jcount(declarations, members) {
                    usize member = sh39_jat(declarations, members, member_index);
                    text field_signature = sh39_jget(declarations, member, "signature");
                    text parent = ""; usize document_index = 0;
                    while document_index < 4 {
                        ref Sh39ReferenceJson document = *(reinterpret(ptr Sh39ReferenceJson, contracts + document_index * size_of(Sh39ReferenceJson)));
                        usize matched = sh39_topics_contract_match(document, module, kind, signature);
                        if matched < document.nodes.length { parent = sh39_jget(document, matched, "api_id"); }
                        document_index = document_index + 1;
                    }
                    sh39_topics_api_row(root, build, declarations, source, declaration, module, "field", field_signature, sh39_jget(declarations, member, "name"), parent, contracts, 4, api, emitted);
                    member_index = member_index + 1;
                }
            }
            index = index + 1;
        }
        source_index = source_index + 1;
    }
    usize contracted = 0; index = 0;
    while index < 4 {
        ref Sh39ReferenceJson document = *(reinterpret(ptr Sh39ReferenceJson, contracts + index * size_of(Sh39ReferenceJson)));
        contracted = contracted + sh39_jcount(document, sh39_jfield(document, 0, "entries"));
        build.ok = build.ok && document.ok; sh39_jdestroy(document); index = index + 1;
    }
    if contracted != emitted { build.ok = false; io.error("reference: missing or orphaned API/field contract records\n"); }
    d_put(api, "]}\n"); sh39_topics_metadata(build, "api", api);
    build.ok = build.ok && declarations.ok; sh39_jdestroy(declarations); memory.free(contracts); d_buffer_destroy(api);
}
