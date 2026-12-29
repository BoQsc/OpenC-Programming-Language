import system.memory;
import system.text;

unsafe bool sh39_windows_backend_gate_integrate(text seed, text root, text base_project, ref DBuffer compiler, ref Sh39CoreRun run) {
    text directory = sh39_library_join(run.output, "source-integration");
    DBuffer source = sh39_library_read(base_project, 262144); Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source));
    bool passed = source.ok && document.ok && sh39_core_extra_bind(base_project, 262144, run.bindings) && sh39_library_mkdir(directory);
    usize modules = sh39_jfield(document, 0, "modules");
    DBuffer manifest = d_buffer_create(1048576); d_put(manifest, "{\"modules\":{");
    bool windows = false; bool content = false; bool dispatcher = false; bool main_module = false; usize module_index = 0;
    while passed && module_index < sh39_jcount(document, modules) {
        usize key = sh39_jat(document, modules, module_index); text name = sh39_jstr(document, key); usize paths = key + 1;
        if module_index != 0 { d_put_byte(manifest, 44); } sh39_library_json(manifest, name); d_put(manifest, ":["); usize index = 0;
        while passed && index < sh39_jcount(document, paths) {
            text relative = sh39_jstr(document, sh39_jat(document, paths, index));
            text resolved = sh39_core_resolve(sh39_core_parent(base_project), relative); text basename = sh39_audit_basename(resolved);
            if basename == "backend_native_runtime_part2b.p" {
                DBuffer original = sh39_library_read(resolved, 2097152); DBuffer changed = d_buffer_create(2097408);
                text value = d_buffer_text(original); text marker = "    if detail_kind == 3 {"; usize at = native_find(value, marker);
                bool unique = at < original.length && !native_contains(sh39_library_slice(value, at + text.byte_length(marker), original.length - at - text.byte_length(marker)), marker);
                passed = original.ok && unique && sh39_core_extra_bind(resolved, 2097152, run.bindings);
                if native_contains(value, "if sh28_windows_runtime(") { d_put(changed, value); }
                else { passed = sh39_core_replace_once(changed, value, marker, "    if sh28_windows_runtime(context, call_span, function, instruction, result) { return true; }\n    if detail_kind == 3 {") && passed; }
                resolved = sh39_library_join(directory, "backend_native_runtime_part2b.p");
                passed = passed && sh39_library_write(resolved, changed) && sh39_core_extra_bind(resolved, 2097408, run.bindings);
                dispatcher = true; d_buffer_destroy(original); d_buffer_destroy(changed);
            } else if basename == "sh28_windows_backend.p" { resolved = sh39_library_join(root, "compiler/selfhost/source/sh28_windows_backend.p"); windows = true; }
            else if basename == "sh28_content_backend.p" { content = true; }
            passed = passed && sh39_core_extra_bind(resolved, 16777216, run.bindings);
            if index != 0 { d_put_byte(manifest, 44); } sh39_library_json(manifest, resolved); index = index + 1;
        }
        if name == "openc.selfhost.main" {
            main_module = true;
            if !windows { if index != 0 { d_put_byte(manifest, 44); } text filename = sh39_library_join(root, "compiler/selfhost/source/sh28_windows_backend.p"); sh39_library_json(manifest, filename); passed = sh39_core_extra_bind(filename, 16777216, run.bindings) && passed; index = index + 1; }
            if !content { if index != 0 { d_put_byte(manifest, 44); } text filename = sh39_library_join(root, "compiler/selfhost/source/sh28_content_backend.p"); sh39_library_json(manifest, filename); passed = sh39_core_extra_bind(filename, 16777216, run.bindings) && passed; }
        }
        d_put_byte(manifest, 93); module_index = module_index + 1;
    }
    d_put_byte(manifest, 125); usize field = 0;
    while passed && field < sh39_jcount(document, 0) {
        usize key = sh39_jat(document, 0, field); text name = sh39_jstr(document, key);
        if name != "modules" && name != "output_directory" {
            d_put_byte(manifest, 44); sh39_library_json(manifest, name); d_put_byte(manifest, 58);
            if name == "runtime_directory" || name == "standard_library_directory" || name == "windows_manifest" { sh39_library_json(manifest, sh39_core_resolve(sh39_core_parent(base_project), sh39_jstr(document, key + 1))); }
            else { d_put(manifest, sh39_jraw(document, key + 1)); }
        }
        field = field + 1;
    }
    d_put(manifest, ",\"output_directory\":"); sh39_library_json(manifest, sh39_library_join(directory, "objects")); d_put_byte(manifest, 125);
    text project = sh39_library_join(directory, "compiler.project.json"); text binary = sh39_library_join(directory, "compiler.exe");
    passed = passed && dispatcher && main_module && document.ok && manifest.ok && sh39_library_write(project, manifest) && sh39_core_extra_bind(project, 1048576, run.bindings);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, seed); d_put(command, " build --no-cache"); sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", binary);
    Sh39Capture capture = sh39_capture_create(2097152); ptr byte owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(owner);
    bool built = passed && sh39_core_run(command, directory, 900000, 268435456, 67108864, 2097152, capture, run.observations) && capture.exit_code == 0 && sh39_core_extra_bind(binary, 67108864, run.bindings);
    sh39_platform_check(run.checks, "isolated_source_dispatcher_integration", passed);
    sh39_platform_check(run.checks, "isolated_integration_compiler_ordinary_guard", built);
    if built { d_put(compiler, binary); }
    sh39_jdestroy(document); d_buffer_destroy(source); d_buffer_destroy(manifest); d_buffer_destroy(command); sh28_platform_release_text(directory); return built && compiler.ok;
}
