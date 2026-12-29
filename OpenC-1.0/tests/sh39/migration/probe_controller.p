import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    text compiler = process.argument(0); text directory = process.argument(1); text project = process.argument(2);
    if !sh39_semantic_bound(compiler, "32f34a4cd581e768cfbf2632976fea1b379f68b81538236b87d949fdbdd119a2", 33554432) ||
        !sh39_semantic_bound(project, "b662d515984aeae76713d78a7c187890cbf5733826a4dc86369e681ba438a99b", 262144) { return 1; }
    Sh39MigrationIsolation isolation = sh39_migration_isolation_create(directory);
    ptr byte isolation_owner = reinterpret(ptr byte, &isolation); scope sh39_migration_isolation_destroy_owner(isolation_owner);
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    DBuffer image = sh39_library_read(compiler, 33554432); DBuffer bindings = d_buffer_create(65536);
    ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    text package = sh39_library_join(directory, "package"); text copied = sh39_library_join(package, "openc.exe");
    bool prepared = isolation.ok && host.ok && sh39_files_mkdir(host, package) && sh39_migration_foreign_write(host, copied, image, bindings); d_buffer_destroy(image);
    DBuffer environment = d_buffer_create(65536); ptr byte environment_owner = reinterpret(ptr byte, &environment); scope d_buffer_destroy_owner(environment_owner);
    prepared = prepared && sh39_migration_environment(directory, environment);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, copied); d_put(command, " tool migration-isolation-probe");
    sh39_library_arg(command, directory); sh39_library_arg(command, compiler); sh39_library_arg(command, project);
    DBuffer report = d_buffer_create(4194304); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.isolation_probe_component.v1\",\"overall_sh39_qualified\":false,\"self_bootstrap_executed\":false,");
    bool complete = false;
    bool passed = sh39_migration_foreign_observe(isolation, environment, d_buffer_text(command), directory, "isolation-probe", copied, 30000, prepared && command.ok, complete, report); d_buffer_destroy(command);
    bool single = prepared && sh39_migration_only(host, package, "openc.exe\n");
    bool unchanged = prepared && sh39_migration_bindings_unchanged(d_buffer_text(bindings)) &&
        sh39_semantic_bound(compiler, "32f34a4cd581e768cfbf2632976fea1b379f68b81538236b87d949fdbdd119a2", 33554432) &&
        sh39_semantic_bound(project, "b662d515984aeae76713d78a7c187890cbf5733826a4dc86369e681ba438a99b", 262144);
    bool cleaned = sh39_migration_isolation_end(isolation); passed = passed && complete && single && unchanged && cleaned;
    d_put(report, ",\"single_exe_package\":"); native_put_bool(report, single); d_put(report, ",\"bindings_unchanged\":"); native_put_bool(report, unchanged);
    d_put(report, ",\"profile_handles_cleaned\":"); native_put_bool(report, cleaned); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(directory, "report.json"), report);
    if passed && written { io.println("actual ports13 isolated probe PASS 8 denials; bootstrap not executed"); return 0; } return 1;
}
