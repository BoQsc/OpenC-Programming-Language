import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 sh39_refresh_command() {
    text root = "."; text output = ""; usize seen = 0; usize argument = 2;
    while argument < process.argument_count() {
        text value = process.argument(argument);
        if cli_has_prefix(value, "--root=") && (seen & 1) == 0 { root = cli_remove_prefix(value, "--root="); seen = seen | 1; }
        else if cli_has_prefix(value, "--output=") && (seen & 2) == 0 { output = cli_remove_prefix(value, "--output="); seen = seen | 2; }
        else { return 64; }
        argument = argument + 1;
    }
    if root == "" || output == "" { return 64; }
    root = sh39_workflow_absolute(root); if root == "" { return 64; } scope sh28_platform_release_text(root);
    output = sh39_workflow_absolute(output); if output == "" { return 64; } scope sh28_platform_release_text(output);
    text compiler = process.executable_path(); DBuffer identity = d_buffer_create(65); DBuffer rows = d_buffer_create(32768);
    ptr byte identity_owner = reinterpret(ptr byte, &identity); scope d_buffer_destroy_owner(identity_owner);
    ptr byte rows_owner = reinterpret(ptr byte, &rows); scope d_buffer_destroy_owner(rows_owner);
    if !cli_workflow_sha256(compiler, identity) || !sh39_digest_valid(d_buffer_text(identity)) ||
        sh39_links_attributes(output) != 4294967295 || !cli_release_ensure_directory(output) { return 1; }
    text names = "assets\0register-inputs\0commands\0reference\0resources\0register-outputs\0topics\0reference-check\0resources-check\0registration-check\0assets-check\0";
    text commands = "tool assets\0tool register\0tool reference --refresh-commands\0tool reference\0tool resources\0tool register\0tool reference --phase=topics\0tool reference --check\0tool resources --check\0tool register --check\0tool assets --check\0";
    usize started; usize frequency; status clock = sh39_host_ticks(out started, out frequency); if !clock.ok { return 1; } bool ok = frequency != 0; usize stage = 0;
    while ok && stage < 11 {
        usize now; usize current_frequency; status sampled = sh39_host_ticks(out now, out current_frequency);
        usize elapsed = 1800000; if sampled.ok && current_frequency == frequency && now >= started { elapsed = (now - started) / frequency * 1000; }
        if elapsed >= 1800000 || !sh39_hash_matches(compiler, d_buffer_text(identity)) { ok = false; break; }
        usize timeout = 1800000 - elapsed; if timeout > 900000 { timeout = 900000; }
        DBuffer command = d_buffer_create(65536); cli_workflow_command_start(command, compiler, sh39_ci_table_value(commands, stage));
        cli_workflow_command_named_argument(command, "--root=", root);
        Sh39Capture capture = sh39_capture_create(1048576);
        bool ran = command.ok && sh39_process_capture(d_buffer_text(command), root, "", timeout, capture);
        bool passed = ran && sh39_gate_capture_ok(capture) && capture.exit_code == 0 && sh39_hash_matches(compiler, d_buffer_text(identity));
        DBuffer receipt = d_buffer_create((capture.output.length + capture.errors.length) * 8 + 131072);
        d_put(receipt, "{\"schema\":\"openc.sh39.refresh_stage.v1\",\"stage\":"); cli_json_text(receipt, sh39_ci_table_value(names, stage));
        d_put(receipt, ",\"command\":"); cli_json_text(receipt, d_buffer_text(command)); d_put(receipt, ",\"measurement\":"); sh39_capture_report(receipt, capture);
        d_put(receipt, ",\"status\":"); sh39_put_status(receipt, passed); d_put(receipt, "}\n");
        DBuffer stage_path = d_buffer_create(32768); d_put(stage_path, output); d_put(stage_path, "/"); d_put(stage_path, sh39_ci_table_value(names, stage)); d_put(stage_path, ".json");
        bool stage_saved = receipt.ok && stage_path.ok && sh39_write_new(d_buffer_text(stage_path), d_buffer_text(receipt));
        if stage != 0 { d_put(rows, ","); } d_put(rows, "{\"stage\":"); cli_json_text(rows, sh39_ci_table_value(names, stage)); d_put(rows, ",\"report\":"); cli_json_text(rows, d_buffer_text(stage_path));
        d_put(rows, ",\"status\":"); sh39_put_status(rows, passed && stage_saved); d_put(rows, "}");
        io.print(sh39_ci_table_value(names, stage)); if passed && stage_saved { io.println(": PASS"); } else { io.println(": FAIL"); }
        d_buffer_destroy(stage_path); d_buffer_destroy(receipt); d_buffer_destroy(capture.output); d_buffer_destroy(capture.errors); d_buffer_destroy(command);
        ok = passed && stage_saved && rows.ok; stage = stage + 1;
    }
    ok = ok && stage == 11 && sh39_hash_matches(compiler, d_buffer_text(identity));
    DBuffer report = d_buffer_create(rows.length + 4096);
    d_put(report, "{\"schema\":\"openc.sh39.refresh.v1\",\"qualification_claimed\":false,\"rebuild_required\":true,\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(identity));
    d_put(report, ",\"root\":"); cli_json_text(report, root); d_put(report, ",\"required_stages\":11,\"completed_stages\":"); d_put_usize(report, stage);
    d_put(report, ",\"stages\":["); d_put(report, d_buffer_text(rows)); d_put(report, "],\"status\":"); sh39_put_status(report, ok); d_put(report, "}\n");
    text filename = sh39_workflow_join(output, "refresh.json"); bool saved = report.ok && sh39_write_new(filename, d_buffer_text(report));
    sh28_platform_release_text(filename); d_buffer_destroy(report); if !ok || !saved { return 1; } return 0;
}

usize sh39_topics_rank(text id) {
    if id == "reference" { return 0; } if id == "practical-guide" { return 1; }
    if id == "capabilities" { return 2; } if id == "foundations" { return 3; } if id == "engineering-practices" { return 4; }
    if starts_with_ascii(id, 0, "core.") || id == "grammar" || id == "security" { return 5; }
    if starts_with_ascii(id, 0, "api.") || id == "api-catalog" || id == "library" || id == "windows-modules" || id == "hosted" || id == "native" { return 6; }
    if id == "tooling" || id == "tooling-spec" || id == "workbench" || id == "diagnostics" { return 7; }
    if starts_with_ascii(id, 0, "example.") { return 8; } if id == "developer-guide" { return 9; } return 10;
}

bool sh39_topics_tsv(text value) {
    usize index = 0;
    while index < text.byte_length(value) { u8 octet = byte_at_or_zero(value, index); if octet == 9 || octet == 10 || octet == 13 { return false; } index = index + 1; }
    return true;
}

unsafe void sh39_topics_finish(ref Sh39ReferenceBuild build) {
    ptr byte order = memory.alloc((build.topic_count + 1) * size_of(usize)); usize index = 0;
    while index < build.topic_count { write_usize(order, index * size_of(usize), index); index = index + 1; }
    index = 1;
    while index < build.topic_count {
        usize current = index;
        while current > 0 {
            usize left_index = read_usize(order, (current - 1) * size_of(usize)); usize right_index = read_usize(order, current * size_of(usize));
            ref Sh39ReferenceTopic left = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + left_index * size_of(Sh39ReferenceTopic)));
            ref Sh39ReferenceTopic right = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + right_index * size_of(Sh39ReferenceTopic)));
            usize left_rank = sh39_topics_rank(left.id); usize right_rank = sh39_topics_rank(right.id);
            if left_rank < right_rank || (left_rank == right_rank && sh39_jcompare(left.id, right.id) <= 0) { break; }
            write_usize(order, (current - 1) * size_of(usize), right_index); write_usize(order, current * size_of(usize), left_index); current = current - 1;
        }
        index = index + 1;
    }
    DBuffer topics = d_buffer_create(4194304); DBuffer search = d_buffer_create(1048576); DBuffer index_rows = d_buffer_create(1048576);
    d_put(topics, "{\"schema\": \"openc.sh29.topics.v1\", \"topics\": [");
    d_put(search, "{\"schema\": \"openc.sh29.search.v1\", \"algorithm\": \"case-insensitive canonical title/full-page search plus nonempty alias-ID search; aliases excluded from empty listing; one canonical page per virtual_path\", \"pages\": [");
    index = 0;
    while build.ok && index < build.topic_count {
        ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + read_usize(order, index * size_of(usize)) * size_of(Sh39ReferenceTopic)));
        DBuffer page = d_buffer_create(262144); d_put(page, topic.title); d_put(page, "\n"); usize underline = 0; usize title_length = text.length(topic.title);
        while underline < title_length && underline < 80 { d_put(page, "="); underline = underline + 1; }
        d_put(page, "\nSource: "); d_put(page, topic.origin); if topic.anchor != "" { d_put(page, "#"); d_put(page, topic.anchor); } d_put(page, "\n\n");
        if topic.rendered { d_put(page, topic.body); } else { sh39_topics_plain_context(topic.body, topic.origin, reinterpret(ptr byte, &build), page); }
        sh39_ref_trim(page); d_put(page, "\n");
        text relative = text.concat(text.concat("topics/", topic.id), ".txt"); text virtual_path = text.concat("@openc/docs/", relative);
        sh39_topics_resource(build, relative, topic.origin, page);
        if !build.ok { d_buffer_destroy(page); break; }
        topic.page = sh39_ref_value(build.outputs, build.outputs.records.length - 1);
        DBuffer hash = d_buffer_create(64); winmd_sha256_hex(page.data, page.length, hash);
        if index != 0 { d_put(topics, ", "); d_put(search, ", "); }
        d_put(topics, "{\"id\": "); sh39_json_text(topics, topic.id); d_put(topics, ", \"title\": "); sh39_json_text(topics, topic.title);
        d_put(topics, ", \"virtual_path\": "); sh39_json_text(topics, virtual_path); d_put(topics, ", \"kind\": "); sh39_json_text(topics, topic.kind);
        d_put(topics, ", \"origins\": [{\"path\": "); sh39_json_text(topics, topic.origin); d_put(topics, ", \"anchor\": "); sh39_json_text(topics, topic.anchor);
        d_put(topics, ", \"sha256\": "); sh39_json_text(topics, sh39_topics_input_sha(build, topic.origin));
        d_put(topics, "}], \"sha256\": "); sh39_json_text(topics, d_buffer_text(hash)); d_put(topics, ", \"decoded_bytes\": "); d_put_usize(topics, page.length); d_put(topics, "}");
        d_put(search, "{\"id\": "); sh39_json_text(search, topic.id); d_put(search, ", \"title\": "); sh39_json_text(search, topic.title);
        d_put(search, ", \"virtual_path\": "); sh39_json_text(search, virtual_path); d_put(search, ", \"sha256\": "); sh39_json_text(search, d_buffer_text(hash)); d_put(search, "}");
        build.ok = build.ok && sh39_topics_tsv(topic.id) && sh39_topics_tsv(topic.title);
        d_put(index_rows, topic.id); d_put(index_rows, "\t"); d_put(index_rows, topic.title); d_put(index_rows, "\t"); d_put(index_rows, virtual_path); d_put(index_rows, "\t"); d_put(index_rows, topic.kind); d_put(index_rows, "\n");
        d_buffer_destroy(hash); d_buffer_destroy(page); index = index + 1;
    }
    d_put(topics, "], \"aliases\": [");
    ptr byte alias_order = memory.alloc((build.alias_count + 1) * record_stride()); PackedBuffer aliases = PackedBuffer{length = 0, capacity = build.alias_count + 1};
    DBuffer alias_names = d_buffer_create(1048576); index = 0;
    while index < build.alias_count {
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + index * size_of(Sh39ReferenceAlias)));
        project_record_source(alias_order, aliases, TextSpan{start = alias_names.length, length = text.byte_length(alias.id)});
        write_record_field(alias_order, index, 2, index); d_put(alias_names, alias.id); index = index + 1;
    }
    project_sort_modules(d_buffer_text(alias_names), alias_order, aliases); index = 0;
    while build.ok && index < aliases.length {
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + read_record_field(alias_order, index, 2) * size_of(Sh39ReferenceAlias)));
        ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + alias.topic * size_of(Sh39ReferenceTopic)));
        DBuffer marker = d_buffer_create(text.byte_length(alias.anchor) + 32); d_put(marker, "[anchor:"); d_put(marker, alias.anchor); d_put(marker, "]");
        usize found = native_find(topic.page, d_buffer_text(marker)); alias.start = 0; alias.length = text.byte_length(topic.page);
        if found <= text.byte_length(topic.page) {
            alias.start = found; usize after = found + marker.length;
            DBuffer tail = d_buffer_create(text.byte_length(topic.page) - after + 1); d_put_slice(tail, topic.page, after, text.byte_length(topic.page) - after);
            usize next = native_find(d_buffer_text(tail), "[anchor:"); if next <= tail.length { alias.length = after + next - found; } else { alias.length = text.byte_length(topic.page) - found; }
            if native_contains(d_buffer_text(tail), d_buffer_text(marker)) { build.ok = false; }
            d_buffer_destroy(tail);
        }
        if index != 0 { d_put(topics, ", "); }
        d_put(topics, "{\"id\": "); sh39_json_text(topics, alias.id); d_put(topics, ", \"topic_id\": "); sh39_json_text(topics, topic.id);
        d_put(topics, ", \"anchor\": "); sh39_json_text(topics, alias.anchor); d_put(topics, ", \"byte_offset\": "); d_put_usize(topics, alias.start);
        d_put(topics, ", \"byte_length\": "); d_put_usize(topics, alias.length); d_put(topics, "}");
        d_put(index_rows, alias.id); d_put(index_rows, "\t"); d_put(index_rows, alias.id); d_put(index_rows, "\t@openc/docs/topics/"); d_put(index_rows, topic.id);
        d_put(index_rows, ".txt\talias\t"); d_put_usize(index_rows, alias.start); d_put(index_rows, "\t"); d_put_usize(index_rows, alias.length); d_put(index_rows, "\n");
        d_buffer_destroy(marker); index = index + 1;
    }
    if build.topic_count + build.alias_count > 4096 { build.ok = false; }
    d_put(topics, "]}\n"); d_put(search, "]}\n"); sh39_topics_metadata(build, "topics", topics); sh39_topics_metadata(build, "search", search);
    sh39_topics_resource(build, "index.tsv", "docs/reference/sh29_manifest.json", index_rows);
    memory.free(order); memory.free(alias_order); d_buffer_destroy(alias_names); d_buffer_destroy(topics); d_buffer_destroy(search); d_buffer_destroy(index_rows);
}

unsafe void sh39_topics_capabilities(text root, ref Sh39ReferenceBuild build) {
    text authority = "docs/CAPABILITIES.md"; text source = sh39_topics_read(root, authority, build);
    Sh39ReferenceJson project = sh39_jcreate(sh39_topics_read(root, "standard_library/openc.project.json", build));
    Sh39ReferenceJson bundle = sh39_jcreate(sh39_topics_read(root, "compiler/selfhost/sh28_content_manifest.json", build));
    DBuffer result = d_buffer_create(2097152); d_put(result, "{\"schema\": \"openc.sh29.capabilities.v1\", \"authority\": \"docs/CAPABILITIES.md\", \"records\": [");
    Sh39ReferenceStrings headers = sh39_strings_create(); NativeCursor cursor = NativeCursor{value = 0}; usize line_number = 0; usize records = 0;
    while cursor.value < text.byte_length(source) {
        TextSpan line = native_next_line(source, cursor); line_number = line_number + 1;
        if byte_at_or_zero(source, line.start) != 124 { headers.records.length = 0; headers.bytes.length = 0; continue; }
        bool separator = true; usize position = line.start;
        while position < line.start + line.length {
            u8 value = byte_at_or_zero(source, position); if value != 124 && value != 32 && value != 58 && value != 45 { separator = false; } position = position + 1;
        }
        if separator { continue; }
        Sh39ReferenceStrings cells = sh39_strings_create(); position = line.start + 1; usize first = position; usize end = line.start + line.length;
        while position <= end {
            if position == end || byte_at_or_zero(source, position) == 124 {
                usize last = position; while first < last && is_space(byte_at_or_zero(source, first)) { first = first + 1; }
                while last > first && is_space(byte_at_or_zero(source, last - 1)) { last = last - 1; }
                if position < end || last > first {
                    DBuffer cell = d_buffer_create(last - first + 1); d_put_slice(cell, source, first, last - first);
                    usize record = cells.records.length; write_record_field(cells.data, record, 0, cells.bytes.length); write_record_field(cells.data, record, 1, cell.length);
                    d_put(cells.bytes, d_buffer_text(cell)); cells.records.length = record + 1; d_buffer_destroy(cell);
                }
                first = position + 1;
            }
            position = position + 1;
        }
        if headers.records.length == 0 {
            usize cell_index = 0; while cell_index < cells.records.length { sh39_strings_add(headers, sh39_strings_get(cells, cell_index)); cell_index = cell_index + 1; }
        } else {
            if records != 0 { d_put(result, ", "); }
            d_put(result, "{\"source_line\": "); d_put_usize(result, line_number); d_put(result, ", \"fields\": {"); usize cell_index = 0;
            while cell_index < cells.records.length && cell_index < headers.records.length {
                if cell_index != 0 { d_put(result, ", "); } sh39_json_text(result, sh39_strings_get(headers, cell_index)); d_put(result, ": "); sh39_json_text(result, sh39_strings_get(cells, cell_index)); cell_index = cell_index + 1;
            }
            d_put(result, "}, \"qualification_scope\": \"authored capability claim; not per-source execution evidence\", \"evidence_links\": [");
            position = line.start; usize links = 0;
            while position + 2 < end {
                if starts_with_ascii(source, position, "](") {
                    usize close = position + 2; while close < end && byte_at_or_zero(source, close) != 41 { close = close + 1; }
                    if close < end {
                        if links != 0 { d_put(result, ", "); } DBuffer link = d_buffer_create(close - position); d_put_slice(link, source, position + 2, close - position - 2); sh39_json_text(result, d_buffer_text(link)); d_buffer_destroy(link); links = links + 1; position = close;
                    }
                }
                position = position + 1;
            }
            d_put(result, "]}"); records = records + 1;
        }
        sh39_strings_destroy(cells);
    }
    d_put(result, "], \"modules\": ["); usize modules = sh39_jfield(project, 0, "modules"); usize resources = sh39_jfield(bundle, 0, "resources"); usize module_index = 0;
    while build.ok && module_index < sh39_jcount(project, modules) {
        usize key = sh39_jat(project, modules, module_index); text module = sh39_jstr(project, key); usize files = key + 1; bool embedded = true;
        usize file_index = 0;
        while file_index < sh39_jcount(project, files) {
            text source_path = text.concat("standard_library/", sh39_jstr(project, sh39_jat(project, files, file_index))); usize resource_index = 0; bool found = false;
            while resource_index < sh39_jcount(bundle, resources) {
                if sh39_jget(bundle, sh39_jat(bundle, resources, resource_index), "origin") == source_path { found = true; } resource_index = resource_index + 1;
            }
            embedded = embedded && found; file_index = file_index + 1;
        }
        if module_index != 0 { d_put(result, ", "); }
        d_put(result, "{\"module\": "); sh39_json_text(result, module); d_put(result, ", \"target\": "); sh39_json_text(result, sh39_jget(project, 0, "target"));
        d_put(result, ", \"bundle_membership\": "); if embedded { sh39_json_text(result, "embedded_source"); } else { sh39_json_text(result, "repository_source"); }
        d_put(result, ", \"bundle_authority\": \"compiler/selfhost/sh28_content_manifest.json\", \"source_sha256\": {"); file_index = 0;
        while file_index < sh39_jcount(project, files) {
            text file = sh39_jstr(project, sh39_jat(project, files, file_index)); text path = text.concat("standard_library/", file); sh39_topics_read(root, path, build);
            if file_index != 0 { d_put(result, ", "); } sh39_json_text(result, file); d_put(result, ": "); sh39_json_text(result, sh39_topics_input_sha(build, path)); file_index = file_index + 1;
        }
        d_put(result, "}, \"modes\": {"); usize mode_index = 0;
        while mode_index < 4 {
            text mode = "native"; if mode_index == 1 { mode = "script"; } if mode_index == 2 { mode = "eval"; } if mode_index == 3 { mode = "repl"; }
            if mode_index != 0 { d_put(result, ", "); } sh39_json_text(result, mode); d_put(result, ": {\"execution_qualification\": \"not_established_for_this_source_revision\", \"evidence\": null}"); mode_index = mode_index + 1;
        }
        d_put(result, "}, \"declaration_is_execution_evidence\": false}"); module_index = module_index + 1;
    }
    d_put(result, "]}\n"); sh39_topics_metadata(build, "capabilities", result);
    build.ok = build.ok && project.ok && bundle.ok; sh39_jdestroy(project); sh39_jdestroy(bundle); sh39_strings_destroy(headers); d_buffer_destroy(result);
}

unsafe bool sh39_publication_contains(text source, text needle) {
    usize first = native_find(source, needle); if first > text.byte_length(source) { return false; }
    DBuffer tail = d_buffer_create(text.byte_length(source) - first - text.byte_length(needle) + 1);
    d_put_slice(tail, source, first + text.byte_length(needle), text.byte_length(source) - first - text.byte_length(needle));
    bool unique = !native_contains(d_buffer_text(tail), needle); d_buffer_destroy(tail); return unique;
}

unsafe void sh39_publication_decimal(ref DBuffer output, usize value) {
    usize divisor = 1; usize remaining = value; usize digits = 1;
    while remaining >= 10 { divisor = divisor * 10; remaining = remaining / 10; digits = digits + 1; }
    while divisor > 0 { d_put_byte(output, cast(u8, 48 + value / divisor % 10)); digits = digits - 1; if digits > 0 && digits % 3 == 0 { d_put(output, ","); } divisor = divisor / 10; }
}

unsafe void sh39_topics_publication(text root, ref Sh39ReferenceBuild build) {
    text authority = "release/SH29_REFERENCE_PUBLICATION.json";
    Sh39ReferenceJson record = sh39_jcreate(sh39_topics_read(root, authority, build));
    usize asset = sh39_jfield(record, 0, "asset"); usize bytes = sh39_jnumber(record, asset, "bytes");
    text sha = sh39_jget(record, asset, "sha256"); text commit = sh39_jget(record, 0, "release_commit");
    build.ok = build.ok && record.ok && bytes > 0 && text.byte_length(sha) == 64 && text.byte_length(commit) == 40;
    text prose = sh39_topics_read(root, "release/PUBLICATION_STATUS.md", build); usize split = native_find(prose, "\n## ");
    DBuffer current = d_buffer_create(text.byte_length(prose) + 1); if split > text.byte_length(prose) { split = text.byte_length(prose); } d_put_slice(current, prose, 0, split);
    DBuffer check = d_buffer_create(4096); d_put(check, "Current release: **"); d_put(check, sh39_jget(record, 0, "version"));
    build.ok = build.ok && sh39_publication_contains(d_buffer_text(current), d_buffer_text(check));
    check.length = 0; d_put(check, "- Release commit: `"); d_put(check, commit); d_put(check, "`"); build.ok = build.ok && sh39_publication_contains(d_buffer_text(current), d_buffer_text(check));
    check.length = 0; d_put(check, "- Bytes: `"); sh39_publication_decimal(check, bytes); d_put(check, "`"); build.ok = build.ok && sh39_publication_contains(d_buffer_text(current), d_buffer_text(check));
    check.length = 0; d_put(check, "- SHA-256: `"); d_put(check, sha); d_put(check, "`"); build.ok = build.ok && sh39_publication_contains(d_buffer_text(current), d_buffer_text(check));
    check.length = 0; d_put(check, "published at `"); d_put(check, sh39_jget(record, 0, "published_at")); d_put(check, "`"); build.ok = build.ok && sh39_publication_contains(d_buffer_text(current), d_buffer_text(check));
    DBuffer metadata = d_buffer_create(262144); d_put(metadata, "{\"schema\": \"openc.sh29.publication.v1\", \"authority\": \"release/SH29_REFERENCE_PUBLICATION.json\", \"published_record\": "); sh39_jemit(record, 0, metadata, false, false, 0);
    d_put(metadata, ", \"current_source_inherits_release_qualification\": false}\n"); sh39_topics_metadata(build, "publication", metadata);
    if !build.ok { io.error("reference: publication prose disagrees with its canonical historical record\n"); }
    sh39_jdestroy(record); d_buffer_destroy(current); d_buffer_destroy(check); d_buffer_destroy(metadata);
}

unsafe void sh39_topics_manifest(ref Sh39ReferenceBuild build) {
    DBuffer manifest = d_buffer_create(8388608);
    d_put(manifest, "{\"schema\": \"openc.sh29.reference_manifest.v1\", \"producer\": \"openc tool reference\", \"normalization\": \"UTF-8 without BOM; LF\", \"inputs\": ["); usize index = 0;
    while index < build.inputs.records.length {
        text path = text.from_utf8(build.inputs.paths.data + read_record_field(build.inputs.data, index, 0), read_record_field(build.inputs.data, index, 1));
        if index != 0 { d_put(manifest, ", "); }
        d_put(manifest, "{\"path\": "); sh39_json_text(manifest, path); d_put(manifest, ", \"sha256\": "); sh39_json_text(manifest, sh39_topics_input_sha(build, path));
        d_put(manifest, ", \"bytes\": "); d_put_usize(manifest, read_record_field(build.inputs.data, index, 3)); d_put(manifest, "}"); index = index + 1;
    }
    d_put(manifest, "], \"outputs\": ["); index = 0;
    while index < build.outputs.records.length {
        text path = text.from_utf8(build.outputs.paths.data + read_record_field(build.outputs.data, index, 0), read_record_field(build.outputs.data, index, 1));
        text value = sh39_ref_value(build.outputs, index); DBuffer hash = d_buffer_create(64); sh39_sha_text(value, hash);
        if index != 0 { d_put(manifest, ", "); }
        d_put(manifest, "{\"path\": "); sh39_json_text(manifest, path); d_put(manifest, ", \"bytes\": "); d_put_usize(manifest, text.byte_length(value));
        d_put(manifest, ", \"sha256\": "); sh39_json_text(manifest, d_buffer_text(hash));
        if starts_with_ascii(path, 0, "docs/reference/sh29/resources/") {
            d_put(manifest, ", \"virtual_path\": "); sh39_json_text(manifest, text.concat("@openc/docs/", sh39_reference_option(path, 30)));
        }
        d_put(manifest, "}"); d_buffer_destroy(hash); index = index + 1;
    }
    d_put(manifest, "], \"resources\": ["); d_put(manifest, d_buffer_text(build.resources)); d_put(manifest, "], \"coverage\": {\"core_chapters\": "); d_put_usize(manifest, build.core_chapters);
    d_put(manifest, ", \"core_rules\": "); d_put_usize(manifest, build.core_rules); d_put(manifest, ", \"diagnostics\": "); d_put_usize(manifest, build.core_rules);
    d_put(manifest, ", \"api_modules\": "); d_put_usize(manifest, build.api_modules); d_put(manifest, ", \"api_declarations\": "); d_put_usize(manifest, build.api_declarations);
    d_put(manifest, ", \"api_fields\": "); d_put_usize(manifest, build.api_fields); d_put(manifest, ", \"commands\": "); d_put_usize(manifest, build.commands); d_put(manifest, ", \"examples\": "); d_put_usize(manifest, build.examples);
    d_put(manifest, "}, \"totals\": {\"resources\": "); d_put_usize(manifest, build.resource_count); d_put(manifest, ", \"topic_rows\": "); d_put_usize(manifest, build.topic_count + build.alias_count);
    d_put(manifest, ", \"canonical_pages\": "); d_put_usize(manifest, build.topic_count); d_put(manifest, ", \"decoded_bytes\": "); d_put_usize(manifest, build.resource_bytes); d_put(manifest, "}}\n");
    build.ok = build.ok && build.resources.ok && sh39_ref_add(build.outputs, "docs/reference/sh29_manifest.json", manifest); d_buffer_destroy(manifest);
}

unsafe bool sh39_reference_topics(text root, ref Sh39ReferenceBuild build) {
    sh39_topics_core(root, build);
    if build.ok { sh39_topics_api(root, build); }
    if build.ok { sh39_topics_commands(root, build); }
    if build.ok { sh39_topics_examples(root, build); }
    if build.ok { sh39_topics_pages(root, build); }
    if build.ok { sh39_topics_capabilities(root, build); }
    if build.ok { sh39_topics_publication(root, build); }
    if build.ok { sh39_topics_links(root, build); }
    if build.ok { sh39_topics_finish(build); }
    if build.ok { sh39_topics_manifest(build); }
    return build.ok;
}

unsafe i32 sh39_reference_pipeline_command() {
    text root = "."; text phase = "all"; bool check = false; bool refresh = false; usize index = 2;
    while index < process.argument_count() {
        text argument = process.argument(index);
        if starts_with_ascii(argument, 0, "--root=") { root = sh39_reference_option(argument, 7); }
        else if starts_with_ascii(argument, 0, "--phase=") { phase = sh39_reference_option(argument, 8); }
        else if argument == "--check" && !check { check = true; }
        else if argument == "--refresh-commands" && !refresh { refresh = true; }
        else { return 64; }
        index = index + 1;
    }
    if root == "" || (check && refresh) || (phase != "all" && phase != "topics") { return 64; }
    if refresh {
        Sh39ReferenceBuild registration = sh39_topics_create(); DBuffer descriptor = d_buffer_create(4194304);
        sh39_commands_refresh(root, registration, descriptor);
        bool registered = registration.ok && sh39_reference_output(sh39_reference_path(root, "docs/reference/sh29_commands.json"), descriptor, false);
        d_buffer_destroy(descriptor); sh39_topics_destroy(registration); if !registered { return 1; } return 0;
    }
    Sh39ReferenceCommandGuard command_guard = sh39_commands_guard_create(root);
    if !command_guard.ok { sh39_commands_guard_destroy(command_guard); return 1; }
    Sh39ReferenceOutputs reviewed = sh39_ref_outputs();
    bool ok = sh39_reference_contracts39(root, reviewed);
    if ok { ok = sh39_commands_guard_check(root, command_guard, "reviewed SH39 contracts"); }
    if phase == "all" {
        usize stage = 0;
        while ok && stage < 6 {
            Sh39ReferenceOutputs outputs = sh39_ref_outputs();
            if stage == 0 { ok = sh39_reference_foundations(root, outputs); }
            if stage == 1 { ok = sh39_reference_guides(root, outputs); }
            if stage == 2 { ok = sh39_reference_contracts37(root, outputs); }
            if stage == 3 { ok = sh39_reference_cases37(root, outputs); }
            if stage == 4 {
                DBuffer metadata = d_buffer_create(16777216); DBuffer catalog = d_buffer_create(16777216);
                ok = sh39_reference_inventory(sh39_reference_path(root, "standard_library/openc.project.json"), metadata, catalog) && sh39_ref_add(outputs, "docs/reference/API_CATALOG.md", catalog);
                d_buffer_destroy(metadata); d_buffer_destroy(catalog);
            }
            if stage == 5 { ok = sh39_reference_contracts38(root, outputs); }
            text stage_name = "foundations"; if stage == 1 { stage_name = "guides"; } if stage == 2 { stage_name = "SH37 contracts"; }
            if stage == 3 { stage_name = "SH37 shared cases"; } if stage == 4 { stage_name = "API catalog"; } if stage == 5 { stage_name = "SH38 contracts"; }
            if ok { ok = sh39_commands_guard_check(root, command_guard, stage_name); }
            if ok { ok = sh39_ref_publish(root, outputs, check); }
            sh39_ref_outputs_destroy(outputs); stage = stage + 1;
        }
        if ok { ok = sh39_commands_guard_check(root, command_guard, "SH39 contract outputs") && sh39_ref_publish(root, reviewed, check); }
    }
    sh39_ref_outputs_destroy(reviewed);
    if ok {
        Sh39ReferenceBuild build = sh39_topics_create(); ok = sh39_reference_topics(root, build);
        if ok { ok = sh39_commands_guard_check(root, command_guard, "SH29 reference outputs") && sh39_ref_publish(root, build.outputs, check); } sh39_topics_destroy(build);
    }
    sh39_commands_guard_destroy(command_guard);
    if !ok { io.error("reference: native pipeline failed; no execution qualification claimed\n"); return 1; }
    io.println("native reference pipeline complete (not execution qualification; bundle/register are separate native commands)"); return 0;
}
