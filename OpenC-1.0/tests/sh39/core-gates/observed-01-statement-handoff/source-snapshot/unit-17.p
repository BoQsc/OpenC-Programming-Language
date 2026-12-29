import system.text;

unsafe bool sh39_platform_runtime_emit(text compiler, text source, text directory, text name, text subsystem, ref DBuffer observations) {
    return sh39_platform_invoke(compiler, "--windows-pe32-runtime", source, sh39_library_join(directory, text.concat(name, ".exe")), subsystem, sh39_library_join(directory, text.concat(name, ".json")), directory, 30000, observations);
}

unsafe bool sh39_platform_relocations(ref DBuffer bytes, ref Sh39PlatformPe image) {
    usize tls = sh39_platform_directory(bytes, image, 9, false); usize data = sh39_platform_section(bytes, image, ".data");
    usize rva = sh39_platform_directory(bytes, image, 5, false); usize size = sh39_platform_directory(bytes, image, 5, true);
    if data == bytes.length || rva == 0 || size == 0 || size > 65536 { return false; }
    usize[4] expected = {tls, tls + 8, tls + 16, sh39_platform_number(bytes, data + 12, 4) + 24}; usize count = 0; usize cursor = 0;
    while cursor < size {
        usize at = sh39_platform_rva(bytes, image, rva + cursor, 8); if at == bytes.length || size - cursor < 8 { return false; }
        usize page = sh39_platform_number(bytes, at, 4); usize block = sh39_platform_number(bytes, at + 4, 4);
        if block < 8 || block % 2 != 0 || block > size - cursor { return false; } usize entry = 8;
        while entry < block {
            usize encoded = sh39_platform_rva(bytes, image, rva + cursor + entry, 2); if encoded == bytes.length { return false; }
            usize value = sh39_platform_number(bytes, encoded, 2); if value >> 12 != 0 {
                if count >= 4 || value >> 12 != 10 || page + (value & 4095) != expected[count] { return false; } count = count + 1;
            }
            entry = entry + 2;
        }
        cursor = cursor + block;
    }
    return count == 4;
}

unsafe bool sh39_platform_runtime_unwind(ref DBuffer bytes, ref Sh39PlatformPe image) {
    usize rva = sh39_platform_directory(bytes, image, 3, false); if rva == 0 || sh39_platform_directory(bytes, image, 3, true) != 24 { return false; }
    usize previous = 0; usize previous_end = 0; usize index = 0;
    while index < 2 {
        usize at = sh39_platform_rva(bytes, image, rva + index * 12, 12); if at == bytes.length { return false; }
        usize start = sh39_platform_number(bytes, at, 4); usize end = sh39_platform_number(bytes, at + 4, 4);
        if start >= end || (index != 0 && (start < previous || (start == previous && end < previous_end))) { return false; }
        previous = start; previous_end = end; index = index + 1;
    }
    return true;
}

unsafe bool sh39_platform_runtime_xdata(ref DBuffer bytes, ref Sh39PlatformPe image) {
    usize rva = sh39_platform_directory(bytes, image, 3, false); usize index = 0; text[2] expected = {"0104010004c20000", "0104010004420000"};
    while index < 2 {
        usize row = sh39_platform_rva(bytes, image, rva + index * 12, 12); if row == bytes.length { return false; }
        usize at = sh39_platform_rva(bytes, image, sh39_platform_number(bytes, row + 8, 4), 8); if at == bytes.length { return false; }
        DBuffer golden = d_buffer_create(8); sh39_library_unhex(expected[index], golden); bool same = true; usize cursor = 0;
        while cursor < 8 { if *(bytes.data + at + cursor) != *(golden.data + cursor) { same = false; } cursor = cursor + 1; }
        d_buffer_destroy(golden); if !same { return false; } index = index + 1;
    }
    return true;
}

unsafe void sh39_platform_runtime(text compiler, text root, text output, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    text relative = "tests/programs/sh16_runtime_proof/main.p"; text source = sh39_library_join(root, relative);
    bool bound = sh39_platform_bind(root, relative, bindings); sh39_platform_check(checks, "source_bound", bound);
    bool first = sh39_platform_runtime_emit(compiler, source, output, "runtime-a", "console", observations);
    bool second = sh39_platform_runtime_emit(compiler, source, output, "runtime-b", "console", observations);
    bool windows = sh39_platform_runtime_emit(compiler, source, output, "runtime-windows", "windows", observations);
    sh39_platform_check(checks, "compiler_commands_pass", first && second && windows);
    text[3] names = {"runtime-a.json", "runtime-b.json", "runtime-windows.json"}; bool profile = true; bool internal = true; usize index = 0;
    while index < 3 {
        DBuffer record = sh39_library_read(sh39_library_join(output, names[index]), 131072); text document = d_buffer_text(record);
        profile = record.ok && sh39_library_field(document, "source_profile") == "SH16_WINDOWS_RUNTIME_PROOF" && profile;
        internal = record.ok && sh39_library_raw(document, "external_assembler_invoked") == "false" && sh39_library_raw(document, "external_linker_invoked") == "false" && internal;
        sh39_library_hash_input(sh39_library_join(output, names[index]), 131072, bindings); d_buffer_destroy(record); index = index + 1;
    }
    sh39_platform_check(checks, "source_profile_recorded", profile);
    text bad_source = sh39_library_join(output, "invalid.p"); bool prepared = sh39_library_put_file(bad_source, "i32 main() { return 0; }\n");
    bool invalid = sh39_platform_runtime_emit(compiler, bad_source, output, "invalid", "console", observations);
    sh39_platform_check(checks, "invalid_profile_rejected", prepared && !invalid && sh39_library_attributes(sh39_library_join(output, "invalid.exe")) == 4294967295 && sh39_platform_last_rejected(observations));
    bool write_failure = sh39_platform_invoke(compiler, "--windows-pe32-runtime", source, sh39_library_join(output, "missing-output-directory/runtime.exe"), "console", sh39_library_join(output, "write-failure.json"), output, 30000, observations);
    sh39_platform_check(checks, "output_write_failure_rejected", !write_failure && sh39_platform_last_rejected(observations) && sh39_library_attributes(sh39_library_join(output, "missing-output-directory/runtime.exe")) == 4294967295);
    text console_path = sh39_library_join(output, "runtime-a.exe"); DBuffer console = sh39_library_read(console_path, 20971520); ptr byte console_owner = reinterpret(ptr byte, &console); scope d_buffer_destroy_owner(console_owner);
    DBuffer gui = sh39_library_read(sh39_library_join(output, "runtime-windows.exe"), 20971520); ptr byte gui_owner = reinterpret(ptr byte, &gui); scope d_buffer_destroy_owner(gui_owner);
    Sh39PlatformPe image = sh39_platform_pe(console); Sh39PlatformPe graphical = sh39_platform_pe(gui);
    sh39_platform_check(checks, "deterministic_console_image_bytes", sh39_platform_equal_files(console_path, sh39_library_join(output, "runtime-b.exe"), 20971520));
    sh39_platform_check(checks, "deterministic_console_report_bytes", sh39_platform_equal_files(sh39_library_join(output, "runtime-a.json"), sh39_library_join(output, "runtime-b.json"), 131072));
    sh39_platform_check(checks, "dos_and_pe32_plus_headers", image.valid);
    text[7] sections = {".text", ".rdata", ".data", ".pdata", ".xdata", ".tls", ".reloc"}; bool order = image.valid && image.sections == 7;
    bool aligned = image.valid; bool raw_aligned = image.valid; bool nonoverlap = image.valid; bool executable = image.valid; bool writable = image.valid;
    usize section_alignment = sh39_platform_number(console, image.optional_offset + 32, 4); usize file_alignment = sh39_platform_number(console, image.optional_offset + 36, 4);
    index = 0; while image.valid && index < image.sections {
        usize at = image.table + index * 40; if index >= 7 || sh39_platform_section(console, image, sections[index]) != at { order = false; }
        usize raw = sh39_platform_number(console, at + 20, 4); usize length = sh39_platform_number(console, at + 16, 4); usize flags = sh39_platform_number(console, at + 36, 4);
        if section_alignment == 0 || sh39_platform_number(console, at + 12, 4) % section_alignment != 0 { aligned = false; }
        if file_alignment == 0 || raw % file_alignment != 0 || length % file_alignment != 0 { raw_aligned = false; }
        usize other = 0; while other < index { usize previous = image.table + other * 40; usize start = sh39_platform_number(console, previous + 20, 4); usize end = start + sh39_platform_number(console, previous + 16, 4); if length != 0 && raw < end && start < raw + length { nonoverlap = false; } other = other + 1; }
        bool text_section = sh39_platform_section(console, image, ".text") == at; if ((flags & 536870912) != 0) != text_section { executable = false; }
        index = index + 1;
    }
    usize data = sh39_platform_section(console, image, ".data"); usize tls_section = sh39_platform_section(console, image, ".tls"); usize code = sh39_platform_section(console, image, ".text");
    writable = writable && data != console.length && tls_section != console.length && (sh39_platform_number(console, data + 36, 4) & 2147483648) != 0 && (sh39_platform_number(console, tls_section + 36, 4) & 2147483648) != 0;
    sh39_platform_check(checks, "seven_required_sections", order); sh39_platform_check(checks, "section_rvas_aligned", aligned); sh39_platform_check(checks, "section_raw_data_aligned", raw_aligned);
    sh39_platform_check(checks, "section_raw_ranges_nonoverlapping", nonoverlap); sh39_platform_check(checks, "text_only_executable", executable); sh39_platform_check(checks, "data_and_tls_writable", writable);
    usize entry = sh39_platform_number(console, image.optional_offset + 16, 4); usize entry_start = sh39_platform_number(console, code + 12, 4);
    sh39_platform_check(checks, "entry_in_text", code != console.length && entry >= entry_start && entry - entry_start < sh39_platform_number(console, code + 8, 4));
    sh39_platform_check(checks, "timestamp_and_checksum_reproducible_zero", image.valid && sh39_platform_number(console, image.optional_offset - 16, 4) == 0 && sh39_platform_number(console, image.optional_offset + 64, 4) == 0);
    sh39_platform_check(checks, "aslr_nx_and_high_entropy_enabled", image.valid && (sh39_platform_number(console, image.optional_offset + 70, 2) & 352) == 352);
    sh39_platform_check(checks, "console_subsystem_selected", image.valid && sh39_platform_number(console, image.optional_offset + 68, 2) == 3);
    sh39_platform_check(checks, "graphical_subsystem_selected", graphical.valid && sh39_platform_number(gui, graphical.optional_offset + 68, 2) == 2);
    usize differences = 0; index = 0; if console.ok && gui.ok && console.length == gui.length { while index < console.length { if *(console.data + index) != *(gui.data + index) { differences = differences + 1; } index = index + 1; } }
    sh39_platform_check(checks, "subsystem_is_only_console_gui_header_difference", console.ok && gui.ok && console.length == gui.length && differences == 1);
    DBuffer dlls = d_buffer_create(8192); DBuffer imports = d_buffer_create(65536); bool parsed = sh39_platform_imports(console, image, dlls, imports);
    bool kernel_only = parsed && d_buffer_text(dlls) == "kernel32.dll\n";
    sh39_platform_check(checks, "only_documented_kernel32_imported", kernel_only);
    sh39_platform_check(checks, "complete_expected_import_set", parsed && d_buffer_text(imports) == "CloseHandle\nCreateFileW\nExitProcess\nFreeEnvironmentStringsW\nGetCommandLineW\nGetEnvironmentStringsW\nGetLastError\nGetProcessHeap\nGetStdHandle\nHeapAlloc\nHeapFree\nHeapReAlloc\nReadFile\nWideCharToMultiByte\nWriteFile\nMultiByteToWideChar\nGetTickCount64\nGetModuleFileNameW\nGetFileSizeEx\nLoadLibraryExW\nGetProcAddress\nLocalFree\nFreeLibrary\nCreatePipe\nSetHandleInformation\nCreateProcessW\nWaitForSingleObject\nGetExitCodeProcess\nCreateDirectoryW\nSetFilePointerEx\n");
    sh39_platform_check(checks, "no_crt_imports", kernel_only); d_buffer_destroy(dlls); d_buffer_destroy(imports);
    sh39_platform_check(checks, "import_and_iat_directories_present", image.valid && sh39_platform_directory(console, image, 1, true) == 40 && sh39_platform_directory(console, image, 12, true) == 248);
    sh39_platform_check(checks, "active_dir64_base_relocations", sh39_platform_relocations(console, image));
    usize tls_rva = sh39_platform_directory(console, image, 9, false); usize tls = sh39_platform_rva(console, image, tls_rva, 40); usize base = sh39_platform_number(console, image.optional_offset + 24, 8);
    sh39_platform_check(checks, "tls_directory_complete", tls != console.length && sh39_platform_directory(console, image, 9, true) == 40 && sh39_platform_number(console, tls, 8) == base + 24576 && sh39_platform_number(console, tls + 8, 8) == base + 24584 && sh39_platform_number(console, tls + 16, 8) == base + 12296 && sh39_platform_number(console, tls + 24, 8) == 0 && sh39_platform_number(console, tls + 32, 4) == 8 && sh39_platform_number(console, tls + 36, 4) == 0);
    bool unwind = sh39_platform_runtime_unwind(console, image); sh39_platform_check(checks, "two_sorted_runtime_functions", unwind);
    sh39_platform_check(checks, "version_one_unwind_for_entry_and_panic", sh39_platform_runtime_xdata(console, image));
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, console_path); sh39_library_arg(command, "Живий-UTF8-𐍈");
    Sh39Capture run = sh39_capture_create(1048576); ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_capture_destroy_owner(run_owner);
    bool ran = false; if first && image.valid { ran = sh39_platform_command(command, output, 30000, run, observations); } d_buffer_destroy(command);
    sh39_platform_check(checks, "crt_free_executable_runs", ran && run.exit_code == 0);
    sh39_platform_check(checks, "utf16_command_line_decoded_to_utf8", ran && native_contains(d_buffer_text(run.output), "Живий-UTF8-𐍈"));
    sh39_platform_check(checks, "utf8_console_output_observed", ran && native_contains(d_buffer_text(run.output), "OpenC SH-16 CRT-free runtime PASS\n"));
    sh39_platform_check(checks, "heap_backed_file_read_observed", ran && native_contains(d_buffer_text(run.output), "OpenC native file PASS\n"));
    DBuffer proof = sh39_library_read(sh39_library_join(output, "openc-sh16-proof.txt"), 128); sh39_platform_check(checks, "file_write_observed", proof.ok && d_buffer_text(proof) == "OpenC native file PASS\n"); d_buffer_destroy(proof);
    sh39_platform_check(checks, "panic_path_present_and_unwindable", console.ok && native_contains(d_buffer_text(console), "OpenC SH-16 runtime panic\n") && unwind);
    sh39_platform_check(checks, "no_external_assembler_or_linker_recorded", internal);
    sh39_library_hash_input(console_path, 20971520, bindings);
}

unsafe bool sh39_platform_last_rejected(ref DBuffer observations) {
    text array; DBuffer wrapped = d_buffer_create(observations.length + 2); d_put_byte(wrapped, 91); d_put_raw(wrapped, observations.data, observations.length); d_put_byte(wrapped, 93); array = d_buffer_text(wrapped);
    JsonState state = JsonState{cursor = 0, failed = false}; text last = "";
    while !state.failed { text row = sh39_library_next(array, state); if row == "" { break; } last = row; }
    text measurement = sh39_library_raw(last, "measurement"); text code = sh39_library_raw(measurement, "exit_code");
    bool rejected = !state.failed && sh39_library_raw(measurement, "supervision_complete") == "true" && sh39_library_raw(measurement, "guarded_before_execution") == "true" && code != "" && code != "null" && code != "0" && sh39_library_raw(measurement, "timed_out") == "false" && sh39_library_raw(measurement, "memory_limit_exceeded") == "false" && sh39_library_raw(measurement, "output_limit_exceeded") == "false";
    d_buffer_destroy(wrapped); return rejected;
}
