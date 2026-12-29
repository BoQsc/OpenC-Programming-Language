import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    text snapshot = process.argument(0); text fixtures = process.argument(1); text output = process.argument(2);
    DBuffer metadata = sh39_library_read(sh39_library_join(snapshot, "snapshot.json"), 131072);
    ptr byte metadata_owner = reinterpret(ptr byte, &metadata); scope d_buffer_destroy_owner(metadata_owner); text spec = d_buffer_text(metadata);
    if !metadata.ok || !sh39_json_valid(spec) || sh39_library_field(spec, "schema") != "openc.sh39.component_snapshot.v2" ||
        sh39_library_field(spec, "status") != "PASS" || sh39_library_raw(spec, "source_and_copy_unchanged") != "true" { return 1; }
    usize required = sh39_json_integer(spec, "main_source_count"); if required < 500 || required > 4096 { return 2; }
    text ledger_name = sh39_library_field(spec, "copied_files_ledger");
    if !sh39_migration_relative(ledger_name) { return 3; }
    DBuffer ledger = sh39_library_read(sh39_library_join(snapshot, ledger_name), 2097152);
    ptr byte ledger_owner = reinterpret(ptr byte, &ledger); scope d_buffer_destroy_owner(ledger_owner);
    if !ledger.ok || !sh39_json_valid(d_buffer_text(ledger)) ||
        !sh39_semantic_bound(sh39_library_join(snapshot, ledger_name), sh39_library_field(spec, "copied_files_ledger_sha256"), 2097152) ||
        !sh39_semantic_bound(sh39_library_join(snapshot, "openc.project.json"), sh39_library_field(spec, "project_sha256"), 262144) { return 4; }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    text target = sh39_library_join(output, "compiler/selfhost");
    if !host.ok || !sh39_files_mkdir(host, output) || !sh39_files_mkdir(host, sh39_library_join(output, "compiler")) || !sh39_files_mkdir(host, target) { return 5; }
    DBuffer bindings = d_buffer_create(2097152); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    DBuffer seen = d_buffer_create(1048576); ptr byte seen_owner = reinterpret(ptr byte, &seen); scope d_buffer_destroy_owner(seen_owner); d_put_byte(seen, 10);
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(ledger), "inputs"); usize count = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        text relative = sh39_library_field(row, "path"); text digest = sh39_library_field(row, "sha256");
        DBuffer key = d_buffer_create(text.byte_length(relative) + 3); d_put_byte(key, 10); d_put(key, relative); d_put_byte(key, 10);
        bool safe = sh39_library_field(row, "input_root") == "project" && sh39_migration_relative(relative) && text.byte_length(digest) == 64 && key.ok && !native_contains(d_buffer_text(seen), d_buffer_text(key)); d_buffer_destroy(key);
        if !safe || !sh39_semantic_bound(sh39_library_join(snapshot, relative), digest, 33554432) ||
            !sh39_migration_snapshot_file(host, snapshot, target, relative, bindings) || !sh39_semantic_bound(sh39_library_join(target, relative), digest, 33554432) { return 6; }
        d_put(seen, relative); d_put_byte(seen, 10); count = count + 1; if count > required + 2 { return 7; }
    }
    if state.failed || count != required + 2 || !seen.ok { return 8; }
    DBuffer project = sh39_library_read(sh39_library_join(target, "openc.project.json"), 262144);
    ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    if !project.ok || !sh39_json_valid(d_buffer_text(project)) || !sh39_semantic_bound(sh39_library_join(target, "openc.project.json"), sh39_library_field(spec, "project_sha256"), 262144) { return 9; }
    text modules = sh39_library_raw(d_buffer_text(project), "modules"); JsonState module_state = JsonState{cursor = 0, failed = false}; usize declared = 0;
    if !project_json_take(modules, module_state, 123) { return 10; }
    while !module_state.failed {
        project_json_skip_space(modules, module_state); if byte_at_or_zero(modules, module_state.cursor) == 125 { break; }
        project_json_string(modules, module_state); if !project_json_take(modules, module_state, 58) { break; } project_json_skip_space(modules, module_state);
        usize start = module_state.cursor; if !sh39_json_value(modules, module_state, 1) { break; }
        text list = sh39_library_slice(modules, start, module_state.cursor - start); JsonState members = JsonState{cursor = 0, failed = false};
        while !members.failed {
            text raw = sh39_library_next(list, members); if raw == "" { break; } text relative = sh39_library_decode(raw);
            DBuffer key = d_buffer_create(text.byte_length(relative) + 3); d_put_byte(key, 10); d_put(key, relative); d_put_byte(key, 10);
            bool included = sh39_migration_relative(relative) && key.ok && native_contains(d_buffer_text(seen), d_buffer_text(key)); d_buffer_destroy(key);
            if !included { return 11; } declared = declared + 1;
        }
        if members.failed { return 12; } project_json_skip_space(modules, module_state); if byte_at_or_zero(modules, module_state.cursor) == 125 { break; }
        if !project_json_take(modules, module_state, 44) { break; }
    }
    if !project_json_take(modules, module_state, 125) || module_state.failed || declared != required { return 13; }
    text[3] names = {"tests/sh39/migration/foreign.author.golden.json", "tests/sh39/migration/foreign_native.p", "tests/sh39/migration/foreign_script.p"};
    usize index = 0; while index < 3 { if !sh39_migration_snapshot_file(host, fixtures, output, names[index], bindings) { return 14; } index = index + 1; }
    if !sh39_migration_bindings_unchanged(d_buffer_text(bindings)) { return 15; }
    DBuffer record = d_buffer_create(4194304); d_put(record, "{\"schema\":\"openc.sh39.declared_isolation_inputs.v1\",\"source_files\":"); d_put_usize(record, declared);
    d_put(record, ",\"byte_exact_project\":true,\"all_declared_paths_relative\":true,\"project_sha256\":"); sh39_library_json(record, sh39_library_field(spec, "project_sha256"));
    d_put(record, ",\"snapshot_ledger_sha256\":"); sh39_library_json(record, sh39_library_field(spec, "copied_files_ledger_sha256"));
    d_put(record, ",\"bindings\":"); sh39_library_json(record, d_buffer_text(bindings)); d_put(record, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "declared-inputs.json"), record); d_buffer_destroy(record);
    if !written { return 16; } io.print("declared frozen source inputs PASS units="); io.println(declared); return 0;
}
