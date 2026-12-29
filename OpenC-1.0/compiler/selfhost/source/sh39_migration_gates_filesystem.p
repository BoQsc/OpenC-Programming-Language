import system.io;
import system.memory;
import system.text;

text sh39_migration_fs_digest() { return "f3bc3422dd6641b8d53f1e92e03a3e4c3ffd84d61530ff4b72e672563487ba65"; }

unsafe bool sh39_migration_fs_project(text root, text directory, ref DBuffer bindings, bool write_project) {
    text registry_path = sh39_library_join(root, "standard_library/openc.project.json");
    DBuffer registry = sh39_library_read(registry_path, 262144); ptr byte registry_owner = reinterpret(ptr byte, &registry); scope d_buffer_destroy_owner(registry_owner);
    DBuffer registry_hash = d_buffer_create(65); if registry.ok { winmd_sha256_hex(registry.data, registry.length, registry_hash); }
    d_put(bindings, registry_path); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(registry_hash)); d_put_byte(bindings, 10); d_buffer_destroy(registry_hash);
    DBuffer project = d_buffer_create(32768); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    d_put(project, "{\"name\":\"sh39-public-filesystem\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text modules = sh39_library_raw(d_buffer_text(registry), "modules");
    text[6] selected = {"system.file", "system.io", "system.memory", "system.path", "system.process", "system.text"};
    usize index = 0; bool okay = registry.ok && sh39_json_valid(d_buffer_text(registry));
    while index < 6 {
        text list = sh39_library_raw(modules, selected[index]); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        d_put_byte(project, 44); sh39_library_json(project, selected[index]); d_put(project, ":[");
        while !state.failed {
            text raw = sh39_library_next(list, state); if raw == "" { break; } text member = sh39_library_decode(raw);
            if !starts_with_ascii(member, 0, text.concat(selected[index], "/")) || native_contains(member, "..") || native_contains(member, ":") { okay = false; break; }
            text filename = sh39_library_join(sh39_library_join(root, "standard_library"), member); DBuffer digest = d_buffer_create(65);
            bool hashed = sh39_semantic_hash(filename, 262144, digest); okay = hashed && okay;
            d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10); d_buffer_destroy(digest);
            if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, filename); count = count + 1;
        }
        if state.failed || count == 0 || (index == 0 && count != 4) { okay = false; } d_put_byte(project, 93); index = index + 1;
    }
    d_put(project, "}}");
    if write_project { okay = project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project) && okay; }
    return okay && project.ok && bindings.ok;
}

unsafe bool sh39_migration_fs_sources(text root, text spec, ref DBuffer bindings) {
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; bool okay = true;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        bool bound = sh39_semantic_bind(sh39_library_join(root, sh39_library_field(row, "source")), sh39_library_field(row, "source_sha256"), bindings);
        okay = bound && okay; count = count + 1;
    }
    bool modules = sh39_migration_fs_project(root, "", bindings, false); return okay && modules && !state.failed && count == 8;
}

unsafe bool sh39_migration_observe(text command, text directory, text spec, bool ready, ref bool completed, ref DBuffer report) {
    Sh39Capture result = sh39_capture_create(sh39_json_integer(spec, "output_limit")); ptr byte result_owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(result_owner);
    bool ran = false; if ready { ran = sh39_process_capture(command, directory, "", sh39_json_integer(spec, "timeout_ms"), result); }
    completed = result.complete; bool passed = ran && sh39_semantic_assert(result, spec);
    DBuffer digest = d_buffer_create(65);
    DBuffer bytes = d_buffer_create(text.byte_length(command) + 1); d_put(bytes, command); winmd_sha256_hex(bytes.data, bytes.length, digest); d_buffer_destroy(bytes);
    d_put(report, "{\"command\":"); sh39_library_json(report, command); d_put(report, ",\"command_sha256\":"); sh39_library_json(report, d_buffer_text(digest)); d_buffer_destroy(digest);
    d_put(report, ",\"ready\":"); native_put_bool(report, ready); d_put(report, ",\"expected\":"); d_put(report, spec);
    d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, result); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}"); return passed && report.ok;
}

unsafe bool sh39_migration_fs_case(ref Sh39FilesHost host, text compiler, text root, text output, text row, bool admitted, ref usize observed, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text directory = sh39_library_join(output, name); text work = sh39_library_join(directory, "work");
    bool fresh = admitted && sh39_library_mkdir(directory) && sh39_library_mkdir(work); bool reparse = sh39_library_raw(row, "reparse") == "true";
    text source_path = sh39_library_join(root, sh39_library_field(row, "source"));
    DBuffer source = sh39_library_read(source_path, 131072); ptr byte source_owner = reinterpret(ptr byte, &source); scope d_buffer_destroy_owner(source_owner);
    bool prepared = fresh && source.ok && sh39_semantic_bound(source_path, sh39_library_field(row, "source_sha256"), 131072) &&
        sh39_library_write(sh39_library_join(directory, "main.p"), source);
    DBuffer bindings = d_buffer_create(32768); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    if prepared { prepared = sh39_migration_fs_project(root, directory, bindings, true); }
    text inside = sh39_library_join(directory, "inside"); text outside = sh39_library_join(directory, "outside"); text link = sh39_library_join(inside, "linked");
    if prepared && reparse {
        prepared = sh39_files_mkdir(host, inside) && sh39_files_mkdir(host, outside);
        DBuffer sentinel = d_buffer_create(16); d_put(sentinel, "untouched");
        prepared = prepared && sh39_library_write(sh39_library_join(outside, "sentinel.txt"), sentinel); d_buffer_destroy(sentinel);
        if prepared { prepared = sh39_migration_junction(host, link, outside); }
    }
    d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"fixture_source_sha256\":"); sh39_library_json(report, sh39_library_field(row, "source_sha256"));
    d_put(report, ",\"prepared\":"); native_put_bool(report, prepared); d_put(report, ",\"build\":");
    DBuffer command = d_buffer_create(32768); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    native_put_quoted(command, compiler); d_put(command, " build"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json")));
    sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "program.exe"))); d_put(command, " --no-cache");
    text build_spec = "{\"exit_policy\":\"one-of\",\"exit_codes\":[0],\"stdout_policy\":\"exact\",\"stdout\":\"\",\"stderr_policy\":\"warnings-only\",\"stderr_tokens\":[\"OPENC-STMT-UNREACHABLE-001\"],\"diagnostic_stream\":\"stderr\",\"timeout_ms\":30000,\"private_limit\":268435456,\"output_limit\":8388608}";
    bool built_complete = false; bool built = sh39_migration_observe(d_buffer_text(command), directory, build_spec, prepared && command.ok, built_complete, report);
    if built_complete { observed = observed + 1; }
    command.length = 0; native_put_quoted(command, sh39_library_join(directory, "program.exe")); if reparse { sh39_library_arg(command, inside); }
    DBuffer run_spec = d_buffer_create(2048); ptr byte run_owner = reinterpret(ptr byte, &run_spec); scope d_buffer_destroy_owner(run_owner);
    d_put(run_spec, "{\"exit_policy\":\"one-of\",\"exit_codes\":[0],\"stdout_policy\":\"exact\",\"stdout\":"); sh39_library_json(run_spec, sh39_library_field(row, "stdout"));
    d_put(run_spec, ",\"stderr_policy\":\"exact\",\"stderr\":\"\",\"stderr_tokens\":[],\"diagnostic_stream\":\"stderr\",\"timeout_ms\":10000,\"private_limit\":268435456,\"output_limit\":1048576}");
    d_put(report, ",\"run\":"); bool run_complete = false; bool ran = sh39_migration_observe(d_buffer_text(command), work, d_buffer_text(run_spec), built && command.ok, run_complete, report);
    if run_complete { observed = observed + 1; }
    bool cleanup = fresh && sh39_migration_only(host, work, ""); bool contained = true; bool unlinked = true;
    if reparse {
        DBuffer sentinel = sh39_library_read(sh39_library_join(outside, "sentinel.txt"), 64);
        contained = prepared && sentinel.ok && d_buffer_text(sentinel) == "untouched" && sh39_migration_only(host, outside, "sentinel.txt\n") && sh39_migration_only(host, inside, "linked/@\n");
        d_buffer_destroy(sentinel); unlinked = false;
        if prepared { unlinked = sh39_migration_unlink_junction(host, link) && sh39_migration_only(host, inside, ""); }
    }
    DBuffer native_record = sh39_library_read(sh39_library_join(directory, "program.exe.build.json"), 131072); text record = d_buffer_text(native_record);
    bool native_only = native_record.ok && sh39_json_valid(record) && sh39_library_field(record, "status") == "PASS" && sh39_library_field(record, "backend") == "openc-x64-pe32" &&
        sh39_library_raw(record, "python_invoked") == "false" && sh39_library_raw(record, "dmd_invoked") == "false" && sh39_library_raw(record, "dub_invoked") == "false" &&
        sh39_library_raw(record, "tinycc_invoked") == "false" && sh39_library_raw(record, "external_assembler_invoked") == "false" && sh39_library_raw(record, "external_linker_invoked") == "false";
    d_buffer_destroy(native_record);
    bool immutable = prepared && sh39_semantic_bound(sh39_library_join(directory, "main.p"), sh39_library_field(row, "source_sha256"), 131072);
    bool passed = prepared && built && ran && cleanup && contained && unlinked && native_only && immutable;
    d_put(report, ",\"working_directory_empty\":"); native_put_bool(report, cleanup); d_put(report, ",\"reparse_contained\":"); native_put_bool(report, contained);
    d_put(report, ",\"junction_cleanup\":"); native_put_bool(report, unlinked); d_put(report, ",\"native_backend_only\":"); native_put_bool(report, native_only);
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    io.print("sh39-filesystem "); io.print(name); if passed { io.println(" PASS"); } else { io.println(" FAIL/BLOCKED"); } return passed && report.ok;
}

unsafe bool sh39_migration_filesystem(text compiler, text root, text output, ref DBuffer report) {
    usize start = report.length; text golden_path = sh39_library_join(root, "tests/sh39/migration/filesystem.author.golden.json");
    DBuffer golden = sh39_library_read(golden_path, 131072); ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
    text spec = d_buffer_text(golden); bool authored = golden.ok && sh39_json_valid(spec) && sh39_library_field(spec, "gate") == "sh39-filesystem" &&
        sh39_json_integer(spec, "case_count") == 8 && sh39_json_integer(spec, "required_observations") == 16 && sh39_library_raw(spec, "allow_selection") == "false" &&
        sh39_semantic_bound(golden_path, sh39_migration_fs_digest(), 131072);
    DBuffer image = sh39_library_read(compiler, 33554432); usize bytes = image.length; DBuffer digest = d_buffer_create(65);
    if image.ok { winmd_sha256_hex(image.data, image.length, digest); } bool identity = image.ok && bytes >= 256 && digest.ok && digest.length == 64; d_buffer_destroy(image);
    bool fresh = sh39_library_mkdir(output); DBuffer before = d_buffer_create(131072); bool sources = authored && sh39_migration_fs_sources(root, spec, before);
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    bool admitted = authored && identity && fresh && sources && host.ok;
    d_put(report, "{\"schema\":\"openc.sh39.filesystem_migration.v1\",\"gate\":\"sh39-filesystem\",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"overall_sh39_qualified\":false,\"selection\":\"\",\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(digest));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, bytes); d_put(report, ",\"verifier_input_limit_bytes\":33554432,\"target_bytes\":12582912,\"revision_warning_bytes\":20971520,\"within_target\":"); native_put_bool(report, identity && bytes <= 12582912);
    d_put(report, ",\"revision_required\":"); native_put_bool(report, bytes >= 20971520); d_put(report, ",\"golden_sha256\":"); sh39_library_json(report, sh39_migration_fs_digest());
    d_put(report, ",\"expected_cases\":8,\"expected_observations\":16,\"new_scalar_externals\":0,\"dynamic_win32_procedures\":[\"DeviceIoControl\"],\"admitted\":"); native_put_bool(report, admitted); d_put(report, ",\"cases\":[");
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = "[]"; if authored { rows = sh39_library_raw(spec, "rows"); }
    usize count = 0; usize passed = 0; usize observed = 0; bool checkpoints = true;
    if fresh { checkpoints = sh39_lifetime_checkpoint(output, start, 0, 0, report); }
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        bool okay = sh39_migration_fs_case(host, compiler, root, output, row, admitted, observed, report); if okay { passed = passed + 1; } count = count + 1;
        if fresh { bool checkpoint = sh39_lifetime_checkpoint(output, start, count, observed, report); checkpoints = checkpoint && checkpoints; } if count > 8 { state.failed = true; break; }
    }
    DBuffer after = d_buffer_create(131072); bool immutable = sources && sh39_migration_fs_sources(root, spec, after) && sh39_library_same(before, after) &&
        sh39_semantic_bound(compiler, d_buffer_text(digest), 33554432) && sh39_semantic_bound(golden_path, sh39_migration_fs_digest(), 131072);
    bool partial = count != 8 || observed != 16; bool success = admitted && checkpoints && !state.failed && count == 8 && passed == 8 && !partial && immutable;
    d_put(report, "],\"cases_total\":"); d_put_usize(report, count); d_put(report, ",\"cases_passed\":"); d_put_usize(report, passed); d_put(report, ",\"observations\":"); d_put_usize(report, count * 2);
    d_put(report, ",\"observations_completed\":"); d_put_usize(report, observed); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"partial\":"); native_put_bool(report, partial); d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = false; if fresh && report.ok { DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = true}; written = sh39_library_write(sh39_library_join(output, "report.json"), contents); }
    d_buffer_destroy(after); d_buffer_destroy(before); d_buffer_destroy(digest); return success && written && report.ok;
}
