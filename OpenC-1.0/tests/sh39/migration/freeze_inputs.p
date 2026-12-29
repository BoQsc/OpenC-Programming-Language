import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 4 { return 64; }
    text source_root = process.argument(0); text fixture_root = process.argument(1); text output = process.argument(2);
    DBuffer ledger = sh39_library_read(process.argument(3), 8388608); ptr byte ledger_owner = reinterpret(ptr byte, &ledger); scope d_buffer_destroy_owner(ledger_owner);
    text staged = sh39_library_field(d_buffer_text(ledger), "staged_and_produced");
    if !ledger.ok || !sh39_json_valid(d_buffer_text(ledger)) || staged == "" || !sh39_migration_bindings_unchanged(staged) { return 1; }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    text target = sh39_library_join(output, "compiler/selfhost");
    if !host.ok || !sh39_files_mkdir(host, output) || !sh39_files_mkdir(host, sh39_library_join(output, "compiler")) || !sh39_files_mkdir(host, target) { return 2; }
    DBuffer project = sh39_library_read(sh39_library_join(source_root, "openc.project.json"), 262144);
    ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    DBuffer bindings = d_buffer_create(2097152); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    if !project.ok || !sh39_json_valid(d_buffer_text(project)) || !sh39_migration_snapshot_file(host, source_root, target, "openc.project.json", bindings) { return 3; }
    text modules = sh39_library_raw(d_buffer_text(project), "modules"); JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(modules, state, 123) { return 4; } usize count = 0;
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { break; } project_json_skip_space(modules, state);
        usize start = state.cursor; if !sh39_json_value(modules, state, 1) { break; }
        text list = sh39_library_slice(modules, start, state.cursor - start); JsonState members = JsonState{cursor = 0, failed = false};
        while !members.failed {
            text raw = sh39_library_next(list, members); if raw == "" { break; }
            if !sh39_migration_snapshot_file(host, source_root, target, sh39_library_decode(raw), bindings) { return 5; } count = count + 1;
        }
        if members.failed { return 6; }
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) || state.failed || count < 500 { return 7; }
    text manifest = sh39_library_field(d_buffer_text(project), "windows_manifest");
    if manifest != "" && !sh39_migration_snapshot_file(host, source_root, target, manifest, bindings) { return 8; }
    text[3] fixtures = {"tests/sh39/migration/foreign.author.golden.json", "tests/sh39/migration/foreign_native.p", "tests/sh39/migration/foreign_script.p"};
    usize index = 0; while index < 3 { if !sh39_migration_snapshot_file(host, fixture_root, output, fixtures[index], bindings) { return 9; } index = index + 1; }
    if !sh39_migration_bindings_unchanged(staged) || !sh39_migration_bindings_unchanged(d_buffer_text(bindings)) { return 10; }
    DBuffer evidence = d_buffer_create(4194304); d_put(evidence, "{\"schema\":\"openc.sh39.foreign_frozen_inputs.v1\",\"source_files\":"); d_put_usize(evidence, count);
    d_put(evidence, ",\"copied_source_only_not_reused_results\":true,\"bindings\":"); sh39_library_json(evidence, d_buffer_text(bindings)); d_put(evidence, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "freeze-bindings.json"), evidence); d_buffer_destroy(evidence);
    if !written { return 11; } io.print("frozen source inputs PASS units="); io.println(count); return 0;
}
