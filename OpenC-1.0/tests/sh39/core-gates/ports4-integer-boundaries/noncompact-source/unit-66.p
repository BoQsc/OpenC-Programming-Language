import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_scripting_within_deadline(ref Sh39ScriptingCounts counts) {
    return process.monotonic_milliseconds() - counts.started < counts.deadline_milliseconds;
}

bool sh39_scripting_identity(text value) {
    usize index = 0;
    if value == "" { return false; }
    bool dash = true;
    while index < text.byte_length(value) {
        u8 token = byte_at_or_zero(value, index);
        if token == 45 { if dash { return false; } dash = true; }
        else { if !(token >= 97 && token <= 122) && !(token >= 48 && token <= 57) { return false; } dash = false; }
        index = index + 1;
    }
    return !dash;
}

unsafe bool sh39_scripting_downloads(text compiler, text root, text directory, ref Sh28Host host, ref Sh39ScriptingCounts counts) {
    text provider = "import system.io;\nimport system.memory;\nexport struct Options { u32 timeout_ms; usize byte_limit; usize cancel_event; bool allow_http; }\nexport status get(text url, Options options, out u32 code, out memory.Bytes bytes) { return status{code = 8}; }\nexport status download(text url, text destination, bool replace, Options options, out usize count) { io.println(\"HTTP_STATUS=8\"); return status{code = 8}; }\n";
    bool all_passed = true;
    usize variant = 0;
    while variant < 2 {
        text name = "download-file-http-rejection";
        if variant == 1 { name = "download-replace-http-rejection"; }
        DBuffer source = d_buffer_create(4096);
        d_put(source, "import system.script; script.download(\"https://example.invalid/missing\", \"preserve.txt\"");
        if variant == 1 { d_put(source, ", true"); }
        d_put(source, "); io.println(\"MUST_NOT_RUN\");");
        DBuffer fixture = d_buffer_create(16384);
        d_put(fixture, "{\"id\":"); cli_json_text(fixture, name); d_put(fixture, ",\"kind\":\"runtime-error\",\"source\":");
        cli_json_text(fixture, d_buffer_text(source));
        d_put(fixture, ",\"stdout\":\"HTTP_STATUS=8\\n\",\"diagnostics\":[\"download: HTTP response was not 2xx\"],\"files_before\":{\"preserve.txt\":\"preserve existing contents\"},\"files_after\":{\"preserve.txt\":\"preserve existing contents\"},\"module_overrides\":{\"system.script\":\"@sdk-copy\",\"system.http\":");
        cli_json_text(fixture, provider); d_put(fixture, "}}");
        usize mode_index = 0;
        while mode_index < 2 {
            text mode = "script"; if mode_index == 1 { mode = "native-script"; }
            DBuffer identity = d_buffer_create(128); d_put(identity, name); d_put(identity, ":"); d_put(identity, mode);
            DBuffer local_name = d_buffer_create(128); d_put(local_name, name); d_put(local_name, "-"); d_put(local_name, mode);
            sh39_scripting_row_begin(counts, d_buffer_text(identity), mode);
            usize start = counts.observations.length;
            bool passed = sh39_scripting_within_deadline(counts) && fixture.ok && sh39_scripting_case(compiler, root, d_buffer_text(fixture), mode, sh39_workflow_join(directory, d_buffer_text(local_name)), host, counts.observations);
            passed = passed && !native_contains(project_slice(d_buffer_text(counts.observations), start, counts.observations.length - start), "network operation failed");
            sh39_scripting_row_end(counts, passed);
            all_passed = all_passed && passed;
            d_buffer_destroy(local_name); d_buffer_destroy(identity);
            mode_index = mode_index + 1;
        }
        d_buffer_destroy(fixture); d_buffer_destroy(source);
        variant = variant + 1;
    }
    return all_passed;
}

unsafe bool sh39_scripting_fixture_rows(text compiler, text root, text directory, text fixtures, bool sessions, ref Sh28Host host, ref Sh39ScriptingCounts counts, ref DBuffer seen) {
    text collection = "cases";
    if sessions { collection = "sessions"; }
    text cases = sh39_json_field(fixtures, collection);
    JsonState state = JsonState{cursor = 0, failed = false};
    usize count = 0;
    bool all_passed = true;
    while !state.failed {
        text fixture = sh39_scripting_next(cases, state);
        if fixture == "" { break; }
        text name = sh39_decoded_field(fixture, "id");
        DBuffer marker = d_buffer_create(text.byte_length(name) + 3); d_put(marker, "\n"); d_put(marker, name); d_put(marker, "\n");
        if !sh39_scripting_identity(name) || native_contains(d_buffer_text(seen), d_buffer_text(marker)) { d_buffer_destroy(marker); return false; }
        d_put(seen, d_buffer_text(marker)); d_buffer_destroy(marker);
        text fixture_scope = sh39_json_field(fixture, "scope");
        text selected_modes = sh39_json_field(fixture, "modes");
        usize modes = 3;
        if fixture_scope == "\"core\"" || sessions { modes = 1; }
        else if selected_modes != "" {
            JsonState selected = JsonState{cursor = 0, failed = false};
            text first = sh39_scripting_next(selected_modes, selected);
            text second = sh39_scripting_next(selected_modes, selected);
            if first != "\"script\"" || second != "\"native-script\"" || sh39_scripting_next(selected_modes, selected) != "" || selected.failed { sh28_platform_release_text(name); return false; }
            if sh39_json_field(fixture, "module_overrides") == "" && sh39_json_field(fixture, "legacy_builtin_providers") != "true" { sh28_platform_release_text(name); return false; }
            modes = 2;
        }
        usize mode_index = 0;
        while mode_index < modes {
            text mode = "eval";
            if modes == 2 { if mode_index == 0 { mode = "script"; } else { mode = "native-script"; } }
            else if mode_index == 1 { mode = "script"; }
            else if mode_index == 2 { mode = "native-script"; }
            if fixture_scope == "\"core\"" { mode = "core"; }
            if sessions { mode = "repl"; }
            DBuffer identity = d_buffer_create(text.byte_length(name) + 32); d_put(identity, name); d_put(identity, ":"); d_put(identity, mode);
            DBuffer local_name = d_buffer_create(text.byte_length(name) + 32); d_put(local_name, name); d_put(local_name, "-"); d_put(local_name, mode);
            sh39_scripting_row_begin(counts, d_buffer_text(identity), mode);
            bool passed = false;
            if sh39_scripting_within_deadline(counts) {
                if sessions { passed = sh39_scripting_session(compiler, fixture, sh39_workflow_join(directory, d_buffer_text(local_name)), host, counts.observations); }
                else { passed = sh39_scripting_case(compiler, root, fixture, mode, sh39_workflow_join(directory, d_buffer_text(local_name)), host, counts.observations); }
            }
            sh39_scripting_row_end(counts, passed);
            io.print("SH-39 scripting "); io.print(d_buffer_text(identity)); if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
            all_passed = all_passed && passed;
            d_buffer_destroy(identity); d_buffer_destroy(local_name);
            mode_index = mode_index + 1;
        }
        sh28_platform_release_text(name);
        count = count + 1;
    }
    usize expected = 58;
    if sessions { expected = 8; }
    return all_passed && !state.failed && count == expected && seen.ok;
}

unsafe bool sh39_scripting_gate(text compiler, text root, text output, ref DBuffer report) {
    status created = sh28_template_create_directory(output);
    if !created.ok { return false; }
    text fixture_path = sh39_workflow_join(root, "proposals/0002-friendly-scripting/fixtures/scripting.json");
    text fixtures;
    status loaded = file.read_text(fixture_path, out fixtures);
    if !loaded.ok { return false; }
    scope sh28_platform_release_text(fixtures);
    if !sh39_json_valid(fixtures) || sh39_json_field(fixtures, "schema") != "\"openc.sh38.scripting_fixtures.v1\"" { return false; }
    DBuffer compiler_hash = d_buffer_create(65); DBuffer fixture_hash = d_buffer_create(65);
    bool bound = cli_workflow_sha256(compiler, compiler_hash) && cli_workflow_sha256(fixture_path, fixture_hash);
    Sh28Host host = sh39_scripting_host();
    Sh39ScriptingCounts counts = Sh39ScriptingCounts{rows = 0, passed = 0, required = d_buffer_create(65536), observations = d_buffer_create(4194304), started = process.monotonic_milliseconds(), deadline_milliseconds = 1200000};
    DBuffer seen = d_buffer_create(65536);
    bool cases_passed = sh39_scripting_fixture_rows(compiler, root, output, fixtures, false, host, counts, seen);
    bool sessions_passed = sh39_scripting_fixture_rows(compiler, root, output, fixtures, true, host, counts, seen);
    bool routes_passed = true;
    usize index = 0;
    while index < 9 {
        text name = sh39_scripting_route_name(index);
        sh39_scripting_row_begin(counts, name, "native-route");
        bool passed = sh39_scripting_within_deadline(counts) && sh39_scripting_route(compiler, sh39_workflow_join(output, name), index, host, counts.observations);
        sh39_scripting_row_end(counts, passed); routes_passed = routes_passed && passed;
        index = index + 1;
    }
    bool providers_passed = true;
    index = 0;
    while index < 2 {
        text name = "core-text-provider:native"; text folder = "core-text-provider-native";
        if index == 1 { name = "core-text-provider:module-coff"; folder = "core-text-provider-module-coff"; }
        sh39_scripting_row_begin(counts, name, "core-text-provider");
        bool passed = sh39_scripting_within_deadline(counts) && sh39_scripting_provider(compiler, sh39_workflow_join(output, folder), index == 1, host, counts.observations);
        sh39_scripting_row_end(counts, passed); providers_passed = providers_passed && passed;
        index = index + 1;
    }
    bool downloads_passed = sh39_scripting_downloads(compiler, root, output, host, counts);
    bool success = bound && cases_passed && sessions_passed && routes_passed && providers_passed && downloads_passed && counts.rows == 173 && counts.passed == 173 && sh39_scripting_within_deadline(counts) &&
        sh39_hash_matches(compiler, d_buffer_text(compiler_hash)) && sh39_hash_matches(fixture_path, d_buffer_text(fixture_hash));
    d_put(report, "{\"schema\":\"openc.sh38.scripting.v1\",\"controller\":\"OpenC-SH39\",\"partial\":false,\"gui\":false,\"sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"fixture_sha256\":"); cli_json_text(report, d_buffer_text(fixture_hash));
    d_put(report, ",\"required_cases\":["); d_put(report, d_buffer_text(counts.required));
    d_put(report, "],\"cases\":["); d_put(report, d_buffer_text(counts.observations));
    d_put(report, "],\"observation_count\":"); d_put_usize(report, counts.rows);
    d_put(report, ",\"passed_count\":"); d_put_usize(report, counts.passed);
    d_put(report, ",\"deadline_milliseconds\":1200000,\"elapsed_milliseconds\":"); d_put_usize(report, process.monotonic_milliseconds() - counts.started);
    d_put(report, ",\"independent_core_float_vectors\":35,\"python_invoked\":false,\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = report.ok && counts.required.ok && counts.observations.ok && sh39_write_new(sh39_workflow_join(output, "report.json"), d_buffer_text(report));
    sh28_host_free(host); d_buffer_destroy(seen); d_buffer_destroy(counts.required); d_buffer_destroy(counts.observations);
    d_buffer_destroy(compiler_hash); d_buffer_destroy(fixture_hash);
    return success && written;
}
