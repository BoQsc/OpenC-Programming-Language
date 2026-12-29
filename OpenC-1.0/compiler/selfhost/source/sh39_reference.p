import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39ReferenceCounts {
    usize functions;
    usize resources;
    usize structs;
    usize enums;
    usize constants;
    usize members;
    usize private_external;
    usize modules;
    usize sources;
}

text sh39_reference_path(text root, text relative) {
    return text.concat(text.concat(root, "/"), relative);
}

text sh39_reference_option(text value, usize prefix) {
    text result;
    status sliced = text.slice(value, prefix, text.length(value), out result);
    if !sliced.ok { return ""; }
    return result;
}

Sh39ReferenceCounts sh39_counts_create() {
    return Sh39ReferenceCounts{functions = 0, resources = 0, structs = 0,
        enums = 0, constants = 0, members = 0, private_external = 0, modules = 0, sources = 0};
}

usize sh39_counts_total(ref Sh39ReferenceCounts counts) {
    return counts.functions + counts.resources + counts.structs + counts.enums + counts.constants;
}

unsafe void sh39_counts_unit(ref Sh39ReferenceCounts counts, ref Sh39MetadataUnit unit) {
    usize node = 0;
    while node < unit.syntax.length {
        if sh39_unit_exported(unit, node) {
            usize kind = read_record_field(unit.syntax_data, node, 0);
            if kind == 2 { counts.functions = counts.functions + 1; }
            if kind == 3 { counts.structs = counts.structs + 1; }
            if kind == 4 { counts.resources = counts.resources + 1; }
            if kind == 5 { counts.enums = counts.enums + 1; }
            if kind == 7 { counts.constants = counts.constants + 1; }
        }
        node = node + 1;
    }
    counts.members = counts.members + unit.members;
    counts.private_external = counts.private_external + unit.private_external;
    counts.sources = counts.sources + 1;
}

usize sh39_reference_category(text module) {
    if starts_with_ascii(module, 0, "system.") { return 0; }
    if starts_with_ascii(module, 0, "windows.raw.") { return 3; }
    if module == "windows.com" || module == "windows.winrt" { return 2; }
    if starts_with_ascii(module, 0, "windows.") { return 1; }
    return 4;
}

text sh39_reference_category_name(usize category) {
    if category == 0 { return "Hosted"; }
    if category == 1 { return "Friendly Windows"; }
    if category == 2 { return "COM / WinRT"; }
    if category == 3 { return "Generated raw"; }
    return "Other";
}

unsafe void sh39_fence(ref DBuffer output, text value) {
    usize maximum = 2;
    usize run = 0;
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        if byte_at_or_zero(value, cursor) == 96 { run = run + 1; }
        else { run = 0; }
        if run > maximum { maximum = run; }
        cursor = cursor + 1;
    }
    cursor = 0;
    while cursor <= maximum { d_put_byte(output, 96); cursor = cursor + 1; }
    d_put(output, "openc\n"); d_put(output, value); d_put(output, "\n");
    cursor = 0;
    while cursor <= maximum { d_put_byte(output, 96); cursor = cursor + 1; }
    d_put(output, "\n\n");
}

unsafe void sh39_catalog_source(ref Sh39MetadataUnit unit, text module, text relative, ref DBuffer output) {
    d_put(output, "Source: ["); d_put(output, relative); d_put(output, "](../../"); d_put(output, relative);
    d_put(output, ").\n\nSource SHA-256: `"); d_put(output, d_buffer_text(unit.source_sha256));
    d_put(output, "`.\n\n"); d_put_usize(output, unit.exports);
    d_put(output, " public declarations; "); d_put_usize(output, unit.private_external);
    d_put(output, " private external provider declarations excluded.\n\n");
    if unit.exports == 0 { d_put(output, "No exported declarations.\n\n"); }
    usize node = 0;
    DBuffer signature = d_buffer_create(unit.source.length + 1);
    while node < unit.syntax.length {
        if sh39_unit_exported(unit, node) {
            signature.length = 0;
            sh39_unit_signature(unit, node, signature);
            text name = sh39_node_name(unit, node);
            if module == "system.script" && (name == "print" || name == "println" || name == "write" || name == "append") {
                d_put(output, "Source adapter declaration; the frontend additionally provides the closed multipart family documented in [system.script](../../standard_library/system.script/README.md).\n\n");
            }
            d_put(output, "### `"); d_put(output, name); d_put(output, "` (");
            usize kind = read_record_field(unit.syntax_data, node, 0);
            if kind == 2 && sh39_unit_prefix(unit, node, "external") { d_put(output, "external function"); }
            else { d_put(output, sh39_kind_name(kind)); }
            d_put(output, ")\n\n[Source line ");
            SourcePosition position = position_at(d_buffer_text(unit.source), read_record_field(unit.syntax_data, node, 1));
            d_put_usize(output, position.line); d_put(output, "](../../"); d_put(output, relative);
            d_put(output, "#L"); d_put_usize(output, position.line); d_put(output, ")\n\n");
            sh39_fence(output, d_buffer_text(signature));
        }
        node = node + 1;
    }
    d_buffer_destroy(signature);
}

bool sh39_module_name(text value) {
    if text.byte_length(value) == 0 { return false; }
    usize cursor = 0;
    bool first = true;
    while cursor < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, cursor);
        if octet == 46 {
            if first { return false; }
            first = true;
        } else {
            if first && !is_identifier_start(octet) { return false; }
            if !is_identifier_continue(octet) { return false; }
            first = false;
        }
        cursor = cursor + 1;
    }
    return !first;
}

unsafe void sh39_catalog_header(ref DBuffer output) {
    d_put(output, "# API declaration catalog\n\n");
    d_put(output, "Generated by `openc tool reference --phase=catalog` from [standard_library/openc.project.json](../../standard_library/openc.project.json). Do not edit by hand.\n\n");
    d_put(output, "This is an inventory of current source declarations, not a guarantee that every API is implemented or available in every compiler, runtime, target, or execution mode. It is not a runtime qualification report.\n\n");
    d_put(output, "Public means an explicit `export` declaration. Private external provider declarations are excluded; explicitly exported external declarations are included. The native compiler lexer and declaration parser supply the inventory; overloads are counted separately. Unknown syntax, diagnostics, conditional top-level declarations, or export parity mismatches fail closed.\n\n");
    d_put(output, "Function signatures preserve source spelling, parameters and ownership qualifiers; bodies are replaced by `;`. Exported resources and structs include every field; enums include variants and explicit values; constants retain source initializers. No byte offsets, packing or ABI sizes are inferred.\n\n");
    d_put(output, "Generated raw metadata records in comments are not public OpenC declarations and are not promoted into callable APIs. Metadata counts returned by raw queries likewise do not count as callable declarations.\n\n");
    d_put(output, "## Compiler-only operations outside this inventory\n\n");
    d_put(output, "Intrinsics such as `memory.alloc` are not exported source declarations and are outside this catalog; no intrinsic signatures are synthesized. SH-38's `text(parts...)` is a language constructor, including Core. The `system.script` source adapters additionally have compiler-supported closed multipart families; see [SH-38](../sh38/README.md) for arity, conversion, result limits and ownership. No fictional variadic source declarations are inserted.\n\n");
    d_put(output, "Full Reference is the first reading path; Practical Guide and Foundations are complementary views, not replacement authorities. Shared contract IDs, expected fixtures and execution evidence remain authoritative in their authored inputs; declaration generation does not requalify them.\n\n## Coverage\n\n");
}

unsafe bool sh39_reference_inventory(text project_path, ref DBuffer metadata, ref DBuffer catalog) {
    DBuffer input = sh39_gate_read(project_path, 131072);
    ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    if !input.ok || !sh28_utf8_valid(d_buffer_text(input)) { io.error("reference: project missing, invalid UTF-8 or exceeds 128 KiB\n"); return false; }
    text project = source_without_initial_bom(d_buffer_text(input));
    DBuffer project_bytes = d_buffer_create(text.byte_length(project) + 1);
    d_put(project_bytes, project);
    scope d_buffer_destroy(project_bytes);
    usize capacity = text.byte_length(project) + 2;
    PackedBuffer modules = PackedBuffer{length = 0, capacity = capacity};
    PackedBuffer sources = PackedBuffer{length = 0, capacity = capacity};
    ptr byte module_data = memory.alloc(capacity * record_stride());
    ptr byte source_data = memory.alloc(capacity * record_stride());
    scope memory.free(module_data); scope memory.free(source_data);
    if !project_parse_json(project, module_data, modules, source_data, sources) || modules.length == 0 {
        io.error("reference: invalid or empty library project\n"); return false;
    }
    project_sort_modules(project, module_data, modules);
    DBuffer table = d_buffer_create(4194304);
    DBuffer body = d_buffer_create(16777216);
    ptr byte category_data = memory.alloc(5 * size_of(Sh39ReferenceCounts));
    usize category = 0;
    while category < 5 {
        *(reinterpret(ptr Sh39ReferenceCounts, category_data + category * size_of(Sh39ReferenceCounts))) = sh39_counts_create();
        category = category + 1;
    }
    Sh39ReferenceCounts total = sh39_counts_create();
    d_put(metadata, "{\n  \"schema\": \"openc.public_metadata.v1\",\n  \"producer\": \"openc tool metadata\",\n");
    d_put(metadata, "  \"authority\": \"Explicit source exports; not ABI layout or execution evidence\",\n");
    d_put(metadata, "  \"normalization\": \"UTF-8 without BOM; CRLF to LF; byte offsets refer to normalized source\",\n");
    d_put(metadata, "  \"reading_order\": [\"Full Reference\", \"Practical Guide\", \"Foundations\"],\n  \"sources\": [\n");
    bool ok = true;
    usize module_record = 0;
    usize emitted_sources = 0;
    while ok && module_record < modules.length {
        text module = text.from_utf8(project_bytes.data + read_record_field(module_data, module_record, 0), read_record_field(module_data, module_record, 1));
        if !sh39_module_name(module) { ok = false; break; }
        if module_record > 0 {
            text previous = text.from_utf8(project_bytes.data + read_record_field(module_data, module_record - 1, 0), read_record_field(module_data, module_record - 1, 1));
            if previous == module { ok = false; break; }
        }
        usize first = read_record_field(module_data, module_record, 2);
        usize count = read_record_field(module_data, module_record, 3);
        if count == 0 { ok = false; break; }
        category = sh39_reference_category(module);
        ref Sh39ReferenceCounts group = *(reinterpret(ptr Sh39ReferenceCounts, category_data + category * size_of(Sh39ReferenceCounts)));
        group.modules = group.modules + 1;
        total.modules = total.modules + 1;
        Sh39ReferenceCounts module_counts = sh39_counts_create();
        DBuffer links = d_buffer_create(65536);
        d_put(body, "## "); d_put(body, module); d_put(body, "\n\n");
        usize source_index = 0;
        while ok && source_index < count {
            usize source_record = first + source_index;
            text filename = text.from_utf8(project_bytes.data + read_record_field(source_data, source_record, 0), read_record_field(source_data, source_record, 1));
            usize length = text.byte_length(filename);
            if !sh39_relative_path(filename) || length < 3 || !span_equals_ascii(filename, length - 2, 2, ".p") {
                ok = false; break;
            }
            usize prior = 0;
            while prior < source_record {
                text previous_source = text.from_utf8(project_bytes.data + read_record_field(source_data, prior, 0), read_record_field(source_data, prior, 1));
                if previous_source == filename { ok = false; break; }
                prior = prior + 1;
            }
            if !ok { break; }
            DBuffer relative = d_buffer_create(length + 32);
            d_put(relative, "standard_library/"); d_put(relative, filename);
            ptr byte raw_data;
            usize raw_length;
            status read = file.read_bytes_raw(sh39_reference_path(path.directory(project_path), filename), out raw_data, out raw_length);
            if !read.ok { d_buffer_destroy(relative); ok = false; break; }
            Sh39MetadataUnit unit = sh39_unit_create(text.from_utf8(raw_data, raw_length));
            memory.free(raw_data);
            if !unit.ok {
                io.error("reference: frontend rejected "); io.error(filename); io.error("\n");
                sh39_unit_destroy(unit); d_buffer_destroy(relative); ok = false; break;
            }
            sh39_counts_unit(total, unit); sh39_counts_unit(group, unit); sh39_counts_unit(module_counts, unit);
            if source_index != 0 { d_put(links, ", "); }
            d_put(links, "[source](../../"); d_put(links, d_buffer_text(relative)); d_put(links, ")");
            sh39_catalog_source(unit, module, d_buffer_text(relative), body);
            if emitted_sources != 0 { d_put(metadata, ",\n"); }
            d_put(metadata, "    {\"module\": "); sh39_json_text(metadata, module);
            d_put(metadata, ", \"source\": "); sh39_json_text(metadata, d_buffer_text(relative));
            d_put(metadata, ", \"source_sha256\": "); sh39_json_text(metadata, d_buffer_text(unit.source_sha256));
            d_put(metadata, ", \"private_external_excluded\": "); d_put_usize(metadata, unit.private_external);
            d_put(metadata, ", \"lexical_export_parity\": "); d_put_usize(metadata, unit.exports);
            d_put(metadata, ", \"declarations\": [");
            usize node = 0;
            usize emitted = 0;
            while node < unit.syntax.length {
                if sh39_unit_exported(unit, node) {
                    if emitted != 0 { d_put(metadata, ", "); }
                    sh39_put_declaration(unit, node, module, metadata);
                    emitted = emitted + 1;
                }
                node = node + 1;
            }
            d_put(metadata, "]}");
            emitted_sources = emitted_sources + 1;
            sh39_unit_destroy(unit); d_buffer_destroy(relative);
            source_index = source_index + 1;
        }
        d_put(table, "| `"); d_put(table, module); d_put(table, "` | ");
        d_put_usize(table, sh39_counts_total(module_counts)); d_put(table, " | ");
        d_put_usize(table, module_counts.members); d_put(table, " | "); d_put(table, d_buffer_text(links)); d_put(table, " |\n");
        if !links.ok { ok = false; }
        d_buffer_destroy(links);
        module_record = module_record + 1;
    }
    d_put(metadata, "\n  ],\n  \"counts\": {\"modules\": "); d_put_usize(metadata, total.modules);
    d_put(metadata, ", \"sources\": "); d_put_usize(metadata, total.sources);
    d_put(metadata, ", \"declarations\": "); d_put_usize(metadata, sh39_counts_total(total));
    d_put(metadata, ", \"fields_or_variants\": "); d_put_usize(metadata, total.members);
    d_put(metadata, ", \"private_external_excluded\": "); d_put_usize(metadata, total.private_external);
    d_put(metadata, "},\n  \"execution_verified\": false\n}\n");
    sh39_catalog_header(catalog);
    d_put_usize(catalog, total.modules); d_put(catalog, " modules; "); d_put_usize(catalog, total.sources);
    d_put(catalog, " project source entries; "); d_put_usize(catalog, sh39_counts_total(total));
    d_put(catalog, " public declarations; "); d_put_usize(catalog, total.members);
    d_put(catalog, " aggregate fields/enum variants; "); d_put_usize(catalog, total.private_external);
    d_put(catalog, " private external provider declarations excluded.\n\n");
    d_put(catalog, "| Surface | Modules | Functions | Resources | Structs | Enums | Constants |\n| --- | ---: | ---: | ---: | ---: | ---: | ---: |\n");
    category = 0;
    while category < 5 {
        ref Sh39ReferenceCounts selected = *(reinterpret(ptr Sh39ReferenceCounts, category_data + category * size_of(Sh39ReferenceCounts)));
        if selected.modules != 0 {
            d_put(catalog, "| "); d_put(catalog, sh39_reference_category_name(category)); d_put(catalog, " | ");
            d_put_usize(catalog, selected.modules); d_put(catalog, " | "); d_put_usize(catalog, selected.functions);
            d_put(catalog, " | "); d_put_usize(catalog, selected.resources); d_put(catalog, " | "); d_put_usize(catalog, selected.structs);
            d_put(catalog, " | "); d_put_usize(catalog, selected.enums); d_put(catalog, " | "); d_put_usize(catalog, selected.constants);
            d_put(catalog, " |\n");
        }
        category = category + 1;
    }
    memory.free(category_data);
    d_put(catalog, "\nZero counts mean no such public declarations exist in these project sources; they are not omitted sections.\n\n");
    d_put(catalog, "| Module | Public declarations | Fields / variants | Source |\n| --- | ---: | ---: | ---: | --- |\n");
    d_put(catalog, d_buffer_text(table)); d_put(catalog, "\n"); d_put(catalog, d_buffer_text(body));
    while catalog.length > 1 && *(catalog.data + catalog.length - 1) == cast(byte, 10) &&
        *(catalog.data + catalog.length - 2) == cast(byte, 10) { catalog.length = catalog.length - 1; }
    ok = ok && table.ok && body.ok && metadata.ok && catalog.ok;
    d_buffer_destroy(table); d_buffer_destroy(body);
    if !ok { io.error("reference: invalid inventory, duplicate input, or generation capacity exceeded\n"); }
    return ok;
}

unsafe bool sh39_reference_output(text filename, ref DBuffer output, bool check) {
    if !output.ok { return false; }
    if check {
        ptr byte data; usize length;
        status loaded = coff_read_bounded(filename, output.capacity, out data, out length);
        if !loaded.ok { io.error("reference: missing output "); io.error(filename); io.error("\n"); return false; }
        bool equal = length == output.length;
        usize cursor = 0;
        while equal && cursor < length {
            if *(data + cursor) != *(output.data + cursor) { equal = false; }
            cursor = cursor + 1;
        }
        memory.free(data);
        if !equal { io.error("reference: stale output "); io.error(filename); io.error("\n"); }
        return equal;
    }
    status written = coff_write_text(filename, d_buffer_text(output));
    if !written.ok { io.error("reference: could not write "); io.error(filename); io.error("\n"); }
    return written.ok;
}

unsafe i32 sh39_reference_command() {
    text root = ".";
    text phase = "all";
    bool check = false;
    bool refresh_commands = false;
    usize argument = 2;
    while argument < process.argument_count() {
        text value = process.argument(argument);
        if starts_with_ascii(value, 0, "--root=") { root = sh39_reference_option(value, 7); }
        else if starts_with_ascii(value, 0, "--phase=") { phase = sh39_reference_option(value, 8); }
        else if value == "--check" && !check { check = true; }
        else if value == "--refresh-commands" && !refresh_commands { refresh_commands = true; }
        else { io.error("usage: openc tool reference [--root=ROOT] [--phase=all|topics|catalog|contracts37|cases37|contracts38|contracts39|foundations|guides] [--check|--refresh-commands]\n"); return 64; }
        argument = argument + 1;
    }
    if text.byte_length(root) == 0 { return 64; }
    if refresh_commands || phase == "all" || phase == "topics" { return sh39_reference_pipeline_command(); }
    if phase == "contracts37" || phase == "cases37" || phase == "contracts38" || phase == "contracts39" || phase == "foundations" || phase == "guides" {
        Sh39ReferenceOutputs outputs = sh39_ref_outputs();
        bool contracts_ok = false;
        if phase == "contracts37" { contracts_ok = sh39_reference_contracts37(root, outputs); }
        else if phase == "cases37" { contracts_ok = sh39_reference_cases37(root, outputs); }
        else if phase == "contracts38" { contracts_ok = sh39_reference_contracts38(root, outputs); }
        else if phase == "contracts39" { contracts_ok = sh39_reference_contracts39(root, outputs); }
        else if phase == "foundations" { contracts_ok = sh39_reference_foundations(root, outputs); }
        else { contracts_ok = sh39_reference_guides(root, outputs); }
        if contracts_ok { contracts_ok = sh39_ref_publish(root, outputs, check); }
        sh39_ref_outputs_destroy(outputs);
        if !contracts_ok { return 1; }
        io.println("reference selected phase complete (not execution qualification)"); return 0;
    }
    if phase != "catalog" {
        io.error("reference: unknown producer phase\n"); return 64;
    }
    if text.byte_length(root) == 0 { return 64; }
    DBuffer metadata = d_buffer_create(16777216);
    DBuffer catalog = d_buffer_create(16777216);
    bool ok = sh39_reference_inventory(sh39_reference_path(root, "standard_library/openc.project.json"), metadata, catalog);
    if ok { ok = sh39_reference_output(sh39_reference_path(root, "docs/reference/API_CATALOG.md"), catalog, check); }
    d_buffer_destroy(metadata); d_buffer_destroy(catalog);
    if !ok { return 1; }
    if check { io.println("reference catalog CHECK PASS (not full-pipeline qualification)"); }
    else { io.println("reference catalog GENERATED (not execution qualification)"); }
    return 0;
}

unsafe i32 sh39_metadata_command() {
    text root = ".";
    text project = "";
    text output = "";
    bool check = false;
    usize argument = 2;
    while argument < process.argument_count() {
        text value = process.argument(argument);
        if starts_with_ascii(value, 0, "--root=") { root = sh39_reference_option(value, 7); }
        else if starts_with_ascii(value, 0, "--project=") { project = sh39_reference_option(value, 10); }
        else if starts_with_ascii(value, 0, "--output=") { output = sh39_reference_option(value, 9); }
        else if value == "--check" && !check { check = true; }
        else { io.error("usage: openc tool metadata [--root=ROOT] [--project=PROJECT] [--output=FILE] [--check]\n"); return 64; }
        argument = argument + 1;
    }
    if text.byte_length(root) == 0 || (check && text.byte_length(output) == 0) { return 64; }
    if text.byte_length(project) == 0 { project = sh39_reference_path(root, "standard_library/openc.project.json"); }
    DBuffer metadata = d_buffer_create(16777216);
    DBuffer catalog = d_buffer_create(16777216);
    bool ok = sh39_reference_inventory(project, metadata, catalog);
    if ok {
        if text.byte_length(output) != 0 { ok = sh39_reference_output(output, metadata, check); }
        else { io.print(d_buffer_text(metadata)); }
    }
    d_buffer_destroy(metadata); d_buffer_destroy(catalog);
    if !ok { return 1; }
    return 0;
}
