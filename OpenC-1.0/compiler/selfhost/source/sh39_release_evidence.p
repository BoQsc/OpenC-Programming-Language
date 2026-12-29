import system.memory;
import system.text;

text sh39_release_tool(usize index) {
    if index == 0 { return "openc"; } if index == 1 { return "msvc"; } if index == 2 { return "clang"; } if index == 3 { return "dmd"; } if index == 4 { return "ldc"; } return "";
}

text sh39_release_lane(usize index) {
    if index == 0 { return "small_single_file"; } if index == 1 { return "many_files"; } if index == 2 { return "large_functions"; }
    if index == 3 { return "control_flow"; } if index == 4 { return "startup_file_allocation"; } return "";
}

unsafe bool sh39_release_checks(text document, usize expected, bool only_true) {
    if !sh39_release_object(document, "", expected) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(document, state, 123) { return false; }
    while !state.failed {
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; }
        project_json_string(document, state); if !project_json_take(document, state, 58) { return false; }
        project_json_skip_space(document, state); usize start = state.cursor; if !sh39_json_value(document, state, 1) { return false; }
        text value = sh39_library_slice(document, start, state.cursor - start);
        if value == "false" || (only_true && value != "true") { return false; }
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; } if !project_json_take(document, state, 44) { return false; }
    } return project_json_take(document, state, 125) && !state.failed;
}

unsafe bool sh39_release_samples(text source, usize expected) {
    if sh39_release_array_count(source) != expected { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text sample = sh39_library_next(source, state); if sample == "" { break; }
        if !sh39_release_object(sample, "", 0) || sh39_library_raw(sample, "passed") != "true" { return false; } count = count + 1;
    } return !state.failed && count == expected;
}

unsafe bool sh39_release_comparator_lane(text report, text name, usize samples, ref DBuffer errors) {
    text ratios = sh39_library_raw(sh39_library_raw(report, "ratios"), name);
    text cells = sh39_library_raw(sh39_library_raw(sh39_library_raw(report, "lanes"), name), "compilers");
    if !sh39_release_issue(sh39_release_object(ratios, "\nopenc_to_msvc\nopenc_to_clang\nopenc_to_dmd\nopenc_to_ldc\n", 4), "comparator ratio cells differ", errors) ||
        !sh39_release_issue(sh39_release_object(cells, "\nopenc\nmsvc\nclang\ndmd\nldc\n", 5), "comparator tools differ", errors) { return false; }
    usize index = 0;
    while index < 5 {
        text tool = sh39_release_tool(index); text cell = sh39_library_raw(cells, tool);
        if !sh39_release_issue(sh39_release_object(cell, "", 0) && sh39_release_samples(sh39_library_raw(cell, "samples"), samples), "passing sample count differs", errors) { return false; }
        if index != 0 {
            if !sh39_release_issue(sh39_release_ratio(sh39_library_raw(ratios, text.concat("openc_to_", tool))), "parity ceiling or numeric type differs", errors) { return false; }
        } index = index + 1;
    } return true;
}

unsafe bool sh39_release_comparators(text report, text compiler_hash, text corpus_hash, text names, usize samples, ref DBuffer errors) {
    usize expected = sh39_release_array_count(names);
    if !sh39_release_issue(sh39_release_hex(compiler_hash, 64) && sh39_release_hex(corpus_hash, 64), "expected compiler/corpus hashes invalid", errors) ||
        !sh39_release_issue(expected > 0 && expected <= 1024 && (samples == 20 || samples == 5), "frozen lane/sample contract invalid", errors) ||
        !sh39_release_issue(sh39_release_object(report, "", 0) && sh39_library_field(report, "schema") == "openc.sh27.production_comparators.v1" &&
            sh39_library_field(report, "status") == "PASS_PARITY", "parity report schema or status differs", errors) { return false; }
    text tools = sh39_library_raw(report, "tools"); text openc = sh39_library_raw(tools, "openc"); text corpus = sh39_library_raw(report, "corpus");
    if !sh39_release_issue(sh39_library_field(openc, "sha256") == compiler_hash && sh39_library_field(corpus, "sha256") == corpus_hash, "compiler or corpus identity differs", errors) ||
        !sh39_release_issue(sh39_release_array_count(sh39_library_raw(report, "missing_tools")) == 0, "missing comparator tools", errors) { return false; }
    text checks = sh39_library_raw(report, "checks"); text pins = sh39_library_raw(checks, "version_pin_checks");
    if !sh39_release_issue(sh39_release_checks(checks, 0, false) && sh39_release_object(pins, "\nmsvc\nclang\ndmd\nldc\n", 4) &&
        sh39_release_checks(pins, 4, true), "failed checks or version pins", errors) { return false; }
    DBuffer keys = d_buffer_create(65536); ptr byte owner = reinterpret(ptr byte, &keys); scope d_buffer_destroy_owner(owner); d_put_byte(keys, 10);
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text value = sh39_library_next(names, state); if value == "" { break; } text name = sh39_library_decode(value);
        DBuffer needle = d_buffer_create(text.byte_length(name) + 3); d_put_byte(needle, 10); d_put(needle, name); d_put_byte(needle, 10);
        bool unique = name != "" && needle.ok && !native_contains(d_buffer_text(keys), d_buffer_text(needle));
        d_buffer_destroy(needle); if !unique { return sh39_release_issue(false, "duplicate or invalid lane name", errors); }
        d_put(keys, name); d_put_byte(keys, 10); count = count + 1;
    }
    if state.failed || count != expected || !keys.ok || !sh39_release_object(sh39_library_raw(report, "ratios"), d_buffer_text(keys), expected) ||
        !sh39_release_object(sh39_library_raw(report, "lanes"), "", 0) { return sh39_release_issue(false, "frozen lane inventory differs", errors); }
    JsonState lanes = JsonState{cursor = 0, failed = false};
    while !lanes.failed {
        text value = sh39_library_next(names, lanes); if value == "" { break; }
        if !sh39_release_comparator_lane(report, sh39_library_decode(value), samples, errors) { return false; }
    } return !lanes.failed;
}

text sh39_release_module_report(usize index) {
    if index == 0 { return "native-cache.json"; } if index == 1 { return "native-cache-retry.json"; }
    if index == 2 { return "frontend-publication.json"; } if index == 3 { return "frontend-edges.json"; }
    if index == 4 { return "large-coff.json"; } if index == 5 { return "source-partition-coff.json"; }
    if index == 6 { return "source-partition-cache.json"; } if index == 7 { return "project-batch.json"; }
    if index == 8 { return "strict20.json"; } if index == 9 { return "native-cache-compiler-pairs.json"; }
    if index == 10 { return "native-cache-medium-pairs.json"; } if index == 11 { return "native-release-result.json"; }
    if index == 12 { return "native-release-manifests.json"; } return "";
}

unsafe bool sh39_release_modules(text reports, text compiler_hash, ref DBuffer errors) {
    if !sh39_release_hex(compiler_hash, 64) || !sh39_release_object(reports, "", 13) { return sh39_release_issue(false, "module report inventory invalid", errors); }
    usize index = 0;
    while index < 13 {
        text report = sh39_library_raw(reports, sh39_release_module_report(index)); text digest = sh39_library_raw(report, "compiler_sha256");
        if !sh39_release_issue(sh39_release_object(report, "", 0) && sh39_library_field(report, "status") == "PASS", "module report did not pass", errors) ||
            !sh39_release_issue(digest == "" || digest == "null" || sh39_library_field(report, "compiler_sha256") == compiler_hash, "module compiler differs", errors) { return false; } index = index + 1;
    }
    text stability = sh39_library_raw(reports, "strict20.json");
    text generations = sh39_library_raw(sh39_library_raw(sh39_library_raw(stability, "lanes"), "native_chain"), "samples");
    if !sh39_release_issue(sh39_library_field(sh39_library_raw(stability, "inputs"), "compiler_sha256") == compiler_hash &&
        sh39_release_array_count(generations) == 20 && sh39_release_checks(sh39_library_raw(stability, "checks"), 13, true), "strict twenty-generation proof differs", errors) { return false; }
    text package = sh39_library_raw(reports, "native-release-result.json");
    return sh39_release_issue(sh39_library_field(sh39_library_raw(package, "hashes"), "compiler") == compiler_hash &&
        sh39_release_checks(sh39_library_raw(package, "checks"), 9, true), "native nine-check package proof differs", errors);
}
