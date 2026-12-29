import system.memory;
import system.text;

unsafe bool sh39_migration_foreign(text compiler, text root, text output, ref DBuffer report) {
    usize start = report.length; text golden_path = sh39_library_join(root, "tests/sh39/migration/foreign.author.golden.json");
    DBuffer golden = sh39_library_read(golden_path, 131072); ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
    text spec = d_buffer_text(golden); bool authored = golden.ok && sh39_migration_foreign_inventory(spec) && sh39_semantic_bound(golden_path, sh39_migration_foreign_digest(), 131072);
    DBuffer image = sh39_library_read(compiler, 33554432); usize image_bytes = image.length; DBuffer image_hash = d_buffer_create(65);
    ptr byte image_hash_owner = reinterpret(ptr byte, &image_hash); scope d_buffer_destroy_owner(image_hash_owner);
    if image.ok { winmd_sha256_hex(image.data, image.length, image_hash); }
    bool identity = image.ok && image_bytes >= 256 && image_hash.ok && image_hash.length == 64;
    bool fresh = sh39_library_mkdir(output); text isolated_root = sh39_library_join(output, "isolated");
    Sh39MigrationIsolation isolation = Sh39MigrationIsolation{kernel = 0, security = 0, profiles = 0, api = null, sid = null, name = null,
        attributes = null, values = null, profile_created = false, attributes_initialized = false, root_created = false, root_granted = false, ok = false};
    ptr byte isolation_owner = reinterpret(ptr byte, &isolation); scope sh39_migration_isolation_destroy_owner(isolation_owner);
    if fresh && authored && identity { isolation = sh39_migration_isolation_create(isolated_root); }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    DBuffer originals = d_buffer_create(2097152); ptr byte originals_owner = reinterpret(ptr byte, &originals); scope d_buffer_destroy_owner(originals_owner);
    DBuffer clones = d_buffer_create(2097152); ptr byte clones_owner = reinterpret(ptr byte, &clones); scope d_buffer_destroy_owner(clones_owner);
    DBuffer environment = d_buffer_create(65536); ptr byte environment_owner = reinterpret(ptr byte, &environment); scope d_buffer_destroy_owner(environment_owner);
    text package = sh39_library_join(isolated_root, "package"); text inputs = sh39_library_join(isolated_root, "inputs");
    text produced = sh39_library_join(isolated_root, "produced"); text snapshot = sh39_library_join(inputs, "selfhost");
    text copied = sh39_library_join(package, "openc.exe"); text generated = sh39_library_join(produced, "bootstrap.exe");
    bool prepared = fresh && authored && identity && isolation.ok && host.ok && sh39_files_mkdir(host, package) && sh39_files_mkdir(host, inputs) && sh39_files_mkdir(host, produced);
    if prepared { prepared = sh39_migration_foreign_write(host, copied, image, clones); } d_buffer_destroy(image);
    usize source_count = 0;
    if prepared { prepared = sh39_migration_snapshot(root, snapshot, originals, source_count) && sh39_migration_foreign_clones(d_buffer_text(originals), root, snapshot, clones); }
    text native_spec = sh39_library_raw(spec, "native_source"); text script_spec = sh39_library_raw(spec, "script_source");
    text[2] sources = {sh39_library_field(native_spec, "source"), sh39_library_field(script_spec, "source")};
    text[2] digests = {sh39_library_field(native_spec, "sha256"), sh39_library_field(script_spec, "sha256")}; text[2] targets = {"main.p", "script.p"};
    usize member = 0;
    while member < 2 {
        bool safe = authored && sh39_migration_relative(sources[member]); text input = sh39_library_join(root, sources[member]);
        bool bound = safe && sh39_semantic_bind(input, digests[member], originals); DBuffer source = sh39_library_read(input, 131072);
        bool copied_source = false; if prepared && bound && source.ok { copied_source = sh39_migration_foreign_write(host, sh39_library_join(inputs, targets[member]), source, clones); }
        d_buffer_destroy(source); prepared = copied_source && prepared; member = member + 1;
    }
    DBuffer project = d_buffer_create(1024);
    d_put(project, "{\"name\":\"sh39-isolated-smoke\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"subsystem\":\"windows\",\"modules\":{\"app.main\":[\"main.p\"]}}\n");
    if prepared { prepared = sh39_migration_foreign_write(host, sh39_library_join(inputs, "openc.project.json"), project, clones); } d_buffer_destroy(project);
    prepared = prepared && sh39_migration_environment(isolated_root, environment) && sh39_migration_only(host, package, "openc.exe\n");
    d_put(report, "{\"schema\":\"openc.sh39.foreign_runtime_migration.v1\",\"gate\":\"sh39-foreign-runtime-unavailable\",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"overall_sh39_qualified\":false,\"selection\":\"\",\"reused_legacy_report\":false,\"compiler_sha256\":");
    sh39_library_json(report, d_buffer_text(image_hash)); d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, image_bytes);
    d_put(report, ",\"verifier_input_limit_bytes\":33554432,\"target_bytes\":12582912,\"revision_warning_bytes\":20971520,\"within_target\":"); native_put_bool(report, identity && image_bytes <= 12582912);
    d_put(report, ",\"revision_required\":"); native_put_bool(report, image_bytes >= 20971520);
    d_put(report, ",\"expected_cases\":11,\"expected_observations\":11,\"required_generations\":1,\"full_20_generation_lineage_separately_required\":true,\"lineage_waived\":false,\"native_run_semantics\":\"separately-supervised-produced-artifact\",\"source_files_copied\":"); d_put_usize(report, source_count);
    d_put(report, ",\"golden_sha256\":"); sh39_library_json(report, sh39_migration_foreign_digest()); d_put(report, ",\"prepared\":"); native_put_bool(report, prepared);
    d_put(report, ",\"filesystem_boundary\":\"no-capability-AppContainer-owned-root-only\",\"child_process_policy\":\"restricted\",\"new_scalar_externals\":0,\"cases\":[");
    usize count = 0; usize passed = 0; usize observed = 0; bool copied_built = false; bool generated_built = false; bool bootstrapped = false; bool checkpoints = true;
    if fresh { checkpoints = sh39_lifetime_checkpoint(output, start, 0, 0, report); }
    while count < 11 {
        if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"name\":"); sh39_library_json(report, sh39_migration_foreign_name(count)); d_put(report, ",");
        text active = copied; if count >= 6 { active = generated; }
        bool ready = prepared && (count < 6 || bootstrapped); bool probe = count == 0 || count == 6;
        text artifact = sh39_library_join(produced, "native-copy.exe"); if count >= 6 { artifact = sh39_library_join(produced, "native-bootstrap.exe"); }
        DBuffer command = d_buffer_create(32768); text expected = ""; usize timeout = 30000;
        if count == 2 || count == 8 {
            native_put_quoted(command, artifact); ready = ready && (count == 2 && copied_built || count == 8 && generated_built); expected = sh39_library_field(spec, "stdout");
        } else {
            native_put_quoted(command, active);
            if probe {
                d_put(command, " tool migration-isolation-probe"); sh39_library_arg(command, isolated_root); sh39_library_arg(command, compiler);
                sh39_library_arg(command, sh39_library_join(root, "compiler/selfhost/openc.project.json")); expected = "isolation-probe";
            } else if count == 1 || count == 7 || count == 5 {
                d_put(command, " build"); text project_path = sh39_library_join(inputs, "openc.project.json"); text target = artifact;
                if count == 5 { project_path = sh39_library_join(snapshot, "openc.project.json"); target = generated; timeout = 300000; }
                sh39_library_arg(command, text.concat("--project=", project_path)); sh39_library_arg(command, text.concat("--output=", target)); d_put(command, " --no-cache");
            } else if count == 3 || count == 9 {
                d_put(command, " script"); sh39_library_arg(command, sh39_library_join(inputs, "script.p")); expected = sh39_library_field(spec, "stdout");
            } else { d_put(command, " eval"); sh39_library_arg(command, sh39_library_field(spec, "eval")); expected = sh39_library_field(spec, "eval_stdout"); }
        }
        bool complete = false;
        bool okay = sh39_migration_foreign_observe(isolation, environment, d_buffer_text(command), isolated_root, expected, active, timeout, ready && command.ok, complete, report); d_buffer_destroy(command);
        if complete { observed = observed + 1; }
        bool native_only = true;
        if count == 1 || count == 7 {
            native_only = okay && sh39_migration_foreign_native(artifact) && sh39_migration_foreign_bind(artifact, clones) && sh39_migration_foreign_bind(text.concat(artifact, ".build.json"), clones);
            if count == 1 { copied_built = native_only; } else { generated_built = native_only; }
        }
        if count == 5 {
            native_only = okay && sh39_migration_foreign_native(generated) && sh39_migration_foreign_bind(generated, clones) && sh39_migration_foreign_bind(text.concat(generated, ".build.json"), clones); bootstrapped = native_only;
        }
        okay = okay && native_only; if okay { passed = passed + 1; }
        d_put(report, ",\"native_backend_only\":"); native_put_bool(report, native_only); d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); count = count + 1;
        if fresh { bool checkpoint = sh39_lifetime_checkpoint(output, start, count, observed, report); checkpoints = checkpoint && checkpoints; }
    }
    bool immutable = prepared && sh39_migration_bindings_unchanged(d_buffer_text(originals)) && sh39_migration_bindings_unchanged(d_buffer_text(clones)) &&
        sh39_semantic_bound(compiler, d_buffer_text(image_hash), 33554432) && sh39_semantic_bound(golden_path, sh39_migration_foreign_digest(), 131072);
    bool single = prepared && sh39_migration_only(host, package, "openc.exe\n");
    DBuffer generated_hash = d_buffer_create(65); usize generated_bytes = 0;
    bool generation_identity = bootstrapped && sh39_files_digest(host, generated, 33554432, generated_hash, generated_bytes);
    bool cleaned = sh39_migration_isolation_end(isolation); bool partial = observed != 11;
    DBuffer binding_record = d_buffer_create(8388608); d_put(binding_record, "{\"originals\":"); sh39_library_json(binding_record, d_buffer_text(originals));
    d_put(binding_record, ",\"staged_and_produced\":"); sh39_library_json(binding_record, d_buffer_text(clones)); d_put(binding_record, "}\n");
    bool bindings_written = false; if fresh && binding_record.ok { bindings_written = sh39_library_write(sh39_library_join(output, "source-bindings.json"), binding_record); }
    DBuffer bindings_hash = d_buffer_create(65); if binding_record.ok { winmd_sha256_hex(binding_record.data, binding_record.length, bindings_hash); } d_buffer_destroy(binding_record);
    bool success = prepared && checkpoints && passed == 11 && !partial && immutable && single && generation_identity && cleaned && bindings_written;
    d_put(report, "],\"cases_total\":11,\"cases_passed\":"); d_put_usize(report, passed); d_put(report, ",\"observations\":11,\"observations_completed\":"); d_put_usize(report, observed);
    d_put(report, ",\"generations_completed\":"); if generation_identity { d_put_usize(report, 1); } else { d_put_usize(report, 0); }
    d_put(report, ",\"generated_compiler_sha256\":"); sh39_library_json(report, d_buffer_text(generated_hash)); d_put(report, ",\"generated_compiler_bytes\":"); d_put_usize(report, generated_bytes); d_buffer_destroy(generated_hash);
    d_put(report, ",\"package_contains_only_copied_exe\":"); native_put_bool(report, single); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"source_bindings_sha256\":"); sh39_library_json(report, d_buffer_text(bindings_hash)); d_buffer_destroy(bindings_hash);
    d_put(report, ",\"profile_handles_cleaned\":"); native_put_bool(report, cleaned); d_put(report, ",\"partial\":"); native_put_bool(report, partial); d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = false;
    if fresh && report.ok { DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = true}; written = sh39_library_write(sh39_library_join(output, "report.json"), contents); }
    return success && written && report.ok;
}
