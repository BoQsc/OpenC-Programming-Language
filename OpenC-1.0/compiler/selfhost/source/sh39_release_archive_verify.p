import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39ReleaseIndex { ptr byte data; usize count; }

unsafe Sh39ReleaseIndex sh39_release_index_create() {
    ptr byte data = memory.alloc(2359296); Sh39ReleaseIndex index = Sh39ReleaseIndex{own data = data, count = 0};
    if index.data != null { usize cursor = 0; while cursor < 16384 { *(index.data + cursor * 144) = cast(byte, 0); cursor = cursor + 1; } }
    return index;
}

unsafe void sh39_release_index_destroy(ptr byte owner) {
    ref Sh39ReleaseIndex index = *reinterpret(ptr Sh39ReleaseIndex, owner); memory.free(index.data); index.data = null;
}

unsafe usize sh39_release_index_slot(ref const Sh39ReleaseIndex index, text key) {
    if index.data == null || !sh39_digest_valid(key) { return 16384; }
    usize bucket = 0; usize cursor = 0;
    while cursor < 4 { bucket = bucket * 16 + hex_value(byte_at_or_zero(key, cursor)); cursor = cursor + 1; } bucket = bucket & 16383;
    usize probes = 0;
    while probes < 16384 {
        ptr byte row = index.data + bucket * 144;
        if *row == cast(byte, 0) || text.from_utf8(row, 64) == key { return bucket; }
        bucket = (bucket + 1) & 16383; probes = probes + 1;
    }
    return 16384;
}

unsafe bool sh39_release_index_add(ref Sh39ReleaseIndex index, text key, usize bytes, text digest) {
    usize slot = sh39_release_index_slot(index, key);
    if slot == 16384 || index.count >= 8192 || *(index.data + slot * 144) != cast(byte, 0) || (digest != "" && !sh39_digest_valid(digest)) { return false; }
    ptr byte row = index.data + slot * 144; text.copy_utf8_unchecked(row, key); write_usize(row, 64, bytes); write_usize(row, 72, 0);
    if digest != "" { text.copy_utf8_unchecked(row + 80, digest); } else { *(row + 80) = cast(byte, 0); }
    index.count = index.count + 1; return true;
}

unsafe bool sh39_release_name_hash(text name, ref DBuffer hash) {
    hash.length = 0; ptr byte bytes = memory.alloc(text.byte_length(name) + 1); if bytes == null { return false; } scope memory.free(bytes);
    text.copy_utf8_unchecked(bytes, name); winmd_sha256_hex(bytes, text.byte_length(name), hash); return hash.ok && hash.length == 64;
}

unsafe bool sh39_release_index_has(ref const Sh39ReleaseIndex index, text name, ref DBuffer hash) {
    if !sh39_release_name_hash(name, hash) { return false; } usize slot = sh39_release_index_slot(index, d_buffer_text(hash));
    return slot != 16384 && *(index.data + slot * 144) != cast(byte, 0);
}

unsafe bool sh39_release_plan_file(text root, text name) {
    usize cursor = 0;
    while cursor <= text.byte_length(name) {
        if cursor == text.byte_length(name) || byte_at_or_zero(name, cursor) == 47 {
            text filename = sh39_library_join(root, sh39_library_slice(name, 0, cursor)); usize attributes = sh39_library_attributes(filename); sh28_platform_release_text(filename);
            if attributes == 4294967295 || (attributes & 1024) != 0 { return false; }
            if cursor == text.byte_length(name) { return (attributes & 16) == 0; }
            if (attributes & 16) == 0 { return false; }
        }
        cursor = cursor + 1;
    }
    return false;
}

unsafe bool sh39_release_archive_bind(text filename, ref DBuffer bindings) {
    usize bytes; text digest; status hashed = sh39_release_file_hash(filename, 67108864, out bytes, out digest); if !hashed.ok { return false; }
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, digest); d_put_byte(bindings, 10); sh28_platform_release_text(digest); return bindings.ok;
}

unsafe bool sh39_release_archive_bindings(ref DBuffer bindings) {
    if !bindings.ok { return false; } usize cursor = 0;
    while cursor < bindings.length {
        usize start = cursor; while cursor < bindings.length && *(bindings.data + cursor) != cast(byte, 0) { cursor = cursor + 1; }
        if cursor == bindings.length || bindings.length - cursor < 66 { return false; }
        text filename = text.from_utf8(bindings.data + start, cursor - start); text expected = text.from_utf8(bindings.data + cursor + 1, 64);
        usize bytes; text digest; status hashed = sh39_release_file_hash(filename, 67108864, out bytes, out digest); if !hashed.ok { return false; }
        bool same = digest == expected; sh28_platform_release_text(digest); if !same { return false; } cursor = cursor + 66;
    }
    return true;
}

unsafe bool sh39_release_plan_coverage(text root, ref Sh39ReleaseIndex index, ref DBuffer bindings, ref usize sources) {
    text plan_path = sh39_library_join(root, "release/SH21_NATIVE_RELEASE_PLAN.tsv"); scope sh28_platform_release_text(plan_path);
    DBuffer plan = sh39_library_read(plan_path, 4194304); ptr byte plan_owner = reinterpret(ptr byte, &plan); scope d_buffer_destroy_owner(plan_owner);
    DBuffer hash = d_buffer_create(65); DBuffer normalized = d_buffer_create(8193);
    ptr byte hash_owner = reinterpret(ptr byte, &hash); scope d_buffer_destroy_owner(hash_owner);
    ptr byte normalized_owner = reinterpret(ptr byte, &normalized); scope d_buffer_destroy_owner(normalized_owner);
    if !plan.ok || !sh28_utf8_valid(d_buffer_text(plan)) || !sh39_library_hash_input(plan_path, 4194304, bindings) { return false; }
    NativeCursor cursor = NativeCursor{value = 0}; TextSpan header = native_next_line(d_buffer_text(plan), cursor);
    text prefix = "openc.native_release_plan.v1\t1\t"; text line = project_slice(d_buffer_text(plan), header.start, header.length);
    if !cli_has_prefix(line, prefix) { return false; }
    usize expected; status parsed = sh39_release_uint(cli_remove_prefix(line, prefix), out expected); if !parsed.ok || expected == 0 || expected > 8192 { return false; }
    while cursor.value < plan.length {
        TextSpan span = native_next_line(d_buffer_text(plan), cursor); text name = project_slice(d_buffer_text(plan), span.start, span.length);
        if !sh39_release_relative_limit(name, 196605) || !sh39_release_name_hash(name, hash) || !sh39_release_index_add(index, d_buffer_text(hash), 0, "") { return false; }
        if !sh39_release_plan_file(root, name) { return false; }
    }
    if index.count != expected { return false; }
    text project_path = sh39_library_join(root, "compiler/selfhost/openc.project.json"); text contract_path = sh39_library_join(root, "SOURCE_COMPLETENESS_CONTRACT.json");
    scope sh28_platform_release_text(project_path); scope sh28_platform_release_text(contract_path);
    DBuffer raw = sh39_library_read(project_path, 4194304); DBuffer contract_raw = sh39_library_read(contract_path, 4194304);
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(raw)); Sh39ReferenceJson contract = sh39_jcreate(d_buffer_text(contract_raw));
    d_buffer_destroy(raw); d_buffer_destroy(contract_raw);
    bool valid = project.ok && contract.ok && sh39_library_hash_input(project_path, 4194304, bindings) && sh39_library_hash_input(contract_path, 4194304, bindings);
    Sh39ReleaseIndex registered = sh39_release_index_create(); ptr byte registered_owner = reinterpret(ptr byte, &registered); scope sh39_release_index_destroy(registered_owner);
    usize groups = sh39_jfield(contract, 0, "groups"); usize group = 0;
    while valid && group < sh39_jcount(contract, groups) {
        usize files = sh39_jat(contract, groups, group) + 1; usize member = 0;
        while valid && member < sh39_jcount(contract, files) {
            text name = sh39_jstr(contract, sh39_jat(contract, files, member)); valid = sh39_release_relative_limit(name, 196605) && sh39_release_name_hash(name, hash);
            if valid && !sh39_release_index_has(registered, name, hash) { valid = sh39_release_index_add(registered, d_buffer_text(hash), 0, ""); }
            member = member + 1;
        }
        group = group + 1;
    }
    usize modules = sh39_jfield(project, 0, "modules"); group = 0; sources = 0;
    while valid && group < sh39_jcount(project, modules) {
        usize files = sh39_jat(project, modules, group) + 1; usize member = 0;
        while valid && member < sh39_jcount(project, files) {
            text name = sh39_jstr(project, sh39_jat(project, files, member));
            valid = sh39_discovery_project_member("compiler/selfhost", name, normalized) && sh39_release_index_has(index, d_buffer_text(normalized), hash) && sh39_release_index_has(registered, d_buffer_text(normalized), hash);
            sources = sources + 1; member = member + 1;
        }
        group = group + 1;
    }
    sh39_jdestroy(project); sh39_jdestroy(contract); return valid && sources != 0;
}

unsafe bool sh39_release_archive_standalone(text name, ref const Sh39ReleaseCaseFold fold, ref DBuffer folded) {
    if !sh39_release_casefold(name, fold, folded) { return false; } text lower = d_buffer_text(folded);
    if cli_release_has_suffix(lower, ".c") || cli_release_has_suffix(lower, ".d") || cli_release_has_suffix(lower, ".h") || cli_release_has_suffix(lower, ".py") || cli_release_has_suffix(lower, ".pyc") { return false; }
    usize cursor = 0;
    while cursor < folded.length {
        usize start = cursor; while cursor < folded.length && byte_at_or_zero(lower, cursor) != 47 { cursor = cursor + 1; }
        text part = sh39_library_slice(lower, start, cursor - start); cursor = cursor + 1;
        if part == "tinycc-win64" { return false; }
        if cursor >= folded.length && (part == "dub.json" || part == "dub.selections.json") { return false; }
    }
    return true;
}

unsafe bool sh39_release_archive_manifest(text root, text archive, text prefix, text manifest_path, bool standalone, ref Sh39ReleaseIndex planned, ref Sh39ReleaseIndex members, ref const Sh39ReleaseCaseFold fold, ref DBuffer folded, ref usize listed) {
    DBuffer manifest = sh39_library_read(manifest_path, 16777216); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    DBuffer hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope d_buffer_destroy_owner(hash_owner);
    if !manifest.ok || !sh28_utf8_valid(d_buffer_text(manifest)) { return false; }
    text manifest_name = "MANIFEST.sha256"; if standalone { manifest_name = "STANDALONE-MANIFEST.sha256"; }
    NativeCursor cursor = NativeCursor{value = 0}; listed = 0;
    while cursor.value < manifest.length {
        TextSpan span = native_next_line(d_buffer_text(manifest), cursor); text line = project_slice(d_buffer_text(manifest), span.start, span.length);
        if span.length < 67 || byte_at_or_zero(line, 64) != 32 || byte_at_or_zero(line, 65) != 32 { return false; }
        text expected = sh39_library_slice(line, 0, 64); text name = sh39_library_slice(line, 66, span.length - 66);
        if !sh39_digest_valid(expected) || name == manifest_name || !sh39_release_relative_limit(name, 196605) || !sh39_release_index_has(members, name, hash) { return false; }
        usize slot = sh39_release_index_slot(members, d_buffer_text(hash)); ptr byte row = members.data + slot * 144;
        if read_usize(row, 72) != 0 || text.from_utf8(row + 80, 64) != expected { return false; } write_usize(row, 72, 1);
        if standalone { if !sh39_release_archive_standalone(name, fold, folded) { return false; } }
        else {
            if !sh39_release_index_has(planned, name, hash) { return false; }
            text authored = sh39_library_join(root, name); usize bytes; text digest; status read = sh39_release_file_hash(authored, 16777216, out bytes, out digest); sh28_platform_release_text(authored);
            if !read.ok { return false; } bool same = digest == expected && bytes == read_usize(row, 64); sh28_platform_release_text(digest); if !same { return false; }
        }
        listed = listed + 1;
    }
    return listed + 1 == members.count && (standalone || (planned.count == members.count && sh39_release_index_has(planned, manifest_name, hash)));
}

unsafe bool sh39_release_archive_verify(text root, text archive, text prefix, text manifest_path, bool standalone, ref Sh39ReleaseIndex planned, ref DBuffer receipt) {
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open_limits(archive, zip, 67108864, 8192); if !opened.ok || zip.entries == 0 { return false; }
    Sh39ReleaseIndex members = sh39_release_index_create(); Sh39ReleaseIndex folded_names = sh39_release_index_create();
    ptr byte members_owner = reinterpret(ptr byte, &members); scope sh39_release_index_destroy(members_owner);
    ptr byte folded_owner = reinterpret(ptr byte, &folded_names); scope sh39_release_index_destroy(folded_owner);
    Sh39ReleaseCaseFold fold = sh39_release_casefold_create(); scope memory.free(fold.rows); if !fold.ok { return false; }
    DBuffer names = d_buffer_create(393212); DBuffer folded = d_buffer_create(589816); DBuffer hash = d_buffer_create(65);
    ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    ptr byte fold_buffer_owner = reinterpret(ptr byte, &folded); scope d_buffer_destroy_owner(fold_buffer_owner);
    ptr byte hash_owner = reinterpret(ptr byte, &hash); scope d_buffer_destroy_owner(hash_owner);
    text manifest_name = "MANIFEST.sha256"; if standalone { manifest_name = "STANDALONE-MANIFEST.sha256"; }
    usize expanded = 0; usize ordinal = 0; bool manifest_found = false;
    while ordinal < zip.entries {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return false; }
        if entry.directory || entry.original != entry.name || !cli_has_prefix(entry.name, prefix) || entry.bytes > 16777216 || entry.bytes > 67108864 - expanded { return false; }
        text name = cli_remove_prefix(entry.name, prefix); expanded = expanded + entry.bytes;
        if !sh39_release_relative_limit(name, 196605) || !sh39_release_casefold(entry.name, fold, folded) || !sh39_release_name_hash(d_buffer_text(folded), hash) || !sh39_release_index_add(folded_names, d_buffer_text(hash), 0, "") { return false; }
        text destination = ""; if name == manifest_name { destination = manifest_path; manifest_found = true; }
        text digest; status unpacked = sh39_release_unpack_slice(archive, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, destination, out digest);
        if !unpacked.ok { return false; }
        bool added = sh39_release_name_hash(name, hash) && sh39_release_index_add(members, d_buffer_text(hash), entry.bytes, digest); sh28_platform_release_text(digest); if !added { return false; }
        ordinal = ordinal + 1;
    }
    usize listed = 0;
    if !manifest_found || !sh39_release_archive_manifest(root, archive, prefix, manifest_path, standalone, planned, members, fold, folded, listed) { return false; }
    usize archive_bytes; text archive_digest; status hashed = sh39_release_file_hash(archive, 67108864, out archive_bytes, out archive_digest); if !hashed.ok { return false; }
    d_put(receipt, "{\"sha256\":"); cli_json_text(receipt, archive_digest); d_put(receipt, ",\"manifest_entries\":"); d_put_usize(receipt, listed); d_put_byte(receipt, 125); sh28_platform_release_text(archive_digest);
    return receipt.ok;
}

unsafe bool sh39_release_archive_pairs(text root, text directory, text output, ref DBuffer receipt) {
    Sh39ReleaseIndex planned = sh39_release_index_create(); ptr byte planned_owner = reinterpret(ptr byte, &planned); scope sh39_release_index_destroy(planned_owner);
    DBuffer bindings = d_buffer_create(131072); DBuffer before = d_buffer_create(131072); DBuffer results = d_buffer_create(65536);
    ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    ptr byte before_owner = reinterpret(ptr byte, &before); scope d_buffer_destroy_owner(before_owner);
    ptr byte results_owner = reinterpret(ptr byte, &results); scope d_buffer_destroy_owner(results_owner);
    usize sources = 0; bool valid = sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output) && sh39_release_plan_coverage(root, planned, bindings, sources);
    text version_path = sh39_library_join(root, "VERSION"); scope sh28_platform_release_text(version_path);
    DBuffer version = sh39_library_read(version_path, 4096); ptr byte version_owner = reinterpret(ptr byte, &version); scope d_buffer_destroy_owner(version_owner);
    DBuffer prefix = d_buffer_create(128); ptr byte prefix_owner = reinterpret(ptr byte, &prefix); scope d_buffer_destroy_owner(prefix_owner);
    d_put(prefix, "OpenC-"); d_put(prefix, sh39_retained_trim(d_buffer_text(version))); d_put_byte(prefix, 47);
    valid = valid && version.ok && prefix.ok && sh39_library_hash_input(version_path, 4096, bindings);
    text[4] names = {"standalone-a.zip", "standalone-b.zip", "source-a.zip", "source-b.zip"}; usize index = 0;
    while valid && index < 4 {
        text filename = sh39_library_join(directory, names[index]); valid = sh39_release_archive_bind(filename, before); sh28_platform_release_text(filename); index = index + 1;
    }
    index = 0; DBuffer previous = d_buffer_create(65); ptr byte previous_owner = reinterpret(ptr byte, &previous); scope d_buffer_destroy_owner(previous_owner);
    while valid && index < 4 {
        text filename = sh39_library_join(directory, names[index]); text manifest_path = sh39_library_join(output, text.concat(names[index], ".manifest.txt"));
        DBuffer record = d_buffer_create(1024);
        valid = sh39_release_archive_verify(root, filename, d_buffer_text(prefix), manifest_path, index < 2, planned, record);
        if valid {
            text digest = sh39_library_field(d_buffer_text(record), "sha256");
            if (index & 1) == 0 { previous.length = 0; d_put(previous, digest); } else { valid = previous.ok && digest == d_buffer_text(previous); }
            if index != 0 { d_put_byte(results, 44); } cli_json_text(results, names[index]); d_put_byte(results, 58); d_put(results, d_buffer_text(record));
        }
        sh28_platform_release_text(filename); sh28_platform_release_text(manifest_path); d_buffer_destroy(record); index = index + 1;
    }
    bool unchanged = sh39_release_archive_bindings(bindings) && sh39_release_archive_bindings(before);
    bool complete = valid && index == 4 && results.ok && unchanged;
    d_put(receipt, "{\"schema\":\"openc.native_release_source_coverage.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"publication_attempted\":false,\"case_folding\":\"Unicode-17.0.0-default-full\",\"plan_entries\":"); d_put_usize(receipt, planned.count);
    d_put(receipt, ",\"compiler_sources\":"); d_put_usize(receipt, sources); d_put(receipt, ",\"archives\":{"); d_put(receipt, d_buffer_text(results));
    d_put(receipt, "},\"source_and_archives_unchanged\":"); native_put_bool(receipt, unchanged); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, complete); d_put(receipt, "}\n");
    text target = sh39_library_join(output, "archive-manifests.json"); bool written = receipt.ok && sh39_write_new(target, d_buffer_text(receipt)); sh28_platform_release_text(target);
    return complete && written;
}

unsafe bool sh39_release_archive_request(text root, text request, text output, ref DBuffer receipt) {
    text directory = sh39_library_field(request, "directory");
    if !sh39_release_object(request, "\nschema\noperation\ndirectory\n", 3) || sh39_library_field(request, "schema") != "openc.sh39.release_request.v1" ||
        sh39_library_field(request, "operation") != "verify-archives" || !sh39_release_relative(directory) { return false; }
    text filename = sh39_release_input(root, directory); scope sh28_platform_release_text(filename); return sh39_release_archive_pairs(root, filename, output, receipt);
}
