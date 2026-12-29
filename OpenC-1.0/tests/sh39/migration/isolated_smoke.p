import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    text compiler = process.argument(0); text root = process.argument(1); text directory = process.argument(2);
    Sh39MigrationIsolation isolation = sh39_migration_isolation_create(directory);
    ptr byte isolation_owner = reinterpret(ptr byte, &isolation); scope sh39_migration_isolation_destroy_owner(isolation_owner);
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    DBuffer golden = sh39_library_read(sh39_library_join(root, "tests/sh39/migration/foreign.author.golden.json"), 131072);
    ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner); text spec = d_buffer_text(golden);
    bool authored = golden.ok && sh39_migration_foreign_inventory(spec) && sh39_semantic_bound(sh39_library_join(root, "tests/sh39/migration/foreign.author.golden.json"), sh39_migration_foreign_digest(), 131072);
    text package = sh39_library_join(directory, "package"); text inputs = sh39_library_join(directory, "inputs"); text produced = sh39_library_join(directory, "produced");
    bool prepared = isolation.ok && host.ok && authored && sh39_files_mkdir(host, package) && sh39_files_mkdir(host, inputs) && sh39_files_mkdir(host, produced);
    DBuffer bindings = d_buffer_create(65536); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    DBuffer image = sh39_library_read(compiler, 33554432); text copied = sh39_library_join(package, "openc.exe");
    if prepared { prepared = sh39_migration_foreign_write(host, copied, image, bindings); } d_buffer_destroy(image);
    text[2] sections = {"native_source", "script_source"}; text[2] targets = {"main.p", "script.p"}; usize index = 0;
    while index < 2 {
        text section = sh39_library_raw(spec, sections[index]); text filename = sh39_library_join(root, sh39_library_field(section, "source"));
        DBuffer source = sh39_library_read(filename, 131072);
        bool bound = sh39_semantic_bound(filename, sh39_library_field(section, "sha256"), 131072);
        if prepared { prepared = bound && sh39_migration_foreign_write(host, sh39_library_join(inputs, targets[index]), source, bindings); }
        d_buffer_destroy(source); index = index + 1;
    }
    DBuffer project = d_buffer_create(1024); d_put(project, "{\"name\":\"isolated-smoke-component\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"subsystem\":\"windows\",\"modules\":{\"app.main\":[\"main.p\"]}}\n");
    if prepared { prepared = sh39_migration_foreign_write(host, sh39_library_join(inputs, "openc.project.json"), project, bindings); } d_buffer_destroy(project);
    DBuffer environment = d_buffer_create(65536); ptr byte environment_owner = reinterpret(ptr byte, &environment); scope d_buffer_destroy_owner(environment_owner);
    prepared = prepared && sh39_migration_environment(directory, environment);
    DBuffer report = d_buffer_create(4194304); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.isolated_smoke_component.v1\",\"full_foreign_gate_pass\":false,\"self_bootstrap_executed\":false,\"overall_sh39_qualified\":false,\"cases\":[");
    usize passed = 0; usize observed = 0; bool built = false; index = 0; text artifact = sh39_library_join(produced, "smoke.exe");
    while index < 4 {
        if index != 0 { d_put_byte(report, 44); } d_put(report, "{\"action\":"); d_put_usize(report, index); d_put_byte(report, 44);
        DBuffer command = d_buffer_create(32768); text expected = ""; bool ready = prepared;
        if index == 1 { native_put_quoted(command, artifact); ready = ready && built; expected = sh39_library_field(spec, "stdout"); }
        else {
            native_put_quoted(command, copied);
            if index == 0 {
                d_put(command, " build"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(inputs, "openc.project.json")));
                sh39_library_arg(command, text.concat("--output=", artifact)); d_put(command, " --no-cache");
            } else if index == 2 { d_put(command, " script"); sh39_library_arg(command, sh39_library_join(inputs, "script.p")); expected = sh39_library_field(spec, "stdout"); }
            else { d_put(command, " eval"); sh39_library_arg(command, sh39_library_field(spec, "eval")); expected = sh39_library_field(spec, "eval_stdout"); }
        }
        bool complete = false;
        bool okay = sh39_migration_foreign_observe(isolation, environment, d_buffer_text(command), directory, expected, copied, 30000, ready && command.ok, complete, report); d_buffer_destroy(command);
        if index == 0 { built = okay && sh39_migration_foreign_native(artifact); okay = built; }
        if okay { passed = passed + 1; } if complete { observed = observed + 1; }
        d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); index = index + 1;
    }
    bool unchanged = prepared && sh39_migration_bindings_unchanged(d_buffer_text(bindings));
    bool single = prepared && sh39_migration_only(host, package, "openc.exe\n"); bool cleaned = sh39_migration_isolation_end(isolation);
    bool success = passed == 4 && observed == 4 && unchanged && single && cleaned;
    d_put(report, "],\"cases_passed\":"); d_put_usize(report, passed); d_put(report, ",\"observations_completed\":"); d_put_usize(report, observed);
    d_put(report, ",\"staged_inputs_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"package_contains_only_copied_exe\":"); native_put_bool(report, single);
    d_put(report, ",\"profile_handles_cleaned\":"); native_put_bool(report, cleaned); d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(directory, "report.json"), report);
    if success && written { io.println("isolated smoke component PASS 4; bootstrap not executed"); return 0; } return 1;
}
