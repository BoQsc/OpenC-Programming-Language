import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_release_assembly_names_contract() {
    Sh39ReleaseNames names = sh39_release_names_create(); ptr byte owner = reinterpret(ptr byte, &names); scope sh39_release_names_destroy(owner);
    DBuffer name = d_buffer_create(64); ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    usize count = 70000;
    while count != 0 {
        count = count - 1; name.length = 0; d_put(name, "entry-"); d_put_usize(name, count);
        if !name.ok || !sh39_release_names_add(names, d_buffer_text(name), 32) { return false; }
    }
    ptr byte index = sh39_release_names_sorted(names); if index == null { return false; } scope memory.free(index);
    if names.files != 70000 || names.count != 70000 || names.committed > 1048576 { return false; }
    usize cursor = 1;
    while cursor < names.files {
        if !sh39_audit_less(sh39_release_names_value(names, read_usize(index, (cursor - 1) * 8)), sh39_release_names_value(names, read_usize(index, cursor * 8))) { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_release_assembly_zip64(text output, ref bool ordinary_denied) {
    text source = sh39_library_join(output, "zip64-empty.bin"); text archive = sh39_library_join(output, "zip64-65536.zip"); text spool = sh39_library_join(output, "zip64-central.tmp");
    scope sh28_platform_release_text(source); scope sh28_platform_release_text(archive); scope sh28_platform_release_text(spool);
    status source_created = sh39_release_file_write_new(source, null, 0); if !source_created.ok { return false; }
    usize handle; status created = sh39_release_stream_create(archive, out handle); if !created.ok { return false; }
    usize central; status central_created = sh39_release_stream_create_access(spool, 3221225472, out central);
    if !central_created.ok { sh39_release_handle_close(handle); return false; }
    Sh39ReleaseArchive writer = Sh39ReleaseArchive{handle = handle, offset = 0, entries = 0, central_handle = central, central_bytes = 0,
        central = d_buffer_create(65584), tree = sh39_release_hash_create(), ok = true};
    ptr byte writer_owner = reinterpret(ptr byte, &writer); scope sh39_release_archive_close(writer_owner);
    DBuffer bindings = d_buffer_create(1); DBuffer name = d_buffer_create(64); usize cursor = 0; bool valid = true;
    while valid && cursor < 65536 {
        name.length = 0; d_put(name, "member-"); d_put_usize(name, cursor); d_put(name, ".json");
        valid = name.ok && sh39_release_evidence_member(writer, d_buffer_text(name), source, bindings); cursor = cursor + 1;
    }
    valid = valid && writer.entries == 65536 && sh39_release_archive_finish(writer); sh39_release_archive_close(writer_owner);
    bool removed = sh39_library_remove(spool); valid = valid && removed && sh39_library_attributes(spool) == 4294967295;
    Sh39ReleaseZip ordinary = sh39_release_zip_create(); ptr byte ordinary_owner = reinterpret(ptr byte, &ordinary); scope sh39_release_zip_destroy_owner(ordinary_owner);
    status rejected = sh39_release_zip_open(archive, ordinary); ordinary_denied = rejected.code == 2;
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open_aggregate(archive, zip); valid = valid && opened.ok && zip.entries == 65536;
    DBuffer names = d_buffer_create(393212); cursor = 0;
    while valid && cursor < 65536 {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry);
        name.length = 0; d_put(name, "member-"); d_put_usize(name, cursor); d_put(name, ".json");
        if !next.ok { valid = false; } else { valid = entry.name == d_buffer_text(name) && entry.bytes == 0 && entry.compressed == 0 && entry.crc == 0 && entry.method == 0; }
        cursor = cursor + 1;
    }
    d_buffer_destroy(names); d_buffer_destroy(name); d_buffer_destroy(bindings); return valid && cursor == 65536;
}

unsafe bool sh39_release_assembly_tree_changes(text evidence, text output) {
    DBuffer bindings = d_buffer_create(65536); DBuffer array = d_buffer_create(65536); text archive = sh39_library_join(output, "tree-snapshot.zip");
    text added = sh39_library_join(evidence, "late-added.txt"); scope sh28_platform_release_text(archive); scope sh28_platform_release_text(added);
    bool built = sh39_release_evidence_archive(evidence, archive, bindings);
    d_put_byte(array, 91); d_put(array, d_buffer_text(bindings)); d_put_byte(array, 93);
    bool before = built && array.ok && sh39_release_assembly_unchanged(d_buffer_text(array));
    bool wrote = sh39_write_new(added, "owned added source\n"); bool changed = wrote && !sh39_release_assembly_unchanged(d_buffer_text(array));
    bool removed = wrote && sh39_library_remove(added); bool restored = removed && sh39_release_assembly_unchanged(d_buffer_text(array));
    d_buffer_destroy(bindings); d_buffer_destroy(array); return before && changed && restored;
}

unsafe bool sh39_release_assembly_test_write(text directory, text relative, text body) {
    text filename = sh39_library_join(directory, relative); scope sh28_platform_release_text(filename);
    return cli_release_ensure_directory(path.directory(filename)) && sh39_write_new(filename, body);
}

unsafe bool sh39_release_assembly_fixture(text root, text native_directory, text evidence) {
    bool valid = cli_release_ensure_directory(root) && cli_release_ensure_directory(native_directory) && cli_release_ensure_directory(evidence);
    usize index = 0;
    while index < 6 { text relative = sh39_release_direct_path(index); valid = sh39_release_assembly_test_write(root, relative, text.concat(relative, "\n")) && valid; index = index + 1; }
    index = 6;
    while index < 13 { text relative = sh39_release_native_path(index, "1.0.1"); valid = sh39_release_assembly_test_write(native_directory, relative, text.concat(relative, "\n")) && valid; index = index + 1; }
    valid = sh39_release_assembly_test_write(native_directory, "relocated-OpenC-vscode-1.0.0-a.vsix", "retained legacy fixture\n") && valid;
    valid = sh39_release_assembly_test_write(evidence, "qualification.json", "{\"test_fixture\":true}\n") && valid;
    valid = sh39_release_assembly_test_write(evidence, "nested/raw.json", "{\"raw_fixture\":true}\n") && valid;
    valid = sh39_release_assembly_test_write(evidence, "world-世界.txt", "binary:\0世界🙂\n") && valid;
    valid = sh39_release_assembly_test_write(evidence, "empty", "") && valid;
    valid = sh39_release_assembly_test_write(evidence, "downloads/unused.bin", "not part of publication evidence") && valid;
    valid = sh39_release_assembly_test_write(evidence, "nested/downloads/unused.bin", "not part of publication evidence") && valid;
    return valid;
}

unsafe bool sh39_release_assembly_version(text fixture, text native_directory, text evidence, text output, text version) {
    text intent = text.concat(text.concat("{\"version\":\"", version), "\",\"release_scope\":\"windows_x86_64_hosted\"}");
    text first = sh39_library_join(output, text.concat("assets-a-", version));
    text second = sh39_library_join(output, text.concat("assets-b-", version));
    DBuffer bindings = d_buffer_create(262144); DBuffer errors = d_buffer_create(65536);
    DBuffer before = d_buffer_create(65536); DBuffer after = d_buffer_create(65536);
    text commit = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    bool valid = sh39_release_assemble(fixture, native_directory, evidence, first, intent, commit, bindings, errors);
    valid = sh39_release_assemble(fixture, native_directory, evidence, second, intent, commit, bindings, errors) && valid;
    valid = sh39_release_verify_set(first, intent, commit, false, before, errors) &&
        sh39_release_verify_set(second, intent, commit, false, after, errors) && sh39_library_same(before, after) && valid;
    d_buffer_destroy(bindings); d_buffer_destroy(errors); d_buffer_destroy(before); d_buffer_destroy(after);
    sh28_platform_release_text(first); sh28_platform_release_text(second); return valid;
}

unsafe bool sh39_release_assembly_zip_contract(text archive, text evidence) {
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(archive, zip); if !opened.ok { return false; }
    DBuffer names = d_buffer_create(65536); bool valid = zip.entries == 4; usize index = 0; bool unicode = false; bool empty = false;
    while valid && index < zip.entries {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry);
        if !next.ok { valid = false; break; }
        text filename = sh39_library_join(evidence, entry.name); usize length; text expected;
        status read = sh39_release_file_hash(filename, 67108864, out length, out expected); sh28_platform_release_text(filename);
        text actual; status unpacked = sh39_release_unpack_slice(archive, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, "", out actual);
        valid = read.ok && unpacked.ok && entry.method == 0 && !entry.directory;
        if read.ok && unpacked.ok { valid = length == entry.bytes && actual == expected && valid; }
        if read.ok { sh28_platform_release_text(expected); } if unpacked.ok { sh28_platform_release_text(actual); }
        if entry.name == "world-世界.txt" { unicode = true; }
        if entry.name == "empty" { empty = entry.bytes == 0 && entry.crc == 0; }
        valid = valid && !native_contains(entry.name, "downloads"); index = index + 1;
    }
    d_buffer_destroy(names); return valid && index == 4 && unicode && empty;
}

unsafe bool sh39_release_assembly_oversized(text evidence, text output) {
    text filename = sh39_library_join(evidence, "over-limit.bin"); text archive = sh39_library_join(output, "over-limit.zip");
    usize handle; status created = sh39_release_stream_create(filename, out handle); bool valid = false;
    if created.ok {
        usize returned = 0; usize[4] arguments = {handle, 67108865, 0, 0};
        status sought = sh39_host_call("SetFilePointerEx", reinterpret(ptr byte, &arguments), 4, returned);
        bool sized = sought.ok && returned != 0;
        status ended = sh39_host_call("SetEndOfFile", reinterpret(ptr byte, &arguments), 1, returned); sized = sized && ended.ok && returned != 0;
        sh39_release_handle_close(handle);
        DBuffer bindings = d_buffer_create(262144);
        valid = sized && !sh39_release_evidence_archive(evidence, archive, bindings) && sh39_library_attributes(archive) == 4294967295;
        d_buffer_destroy(bindings); bool removed = sh39_library_remove(filename); valid = removed && valid;
    }
    sh28_platform_release_text(filename); sh28_platform_release_text(archive); return valid;
}

unsafe bool sh39_release_assembly_tests(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-release-assembly", false);
    sh39_gate_assert(gate, "assembly-implementation-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_assembly.p"));
    sh39_gate_assert(gate, "assembly-regressions-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_assembly_tests.p"));
    sh39_gate_assert(gate, "assembly-streaming-io-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_io.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_stream.p"));
    text fixture = sh39_library_join(output, "fixture"); text native_directory = sh39_library_join(output, "native"); text evidence = sh39_library_join(output, "evidence");
    sh39_gate_case(gate, "authored-synthetic-release-inputs-created", sh39_release_assembly_fixture(fixture, native_directory, evidence));
    sh39_gate_case(gate, "legacy-1.0.0-fifteen-assets-deterministic", sh39_release_assembly_version(fixture, native_directory, evidence, output, "1.0.0"));
    sh39_gate_case(gate, "legacy-1.0.1-sixteen-assets-deterministic", sh39_release_assembly_version(fixture, native_directory, evidence, output, "1.0.1"));
    text assets = sh39_library_join(output, "assets-a-1.0.1"); text record_path = sh39_library_join(assets, "OpenC-Core-1.0-release-record.json");
    DBuffer record = sh39_library_read(record_path, 262144); text owner = sh39_library_raw(d_buffer_text(record), "authorization");
    sh39_gate_case(gate, "candidate-never-authorizes-publication", record.ok && sh39_library_field(owner, "status") == "CANDIDATE_RELEASE_READY" &&
        sh39_library_raw(owner, "authorized_utc") == "null" && sh39_library_raw(d_buffer_text(record), "released") == "false" && sh39_library_raw(d_buffer_text(record), "published_utc") == "null");
    text archive = sh39_library_join(assets, "OpenC-1.0.1-SH27-evidence.zip");
    sh39_gate_case(gate, "stored-archive-crc-hashes-utf8-empty-and-download-exclusion", sh39_release_assembly_zip_contract(archive, evidence));
    DBuffer binding = d_buffer_create(262144); DBuffer errors = d_buffer_create(65536); DBuffer digest = d_buffer_create(65);
    text intent = "{\"version\":\"1.0.1\",\"release_scope\":\"windows_x86_64_hosted\"}"; text commit = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    bool preserved = cli_workflow_sha256(record_path, digest);
    sh39_gate_case(gate, "existing-assembly-rejected-without-overwrite", preserved && !sh39_release_assemble(fixture, native_directory, evidence, assets, intent, commit, binding, errors) && sh39_hash_matches(record_path, d_buffer_text(digest)));
    digest.length = 0; preserved = cli_workflow_sha256(archive, digest);
    sh39_gate_case(gate, "existing-archive-rejected-without-overwrite", preserved && !sh39_release_evidence_archive(evidence, archive, binding) && sh39_hash_matches(archive, d_buffer_text(digest)));
    text invalid_archive = sh39_library_join(output, "invalid-input.zip");
    sh39_gate_case(gate, "failed-archive-owned-partial-cleaned", !sh39_release_evidence_archive(record_path, invalid_archive, binding) && sh39_library_attributes(invalid_archive) == 4294967295);
    text deep = sh39_library_join(output, "深い-世界/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
    text deep_archive = sh39_library_join(deep, "evidence.zip");
    sh39_gate_case(gate, "long-unicode-path-archive-roundtrip", cli_release_ensure_directory(deep) && sh39_release_evidence_archive(evidence, deep_archive, binding) && sh39_release_assembly_zip_contract(deep_archive, evidence));
    sh39_gate_case(gate, "oversized-member-rejected-and-owned-files-cleaned", sh39_release_assembly_oversized(evidence, output));
    text missing = sh39_library_join(output, "missing-native"); text missing_output = sh39_library_join(output, "missing-native-assets");
    sh39_gate_case(gate, "missing-native-payload-fails-assembly", !sh39_release_assemble(fixture, missing, evidence, missing_output, intent, commit, binding, errors));
    text tampered = sh39_library_join(assets, "OpenC-Core-1.0-standard.md");
    status changed = file.write_text(tampered, "changed fixture payload\n"); DBuffer snapshot = d_buffer_create(65536);
    sh39_gate_case(gate, "changed-payload-rejected-by-separate-set-verifier", changed.ok && !sh39_release_verify_set(assets, intent, commit, false, snapshot, errors));
    text wrong_version = sh39_library_join(output, "wrong-version"); text wrong_commit = sh39_library_join(output, "wrong-commit");
    bool rejected = !sh39_release_assemble(fixture, native_directory, evidence, wrong_version, "{\"version\":\"bad\"}", commit, binding, errors) && sh39_library_attributes(wrong_version) == 4294967295;
    rejected = !sh39_release_assemble(fixture, native_directory, evidence, wrong_commit, intent, "bad", binding, errors) && sh39_library_attributes(wrong_commit) == 4294967295 && rejected;
    sh39_gate_case(gate, "invalid-version-and-commit-rejected-before-output", rejected);
    binding.length = 0; digest.length = 0; text qualification = sh39_library_join(evidence, "qualification.json");
    bool hashed = cli_workflow_sha256(qualification, digest); sh39_release_assembly_binding(binding, qualification, 22, d_buffer_text(digest));
    DBuffer array = d_buffer_create(binding.length + 3); d_put_byte(array, 91); d_put(array, d_buffer_text(binding)); d_put_byte(array, 93);
    bool initially_valid = array.ok && sh39_release_assembly_unchanged(d_buffer_text(array));
    status mutated = file.write_text(qualification, "{\"changed\":true}\n");
    sh39_gate_case(gate, "changed-source-input-binding-rejected", hashed && initially_valid && mutated.ok && !sh39_release_assembly_unchanged(d_buffer_text(array)));
    sh39_gate_case(gate, "70000-name-index-sort-with-committed-pages-only", sh39_release_assembly_names_contract());
    bool ordinary_denied = false;
    sh39_gate_case(gate, "real-65536-member-ZIP64-stored-roundtrip", sh39_release_assembly_zip64(output, ordinary_denied));
    sh39_gate_case(gate, "ordinary-hosted-artifact-30000-entry-bound-retained", ordinary_denied);
    sh39_gate_case(gate, "tree-binding-detects-added-files-and-byte-exact-restoration", sh39_release_assembly_tree_changes(evidence, output));
    sh39_release_archive_verify_contracts(gate);
    bool passed = sh39_gate_finish(gate, 52, report); sh39_gate_destroy(gate);
    d_buffer_destroy(record); d_buffer_destroy(binding); d_buffer_destroy(errors); d_buffer_destroy(digest); d_buffer_destroy(snapshot); d_buffer_destroy(array);
    sh28_platform_release_text(fixture); sh28_platform_release_text(native_directory); sh28_platform_release_text(evidence);
    sh28_platform_release_text(assets); sh28_platform_release_text(record_path); sh28_platform_release_text(archive); sh28_platform_release_text(invalid_archive);
    sh28_platform_release_text(deep); sh28_platform_release_text(deep_archive); sh28_platform_release_text(missing); sh28_platform_release_text(missing_output);
    sh28_platform_release_text(tampered); sh28_platform_release_text(wrong_version); sh28_platform_release_text(wrong_commit); sh28_platform_release_text(qualification); return passed;
}

unsafe i32 sh39_release_assembly_check_command() {
    if process.argument_count() != 4 { io.error("usage: openc tool release-assembly-check ROOT FRESH_OUTPUT\n"); return 64; }
    DBuffer report = d_buffer_create(1048576);
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    if root == "" || output == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } return 64; }
    bool passed = root != "" && output != "" && sh39_release_assembly_tests(process.executable_path(), root, output, report);
    sh28_platform_release_text(root); sh28_platform_release_text(output);
    io.print(d_buffer_text(report)); d_buffer_destroy(report); if passed { return 0; } return 1;
}
