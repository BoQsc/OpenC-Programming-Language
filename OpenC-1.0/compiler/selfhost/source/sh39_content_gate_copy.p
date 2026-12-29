import system.memory;
import system.text;

unsafe bool sh39_content_gate_command(ref Sh39ContentGate gate, text executable, text directory, text verb,
    text first, text second, text third, text fourth, i32 expected, text token) {
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, executable);
    if verb != "" { d_put(command, " "); d_put(command, verb); }
    if first != "" { sh39_content_gate_argument(command, first); }
    if second != "" { sh39_content_gate_argument(command, second); }
    if third != "" { sh39_content_gate_argument(command, third); }
    if fourth != "" { sh39_content_gate_argument(command, fourth); }
    bool passed = sh39_content_gate_execute(gate, command, directory, expected, token); d_buffer_destroy(command); return passed;
}

unsafe text sh39_content_gate_option(text name, text value) {
    DBuffer result = d_buffer_create(text.byte_length(name) + text.byte_length(value) + 1); d_put(result, name); d_put(result, value); return d_buffer_text(result);
}

unsafe bool sh39_content_gate_cast_fixture(text root, text directory, bool imported) {
    status created = sh28_template_create_directory(directory); if !created.ok { return false; }
    DBuffer input = d_buffer_create(32768); ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    bool loaded = sh39_content_fixture(root, "cast", input); text source = d_buffer_text(input);
    if !imported { usize at = 0; while at < text.byte_length(source) && byte_at_or_zero(source, at) != 10 { at = at + 1; } source = project_slice(source, at + 1, text.byte_length(source) - at - 1); }
    return loaded && sh39_content_gate_write(sh39_resources_join(directory, "main.p"), source) &&
        sh39_content_gate_write(sh39_resources_join(directory, "helper_a.p"), "i32 helper_a() { return 1; }\n") &&
        sh39_content_gate_write(sh39_resources_join(directory, "helper_b.p"), "i32 helper_b() { return 2; }\n") &&
        sh39_content_gate_write(sh39_resources_join(directory, "record.p"), "export struct Record { u32 value; }\n") &&
        sh39_content_gate_write(sh39_resources_join(directory, "openc.project.json"), "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\",\"helper_a.p\",\"helper_b.p\"],\"named.types\":[\"record.p\"]}}\n");
}

unsafe bool sh39_content_gate_casts(ref Sh39ContentGate gate, text copied, text foreign) {
    text directory = sh39_resources_join(foreign, "cast targets");
    bool prepared = sh39_content_gate_cast_fixture(gate.root, directory, true); sh39_content_gate_assert(gate, prepared, "full const primitive/named pointer cast fixture"); if !prepared { return false; }
    usize index = 0; text[3] chunks = {"1", "2", "4"}; text[3] names = {"cast-targets-1.exe", "cast-targets-2.exe", "cast-targets-4.exe"};
    while index < 3 {
        text timing = sh39_resources_join(foreign, sh39_content_gate_option("cast-timing-", chunks[index]));
        bool built = sh39_content_gate_command(gate, copied, foreign, "artifact --kind=exe",
            sh39_content_gate_option("--source-chunks=", chunks[index]), sh39_content_gate_option("--project=", sh39_resources_join(directory, "openc.project.json")),
            sh39_content_gate_option("--output=", sh39_resources_join(foreign, names[index])), sh39_content_gate_option("--timings=", timing), 0, "");
        DBuffer measured = d_buffer_create(1048576); bool loaded = sh39_content_gate_read(timing, 1048575, measured);
        text wanted = chunks[index]; if index == 0 { wanted = "0"; }
        bool selected = loaded && sh39_json_field(d_buffer_text(measured), "parallel_source_chunks") == wanted;
        d_buffer_destroy(measured); sh39_content_gate_assert(gate, selected, "source-chunk timing selection exactly 0/2/4"); if !built || !selected { return false; } index = index + 1;
    }
    bool identical = cli_release_files_equal(sh39_resources_join(foreign, names[0]), sh39_resources_join(foreign, names[1])) && cli_release_files_equal(sh39_resources_join(foreign, names[0]), sh39_resources_join(foreign, names[2]));
    sh39_content_gate_assert(gate, identical, "sequential and two/four chunk cast-target PEs byte-identical");
    text missing = sh39_resources_join(foreign, "cast targets missing import"); if !sh39_content_gate_cast_fixture(gate.root, missing, false) { return false; }
    text rejected = sh39_resources_join(foreign, "cast-targets-rejected.exe"); DBuffer command = d_buffer_create(32768);
    native_put_quoted(command, copied); d_put(command, " artifact --kind=exe --source-chunks=4");
    sh39_content_gate_named(command, "--project=", sh39_resources_join(missing, "openc.project.json")); sh39_content_gate_named(command, "--output=", rejected);
    DBuffer stdout = d_buffer_create(4194304); DBuffer stderr = d_buffer_create(4194304); DBuffer unexpected = d_buffer_create(16777216);
    bool failed = sh39_content_gate_run(gate, command, foreign, "", 1, 180000, stdout, stderr) &&
        (native_contains(d_buffer_text(stdout), "unknown_named_type") || native_contains(d_buffer_text(stderr), "unknown_named_type")) &&
        !sh39_content_gate_read(rejected, 16777216, unexpected);
    d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr); d_buffer_destroy(unexpected);
    sh39_content_gate_assert(gate, failed, "source-local missing cast-target import rejected and no executable produced"); return identical && failed;
}

unsafe bool sh39_content_gate_starters(ref Sh39ContentGate gate, text copied, text foreign) {
    text[3] kinds = {"console", "script", "window"}; usize index = 0;
    while index < 3 {
        text kind = kinds[index]; text destination = sh39_content_gate_option(kind, " starter"); text directory = sh39_resources_join(foreign, destination);
        if !sh39_content_gate_command(gate, copied, foreign, "new", destination, sh39_content_gate_option("--template=", kind), "", "", 0, "") { return false; }
        text wanted = "main.p\nopenc.project.json\n"; if kind == "script" { wanted = "main.p\nopenc.project.json\ntask.p\n"; }
        bool membership = sh39_content_gate_only(directory, wanted); sh39_content_gate_assert(gate, membership, "exact starter file membership"); if !membership { return false; }
        text[3] filenames = {"main.p", "openc.project.json", "task.p"}; usize count = 2; if kind == "script" { count = 3; }
        usize member = 0;
        while member < count { text backup = sh39_resources_join(gate.output, sh39_content_gate_option(kind, filenames[member])); if !sh39_content_gate_copy(sh39_resources_join(directory, filenames[member]), backup) { return false; } member = member + 1; }
        if !sh39_content_gate_command(gate, copied, foreign, "new", destination, sh39_content_gate_option("--template=", kind), "", "", 1, "") { return false; }
        bool preserved = sh39_content_gate_only(directory, wanted); member = 0;
        while member < count { if !cli_release_files_equal(sh39_resources_join(directory, filenames[member]), sh39_resources_join(gate.output, sh39_content_gate_option(kind, filenames[member]))) { preserved = false; } member = member + 1; }
        sh39_content_gate_assert(gate, preserved, "existing starter collision leaves every file byte-unchanged"); if !preserved { return false; }
        text project = sh39_resources_join(directory, "openc.project.json"); text option = sh39_content_gate_option("--project=", project);
        if !sh39_content_gate_command(gate, copied, foreign, "check", option, "", "", "", 0, "") { return false; }
        if kind == "script" && !sh39_content_gate_command(gate, copied, foreign, "script", sh39_resources_join(directory, "task.p"), "", "", "", 0, "OpenC script starter") { return false; }
        if !sh39_content_gate_command(gate, copied, foreign, "test", option, "--no-run", "", "", 0, "") { return false; }
        text executable = sh39_resources_join(foreign, sh39_content_gate_option(kind, ".exe"));
        if !sh39_content_gate_command(gate, copied, foreign, "build", option, sh39_content_gate_option("--output=", executable), "--no-cache", "", 0, "") { return false; }
        bool imports = sh39_content_gate_imports(executable, kind == "window"); sh39_content_gate_assert(gate, imports, "all generated imports are permitted OS DLLs; window resolves User32"); if !imports { return false; }
        if !sh39_content_gate_command(gate, copied, foreign, "fmt", "--write", option, "", "", 0, "") { return false; }
        bool unchanged = cli_release_files_equal(project, sh39_resources_join(gate.output, sh39_content_gate_option(kind, "openc.project.json")));
        sh39_content_gate_assert(gate, unchanged, "formatting editable sources preserves project module metadata"); if !unchanged { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool sh39_content_gate_override(ref Sh39ContentGate gate, text copied, text foreign) {
    text directory = sh39_resources_join(foreign, "override"); status created = sh28_template_create_directory(directory);
    bool written = created.ok && sh39_content_gate_write(sh39_resources_join(directory, "main.p"), "import windows.window;\ni32 main() { return window.answer(); }\n") &&
        sh39_content_gate_write(sh39_resources_join(directory, "local.p"), "export i32 answer() { return 91; }\n") &&
        sh39_content_gate_write(sh39_resources_join(directory, "openc.project.json"), "{\"modules\":{\"starter.main\":[\"main.p\"],\"windows.window\":[\"local.p\"]}}");
    if !written { return false; }
    bool built = sh39_content_gate_command(gate, copied, foreign, "build", sh39_content_gate_option("--project=", sh39_resources_join(directory, "openc.project.json")), sh39_content_gate_option("--output=", sh39_resources_join(foreign, "override.exe")), "--no-cache", "", 0, "");
    text bad = sh39_resources_join(foreign, "bad.project.json");
    if !sh39_content_gate_write(bad, "{\"modules\":{\"starter.main\":[\"@openc/../main.p\"]}}") { return false; }
    bool traversal = sh39_content_gate_command(gate, copied, foreign, "check", sh39_content_gate_option("--project=", bad), "", "", "", 1, "");
    if !sh39_content_gate_write(bad, "{\"modules\":{\"starter.main\":[\"@openc/not-present.p\"]}}") { return false; }
    bool missing = sh39_content_gate_command(gate, copied, foreign, "check", sh39_content_gate_option("--project=", bad), "", "", "", 1, ""); return built && traversal && missing;
}

unsafe bool sh39_content_gate_independent(ref Sh39ContentGate gate, text foreign) {
    text directory = sh39_resources_join(gate.output, "independent programs"); status created = sh28_template_create_directory(directory); if !created.ok { return false; }
    text[7] names = {"cast-targets-1.exe", "cast-targets-2.exe", "cast-targets-4.exe", "console.exe", "script.exe", "window.exe", "override.exe"};
    usize index = 0;
    while index < 7 {
        text target = sh39_resources_join(directory, names[index]); bool copied = sh39_content_gate_copy(sh39_resources_join(foreign, names[index]), target);
        sh39_content_gate_assert(gate, copied, "produced executable copied without compiler/SDK/runtime DLL"); if !copied { return false; }
        if index != 5 {
            i32 expected = 0; if index == 6 { expected = 91; }
            text token = ""; if index == 3 { token = "Hello from OpenC!"; } if index == 4 { token = "OpenC script starter"; }
            if !sh39_content_gate_command(gate, target, directory, "", "", "", "", "", expected, token) { return false; }
        }
        index = index + 1;
    }
    bool only = sh39_content_gate_only(directory, "cast-targets-1.exe\ncast-targets-2.exe\ncast-targets-4.exe\nconsole.exe\noverride.exe\nscript.exe\nwindow.exe\n");
    sh39_content_gate_assert(gate, only, "independent directory contains EXEs only, no openc or libraries");
    DBuffer files = d_buffer_create(65536); DBuffer dirs = d_buffer_create(65536); bool install = sh39_content_gate_listing(foreign, files, dirs);
    install = install && !native_contains(d_buffer_text(dirs), "standard_library\n") && !native_contains(d_buffer_text(dirs), "runtime\n");
    d_buffer_destroy(files); d_buffer_destroy(dirs); sh39_content_gate_assert(gate, install, "no install/extraction standard_library or runtime tree appeared"); return only && install;
}

unsafe bool sh39_content_gate_explain(ref Sh39ContentGate gate, text copied, text foreign) {
    DBuffer manifest = d_buffer_create(262144); DBuffer rules = d_buffer_create(262144);
    bool loaded = sh39_content_gate_read(sh39_resources_join(gate.root, "compiler/selfhost/sh28_content_manifest.json"), 262143, manifest);
    text entries = sh39_json_field(d_buffer_text(manifest), "resources"); JsonState state = JsonState{cursor = 0, failed = false};
    bool authenticated = false; if !project_json_take(entries, state, 91) { loaded = false; }
    while loaded && !state.failed {
        project_json_skip_space(entries, state); if byte_at_or_zero(entries, state.cursor) == 93 { break; }
        usize start = state.cursor; project_json_skip_value(entries, state); text row = project_slice(entries, start, state.cursor - start);
        if cli_release_has_suffix(sh39_decoded_field(row, "path"), "OpenC_Core_Rule_Index.json") {
            text origin = sh39_decoded_field(row, "origin");
            loaded = sh39_relative_safe(origin) && sh39_content_gate_read(sh39_resources_join(gate.root, origin), 262143, rules);
            DBuffer digest = d_buffer_create(65); winmd_sha256_hex(rules.data, rules.length, digest);
            DBuffer count = d_buffer_create(32); d_put_usize(count, rules.length);
            authenticated = d_buffer_text(digest) == sh39_decoded_field(row, "sha256") && sh39_json_field(row, "decoded_bytes") == d_buffer_text(count);
            d_buffer_destroy(digest); d_buffer_destroy(count); break;
        }
        project_json_skip_space(entries, state); if byte_at_or_zero(entries, state.cursor) == 93 { break; } if !project_json_take(entries, state, 44) { break; }
    }
    sh39_content_gate_assert(gate, loaded && authenticated, "canonical rule-index raw byte length and SHA-256 match resource manifest");
    text array = sh39_json_field(d_buffer_text(rules), "rules"); JsonState first = JsonState{cursor = 0, failed = false};
    text id = "";
    if project_json_take(array, first, 91) { project_json_skip_space(array, first); usize start = first.cursor; project_json_skip_value(array, first); id = sh39_decoded_field(project_slice(array, start, first.cursor - start), "id"); }
    bool valid = loaded && authenticated && id != "" && sh39_content_gate_command(gate, copied, foreign, "explain", id, "", "", "", 0, id) &&
        sh39_content_gate_command(gate, copied, foreign, "explain", "OPENC-NONEXISTENT-SH28-VERIFY", "", "", "", 2, "");
    d_buffer_destroy(manifest); d_buffer_destroy(rules); return valid;
}

unsafe bool sh39_content_gate_copy_alone(ref Sh39ContentGate gate) {
    text foreign = sh39_resources_join(gate.output, "foreign workbench"); status created = sh28_template_create_directory(foreign);
    text copied = sh39_resources_join(foreign, "openc.exe");
    DBuffer image = d_buffer_create(33554432); bool size = sh39_content_gate_read(gate.compiler, 33554432, image) && sh39_content_gate_pe(image);
    d_buffer_destroy(image); sh39_content_gate_assert(gate, size, "complete compiler PE within independent 32 MiB verifier read cap");
    bool prepared = size && created.ok && sh39_content_gate_copy(gate.compiler, copied) && sh39_content_gate_only(foreign, "openc.exe\n");
    sh39_content_gate_assert(gate, prepared, "initial foreign directory contains only exact compiler copy"); if !prepared { return false; }
    Sh39ContentEnvironment environment = Sh39ContentEnvironment{kernel = 0, path = null, home = null, root = null, changed = false};
    ptr byte owner = reinterpret(ptr byte, &environment); scope sh39_content_gate_environment_restore(owner);
    bool isolated = sh39_content_gate_environment(environment); sh39_content_gate_assert(gate, isolated, "PATH is System32 only; OPENC_HOME and OPENC_ROOT removed for captured children");
    if !isolated { return false; }
    MiOfflineGuard guard = mi_guard_new(gate, copied, foreign); ptr byte guard_owner = reinterpret(ptr byte, &guard); scope mi_guard_destroy(guard_owner);
    bool blocked = guard.prepared && mi_guard_actor(gate, guard, "create");
    sh39_content_gate_assert(gate, blocked, "effective exact-copy outbound block established before any compiler/program workload");
    bool help = blocked && sh39_content_gate_command(gate, copied, foreign, "help", "", "", "", "", 0, "OpenC");
    bool casts = help && sh39_content_gate_casts(gate, copied, foreign);
    bool starters = casts && sh39_content_gate_starters(gate, copied, foreign);
    bool overrides = starters && sh39_content_gate_override(gate, copied, foreign);
    bool independent = overrides && sh39_content_gate_independent(gate, foreign);
    bool explain = independent && sh39_content_gate_explain(gate, copied, foreign);
    bool functional = help && casts && starters && overrides && independent && explain;
    sh39_content_gate_assert(gate, functional, "all retained copy-alone functional assertions completed without foreign runtime/toolchain");
    bool verified = functional && mi_guard_actor(gate, guard, "verify");
    bool cleaned = mi_guard_close(gate, guard);
    sh39_content_gate_assert(gate, verified && cleaned, "exact-copy isolation reverified after workload and unique rule absent from both stores");
    return blocked && functional && verified && cleaned;
}
