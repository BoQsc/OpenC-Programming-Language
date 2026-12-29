import system.io;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_files_render(ref Sh39FilesHost host, text root, text directory, bool legacy, usize index, bool script, ref DBuffer source_digest) {
    text relative = sh39_files_fixture(legacy, index);
    if !sh39_files_matches_digest(host, sh39_files_join(root, relative), sh39_files_fixture_sha256(legacy, index), 131072) { return false; }
    DBuffer source = sh39_files_read(host, sh39_files_join(root, relative), 131072);
    bool migration = sh39_files_fixture_migration(legacy, index, source);
    DBuffer authored = d_buffer_create(source.length + 256); d_put_raw(authored, source.data, source.length);
    if script {
        if legacy { d_put(authored, "\ni32 test_exit = main(); io.print(\"test-exit=\"); io.print(test_exit); io.println(\"\");\n"); }
        else { d_put(authored, "\nprocess.exit(main());\n"); }
    }
    bool okay = source.ok && migration && authored.ok && sh39_files_write(host, sh39_files_join(directory, "main.p"), authored) && sh39_files_project(host, directory);
    if okay { winmd_sha256_hex(authored.data, authored.length, source_digest); }
    d_buffer_destroy(authored); d_buffer_destroy(source); return okay && source_digest.ok && source_digest.length == 64;
}

unsafe bool sh39_files_helper(ref Sh39FilesHost host, text compiler, text root, text output, ref DBuffer report) {
    text relative = "tests/sh28_core_differential/sh37_environment_child.p";
    bool okay = sh39_files_matches_digest(host, sh39_files_join(root, relative), sh39_files_helper_sha256(), 131072);
    text directory = sh39_files_join(output, "environment-helper"); okay = sh39_files_mkdir(host, directory) && okay;
    DBuffer source = sh39_files_read(host, sh39_files_join(root, relative), 131072);
    okay = okay && source.ok && sh39_files_write(host, sh39_files_join(directory, "main.p"), source) && sh39_files_project(host, directory);
    d_buffer_destroy(source);
    DBuffer command = d_buffer_create(32768); sh39_files_build_command(command, compiler, directory);
    Sh39Capture captured = sh39_capture_create(8388608); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    if okay && command.ok { okay = sh39_process_capture(d_buffer_text(command), root, "", 120000, captured); }
    else { okay = false; }
    okay = okay && sh39_files_captured(captured, 268435456, 8388608) && captured.exit_code == 0;
    d_put(report, "{\"command_binding\":"); sh39_files_command_json(report, command); d_put(report, ",\"measurement\":"); sh39_files_capture_json(report, captured);
    d_put(report, ",\"status\":"); sh39_files_status(report, okay); d_put(report, "}"); d_buffer_destroy(command); return okay;
}

unsafe bool sh39_files_case(ref Sh39FilesHost host, text compiler, text root, text output, text compiler_digest, bool legacy, usize index, bool script, bool admitted, ref bool completed, ref DBuffer report) {
    text name = sh39_files_name(legacy, index); text mode = "native"; if script { mode = "script"; }
    DBuffer identifier = d_buffer_create(256); d_put(identifier, name); d_put(identifier, "-"); d_put(identifier, mode);
    text directory = sh39_files_join(output, d_buffer_text(identifier));
    DBuffer fixture_name = d_buffer_create(512); d_put(fixture_name, d_buffer_text(identifier)); d_put(fixture_name, "-fixtures 世界🙂");
    text fixture = sh39_files_join(output, d_buffer_text(fixture_name));
    d_put(report, "{\"name\":"); if legacy { sh39_files_json(report, name); } else { sh39_files_json(report, d_buffer_text(identifier)); }
    d_put(report, ",\"id\":"); sh39_files_json(report, d_buffer_text(identifier)); d_put(report, ",\"case_name\":"); sh39_files_json(report, name);
    d_put(report, ",\"mode\":"); sh39_files_json(report, mode); d_put(report, ",\"fixture_source\":"); sh39_files_json(report, sh39_files_fixture(legacy, index));
    d_put(report, ",\"fixture_source_sha256\":"); sh39_files_json(report, sh39_files_fixture_sha256(legacy, index));
    text original_fixture = sh39_files_original_fixture_sha256(legacy, index);
    d_put(report, ",\"pre_migration_source_sha256\":"); sh39_files_json(report, original_fixture);
    d_put(report, ",\"semantic_migration\":"); text migration = ""; if original_fixture != "" { migration = "unexpected-success-owner-cleanup-v1"; } sh39_files_json(report, migration);
    d_put(report, ",\"compiler_sha256\":"); sh39_files_json(report, compiler_digest); d_put(report, ",\"public_calls\":"); d_put(report, sh39_files_public_calls(legacy, index));
    DBuffer expected = d_buffer_create(131072); sh39_files_expected_output(legacy, index, script, expected);
    d_put(report, ",\"expected\":{\"exit\":0,\"stdout\":"); sh39_files_json(report, d_buffer_text(expected)); d_put(report, ",\"stderr\":\"\",\"stdout_hex\":"); sh39_files_hex(report, expected); d_put(report, "}");
    DBuffer rendered_digest = d_buffer_create(65); DBuffer command = d_buffer_create(32768); DBuffer input = d_buffer_create(65540);
    text blocker = ""; completed = false;
    bool okay = admitted && host.ok && sh39_files_matches_digest(host, compiler, compiler_digest, 33554432);
    if !okay { blocker = "compiler/source/helper admission failed"; }
    if okay { okay = sh39_files_mkdir(host, directory); if !okay { blocker = "fresh case directory required"; } }
    if okay { okay = sh39_files_render(host, root, directory, legacy, index, script, rendered_digest); if !okay { blocker = "fixture digest/render/project failure"; } }
    if okay && !legacy { okay = sh39_files_prepare(host, fixture, name); if !okay { blocker = "native fixture preparation failed"; } }
    d_put(report, ",\"rendered_source_sha256\":"); sh39_files_json(report, d_buffer_text(rendered_digest));
    if okay && !script {
        sh39_files_build_command(command, compiler, directory);
        d_put(report, ",\"build_command_binding\":"); sh39_files_command_json(report, command); d_put_byte(report, 44);
        okay = command.ok && sh39_library_build(compiler, root, directory, false, report);
        if !okay { blocker = "guarded native build failed"; }
    }
    Sh39FilesAcl acl = Sh39FilesAcl{original = null, path = "", control = 0, changed = false}; usize locked = 0;
    if okay && !legacy {
        if name == "temporary-denied" || name == "copy-denied-destination" { okay = sh39_files_acl_begin(host, sh39_files_join(fixture, "blocked"), false, acl); }
        if name == "copy-denied-source" { okay = sh39_files_acl_begin(host, sh39_files_join(fixture, "source.bin"), true, acl); }
        if name == "copy-locked-source" { locked = sh39_files_open(host, sh39_files_join(fixture, "source.bin"), 2147483648, 0, 3); okay = locked != 0; }
        if !okay { blocker = "native ACL/locked-source fixture setup failed"; }
    }
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    if okay {
        command.length = 0;
        if script { native_put_quoted(command, compiler); d_put(command, " script"); sh39_files_command_arg(command, sh39_files_join(directory, "main.p")); }
        else { native_put_quoted(command, sh39_files_join(directory, "program.exe")); }
        if !legacy {
            if script { d_put(command, " --"); }
            DBuffer argument = d_buffer_create(32768);
            if name == "temporary-repeated-cleanup" || name == "copy-repeated-cleanup" { d_put(argument, "../"); d_put(argument, d_buffer_text(fixture_name)); }
            else { d_put(argument, fixture); }
            sh39_files_command_arg(command, d_buffer_text(argument));
            if name == "temporary-invalid-paths" || name == "copy-invalid-paths" { argument.length = 0; usize cursor = 0; while cursor < 16001 { d_put_byte(argument, 120); cursor = cursor + 1; } sh39_files_command_arg(command, d_buffer_text(argument)); }
            if !argument.ok { command.ok = false; } d_buffer_destroy(argument);
        }
        if legacy { sh39_files_input(name, input); }
        usize timeout = 120000; if legacy { timeout = 60000; if name == "process-path-scratch" { timeout = 30000; } }
        bool ran = command.ok && input.ok && sh39_process_capture(d_buffer_text(command), directory, d_buffer_text(input), timeout, captured);
        completed = captured.complete;
        usize private_limit = 134217728; if legacy && name == "process-path-scratch" { private_limit = 67108864; }
        okay = ran && sh39_files_captured(captured, private_limit, 1048576) && captured.exit_code == 0 && captured.errors.length == 0 && sh39_files_same(captured.output, expected);
        if !okay { blocker = "execution/output/exit/resource assertion failed"; }
        d_put(report, ",\"run_command_binding\":"); sh39_files_command_json(report, command); d_put(report, ",\"measurement\":"); sh39_files_capture_json(report, captured);
        d_put(report, ",\"runtime_private_limit\":"); d_put_usize(report, private_limit);
    }
    sh39_files_close(host, locked); bool restored = sh39_files_acl_end(host, acl);
    d_put(report, ",\"security_restored\":"); sh39_files_bool(report, restored); okay = okay && restored;
    if !legacy && sh39_files_attributes(host, fixture) != 4294967295 {
        d_put(report, ",\"independent\":"); bool independent = sh39_files_independent(host, fixture, name, report); okay = independent && okay;
        if !independent && blocker == "" { blocker = "independent file inventory/content/identity/handle assertion failed"; }
    }
    bool immutable = sh39_files_matches_digest(host, compiler, compiler_digest, 33554432) &&
        sh39_files_matches_digest(host, sh39_files_join(root, sh39_files_fixture(legacy, index)), sh39_files_fixture_sha256(legacy, index), 131072);
    if completed { immutable = immutable && sh39_files_matches_digest(host, sh39_files_join(directory, "main.p"), d_buffer_text(rendered_digest), 131328); }
    okay = okay && immutable;
    if !immutable && blocker == "" { blocker = "source or compiler digest changed"; }
    if !restored && blocker == "" { blocker = "fixture ACL restoration failed"; }
    d_put(report, ",\"source_and_compiler_unchanged\":"); sh39_files_bool(report, immutable); d_put(report, ",\"executed\":"); sh39_files_bool(report, captured.launched);
    d_put(report, ",\"blocker\":"); sh39_files_json(report, blocker); d_put(report, ",\"status\":"); sh39_files_status(report, okay); d_put(report, "}");
    d_buffer_destroy(identifier); d_buffer_destroy(fixture_name); d_buffer_destroy(expected); d_buffer_destroy(rendered_digest); d_buffer_destroy(command); d_buffer_destroy(input); return okay && report.ok;
}

unsafe bool sh39_files_sources(ref Sh39FilesHost host, text root, bool legacy, ref DBuffer hashes, ref DBuffer report) {
    text[6] modules = {"file", "io", "memory", "path", "process", "text"}; bool okay = true; usize index = 0;
    d_put(report, "{");
    while index < 6 {
        DBuffer relative = d_buffer_create(128); d_put(relative, "standard_library/system."); d_put(relative, modules[index]); d_put(relative, "/source/"); d_put(relative, modules[index]); d_put(relative, ".p");
        DBuffer digest = d_buffer_create(65); usize bytes = 0;
        bool found = sh39_files_digest(host, sh39_files_join(root, d_buffer_text(relative)), 131072, digest, bytes); okay = found && okay;
        if index != 0 { d_put(report, ","); } sh39_files_json(report, d_buffer_text(relative)); d_put(report, ":"); sh39_files_json(report, d_buffer_text(digest));
        if found { d_put(hashes, d_buffer_text(digest)); } else { hashes.ok = false; }
        d_buffer_destroy(digest); d_buffer_destroy(relative); index = index + 1;
    }
    DBuffer authority = d_buffer_create(65); usize authority_bytes = 0;
    bool bound = sh39_files_digest(host, sh39_files_join(root, sh39_files_authority(legacy)), 131072, authority, authority_bytes) && d_buffer_text(authority) == sh39_files_authority_sha256(legacy);
    d_put(report, ","); sh39_files_json(report, sh39_files_authority(legacy)); d_put(report, ":"); sh39_files_json(report, d_buffer_text(authority));
    d_buffer_destroy(authority); d_put(report, "}"); return okay && bound && hashes.ok;
}

unsafe bool sh39_files_sources_unchanged(ref Sh39FilesHost host, text root, bool legacy, ref DBuffer hashes) {
    if !hashes.ok || hashes.length != 384 { return false; }
    text[6] modules = {"file", "io", "memory", "path", "process", "text"}; usize index = 0; bool okay = true;
    while index < 6 {
        DBuffer relative = d_buffer_create(128); d_put(relative, "standard_library/system."); d_put(relative, modules[index]); d_put(relative, "/source/"); d_put(relative, modules[index]); d_put(relative, ".p");
        text wanted = text.from_utf8(hashes.data + index * 64, 64);
        bool matched = sh39_files_matches_digest(host, sh39_files_join(root, d_buffer_text(relative)), wanted, 131072); okay = matched && okay;
        d_buffer_destroy(relative); index = index + 1;
    }
    return okay && sh39_files_matches_digest(host, sh39_files_join(root, sh39_files_authority(legacy)), sh39_files_authority_sha256(legacy), 131072);
}

unsafe bool sh39_files_checkpoint(ref Sh39FilesHost host, text output, usize start, usize rows, usize completed, ref DBuffer report) {
    usize saved = report.length;
    d_put(report, "],\"cases_recorded\":"); d_put_usize(report, rows); d_put(report, ",\"cases_completed\":"); d_put_usize(report, completed);
    d_put(report, ",\"partial\":true,\"status\":\"RUNNING\"}\n");
    DBuffer filename = d_buffer_create(text.byte_length(output) + 64); d_put(filename, output); d_put(filename, "/progress-"); d_put_usize(filename, rows); d_put(filename, ".json");
    DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = report.ok};
    bool okay = filename.ok && sh39_files_write(host, d_buffer_text(filename), contents); report.length = saved; d_buffer_destroy(filename); return okay;
}

unsafe bool sh39_filesystem_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    usize report_start = report.length; bool legacy = gate_name == "sh37-libraries";
    bool recognized = legacy || gate_name == "sh38-filesystem";
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    DBuffer digest = d_buffer_create(65); DBuffer source_hashes = d_buffer_create(385); usize compiler_bytes = 0;
    bool identity = host.ok && sh39_files_digest(host, compiler, 33554432, digest, compiler_bytes) && compiler_bytes >= 256;
    bool fresh = host.ok && sh39_files_mkdir(host, output);
    d_put(report, "{\"schema\":\"openc.sh39.filesystem_gate.v1\",\"gate\":"); sh39_files_json(report, gate_name);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"gui\":false,\"libraries\":\"embedded\",\"execution\":\"both\",\"compiler_sha256\":"); sh39_files_json(report, d_buffer_text(digest));
    d_put(report, ",\"sha256\":"); sh39_files_json(report, d_buffer_text(digest)); d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes);
    d_put(report, ",\"verifier_input_limit_bytes\":33554432,\"target_bytes\":12582912,\"redesign_warning_bytes\":20971520,\"within_target\":"); sh39_files_bool(report, identity && compiler_bytes <= 12582912);
    d_put(report, ",\"revision_required\":"); sh39_files_bool(report, compiler_bytes >= 20971520);
    d_put(report, ",\"overall_sh39_qualified\":false,\"functional_gate_only\":true");
    d_put(report, ",\"source_sha256\":"); bool sources = host.ok && sh39_files_sources(host, root, legacy, source_hashes, report); if !host.ok { d_put(report, "{}"); }
    d_put(report, ",\"expected_case_count\":"); usize expected_count = sh39_files_count(legacy) * 2; d_put_usize(report, expected_count);
    d_put(report, ",\"expected_fixture_count\":"); d_put_usize(report, sh39_files_count(legacy)); d_put(report, ",\"expected_inventory\":[");
    usize index = 0;
    while index < sh39_files_count(legacy) { if index != 0 { d_put(report, ","); } sh39_files_json(report, sh39_files_name(legacy, index)); index = index + 1; }
    d_put(report, "],\"admission\":{\"recognized_gate\":"); sh39_files_bool(report, recognized); d_put(report, ",\"compiler_identity\":"); sh39_files_bool(report, identity);
    d_put(report, ",\"fresh_output\":"); sh39_files_bool(report, fresh); d_put(report, ",\"source_bindings\":"); sh39_files_bool(report, sources); d_put(report, "}");
    bool admitted = recognized && identity && fresh && sources;
    if legacy {
        d_put(report, ",\"helper_build\":");
        if admitted { admitted = sh39_files_helper(host, compiler, root, output, report); }
        else { d_put(report, "{\"status\":\"BLOCKED\",\"blocker\":\"gate admission failed\"}"); }
    }
    Sh39FilesEnvironment environment = Sh39FilesEnvironment{helper = d_buffer_create(65536), value = d_buffer_create(65536), missing = d_buffer_create(65536), had_helper = false, had_value = false, had_missing = false, active = false};
    if admitted && legacy { admitted = sh39_files_environment_begin(host, sh39_files_join(output, "environment-helper/program.exe"), environment); }
    d_put(report, ",\"cases\":["); usize passed = 0; usize completed_count = 0; index = 0;
    bool checkpoints = true;
    if fresh { checkpoints = sh39_files_checkpoint(host, output, report_start, 0, 0, report); }
    while index < sh39_files_count(legacy) {
        usize mode = 0;
        while mode < 2 {
            if index != 0 || mode != 0 { d_put(report, ","); } bool completed = false;
            bool okay = sh39_files_case(host, compiler, root, output, d_buffer_text(digest), legacy, index, mode == 1, admitted, completed, report);
            if okay { passed = passed + 1; } if completed { completed_count = completed_count + 1; }
            if fresh { bool checkpoint = sh39_files_checkpoint(host, output, report_start, index * 2 + mode + 1, completed_count, report); checkpoints = checkpoint && checkpoints; }
            io.print(gate_name); io.print(" "); io.print(sh39_files_name(legacy, index)); if mode == 0 { io.print(" native "); } else { io.print(" script "); }
            if okay { io.println("PASS"); } else { io.println("FAIL/BLOCKED"); } mode = mode + 1;
        }
        index = index + 1;
    }
    bool restored = sh39_files_environment_end(host, environment);
    bool immutable = identity && sh39_files_matches_digest(host, compiler, d_buffer_text(digest), 33554432) && sh39_files_sources_unchanged(host, root, legacy, source_hashes);
    if legacy { immutable = immutable && sh39_files_matches_digest(host, sh39_files_join(root, "tests/sh28_core_differential/sh37_environment_child.p"), sh39_files_helper_sha256(), 131072); }
    bool success = admitted && restored && immutable && checkpoints && passed == expected_count && completed_count == expected_count && report.ok;
    d_put(report, "],\"cases_total\":"); d_put_usize(report, expected_count); d_put(report, ",\"cases_passed\":"); d_put_usize(report, passed); d_put(report, ",\"cases_completed\":"); d_put_usize(report, completed_count);
    d_put(report, ",\"partial\":"); sh39_files_bool(report, completed_count != expected_count); d_put(report, ",\"environment_restored\":"); sh39_files_bool(report, restored);
    d_put(report, ",\"source_and_compiler_unchanged\":"); sh39_files_bool(report, immutable); d_put(report, ",\"status\":"); sh39_files_status(report, success); d_put(report, "}\n");
    bool written = false;
    if fresh && report.ok {
        DBuffer contents = DBuffer{data = report.data + report_start, length = report.length - report_start, capacity = report.length - report_start, ok = true};
        written = sh39_files_write(host, sh39_files_join(output, "report.json"), contents);
    }
    d_buffer_destroy(source_hashes); d_buffer_destroy(digest); return success && written;
}
