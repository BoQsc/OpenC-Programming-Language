import system.text;

unsafe void sh39_platform_declarations(ref DBuffer source, ref DBuffer declarations) {
    usize cursor = 0;
    while cursor < source.length {
        usize start = cursor; while cursor < source.length && *(source.data + cursor) != cast(byte, 10) && *(source.data + cursor) != cast(byte, 13) { cursor = cursor + 1; }
        usize end = cursor; while cursor < source.length && (*(source.data + cursor) == cast(byte, 10) || *(source.data + cursor) == cast(byte, 13)) { cursor = cursor + 1; }
        usize first = start; while first < end && (*(source.data + first) == cast(byte, 32) || *(source.data + first) == cast(byte, 9)) { first = first + 1; }
        if first == end || (end - first >= 2 && *(source.data + first) == cast(byte, 47) && *(source.data + first + 1) == cast(byte, 47)) { continue; }
        d_put_raw(declarations, source.data + start, end - start); d_put_byte(declarations, 10);
    }
}

unsafe void sh39_platform_winmd(text compiler, text root, text output, ref Sh39PlatformChecks checks, ref DBuffer observations, ref DBuffer bindings) {
    text pin_path = "compiler/targets/windows-win32-metadata.json"; text contract_path = "compiler/targets/windows-winmd-projection-contract.json"; text generated = sh39_library_join(root, "standard_library/windows.raw/generated");
    DBuffer pin = sh39_library_read(sh39_library_join(root, pin_path), 131072); ptr byte pin_owner = reinterpret(ptr byte, &pin); scope d_buffer_destroy_owner(pin_owner);
    DBuffer contract = sh39_library_read(sh39_library_join(root, contract_path), 131072); ptr byte contract_owner = reinterpret(ptr byte, &contract); scope d_buffer_destroy_owner(contract_owner);
    DBuffer manifest = sh39_library_read(sh39_library_join(generated, "manifest.json"), 131072); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    text document = d_buffer_text(manifest); text pinned = d_buffer_text(pin); text contracted = d_buffer_text(contract);
    bool bound = sh39_platform_bind(root, pin_path, bindings) && sh39_platform_bind(root, contract_path, bindings) && sh39_platform_bind(root, "standard_library/windows.raw/generated/manifest.json", bindings);
    sh39_platform_check(checks, "metadata_contract_inputs_bound", bound);
    sh39_platform_check(checks, "pin_schema", pin.ok && sh39_library_field(pinned, "schema") == "openc.windows_win32_metadata_pin.v1");
    sh39_platform_check(checks, "contract_schema", contract.ok && sh39_library_field(contracted, "schema") == "openc.windows_raw_projection_contract.v1");
    sh39_platform_check(checks, "manifest_schema_and_status", manifest.ok && sh39_library_field(document, "schema") == "openc.windows_raw_projection_manifest.v1" && sh39_library_field(document, "status") == "PASS");
    text metadata = sh39_library_raw(document, "metadata"); text generator = sh39_library_raw(document, "generator");
    sh39_platform_check(checks, "pinned_metadata_identity", sh39_library_field(metadata, "package") == sh39_library_field(pinned, "package") && sh39_library_field(metadata, "version") == sh39_library_field(pinned, "version") && sh39_library_field(metadata, "sha256") == sh39_library_field(pinned, "member_sha256") && sh39_library_raw(metadata, "bytes") == sh39_library_raw(pinned, "member_bytes") && metadata != "");
    sh39_platform_check(checks, "generator_contract_identity", sh39_library_field(generator, "version") == sh39_library_field(contracted, "generator_version") && sh39_library_hash(sh39_library_join(root, contract_path), sh39_library_field(generator, "contract_sha256")) && sh39_library_field(generator, "implementation_language") == "OpenC");
    sh39_platform_check(checks, "real_ecma335_table_counts", sh39_platform_json_equal(sh39_library_raw(document, "table_rows"), "{\"TypeRef\":16516,\"TypeDef\":37311,\"Field\":247642,\"MethodDef\":70707,\"Param\":219381,\"InterfaceImpl\":7960,\"Constant\":156755,\"CustomAttribute\":152119,\"ClassLayout\":1250,\"FieldLayout\":4523,\"ModuleRef\":377,\"ImplMap\":18321,\"NestedClass\":2165}", 0));
    sh39_platform_check(checks, "real_custom_attribute_counts", sh39_platform_json_equal(sh39_library_raw(document, "recognized_attributes"), "{\"Documentation\":59584,\"SupportedArchitecture\":692,\"SupportedOSPlatform\":14877,\"Ansi\":3023,\"Unicode\":2852,\"NativeArrayInfo\":5347,\"Retained\":18,\"RAIIFree\":209,\"FreeWith\":14,\"InvalidHandleValue\":398,\"NativeTypedef\":420,\"NativeBitfield\":2747,\"Constant\":2610,\"FlexibleArray\":903,\"MemorySize\":2582,\"StructSizeField\":464}", 0));
    text format = sh39_library_raw(document, "input_format"); sh39_platform_check(checks, "real_pe_cli_stream_shape", sh39_json_integer(format, "pe_magic") == 267 && sh39_json_integer(format, "metadata_bytes") == 24354248 && sh39_json_integer(format, "tables_stream_bytes") == 10456972 && sh39_json_integer(format, "strings_heap_bytes") == 6665680 && sh39_json_integer(format, "blob_heap_bytes") == 7231468);
    sh39_platform_check(checks, "ordinary_build_does_not_parse_winmd", sh39_library_raw(document, "ordinary_build_parses_winmd") == "false");
    sh39_platform_check(checks, "no_c_header_parser", sh39_library_raw(document, "c_headers_parsed") == "false");
    sh39_platform_check(checks, "no_third_party_metadata_library", sh39_library_raw(document, "third_party_metadata_library_used") == "false");
    text[7] modules = {"foundation", "file", "memory", "process", "thread", "window", "graphics"}; JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(document, "modules");
    DBuffer combined = d_buffer_create(8388608); ptr byte combined_owner = reinterpret(ptr byte, &combined); scope d_buffer_destroy_owner(combined_owner);
    DBuffer project = d_buffer_create(16384); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    d_put(project, "{\"name\":\"sh17-generated-raw-projection\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    bool seven = true; bool hashes = true; bool authored = true; usize index = 0;
    while index < 7 {
        text row = sh39_library_next(rows, state); text filename = text.concat(text.concat("windows.raw.", modules[index]), ".p");
        seven = seven && row != "" && sh39_library_field(row, "name") == modules[index] && sh39_library_field(row, "file") == filename;
        text path = sh39_library_join(generated, filename); DBuffer source = sh39_library_read(path, 8388608);
        hashes = source.ok && sh39_library_hash(path, sh39_library_field(row, "sha256")) && sh39_library_hash_input(path, 8388608, bindings) && hashes;
        if index != 0 { d_put_byte(combined, 10); } d_put_raw(combined, source.data, source.length);
        DBuffer declarations = d_buffer_create(1048576); sh39_platform_declarations(source, declarations);
        text destination = sh39_library_join(output, filename); authored = declarations.ok && declarations.length != 0 && sh39_library_write(destination, declarations) && authored;
        if index != 0 { d_put_byte(project, 44); } sh39_library_json(project, text.concat("windows.raw.", modules[index])); d_put(project, ":["); sh39_library_json(project, destination); d_put_byte(project, 93);
        d_buffer_destroy(declarations); d_buffer_destroy(source); index = index + 1;
    }
    seven = sh39_library_next(rows, state) == "" && !state.failed && seven;
    sh39_platform_check(checks, "seven_raw_modules", seven); sh39_platform_check(checks, "all_generated_hashes_match", seven && hashes && combined.ok);
    text value = d_buffer_text(combined);
    sh39_platform_check(checks, "preserves_dll_and_export", native_contains(value, "43726561746546696c6557") && native_contains(value, "4b45524e454c33322e646c6c"));
    sh39_platform_check(checks, "preserves_documentation", native_contains(value, "446f63756d656e746174696f6e417474726962757465"));
    sh39_platform_check(checks, "preserves_ansi_unicode", native_contains(value, "416e7369417474726962757465") && native_contains(value, "556e69636f6465417474726962757465"));
    sh39_platform_check(checks, "preserves_architecture", native_contains(value, "537570706f72746564417263686974656374757265417474726962757465"));
    sh39_platform_check(checks, "preserves_get_last_error", native_contains(value, "// I|1902|321|3813|43726561746546696c6557"));
    sh39_platform_check(checks, "preserves_array_length", native_contains(value, "4e61746976654172726179496e666f417474726962757465") && native_contains(value, "4d656d6f727953697a65417474726962757465"));
    sh39_platform_check(checks, "preserves_retained_pointer", native_contains(value, "52657461696e6564417474726962757465"));
    sh39_platform_check(checks, "preserves_typed_handle_cleanup", native_contains(value, "5241494946726565417474726962757465") && native_contains(value, "496e76616c696448616e646c6556616c7565417474726962757465"));
    sh39_platform_check(checks, "preserves_bitfield_and_layout", native_contains(value, "4e61746976654269746669656c64417474726962757465") && native_contains(value, "// L|") && native_contains(value, "// O|"));
    sh39_platform_check(checks, "preserves_constants_and_unions", native_contains(value, "// C|") && native_contains(value, "// F|"));
    sh39_platform_check(checks, "preserves_parameters_and_signatures", native_contains(value, "// P|") && native_contains(value, "// M|"));
    text[5] reader = {"winmd_types.p", "winmd_reader.p", "winmd_sha256.p", "winmd_metadata.p", "winmd_projection.p"}; bool reader_authored = true; index = 0;
    while index < 5 { reader_authored = sh39_platform_bind(root, text.concat("compiler/selfhost/source/", reader[index]), bindings) && reader_authored; index = index + 1; }
    sh39_platform_check(checks, "reader_authored_in_openc", reader_authored);
    d_put(project, "},\"standard_library_directory\":"); sh39_library_json(project, sh39_library_join(root, "standard_library")); d_put(project, ",\"runtime_directory\":"); sh39_library_json(project, sh39_library_join(root, "runtime")); d_put(project, "}");
    text project_path = sh39_library_join(output, "openc.project.json"); bool written = authored && project.ok && sh39_library_write(project_path, project);
    bool checked = false; if written { checked = sh39_platform_invoke(compiler, "check", text.concat("--project=", project_path), "", "", "", output, 120000, observations); }
    sh39_platform_check(checks, "generated_openc_sources_check", checked);
}
