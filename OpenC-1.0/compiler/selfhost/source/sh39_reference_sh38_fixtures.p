import system.memory;
import system.text;

unsafe usize sh39_contract38_occurrences(text source, text needle) {
    if needle == "" { return 0; }
    usize offset = 0; usize count = 0;
    while offset + text.byte_length(needle) <= text.byte_length(source) {
        if starts_with_ascii(source, offset, needle) { count = count + 1; offset = offset + text.byte_length(needle); }
        else { offset = offset + 1; }
    }
    return count;
}

unsafe bool sh39_contract38_fixture_project(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson fixtures, text id, ref DBuffer project) {
    usize row = sh39_contract38_fixture(fixtures, id);
    text directory = sh39_reference_path(gate.output, id);
    DBuffer filename = d_buffer_create(32768);
    bool created = row < fixtures.nodes.length && cli_release_ensure_directory(directory);
    bool rendered = created && sh39_scripting_project(sh39_jraw(fixtures, row), gate.root, directory, sh39_reference_path(directory, "task.p"), filename);
    if rendered && filename.length != 0 {
        DBuffer bytes = sh39_gate_read(d_buffer_text(filename), 1048576);
        rendered = bytes.ok; d_put_raw(project, bytes.data, bytes.length); d_buffer_destroy(bytes);
    }
    d_buffer_destroy(filename); return rendered && project.ok;
}

unsafe void sh39_contract38_fixtures(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson fixtures) {
    Sh39ReferenceGateNames observations = sh39_gate_names_create();
    usize cases = sh39_jfield(fixtures, 0, "cases"); usize index = 0; bool unique = sh39_contract38_fixture_valid(fixtures);
    while index < sh39_jcount(fixtures, cases) {
        usize row = sh39_jat(fixtures, cases, index); text id = sh39_jget(fixtures, row, "id"); usize mode = 0;
        while mode < sh39_contract38_modes(fixtures, row) {
            text identity = text.concat(text.concat(id, ":"), sh39_contract38_mode(fixtures, row, mode));
            unique = sh39_gate_name_find(observations, identity) == observations.records.length && sh39_gate_name_add(observations, identity) && unique;
            mode = mode + 1;
        }
        index = index + 1;
    }
    text[15] required = {"maximum-parts", "too-many-parts", "text-empty", "maximum-text-result", "text-result-limit", "no-resource-conversion",
        "no-unsafe-pointer-conversion", "unknown-qualified-function", "compile-failure-no-effects", "failure-cleanup",
        "unsupported-f64-foreign-before-effects", "transitive-foreign-before-effects", "input-eof", "input-line-limit", "input-invalid-utf8"};
    index = 0; while index < 15 { unique = sh39_contract38_fixture(fixtures, required[index]) < fixtures.nodes.length && unique; index = index + 1; }
    sh39_contract38_case(gate, "test_cross_mode_inventory_is_complete", unique && observations.records.length != 0);
    sh39_gate_names_destroy(observations);
    bool expected = true; index = 0;
    while index < 2 {
        text id = "maximum-parts"; if index == 1 { id = "too-many-parts"; }
        usize row = sh39_contract38_fixture(fixtures, id); DBuffer source = d_buffer_create(65537); DBuffer output = d_buffer_create(65537);
        bool expanded = sh39_scripting_source(sh39_jraw(fixtures, row), source, output);
        expected = expanded && sh39_contract38_occurrences(d_buffer_text(source), "\"x\"") == 256 + index && expected;
        if index == 0 {
            expected = output.length == 257 && *(output.data + 256) == cast(byte, 10) && expected;
            usize character = 0; while character < 256 { expected = *(output.data + character) == cast(byte, 120) && expected; character = character + 1; }
        }
        d_buffer_destroy(source); d_buffer_destroy(output); index = index + 1;
    }
    DBuffer invalid = d_buffer_create(1048578); DBuffer large = d_buffer_create(1048578);
    usize bad_input = sh39_contract38_fixture(fixtures, "input-invalid-utf8"); usize large_input = sh39_contract38_fixture(fixtures, "input-line-limit");
    expected = sh39_scripting_input(sh39_jraw(fixtures, bad_input), invalid) && invalid.length == 2 && *invalid.data == cast(byte, 255) &&
        *(invalid.data + 1) == cast(byte, 10) && sh39_scripting_input(sh39_jraw(fixtures, large_input), large) && large.length == 65538 && expected;
    sh39_contract38_case(gate, "test_parts_and_input_are_independent_expected_values", expected);
    d_buffer_destroy(invalid); d_buffer_destroy(large);
    text[9] overrides = {"user-print-declaration", "user-declaration-type-check", "override-fixed-functions", "override-custom-arity",
        "override-no-extra-parts", "override-type-check", "override-write-and-fail-ordinary", "override-identical-sdk-trusted", "override-modified-sdk-fixed-signature"};
    bool modes = true; index = 0;
    while index < 9 {
        usize row = sh39_contract38_fixture(fixtures, overrides[index]); usize count = 2; if index < 2 { count = 3; }
        modes = row < fixtures.nodes.length && sh39_contract38_modes(fixtures, row) == count && modes;
        if count == 2 { modes = sh39_contract38_mode(fixtures, row, 0) == "script" && sh39_contract38_mode(fixtures, row, 1) == "native-script" && modes; }
        index = index + 1;
    }
    modes = sh39_contract38_fixture(fixtures, "text-float-negative-zero") < fixtures.nodes.length &&
        sh39_contract38_fixture(fixtures, "text-float-special-values") < fixtures.nodes.length && modes;
    sh39_contract38_case(gate, "test_override_cases_do_not_change_default_contexts", modes);
    DBuffer canonical = d_buffer_create(1048576); bool copies = sh39_scripting_sdk_source(gate.root, canonical);
    copies = sh39_gate_bind(gate, "standard_library/system.script/source/script.p") && copies; index = 0;
    while index < 2 {
        text id = "override-identical-sdk-trusted"; if index == 1 { id = "override-modified-sdk-fixed-signature"; }
        DBuffer project = d_buffer_create(1048576); bool rendered = sh39_contract38_fixture_project(gate, fixtures, id, project);
        text mapping = sh39_json_field(sh39_json_field(d_buffer_text(project), "modules"), "system.script");
        bool selected = mapping == "[\"override-script.p\"]";
        DBuffer actual = sh39_gate_read(sh39_reference_path(sh39_reference_path(gate.output, id), "override-script.p"), 1048576);
        DBuffer required_bytes = d_buffer_create(canonical.length + 2); d_put(required_bytes, d_buffer_text(canonical)); if index == 1 { d_put_byte(required_bytes, 10); }
        copies = rendered && selected && sh39_gate_bytes_equal(actual, required_bytes) && copies;
        d_buffer_destroy(actual); d_buffer_destroy(required_bytes); d_buffer_destroy(project); index = index + 1;
    }
    sh39_contract38_case(gate, "test_sdk_copy_pair_is_byte_identical_then_deliberately_changed", copies); d_buffer_destroy(canonical);
    text[3] legacy = {"legacy-builtin-qualified-io", "legacy-builtin-friendly-unavailable", "legacy-builtin-real-script-override"};
    bool providers = true; index = 0;
    while index < 3 {
        DBuffer project = d_buffer_create(1048576); bool rendered = sh39_contract38_fixture_project(gate, fixtures, legacy[index], project);
        text modules = sh39_json_field(d_buffer_text(project), "modules"); usize module_index = 0;
        while module_index < 6 { providers = sh39_json_field(modules, text.concat("system.", sh39_hosted_module(module_index))) == "[]" && providers; module_index = module_index + 1; }
        bool override_present = sh39_json_field(modules, "system.script") != "";
        providers = rendered && override_present == (index == 2) && providers;
        d_buffer_destroy(project); index = index + 1;
    }
    sh39_contract38_case(gate, "test_legacy_empty_providers_remain_explicit_and_keep_real_override", providers);
    DBuffer minimal = d_buffer_create(1048576);
    bool no_sdk = sh39_contract38_fixture_project(gate, fixtures, "core-float-no-hidden-import", minimal) &&
        sh39_json_field(d_buffer_text(minimal), "modules") == "{\"app.main\":[\"task.p\"]}";
    sh39_contract38_case(gate, "test_minimal_core_provider_has_no_sdk_mapping", no_sdk); d_buffer_destroy(minimal);
    usize first = sh39_jat(fixtures, cases, 0);
    DBuffer duplicate = d_buffer_create(4194304); d_put_byte(duplicate, 91); d_put(duplicate, sh39_jraw(fixtures, first)); d_put_byte(duplicate, 44);
    usize entry = 0; while entry < sh39_jcount(fixtures, cases) { if entry != 0 { d_put_byte(duplicate, 44); } d_put(duplicate, sh39_jraw(fixtures, sh39_jat(fixtures, cases, entry))); entry = entry + 1; } d_put_byte(duplicate, 93);
    bool mutations = duplicate.ok && sh39_contract38_rejected_fixture(fixtures, cases, d_buffer_text(duplicate));
    usize kind = sh39_jfield(fixtures, first, "kind");
    if kind < fixtures.nodes.length { mutations = sh39_contract38_rejected_fixture(fixtures, kind, "\"skip\"") && mutations; }
    else {
        DBuffer changed = d_buffer_create(1048576); text original = sh39_jraw(fixtures, first); d_put(changed, "{\"kind\":\"skip\",");
        d_put(changed, project_slice(original, 1, text.byte_length(original) - 1));
        mutations = changed.ok && sh39_contract38_rejected_fixture(fixtures, first, d_buffer_text(changed)) && mutations; d_buffer_destroy(changed);
    }
    sh39_contract38_case(gate, "test_unknown_fixture_modes_or_duplicates_are_rejected", mutations); d_buffer_destroy(duplicate);
    text[7] unsafe_paths = {"../outside", "C:/outside", "/absolute", "dir/../../outside", "dir\\..\\outside", "C:relative", "\\\\server\\share"};
    bool confined = true; index = 0; while index < 7 { confined = !sh39_relative_safe(unsafe_paths[index]) && confined; index = index + 1; }
    sh39_contract38_case(gate, "test_paths_cannot_escape_owned_fixture", confined && sh39_relative_safe("nested/safe.p"));
}
