import system.file;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_windows_backend_gate_literal(text filename, text marker, ref DBuffer value) {
    DBuffer source = sh39_library_read(filename, 262144); DBuffer normalized = d_buffer_create(262144);
    usize index = 0;
    while source.ok && index < source.length {
        u8 octet = cast(u8, *(source.data + index)); index = index + 1;
        if octet == 13 { if index < source.length && *(source.data + index) == cast(byte, 10) { index = index + 1; } octet = 10; }
        d_put_byte(normalized, octet);
    }
    text body = d_buffer_text(normalized); usize start = native_find(body, marker); bool passed = source.ok && normalized.ok && start < normalized.length;
    if passed {
        start = start + text.byte_length(marker); text tail = sh39_library_slice(body, start, normalized.length - start);
        usize end = native_find(tail, "'''"); passed = end < text.byte_length(tail);
        if passed { d_put_slice(value, tail, 0, end); }
    }
    d_buffer_destroy(source); d_buffer_destroy(normalized); return passed && value.ok;
}

unsafe bool sh39_windows_backend_gate_sources(text root, ref Sh39CoreRun run) {
    bool passed = sh39_library_hash(sh39_library_join(root, "compiler/selfhost/sh28_generate_content.py"), "0052ebbcbbdbfde4036c3512bc17b68ba24aafef6b8d5b98dab6a16bb9a73298");
    text[10] paths = {"compiler/selfhost/sh28_generate_content.py", "compiler/selfhost/source/sh39_windows_backend_gate_files.p", "compiler/selfhost/source/sh39_windows_backend_gate_fixtures.p", "compiler/selfhost/source/sh39_windows_backend_gate_windows.p", "compiler/selfhost/source/sh39_windows_backend_gate_bootstrap.p", "compiler/selfhost/source/sh39_resources_templates.p", "standard_library/windows.foundation/source/foundation.p", "standard_library/windows.window/source/window.p", "standard_library/windows.raw/generated/windows.raw.foundation.p", "standard_library/windows.raw/generated/windows.raw.window.p"};
    usize index = 0; while index < 10 { passed = sh39_platform_bind(root, paths[index], run.bindings) && passed; index = index + 1; }
    DBuffer helper = d_buffer_create(32768); DBuffer starter = d_buffer_create(8192);
    DBuffer expected = d_buffer_create(32768); ptr byte expected_owner = reinterpret(ptr byte, &expected); scope d_buffer_destroy_owner(expected_owner);
    bool expected_loaded = sh39_windows_backend_gate_helper_source(root, expected);
    bool exact_helper = expected_loaded && sh39_windows_backend_gate_literal(sh39_library_join(root, "compiler/selfhost/verify_sh28_windows_backend.py"), "FIXTURE = r'''", helper) && d_buffer_text(helper) == d_buffer_text(expected);
    bool exact_starter = sh39_windows_backend_gate_literal(sh39_library_join(root, "compiler/selfhost/sh28_generate_content.py"), "WINDOW = '''", starter) && d_buffer_text(starter) == sh39_resources_window();
    sh39_platform_check(run.checks, "retained_helper_source_byte_exact", exact_helper);
    sh39_platform_check(run.checks, "canonical_window_template_byte_exact", exact_starter);
    sh39_platform_check(run.checks, "gate_and_windows_sources_bound", passed);
    d_buffer_destroy(helper); d_buffer_destroy(starter); return passed && exact_helper && exact_starter;
}

unsafe bool sh39_windows_backend_gate_imports(text filename) {
    DBuffer bytes = sh39_library_read(filename, 33554432); Sh39PlatformPe image = sh39_platform_pe(bytes);
    DBuffer dlls = d_buffer_create(16384); DBuffer functions = d_buffer_create(262144);
    bool passed = image.valid && sh39_platform_imports(bytes, image, dlls, functions) && d_buffer_text(dlls) == "kernel32.dll\n";
    usize directory = sh39_platform_directory(bytes, image, 1, false);
    usize descriptor = sh39_platform_rva(bytes, image, directory, 20);
    passed = passed && descriptor < bytes.length && sh39_platform_cstring(bytes, image, sh39_platform_number(bytes, descriptor + 12, 4)) == "KERNEL32.dll";
    d_buffer_destroy(bytes); d_buffer_destroy(dlls); d_buffer_destroy(functions); return passed;
}

unsafe bool sh39_windows_backend_gate_build(text compiler, text root, text name, text body, ref DBuffer image_path, ref Sh39CoreRun run) {
    text source = sh39_library_join(run.output, text.concat(name, ".p")); text project = sh39_library_join(run.output, text.concat(name, ".project.json"));
    text binary = sh39_library_join(run.output, text.concat(name, ".exe")); DBuffer manifest = d_buffer_create(16384);
    bool written = sh39_write_new(source, body);
    d_put(manifest, "{\"name\":"); sh39_library_json(manifest, name); d_put(manifest, ",\"modules\":{\"openc.selfhost.main\":["); sh39_library_json(manifest, source);
    d_put(manifest, "],\"windows.foundation\":["); sh39_library_json(manifest, sh39_library_join(root, "standard_library/windows.foundation/source/foundation.p"));
    d_put(manifest, "],\"windows.window\":["); sh39_library_json(manifest, sh39_library_join(root, "standard_library/windows.window/source/window.p"));
    d_put(manifest, "]},\"standard_library_directory\":"); sh39_library_json(manifest, sh39_library_join(root, "standard_library"));
    d_put(manifest, ",\"runtime_directory\":"); sh39_library_json(manifest, sh39_library_join(root, "runtime")); d_put(manifest, ",\"output_directory\":"); sh39_library_json(manifest, sh39_library_join(run.output, name)); d_put_byte(manifest, 125);
    written = written && manifest.ok && sh39_write_new(project, d_buffer_text(manifest)) && sh39_core_extra_bind(source, 32768, run.bindings) && sh39_core_extra_bind(project, 16384, run.bindings);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build --no-cache");
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", binary);
    Sh39Capture capture = sh39_capture_create(2097152); ptr byte owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(owner);
    bool built = written && sh39_core_run(command, run.output, 180000, 268435456, 67108864, 2097152, capture, run.observations) && capture.exit_code == 0;
    sh39_platform_check(run.checks, text.concat(name, "_ordinary_build"), built);
    bool imports = built && sh39_windows_backend_gate_imports(binary); sh39_platform_check(run.checks, text.concat(name, "_exact_KERNEL32_only_imports"), imports);
    if imports { d_put(image_path, binary); }
    d_buffer_destroy(manifest); d_buffer_destroy(command); sh28_platform_release_text(source); sh28_platform_release_text(project); sh28_platform_release_text(binary); return imports && image_path.ok;
}
