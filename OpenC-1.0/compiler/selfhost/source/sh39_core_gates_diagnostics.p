import system.text;

text sh39_core_invalid_name(bool arrays, usize index) {
    text[6] array_names = {"too_few", "too_many", "empty", "wrong_type", "literal_range", "copy_extent"}; text[4] binding_names = {"outside_block", "before_declaration", "sibling_block", "other_function_parameter"};
    if arrays && index < 6 { return array_names[index]; } if !arrays && index < 4 { return binding_names[index]; } return "";
}

text sh39_core_invalid_source(bool arrays, usize index) {
    text[6] array_sources = {"i32 main() { i32[3] a = {1, 2}; return 0; }", "i32 main() { i32[1] a = {1, 2}; return 0; }", "i32 main() { i32[1] a = {}; return 0; }", "i32 main() { i32[1] a = {true}; return 0; }", "i32 main() { u8[1] a = {256}; return 0; }", "i32 main() { i32[2] a = {1, 2}; i32[3] b = a; return 0; }"};
    text[4] binding_sources = {"i32 main() { if true { i32 hidden = 7; } return hidden; }", "i32 main() { i32 result = later; i32 later = 7; return result; }", "i32 main() { if true { i32 hidden = 7; } if true { return hidden; } return 0; }", "i32 first(i32 hidden) { return hidden; } i32 main() { return hidden; }"};
    if arrays && index < 6 { return array_sources[index]; } if !arrays && index < 4 { return binding_sources[index]; } return "";
}

unsafe void sh39_core_diagnostics(text compiler, text root, text output, text gate_name, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    bool arrays = gate_name == "array-initializers"; text relative = "tests/sh27_indexed_bindings/openc.project.json"; if arrays { relative = "tests/sh27_array_initializer_operands/openc.project.json"; }
    text project = sh39_library_join(root, relative); bool bound = sh39_platform_project_bind(root, relative, bindings); sh39_platform_check(checks, "complete_original_project_sources_bound", bound);
    text[2] modes = {"1", "auto"}; bool valid = bound; text first_binary = ""; usize mode = 0;
    while mode < 2 {
        text binary = sh39_library_join(output, text.concat(text.concat("valid-", modes[mode]), ".exe")); if mode == 0 { first_binary = binary; }
        Sh39Capture checked = sh39_capture_create(2097152); Sh39Capture build = sh39_capture_create(2097152); Sh39Capture run = sh39_capture_create(2097152);
        bool check_ok = sh39_core_check_project(compiler, project, root, checked, observations); bool built = sh39_core_artifact(compiler, project, binary, modes[mode], "exe", "", root, 60000, 268435456, 134217728, build, observations);
        bool ran = false; if built && build.exit_code == 0 { ran = sh39_core_execute(binary, output, 60000, 268435456, 134217728, 2097152, run, observations); }
        text expected = "indexed-bindings-ok\n"; if arrays { expected = "112123\n"; }
        bool okay = bound && check_ok && checked.exit_code == 0 && built && build.exit_code == 0 && ran && run.exit_code == 0 && d_buffer_text(run.output) == expected && run.errors.length == 0;
        sh39_platform_check(checks, text.concat("valid_mode_", modes[mode]), okay); valid = okay && valid;
        if mode == 1 { sh39_platform_check(checks, "serial_adaptive_binary_exact", sh39_platform_equal_files(first_binary, binary, 33554432)); }
        if built && build.exit_code == 0 { sh39_library_hash_input(binary, 33554432, bindings); }
        sh39_capture_destroy_owner(reinterpret(ptr byte, &checked)); sh39_capture_destroy_owner(reinterpret(ptr byte, &build)); sh39_capture_destroy_owner(reinterpret(ptr byte, &run)); mode = mode + 1;
    }
    sh39_platform_check(checks, "valid_checks_builds_and_runtime_oracles_passed", valid);
    usize count = 4; if arrays { count = 6; } usize index = 0; bool invalid = true;
    while index < count {
        text name = sh39_core_invalid_name(arrays, index); text directory = sh39_library_join(output, name); bool prepared = sh39_library_mkdir(directory) && sh39_library_put_file(sh39_library_join(directory, "main.p"), text.concat(sh39_core_invalid_source(arrays, index), "\n")) && sh39_core_project(directory, name);
        text invalid_project = sh39_library_join(directory, "openc.project.json"); prepared = sh39_library_hash_input(sh39_library_join(directory, "main.p"), 131072, bindings) && sh39_library_hash_input(invalid_project, 131072, bindings) && prepared;
        Sh39Capture check_one = sh39_capture_create(2097152); Sh39Capture check_auto = sh39_capture_create(2097152); Sh39Capture build_one = sh39_capture_create(2097152); Sh39Capture build_auto = sh39_capture_create(2097152);
        bool first_check = prepared && sh39_core_check_project(compiler, invalid_project, root, check_one, observations);
        bool first_build = prepared && sh39_core_artifact(compiler, invalid_project, sh39_library_join(directory, "1.exe"), "1", "exe", "", root, 60000, 268435456, 134217728, build_one, observations);
        bool second_check = prepared && sh39_core_check_project(compiler, invalid_project, root, check_auto, observations);
        bool second_build = prepared && sh39_core_artifact(compiler, invalid_project, sh39_library_join(directory, "auto.exe"), "auto", "exe", "", root, 60000, 268435456, 134217728, build_auto, observations);
        bool semantic_one = native_contains(d_buffer_text(build_one.output), "SEMANTIC_ERROR") || native_contains(d_buffer_text(build_one.errors), "SEMANTIC_ERROR");
        bool semantic_auto = native_contains(d_buffer_text(build_auto.output), "SEMANTIC_ERROR") || native_contains(d_buffer_text(build_auto.errors), "SEMANTIC_ERROR");
        bool rejected = first_check && first_build && second_check && second_build && check_one.exit_code != 0 && check_auto.exit_code != 0 && build_one.exit_code != 0 && build_auto.exit_code != 0 && semantic_one && semantic_auto && sh39_library_attributes(sh39_library_join(directory, "1.exe")) == 4294967295 && sh39_library_attributes(sh39_library_join(directory, "auto.exe")) == 4294967295;
        bool exact = rejected && sh39_core_capture_same(check_one, check_auto) && sh39_core_capture_same(build_one, build_auto);
        sh39_platform_check(checks, text.concat(name, "_rejected_without_artifacts_and_exact_mode_diagnostics"), exact); invalid = exact && invalid;
        sh39_capture_destroy_owner(reinterpret(ptr byte, &check_one)); sh39_capture_destroy_owner(reinterpret(ptr byte, &check_auto)); sh39_capture_destroy_owner(reinterpret(ptr byte, &build_one)); sh39_capture_destroy_owner(reinterpret(ptr byte, &build_auto)); index = index + 1;
    }
    sh39_platform_check(checks, "invalid_cases_rejected_with_exact_mode_diagnostics", invalid);
}
