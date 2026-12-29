import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_windows_backend_gate_run(text supplied, text root, text output, text base_project, bool bootstrap, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(supplied, root, output, "compiler/selfhost/verify_sh28_windows_backend.py", "ee23d45219f8b172f67acc0fe5de4f6c3ccc940de27df069f7960d4e240619b2", "sh39_windows_backend_gate.p");
    ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    bool ready = run.disk && sh39_windows_backend_gate_sources(root, run); DBuffer integrated = d_buffer_create(32768);
    text compiler = supplied;
    if bootstrap && ready { ready = sh39_windows_backend_gate_integrate(supplied, root, base_project, integrated, run); compiler = d_buffer_text(integrated); }
    DBuffer helper = d_buffer_create(32768); DBuffer starter = d_buffer_create(32768); DBuffer windows = d_buffer_create(8192);
    DBuffer helper_source = d_buffer_create(32768);
    bool helper_built = ready && sh39_windows_backend_gate_helper_source(root, helper_source) &&
        sh39_windows_backend_gate_build(compiler, root, "windows-helpers", d_buffer_text(helper_source), helper, run);
    d_buffer_destroy(helper_source);
    bool starter_built = ready && sh39_windows_backend_gate_build(compiler, root, "window-starter", sh39_resources_window(), starter, run);
    bool hidden = helper_built && starter_built && sh39_windows_backend_gate_alone(d_buffer_text(helper), windows, run);
    sh39_platform_check(run.checks, "all_three_hidden_owned_title_runs", hidden);
    sh39_platform_check(run.checks, "canonical_window_starter_compile_only", starter_built);
    usize compiler_bytes = 0; DBuffer compiler_hash = d_buffer_create(65);
    bool identity = ready && sh39_executable_identity(compiler, compiler_hash, compiler_bytes);
    sh39_platform_check(run.checks, "compiler_image_identity_recorded", identity);
    bool functional = run.disk && ready && identity && run.checks.total == run.checks.passed && run.observations.ok && sh39_platform_unchanged(run.bindings);
    bool legacy_size = identity && compiler_bytes < 12582912;
    sh39_platform_check(run.checks, "legacy_strict_compiler_size_under_12_mib", legacy_size);
    usize helper_bytes = 0; usize starter_bytes = 0;
    if helper_built { usize measured_helper; status size = sh39_file_size(d_buffer_text(helper), out measured_helper); if size.ok { helper_bytes = measured_helper; } }
    if starter_built { usize measured_starter; status size = sh39_file_size(d_buffer_text(starter), out measured_starter); if size.ok { starter_bytes = measured_starter; } }
    DBuffer result = d_buffer_create(32768);
    d_put(result, "{\"schema\":\"openc.sh39.windows_backend.v1\",\"status\":"); sh39_put_status(result, functional && legacy_size);
    d_put(result, ",\"functional_status\":"); sh39_put_status(result, functional); d_put(result, ",\"legacy_strict_compiler_size_under_12_mib\":"); native_put_bool(result, legacy_size);
    d_put(result, ",\"message_box_executed\":false,\"visible_window_requested\":false,\"owned_STATIC_windows_only\":true,\"windows\":["); d_put(result, d_buffer_text(windows));
    d_put(result, "],\"imports\":"); if helper_built && starter_built { d_put(result, "[\"KERNEL32.dll\"]"); } else { d_put(result, "[]"); }
    d_put(result, ",\"imports_verified\":"); native_put_bool(result, helper_built && starter_built);
    d_put(result, ",\"starter_bytes\":"); d_put_usize(result, starter_bytes); d_put(result, ",\"helper_bytes\":"); d_put_usize(result, helper_bytes);
    d_put(result, ",\"compiler_bytes\":"); d_put_usize(result, compiler_bytes); d_put(result, ",\"compiler_sha256\":"); sh39_library_json(result, d_buffer_text(compiler_hash));
    sh39_bootstrap_size_json(result, compiler_bytes);
    d_put(result, ",\"copied_alone\":"); native_put_bool(result, hidden); d_put(result, ",\"canonical_window_template\":"); native_put_bool(result, starter_built);
    d_put(result, ",\"authority_executed\":false,\"qualification_claim\":false,\"native_memory_limits\":{\"private_bytes\":268435456,\"working_set_bytes\":67108864},\"bootstrap_mode\":"); native_put_bool(result, bootstrap); d_put(result, "}\n");
    bool wrote = run.fresh && result.ok && sh39_write_new(sh39_library_join(output, "result.json"), d_buffer_text(result));
    sh39_platform_check(run.checks, "detailed_result_retained", wrote);
    bool passed = sh39_core_finish(run, "windows-backend", report);
    d_buffer_destroy(result); d_buffer_destroy(compiler_hash); d_buffer_destroy(integrated); d_buffer_destroy(helper); d_buffer_destroy(starter); d_buffer_destroy(windows); return passed && wrote;
}

unsafe bool sh39_windows_backend_gate(text compiler, text root, text output, ref DBuffer report) {
    return sh39_windows_backend_gate_run(compiler, root, output, "", false, report);
}

unsafe i32 sh39_windows_backend_gate_command() {
    text root = ""; text supplied = ""; text output = ""; text project = ""; bool bootstrap = false;
    usize seen = 0; usize index = 2;
    while index < process.argument_count() {
        text value = process.argument(index); usize flag = 0;
        if cli_has_prefix(value, "--root=") { flag = 1; root = cli_remove_prefix(value, "--root="); }
        else if cli_has_prefix(value, "--compiler=") { flag = 2; supplied = cli_remove_prefix(value, "--compiler="); }
        else if cli_has_prefix(value, "--bootstrap=") { flag = 4; supplied = cli_remove_prefix(value, "--bootstrap="); bootstrap = true; }
        else if cli_has_prefix(value, "--output=") { flag = 8; output = cli_remove_prefix(value, "--output="); }
        else if cli_has_prefix(value, "--base-project=") { flag = 16; project = cli_remove_prefix(value, "--base-project="); }
        else { return 64; }
        if (seen & flag) != 0 { return 64; } seen = seen | flag; index = index + 1;
    }
    if (seen & 9) != 9 || ((seen & 6) != 2 && (seen & 6) != 4) || (!bootstrap && (seen & 16) != 0) { return 64; }
    root = sh39_workflow_absolute(root); supplied = sh39_workflow_absolute(supplied); output = sh39_workflow_absolute(output);
    if root == "" || supplied == "" || output == "" { return 64; }
    if bootstrap { if project == "" { project = sh39_library_join(root, "build-output/z28/platform/openc.project.json"); } project = sh39_workflow_absolute(project); if project == "" { return 64; } }
    DBuffer report = d_buffer_create(20971520);
    bool passed = sh39_windows_backend_gate_run(supplied, root, output, project, bootstrap, report); d_buffer_destroy(report);
    if passed { io.println("windows-backend: retained gate PASS"); return 0; }
    io.error("windows-backend: retained gate FAIL; inspect functional_status and the unrelaxed legacy size assertion\n"); return 1;
}
