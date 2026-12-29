import system.text;

bool sh39_platform_word_byte(u8 value) { return (value >= 48 && value <= 57) || (value >= 65 && value <= 90) || (value >= 97 && value <= 122) || value == 95; }

unsafe bool sh39_platform_has_word(text source, text word) {
    usize cursor = 0; usize length = text.byte_length(source); usize width = text.byte_length(word);
    while cursor + width <= length {
        if starts_with_ascii(source, cursor, word) && (cursor == 0 || !sh39_platform_word_byte(byte_at_or_zero(source, cursor - 1))) && (cursor + width == length || !sh39_platform_word_byte(byte_at_or_zero(source, cursor + width))) { return true; } cursor = cursor + 1;
    }
    return false;
}

unsafe usize sh39_platform_project_count(text document) {
    text modules = sh39_library_raw(document, "modules"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    if !project_json_take(modules, state, 123) { return 0; }
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { return 0; } project_json_skip_space(modules, state); usize start = state.cursor; if !sh39_json_value(modules, state, 1) { return 0; }
        text paths = sh39_library_slice(modules, start, state.cursor - start); JsonState items = JsonState{cursor = 0, failed = false};
        while !items.failed { text item = sh39_library_next(paths, items); if item == "" { break; } count = count + 1; } if items.failed { return 0; }
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; } if !project_json_take(modules, state, 44) { return 0; }
    }
    if !project_json_take(modules, state, 125) || state.failed { return 0; } return count;
}

unsafe void sh39_platform_modules(text compiler, text root, text output, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    text[12] modules = {"foundation", "file", "memory", "process", "thread", "console", "window", "graphics", "resources", "network", "registry", "shell"};
    DBuffer registration = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072); text registered_modules = sh39_library_raw(d_buffer_text(registration), "modules");
    bool registered = registration.ok; bool authored = true; bool separated = true; bool statuses = true; bool utf = false; bool unsafe_view = false; bool options = true;
    DBuffer combined = d_buffer_create(524288); ptr byte combined_owner = reinterpret(ptr byte, &combined); scope d_buffer_destroy_owner(combined_owner);
    bool inputs = sh39_platform_bind(root, "standard_library/openc.project.json", bindings); usize index = 0;
    while index < 12 {
        text name = modules[index]; text relative = text.concat(text.concat(text.concat("standard_library/windows.", name), "/source/"), text.concat(name, ".p"));
        inputs = sh39_platform_bind(root, relative, bindings) && inputs; DBuffer source = sh39_library_read(sh39_library_join(root, relative), 131072); text value = d_buffer_text(source);
        registered = sh39_library_raw(registered_modules, text.concat("windows.", name)) != "" && registered; authored = source.ok && authored; d_put_raw(combined, source.data, source.length); d_put_byte(combined, 10);
        if index < 5 || index == 6 || index == 7 { separated = native_contains(value, text.concat(text.concat("import windows.raw.", name), ";")) && separated; }
        statuses = native_contains(value, "status ") && statuses;
        if index == 0 { utf = sh39_platform_markers(value, "encode_utf16\ndecode_utf16\nUtf16\nOwnedText", true); unsafe_view = native_contains(value, "export unsafe text view"); }
        if index == 1 { options = native_contains(value, "struct OpenOptions") && options; }
        if index == 3 || index == 4 { options = native_contains(value, "optional u32 timeout") && options; } d_buffer_destroy(source); index = index + 1;
    }
    d_buffer_destroy(registration); text combined_value = d_buffer_text(combined);
    sh39_platform_check(checks, "twelve_friendly_modules_registered", registered); sh39_platform_check(checks, "all_friendly_sources_authored", authored && inputs);
    sh39_platform_check(checks, "raw_friendly_separation", separated);
    sh39_platform_check(checks, "typed_resource_families", sh39_platform_markers(combined_value, "resource File\nresource Heap\nresource Block\nresource Process\nresource Event\nresource DeviceContext\nresource Brush\nresource Library\nresource Session\nresource Key", true));
    sh39_platform_check(checks, "exact_cleanup_operations", sh39_platform_markers(combined_value, "win_file_close_runtime\nwin_memory_free_runtime\nwin_memory_heap_destroy_runtime\nwin_process_close_runtime\nwin_thread_close_runtime\nwin_graphics_dc_release_runtime\nwin_graphics_delete_runtime\nwin_resources_close_runtime\nwin_network_stop_runtime\nwin_registry_close_runtime", true));
    sh39_platform_check(checks, "utf8_utf16_boundary_api", utf); sh39_platform_check(checks, "owned_text_view_is_explicitly_unsafe", unsafe_view);
    sh39_platform_check(checks, "friendly_apis_use_status_results", statuses); sh39_platform_check(checks, "friendly_apis_use_explicit_options", options);
    sh39_platform_check(checks, "friendly_sources_do_not_parse_c_headers", combined.ok && sh39_platform_markers(combined_value, "#include\nwindows.h\nWINAPI", false));
    text core_path = "standard/core/OpenC_Core_Current.md"; DBuffer core = sh39_library_read(sh39_library_join(root, core_path), 4194304);
    sh39_platform_check(checks, "windows_concepts_not_in_core_language", sh39_platform_bind(root, core_path, bindings) && core.ok && !sh39_platform_has_word(d_buffer_text(core), "HANDLE") && !sh39_platform_has_word(d_buffer_text(core), "DWORD") && !sh39_platform_has_word(d_buffer_text(core), "HWND")); d_buffer_destroy(core);
    text provider_path = "runtime/windows/source/openc_platform_windows.c"; text header_path = "runtime/common/source/openc_runtime.h";
    DBuffer provider = sh39_library_read(sh39_library_join(root, provider_path), 1048576); DBuffer header = sh39_library_read(sh39_library_join(root, header_path), 1048576); text supplied = d_buffer_text(provider); text declared = d_buffer_text(header);
    bool provider_bound = provider.ok && header.ok && sh39_platform_bind(root, provider_path, bindings) && sh39_platform_bind(root, header_path, bindings);
    sh39_platform_check(checks, "purpose_built_windows_provider", provider_bound && sh39_platform_markers(supplied, "CreateFileW\nCreateProcessW\nGetProcessHeap\nHeapAlloc\nGetModuleFileNameW\nRegOpenKeyExW\nSHGetFolderPathW", true));
    sh39_platform_check(checks, "unicode_w_apis_only_at_friendly_boundary", provider_bound && sh39_platform_markers(supplied, "CreateFileA(\nCreateProcessA(\nMessageBoxA(\nRegOpenKeyExA(", false));
    sh39_platform_check(checks, "no_direct_windows_syscalls", provider_bound && sh39_platform_markers(supplied, "NtCreate\nNtOpen\nsyscall", false));
    sh39_platform_check(checks, "secure_optional_dll_loading", provider_bound && native_contains(supplied, "LOAD_LIBRARY_SEARCH_SYSTEM32") && native_contains(supplied, "LoadLibraryExW"));
    text contract = "ocw_utf16_encode\nocw_file_open\nocw_heap_allocate\nocw_process_start\nocw_event_create\nocw_console_write\nocw_window_desktop\nocw_dc_acquire\nocw_module_path\nocw_network_start\nocw_registry_open_current_user\nocw_shell_local_app_data";
    sh39_platform_check(checks, "provider_contract_complete", provider_bound && sh39_platform_markers(supplied, contract, true) && sh39_platform_markers(declared, contract, true)); d_buffer_destroy(provider); d_buffer_destroy(header);
    text relative_project = "tests/sh18_windows_modules/openc.project.json"; text project = sh39_library_join(root, relative_project); bool project_bound = sh39_platform_project_bind(root, relative_project, bindings);
    Sh39PlatformEnvironment environment = Sh39PlatformEnvironment{path = d_buffer_create(65536), existed = false, saved = false, changed = false}; ptr byte environment_owner = reinterpret(ptr byte, &environment); scope sh39_platform_environment_destroy(environment_owner);
    bool restricted = sh39_platform_environment(environment); sh39_platform_check(checks, "system32_only_path", restricted);
    text check_path = sh39_library_join(output, "check.json"); bool checked = false;
    if restricted && project_bound { checked = sh39_platform_invoke(compiler, "check", text.concat("--project=", project), text.concat("--output=", check_path), "", "", output, 120000, observations); }
    DBuffer check_record = sh39_library_read(check_path, 1048576); sh39_platform_check(checks, "full_project_check_passes", checked && check_record.ok && sh39_library_field(d_buffer_text(check_record), "status") == "PASS"); d_buffer_destroy(check_record);
    text executable = sh39_library_join(output, "sh18-probe.exe"); text timing = sh39_library_join(output, "sh18-probe.build.json");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build"); sh39_library_arg(command, text.concat("--project=", project)); sh39_library_arg(command, text.concat("--output=", executable)); sh39_library_arg(command, text.concat("--timings=", timing)); d_put(command, " --no-cache");
    Sh39Capture build = sh39_capture_create(4194304); ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner);
    bool built = restricted && project_bound && sh39_platform_command(command, output, 120000, build, observations) && build.exit_code == 0; d_buffer_destroy(command);
    DBuffer image_bytes = sh39_library_read(executable, 20971520); Sh39PlatformPe image = sh39_platform_pe(image_bytes);
    sh39_platform_check(checks, "native_windows_build_passes", built && image_bytes.ok);
    DBuffer record = sh39_library_read(timing, 1048576); DBuffer original_project = sh39_library_read(project, 262144); text build_record = d_buffer_text(record); usize expected_sources = sh39_platform_project_count(d_buffer_text(original_project));
    sh39_platform_check(checks, "native_build_record_passes", record.ok && sh39_library_field(build_record, "schema") == "openc.native_build_timings.v1" && sh39_library_field(build_record, "status") == "PASS" && expected_sources != 0 && sh39_json_integer(build_record, "source_files") == expected_sources && sh39_library_raw(sh39_library_raw(build_record, "phases_ms"), "tinycc") == "0"); d_buffer_destroy(record); d_buffer_destroy(original_project);
    sh39_platform_check(checks, "native_image_without_generated_c_or_external_toolchain", built && image_bytes.ok && build.output.length == 0 && sh39_library_attributes(sh39_library_join(output, "sh18-probe.c")) == 4294967295);
    bool run_directory = sh39_library_mkdir(sh39_library_join(output, "build-output")); bool ran = false;
    Sh39Capture run = sh39_capture_create(1048576); ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner); DBuffer execution = d_buffer_create(32768); sh39_host_quote(execution, executable);
    if built && image.valid && run_directory { ran = sh39_platform_command(execution, output, 30000, run, observations); } d_buffer_destroy(execution);
    sh39_platform_check(checks, "full_behavior_probe_exits_zero", ran && run.exit_code == 0);
    sh39_platform_check(checks, "utf8_console_behavior", ran && d_buffer_text(run.output) == "OpenC SH-18 friendly Windows modules ✓\n");
    sh39_platform_check(checks, "file_roundtrip_and_cleanup", ran && sh39_library_attributes(sh39_library_join(output, "build-output/sh18-friendly-✓.txt")) == 4294967295);
    DBuffer dlls = d_buffer_create(8192); DBuffer imports = d_buffer_create(65536); bool parsed = sh39_platform_imports(image_bytes, image, dlls, imports); text dll_names = d_buffer_text(dlls);
    sh39_platform_check(checks, "pe32_plus_kernel32_import", parsed && native_contains(dll_names, "kernel32.dll\n"));
    sh39_platform_check(checks, "optional_subsystems_dynamically_loaded", parsed && sh39_platform_markers(dll_names, "user32.dll\ngdi32.dll\nadvapi32.dll\nshell32.dll\nws2_32.dll", false));
    sh39_platform_check(checks, "no_ucrt_vcruntime_msvcp_imports", parsed && sh39_platform_markers(dll_names, "ucrtbase.dll\nvcruntime\nmsvcp", false));
    sh39_platform_check(checks, "native_crt_free_kernel32_only", parsed && dll_names == "kernel32.dll\n");
    d_buffer_destroy(dlls); d_buffer_destroy(imports); d_buffer_destroy(image_bytes);
    sh39_platform_check(checks, "native_executable_bound", built && sh39_library_hash_input(executable, 20971520, bindings));
    sh39_platform_check(checks, "path_restored", sh39_platform_environment_restore(environment));
}
