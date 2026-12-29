import system.file;
import system.io;
import system.path;
import system.process;

unsafe i32 sh39_freeze_fixture_main() {
    if process.argument_count() == 3 && process.argument(0) == "--guard" {
        text guard_root = sh39_workflow_absolute(process.argument(1)); text guard_target = sh39_workflow_absolute(process.argument(2));
        Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
        if guard_root == "" || guard_target == "" || !sh39_directory_api(api) { return 64; }
        scope sh28_platform_release_text(guard_root); scope sh28_platform_release_text(guard_target); scope sh28_platform_library_close(api.library);
        if !sh39_snapshot_fresh_output(guard_root, guard_target, api) { return 1; }
        io.println("sh39-snapshot-output-guard-ok"); return 0;
    }
    if process.argument_count() != 1 { return 64; }
    text output = sh39_workflow_absolute(process.argument(0));
    if output == "" { return 64; }
    cli_release_ensure_directory(path.directory(output));
    status created = sh28_template_create_directory(output);
    if !created.ok { return 1; }
    text root = sh39_workflow_join(output, "root");
    cli_release_ensure_directory(sh39_workflow_join(root, "compiler/selfhost/source"));
    text source = sh39_workflow_join(root, "compiler/selfhost/source/main.p");
    text project = sh39_workflow_join(root, "compiler/selfhost/openc.project.json");
    text manifest = sh39_workflow_join(root, "compiler/selfhost/openc.windows.manifest");
    text original = "i32 main() { return 0; }\n";
    text workflow = sh39_workflow_join(output, ".github/workflows/openc-sh39.yml");
    text bootstrap_readme = sh39_workflow_join(output, ".github/bootstrap/README.md");
    cli_release_ensure_directory(path.directory(workflow)); cli_release_ensure_directory(path.directory(bootstrap_readme));
    if !sh39_write_new(workflow, "name: native-sh39\n") || !sh39_write_new(bootstrap_readme, "Explicit development inputs only.\n") { return 15; }
    if !sh39_write_new(source, original) || !sh39_write_new(manifest, "<assembly/>\n") ||
        !sh39_write_new(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"windows_manifest\":\"openc.windows.manifest\",\"modules\":{\"openc.selfhost.main\":[\"source/main.p\"],\"system.io\":[],\"system.file\":[],\"system.memory\":[],\"system.text\":[],\"system.path\":[],\"system.process\":[]}}") { return 2; }
    text freeze = sh39_workflow_join(output, "source-freeze.json");
    if !sh39_freeze_source(root, freeze) || !sh39_frozen_matches(root, freeze) { return 3; }
    status workflow_changed = file.write_text(workflow, "name: changed-sh39\n");
    if !workflow_changed.ok || sh39_frozen_matches(root, freeze) { return 16; }
    status workflow_restored = file.write_text(workflow, "name: native-sh39\n");
    if !workflow_restored.ok || !sh39_frozen_matches(root, freeze) { return 17; }
    status readme_changed = file.write_text(bootstrap_readme, "Changed input policy.\n");
    if !readme_changed.ok || sh39_frozen_matches(root, freeze) { return 18; }
    status readme_restored = file.write_text(bootstrap_readme, "Explicit development inputs only.\n");
    if !readme_restored.ok || !sh39_frozen_matches(root, freeze) { return 19; }
    DBuffer frozen_hash = d_buffer_create(65);
    if !cli_workflow_sha256(freeze, frozen_hash) { d_buffer_destroy(frozen_hash); return 4; }
    if sh39_freeze_source(root, freeze) || !sh39_hash_matches(freeze, d_buffer_text(frozen_hash)) { d_buffer_destroy(frozen_hash); return 5; }
    d_buffer_destroy(frozen_hash);
    status changed = file.write_text(source, "i32 main() { return 1; }\n");
    if !changed.ok || sh39_frozen_matches(root, freeze) { return 6; }
    status restored = file.write_text(source, original);
    if !restored.ok || !sh39_frozen_matches(root, freeze) { return 7; }
    text extra = sh39_workflow_join(root, "new-input.txt");
    if !sh39_write_new(extra, "new input") || sh39_frozen_matches(root, freeze) { return 8; }
    status discarded = cli_cache_discard_temporary(extra);
    if !discarded.ok || !sh39_frozen_matches(root, freeze) { return 9; }
    text snapshot_directory = sh39_workflow_join(output, "snapshot-input");
    cli_release_ensure_directory(snapshot_directory);
    DBuffer snapshot = d_buffer_create(65536);
    bool copied = sh39_bootstrap_snapshot(root, snapshot_directory, true, snapshot);
    text modules = sh39_json_field(d_buffer_text(snapshot), "modules");
    bool relative_paths = sh39_json_field(modules, "openc.selfhost.main") == "[\"snapshot/compiler/selfhost/source/main.p\"]" &&
        sh39_json_field(d_buffer_text(snapshot), "windows_manifest") == "\"snapshot/compiler/selfhost/openc.windows.manifest\"";
    snapshot.length = 0;
    bool matched = sh39_bootstrap_snapshot(root, snapshot_directory, false, snapshot);
    if !copied || !matched || !relative_paths { d_buffer_destroy(snapshot); return 10; }
    text copied_source = sh39_workflow_join(snapshot_directory, "snapshot/compiler/selfhost/source/main.p");
    if !sh39_snapshot_member_path(snapshot_directory, "snapshot/compiler/selfhost/source/main.p", copied_source) ||
        sh39_snapshot_member_path(snapshot_directory, copied_source, copied_source) ||
        sh39_snapshot_member_path(snapshot_directory, "snapshot/compiler/selfhost/../source/main.p", copied_source) { d_buffer_destroy(snapshot); return 14; }
    status snapshot_changed = file.write_text(copied_source, "i32 main() { return 2; }\n");
    snapshot.length = 0;
    if !snapshot_changed.ok || sh39_bootstrap_snapshot(root, snapshot_directory, false, snapshot) { d_buffer_destroy(snapshot); return 11; }
    status snapshot_restored = file.write_text(copied_source, original);
    snapshot.length = 0;
    if !snapshot_restored.ok || !sh39_bootstrap_snapshot(root, snapshot_directory, false, snapshot) { d_buffer_destroy(snapshot); return 12; }
    status source_changed = file.write_text(source, "i32 main() { return 3; }\n");
    snapshot.length = 0;
    bool stale_rejected = source_changed.ok && !sh39_bootstrap_snapshot(root, snapshot_directory, false, snapshot);
    d_buffer_destroy(snapshot);
    if !stale_rejected { return 13; }
    io.println("sh39-freeze-snapshot-roundtrip-ok");
    return 0;
}
