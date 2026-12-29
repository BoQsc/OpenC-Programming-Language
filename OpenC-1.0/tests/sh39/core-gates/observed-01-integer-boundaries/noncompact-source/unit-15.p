import system.memory;
import system.text;

text sh39_platform_abi_name(usize index) {
    text[12] names = {"integer_six", "float_four", "aggregate_pair", "indirect_aggregate", "hidden_aggregate_return", "callback_call", "stack_alignment", "nonvolatile_inner", "nonvolatile_outer", "variadic_float_duplicate", "nonvolatile_vector_inner", "nonvolatile_vector_outer"};
    if index >= 12 { return ""; } return names[index];
}

text sh39_platform_abi_hex(usize index) {
    text[12] code = {"4889c84801d04c01c04c01c848034424284803442430c3", "f20f58c1f20f58c2f20f58c3c3", "4889c84831d0c3", "488b01c3", "4889114889c8c3", "4883ec284889c84889d1ffd04883c428c3", "4889e04883e00fc3", "534889cb4889d84883c0015bc3", "534883ec204889c848bb88776655443322114889d1ffd04889d84883c4205bc3", "66480f7ec84839d00f94c00fb6c0c3", "4883ec28f30f7f74241066480f6ef166480f7ef0f30f6f7424104883c428c3", "4883ec28f30f7f7424104889c84889d148ba78695a4b3c2d1e0f66480f6ef2ffd066480f7ef0f30f6f7424104883c428c3"};
    if index >= 12 { return ""; } return code[index];
}

unsafe usize sh39_platform_abi_export(usize library, text name) { usize address; status found = sh28_platform_symbol(library, name, out address); if !found.ok { return 0; } return address; }

unsafe void sh39_platform_abi_machine(text record, usize library, ref Sh39PlatformChecks checks, ref DBuffer observations) {
    usize[12] addresses = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}; usize index = 0; bool valid = true;
    text machine = sh39_library_raw(record, "machine_code");
    while index < 12 {
        text bytes = sh39_library_field(sh39_library_raw(machine, sh39_platform_abi_name(index)), "bytes");
        DBuffer code = d_buffer_create(256); bool exact = bytes == sh39_platform_abi_hex(index) && sh39_library_unhex(bytes, code);
        if exact { addresses[index] = sh39_library_executable(code); } valid = exact && addresses[index] != 0 && valid;
        d_buffer_destroy(code); index = index + 1;
    }
    sh39_platform_check(checks, "typed_instruction_bytes_match", valid);
    usize[6] arguments = {1, 2, 3, 4, 5, 6}; usize integer_result = 0; usize floating = 0; usize aggregate = 0; usize indirect = 0; usize hidden = 0; usize callback = 0; usize alignment = 0; usize nonvolatile = 0; usize vector = 0; usize variadic = 0;
    usize return_storage = 0; usize[2] pair = {11651590505119483672, 1161981756646125696};
    if valid {
        integer_result = sh28_platform_call(addresses[0], reinterpret(ptr byte, &arguments), 6);
        arguments[0] = addresses[1]; usize float_adapter = sh39_platform_abi_export(library, "sh39_float_adapter");
        if float_adapter != 0 { floating = sh28_platform_call(float_adapter, reinterpret(ptr byte, &arguments), 1); }
        arguments[0] = 1234605616436508552; arguments[1] = 72623859790382856; aggregate = sh28_platform_call(addresses[2], reinterpret(ptr byte, &arguments), 2);
        arguments[0] = sh28_platform_word(reinterpret(ptr byte, &pair)); indirect = sh28_platform_call(addresses[3], reinterpret(ptr byte, &arguments), 1);
        arguments[0] = sh28_platform_word(reinterpret(ptr byte, &return_storage)); arguments[1] = 9833440827789222417; hidden = sh28_platform_call(addresses[4], reinterpret(ptr byte, &arguments), 2);
        DBuffer plus_code = d_buffer_create(16); sh39_library_unhex("488d4101c3", plus_code); usize plus = sh39_library_executable(plus_code); d_buffer_destroy(plus_code);
        if plus != 0 { arguments[0] = plus; arguments[1] = 41; callback = sh28_platform_call(addresses[5], reinterpret(ptr byte, &arguments), 2); sh39_library_virtual_release(plus); }
        arguments[0] = addresses[6]; arguments[1] = 0; alignment = sh28_platform_call(addresses[5], reinterpret(ptr byte, &arguments), 2);
        arguments[0] = addresses[7]; arguments[1] = 99; nonvolatile = sh28_platform_call(addresses[8], reinterpret(ptr byte, &arguments), 2);
        arguments[0] = addresses[10]; arguments[1] = 77; vector = sh28_platform_call(addresses[11], reinterpret(ptr byte, &arguments), 2);
        arguments[0] = addresses[9]; usize variadic_adapter = sh39_platform_abi_export(library, "sh15_call_variadic");
        if variadic_adapter != 0 { variadic = sh28_platform_call(variadic_adapter, reinterpret(ptr byte, &arguments), 1); }
    }
    sh39_platform_check(checks, "integer_register_and_stack_arguments_execute", valid && integer_result == 21);
    sh39_platform_check(checks, "positional_xmm_arguments_execute", valid && floating == 1);
    sh39_platform_check(checks, "direct_eight_byte_aggregates_execute", valid && aggregate == (cast(usize, 1234605616436508552) ^ cast(usize, 72623859790382856)));
    sh39_platform_check(checks, "indirect_aggregate_pointer_executes", valid && indirect == pair[0]);
    sh39_platform_check(checks, "hidden_aggregate_return_pointer_executes", valid && hidden == sh28_platform_word(reinterpret(ptr byte, &return_storage)) && return_storage == 9833440827789222417);
    sh39_platform_check(checks, "callback_and_function_pointer_execute", valid && callback == 42);
    sh39_platform_check(checks, "callback_stack_alignment_executes", valid && alignment == 8);
    sh39_platform_check(checks, "nonvolatile_rbx_preserved_across_nested_call", valid && nonvolatile == 1234605616436508552);
    sh39_platform_check(checks, "nonvolatile_xmm6_preserved_across_nested_call", valid && vector == 1089357896855742840);
    sh39_platform_check(checks, "variadic_float_is_duplicated_to_integer_register", valid && variadic == 1);
    bool added = false; bool matched = false; bool deleted = false; usize registered = 0;
    DBuffer registered_code = d_buffer_create(128); sh39_library_unhex(sh39_platform_abi_hex(5), registered_code); usize code_size = registered_code.length; usize xdata_offset = (registered_code.length + 3) & ~cast(usize, 3);
    while registered_code.length < xdata_offset { d_put_byte(registered_code, 0); } sh39_library_unhex("0104010004420000", registered_code);
    if valid && sh39_library_field(sh39_library_raw(record, "unwind"), "callback_xdata") == "0104010004420000" { registered = sh39_library_executable(registered_code); } d_buffer_destroy(registered_code);
    u32[3] function = {0, cast(u32, code_size), cast(u32, xdata_offset)}; usize returned = 0; usize[3] call = {sh28_platform_word(reinterpret(ptr byte, &function)), 1, registered};
    if registered != 0 {
        status result = sh39_host_call("RtlAddFunctionTable", reinterpret(ptr byte, &call), 3, returned); added = result.ok && returned != 0;
        if added {
            usize ntdll; status opened = sh28_platform_library_open("ntdll.dll", out ntdll);
            if opened.ok {
                usize lookup = sh39_platform_abi_export(ntdll, "RtlLookupFunctionEntry"); usize image_base = 0;
                call[0] = registered + 8; call[1] = sh28_platform_word(reinterpret(ptr byte, &image_base)); call[2] = 0;
                if lookup != 0 { usize found = sh28_platform_call(lookup, reinterpret(ptr byte, &call), 3); if found != 0 { ptr byte row = sh28_platform_pointer(found); matched = sh39_host_number(row, 0, 4) == 0 && sh39_host_number(row, 4, 4) == code_size && sh39_host_number(row, 8, 4) == xdata_offset && image_base == registered; } }
                sh28_platform_library_close(ntdll);
            }
            call[0] = sh28_platform_word(reinterpret(ptr byte, &function)); status removed = sh39_host_call("RtlDeleteFunctionTable", reinterpret(ptr byte, &call), 1, returned); deleted = removed.ok && returned != 0;
        }
        if !added || deleted { sh39_library_virtual_release(registered); }
    }
    sh39_platform_check(checks, "nonleaf_unwind_record_registers_and_resolves", added && matched && deleted);
    if observations.length != 0 { d_put_byte(observations, 44); } d_put(observations, "{\"integer_six_result\":"); d_put_usize(observations, integer_result); d_put(observations, ",\"float_result_equals_11_5\":"); native_put_bool(observations, floating == 1); d_put(observations, ",\"callback_result\":"); d_put_usize(observations, callback); d_put(observations, ",\"callback_entry_rsp_mod_16\":"); d_put_usize(observations, alignment); d_put(observations, ",\"rbx\":"); d_put_usize(observations, nonvolatile); d_put(observations, ",\"xmm6\":"); d_put_usize(observations, vector); d_put(observations, ",\"unwind_added\":"); native_put_bool(observations, added); d_put(observations, ",\"unwind_lookup_matches\":"); native_put_bool(observations, matched); d_put(observations, ",\"unwind_deleted\":"); native_put_bool(observations, deleted); d_put_byte(observations, 125);
    index = 0; while index < 12 { sh39_library_virtual_release(addresses[index]); index = index + 1; }
}

unsafe void sh39_platform_abi(text compiler, text root, text output, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    text first_path = sh39_library_join(output, "substrate-a.json"); text second_path = sh39_library_join(output, "substrate-b.json");
    bool first = sh39_platform_invoke(compiler, "--windows-x64-substrate", first_path, "", "", "", output, 30000, observations);
    bool second = sh39_platform_invoke(compiler, "--windows-x64-substrate", second_path, "", "", "", output, 30000, observations);
    DBuffer document = sh39_library_read(first_path, 131072); ptr byte document_owner = reinterpret(ptr byte, &document); scope d_buffer_destroy_owner(document_owner); text record = d_buffer_text(document);
    sh39_platform_check(checks, "substrate_reports_pass", first && second && document.ok && sh39_library_field(record, "schema") == "openc.windows_x64_substrate.v1" && sh39_library_field(record, "status") == "PASS");
    sh39_platform_check(checks, "llp64_data_model_complete", sh39_platform_json_equal(sh39_library_raw(record, "data_model"), "{\"name\":\"LLP64\",\"pointer_bits\":64,\"usize_bits\":64,\"c_int_bits\":32,\"c_long_bits\":32,\"c_long_long_bits\":64,\"wchar_bits\":16}", 0));
    text classification = sh39_library_raw(record, "classification"); text mixed = sh39_library_raw(classification, "mixed_arguments"); JsonState state = JsonState{cursor = 0, failed = false};
    text[5] kinds = {"integer_register", "vector_register", "integer_register", "vector_register", "stack"}; text[5] registers = {"rcx", "xmm1", "r8", "xmm3", "none"}; bool mixed_ok = true; usize index = 0;
    while index < 5 { text item = sh39_library_next(mixed, state); mixed_ok = mixed_ok && item != "" && sh39_library_field(item, "kind") == kinds[index] && sh39_library_field(item, "register") == registers[index] && sh39_json_integer(item, "stack_offset") == index * 8 && sh39_library_raw(item, "indirect") == sh39_platform_bool(index == 2) && sh39_library_raw(item, "duplicate_float_to_integer") == sh39_platform_bool(index == 3); index = index + 1; }
    mixed_ok = sh39_library_next(mixed, state) == "" && !state.failed && mixed_ok; sh39_platform_check(checks, "mixed_argument_classification_matches", mixed_ok);
    sh39_platform_check(checks, "hidden_return_shifts_first_argument", sh39_platform_json_equal(sh39_library_raw(classification, "hidden_aggregate_return"), "{\"kind\":\"hidden_return\",\"register\":\"rcx\",\"shifts_arguments\":true}", 0) && sh39_library_field(sh39_library_raw(classification, "first_argument_after_hidden_return"), "register") == "rdx");
    text relocations = sh39_library_raw(record, "relocations");
    sh39_platform_check(checks, "relative32_relocation_matches", sh39_platform_json_equal(sh39_library_raw(relocations, "relative32"), "{\"symbol\":7,\"offset\":1,\"width\":4,\"addend\":-4,\"unresolved_bytes\":\"e800000000c3\",\"resolved_target_offset\":16,\"resolved_bytes\":\"e80b000000c3\",\"backward_resolved_bytes\":\"e8fbffffffc3\"}", 0));
    sh39_platform_check(checks, "absolute64_relocation_matches", sh39_platform_json_equal(sh39_library_raw(relocations, "absolute64"), "{\"symbol\":11,\"offset\":2,\"width\":8,\"addend\":0,\"unresolved_bytes\":\"48b80000000000000000c3\",\"resolved_value\":\"0x1122334455667788\",\"resolved_bytes\":\"48b88877665544332211c3\"}", 0));
    text unwind = sh39_library_raw(record, "unwind"); sh39_platform_check(checks, "version_one_unwind_bytes_match", sh39_library_field(unwind, "callback_xdata") == "0104010004420000" && sh39_library_field(unwind, "inner_xdata") == "0101010001300000" && sh39_library_field(unwind, "outer_xdata") == "0105020005320130" && sh39_library_field(unwind, "vector_xdata") == "010a03000a68010004420000" && sh39_library_field(unwind, "runtime_function_bytes") == "000000001100000020000000" && sh39_library_raw(unwind, "runtime_functions_sorted") == "true");
    text layouts = sh39_library_raw(record, "layouts"); sh39_platform_check(checks, "structure_union_explicit_and_bitfield_layouts_present", sh39_json_integer(sh39_library_raw(layouts, "structure"), "size") == 24 && sh39_json_integer(sh39_library_raw(layouts, "union"), "size") == 8 && sh39_json_integer(sh39_library_raw(layouts, "explicit"), "size") == 8 && sh39_json_integer(sh39_library_raw(layouts, "bitfields"), "size") == 4);
    text dependencies = sh39_library_raw(record, "dependencies"); sh39_platform_check(checks, "substrate_has_no_c_header_assembler_or_linker_dependency", sh39_library_raw(dependencies, "c_headers_required_by_substrate") == "false" && sh39_library_raw(dependencies, "external_assembler_required") == "false" && sh39_library_raw(dependencies, "external_linker_required") == "false");
    text target_path = "compiler/targets/windows-x86_64.json"; bool bound = sh39_platform_bind(root, target_path, bindings); DBuffer target = sh39_library_read(sh39_library_join(root, target_path), 131072); text target_record = d_buffer_text(target); text abi = sh39_library_raw(target_record, "abi_contract");
    sh39_platform_check(checks, "target_record_encodes_microsoft_x64_abi", bound && target.ok && sh39_library_field(target_record, "name") == "windows-x86_64" && sh39_library_field(target_record, "abi") == "win64" && sh39_library_field(abi, "schema") == "openc.windows_x64_abi.v1" && sh39_library_field(sh39_library_raw(abi, "data_model"), "name") == "LLP64" && sh39_json_integer(sh39_library_raw(abi, "arguments"), "shadow_space_bytes") == 32 && sh39_json_integer(sh39_library_raw(abi, "stack"), "body_alignment_bytes") == 16 && sh39_json_integer(sh39_library_raw(abi, "unwind"), "version") == 1); d_buffer_destroy(target);
    sh39_platform_check(checks, "deterministic_report_bytes", sh39_platform_equal_files(first_path, second_path, 131072));
    text tcc = sh39_library_join(root, "third_party/tinycc-win64/tcc.exe"); text comparison = "tests/sh39/platform-gates/abi-comparison.c"; text library_path = sh39_library_join(output, "abi-comparison.dll");
    bool inputs = sh39_library_hash_input(tcc, 20971520, bindings) && sh39_platform_bind(root, comparison, bindings);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, tcc); d_put(command, " -shared -o"); sh39_library_arg(command, library_path); sh39_library_arg(command, sh39_library_join(root, comparison));
    Sh39Capture build = sh39_capture_create(1048576); ptr byte build_owner = reinterpret(ptr byte, &build); scope sh39_capture_destroy_owner(build_owner);
    bool built = inputs && sh39_platform_command(command, output, 30000, build, observations) && build.exit_code == 0; d_buffer_destroy(command);
    usize library = 0; if built { usize handle; status opened = sh28_platform_library_open(library_path, out handle); if opened.ok { library = handle; } }
    usize layout = sh39_platform_abi_export(library, "sh15_layout_value"); usize bitfield = sh39_platform_abi_export(library, "sh15_bitfield_value");
    usize[9] expected = {8, 4, 24, 8, 16, 8, 8, 4, 4}; bool layout_ok = library != 0 && layout != 0; index = 0;
    while layout_ok && index < 9 { usize[1] argument = {index}; if sh28_platform_call(layout, reinterpret(ptr byte, &argument), 1) != expected[index] { layout_ok = false; } index = index + 1; }
    usize bits = 0; if library != 0 && bitfield != 0 { bits = sh28_platform_call(bitfield, null, 0); }
    sh39_platform_check(checks, "tinycc_layout_oracle_matches", layout_ok); sh39_platform_check(checks, "tinycc_bitfield_oracle_matches", library != 0 && bitfield != 0 && bits == 87437);
    sh39_platform_abi_machine(record, library, checks, observations); if library != 0 { sh28_platform_library_close(library); }
    sh39_platform_check(checks, "comparison_dll_bound", built && sh39_library_hash_input(library_path, 20971520, bindings));
    sh39_library_hash_input(first_path, 131072, bindings);
}
