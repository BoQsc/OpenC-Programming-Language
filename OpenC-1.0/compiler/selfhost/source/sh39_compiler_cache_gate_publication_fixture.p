import system.file;
import system.memory;
import system.path;
import system.text;

struct Sh39PublicationFixture { text directory; text project; text edit_path; text old; text replacement; text expected; text edited_expected; }

unsafe bool sh39_cc_fixture_edit(text origin, text filename, text old, text replacement) {
    if !sh39_relative_safe(filename) || old == "" || old == replacement || !sh39_content_gate_path_safe(origin, filename) { return false; }
    DBuffer raw = d_buffer_create(1048576); DBuffer normalized = d_buffer_create(1048576); DBuffer changed = d_buffer_create(2097152);
    bool unique = sh39_content_gate_read(sh39_resources_join(origin, filename), 1048576, raw) && sh39_resources_normalize(raw, normalized) && sh39_cc_replace(d_buffer_text(normalized), old, replacement, changed);
    d_buffer_destroy(raw); d_buffer_destroy(normalized); d_buffer_destroy(changed); return unique;
}

unsafe bool sh39_cc_fixture_array(text array, ref Sh39ContentSet values, bool nonempty) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(array, state, 91) { return false; } usize count = 0;
    while !state.failed {
        project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { state.cursor = state.cursor + 1; break; }
        TextSpan raw = project_json_string(array, state); DBuffer decoded = d_buffer_create(raw.length + 1);
        bool valid = !state.failed && lsp_decode_json_string(array, TextSpan{start = raw.start - 1, length = raw.length + 2}, decoded) && sh39_relative_safe(d_buffer_text(decoded)) && !sh39_content_gate_has(values, d_buffer_text(decoded)) && sh39_content_gate_add(values, d_buffer_text(decoded));
        d_buffer_destroy(decoded); if !valid { return false; } count = count + 1;
        project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { state.cursor = state.cursor + 1; break; } if !project_json_take(array, state, 44) { return false; }
    }
    project_json_skip_space(array, state); return !state.failed && state.cursor == text.byte_length(array) && (!nonempty || count != 0);
}

unsafe bool sh39_cc_fixture_modules(text modules, ref Sh39ContentSet sources) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(modules, state, 123) { return false; } usize count = 0;
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { state.cursor = state.cursor + 1; break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { return false; } project_json_skip_space(modules, state);
        usize start = state.cursor; project_json_skip_value(modules, state); if state.failed || !sh39_cc_fixture_array(project_slice(modules, start, state.cursor - start), sources, true) { return false; }
        count = count + 1; project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { state.cursor = state.cursor + 1; break; } if !project_json_take(modules, state, 44) { return false; }
    }
    project_json_skip_space(modules, state); return !state.failed && state.cursor == text.byte_length(modules) && count != 0;
}

unsafe bool sh39_cc_fixture_schema(text suite, text row, text origin, ref Sh39ContentSet sources, ref Sh39ContentSet inputs, ref Sh39PublicationFixture fixture) {
    bool valid = sh39_json_valid(suite) && sh39_decoded_field(suite, "schema") == "openc.sh27.representative_projects.v1" && sh39_json_field(suite, "version") == "1";
    text categories = sh39_json_field(suite, "categories"); JsonState state = JsonState{cursor = 0, failed = false}; valid = valid && project_json_take(categories, state, 91);
    text[3] expected = {"cold", "warm", "edit"}; usize index = 0;
    while valid && index < 3 { TextSpan category = project_json_string(categories, state); valid = !state.failed && project_slice(categories, category.start, category.length) == expected[index]; if index < 2 { valid = valid && project_json_take(categories, state, 44); } index = index + 1; }
    valid = valid && project_json_take(categories, state, 93); project_json_skip_space(categories, state); valid = valid && state.cursor == text.byte_length(categories);
    text limits = sh39_json_field(suite, "limits"); JsonState limit_state = JsonState{cursor = 0, failed = false}; valid = valid && project_json_take(limits, limit_state, 123);
    while valid {
        project_json_skip_space(limits, limit_state); if byte_at_or_zero(limits, limit_state.cursor) == 125 { break; }
        project_json_string(limits, limit_state); valid = valid && project_json_take(limits, limit_state, 58); project_json_skip_space(limits, limit_state); usize start = limit_state.cursor; project_json_skip_value(limits, limit_state); usize value = 0;
        valid = valid && !limit_state.failed && sh39_cc_number(project_slice(limits, start, limit_state.cursor - start), value) && value > 0;
        project_json_skip_space(limits, limit_state); if byte_at_or_zero(limits, limit_state.cursor) == 125 { break; } valid = valid && project_json_take(limits, limit_state, 44);
    }
    fixture.edit_path = sh39_decoded_field(sh39_json_field(row, "edit"), "path"); fixture.old = sh39_decoded_field(sh39_json_field(row, "edit"), "old"); fixture.replacement = sh39_decoded_field(sh39_json_field(row, "edit"), "new");
    fixture.expected = sh39_decoded_field(row, "expected_stdout_utf8"); fixture.edited_expected = sh39_decoded_field(sh39_json_field(row, "edit"), "expected_stdout_utf8");
    valid = valid && sh39_decoded_field(row, "id") == "medium_audit" && sh39_content_gate_has(sources, fixture.edit_path) && sh39_cc_fixture_edit(origin, fixture.edit_path, fixture.old, fixture.replacement) &&
        byte_at_or_zero(sh39_json_field(row, "expected_stdout_utf8"), 0) == 34 && byte_at_or_zero(sh39_json_field(row, "expected_stderr_utf8"), 0) == 34 &&
        byte_at_or_zero(sh39_json_field(sh39_json_field(row, "edit"), "expected_stdout_utf8"), 0) == 34 && byte_at_or_zero(sh39_json_field(row, "run_arguments"), 0) == 91 &&
        sh39_cc_fixture_array(sh39_json_field(row, "input_files"), inputs, false);
    text comparators = sh39_json_field(row, "comparators"); if comparators == "" { comparators = "{}"; } JsonState comparator_state = JsonState{cursor = 0, failed = false}; valid = valid && project_json_take(comparators, comparator_state, 123);
    usize comparator_count = 0; bool saw_c = false; bool saw_d = false;
    while valid {
        project_json_skip_space(comparators, comparator_state); if byte_at_or_zero(comparators, comparator_state.cursor) == 125 { break; }
        TextSpan key = project_json_string(comparators, comparator_state); text language = project_slice(comparators, key.start, key.length); valid = valid && project_json_take(comparators, comparator_state, 58); project_json_skip_space(comparators, comparator_state);
        usize start = comparator_state.cursor; project_json_skip_value(comparators, comparator_state); text spec = project_slice(comparators, start, comparator_state.cursor - start); text filename = sh39_decoded_field(spec, "source");
        text suffix = ".c"; if language == "d" { suffix = ".d"; }
        valid = valid && (language == "c" || language == "d") && cli_release_has_suffix(filename, suffix) && sh39_cc_fixture_edit(origin, filename, sh39_decoded_field(spec, "edit_old"), sh39_decoded_field(spec, "edit_new"));
        if language == "c" { valid = valid && !saw_c; saw_c = true; } if language == "d" { valid = valid && !saw_d; saw_d = true; } comparator_count = comparator_count + 1;
        project_json_skip_space(comparators, comparator_state); if byte_at_or_zero(comparators, comparator_state.cursor) == 125 { break; } valid = valid && project_json_take(comparators, comparator_state, 44);
    }
    return valid && !state.failed && !limit_state.failed && !comparator_state.failed && (comparator_count == 0 || (comparator_count == 2 && saw_c && saw_d));
}

unsafe bool sh39_cc_publication_fixture(ref Sh39ContentGate gate, ref Sh39PublicationFixture fixture) {
    text suite_path = sh39_resources_join(gate.root, "benchmarks/sh27/representative/SUITE.json"); DBuffer suite = d_buffer_create(2097152); bool valid = sh39_content_gate_read(suite_path, 2097152, suite) && sh39_json_valid(d_buffer_text(suite));
    text rows = sh39_json_field(d_buffer_text(suite), "workloads"); JsonState state = JsonState{cursor = 0, failed = false}; valid = valid && project_json_take(rows, state, 91); usize count = 0; text selected = "";
    while valid {
        project_json_skip_space(rows, state); if byte_at_or_zero(rows, state.cursor) == 93 { break; } usize start = state.cursor; project_json_skip_value(rows, state); text row = project_slice(rows, start, state.cursor - start);
        valid = !state.failed && byte_at_or_zero(row, 0) == 123; if sh39_decoded_field(row, "id") == "medium_audit" { count = count + 1; selected = row; }
        project_json_skip_space(rows, state); if byte_at_or_zero(rows, state.cursor) == 93 { break; } valid = valid && project_json_take(rows, state, 44);
    }
    valid = valid && count == 1; text relative = sh39_decoded_field(selected, "project"); valid = valid && sh39_relative_safe(relative) && sh39_content_gate_path_safe(gate.root, relative);
    text original_project = sh39_resources_join(gate.root, relative); text origin = path.directory(original_project); DBuffer project = d_buffer_create(2097152);
    valid = valid && sh39_content_gate_read(original_project, 2097152, project) && sh39_json_valid(d_buffer_text(project));
    Sh39ContentSet sources = sh39_content_gate_set(); Sh39ContentSet inputs = sh39_content_gate_set(); ptr byte sources_owner = reinterpret(ptr byte, &sources); ptr byte inputs_owner = reinterpret(ptr byte, &inputs); scope sh39_content_gate_set_destroy(sources_owner); scope sh39_content_gate_set_destroy(inputs_owner);
    valid = valid && sh39_cc_fixture_modules(sh39_json_field(d_buffer_text(project), "modules"), sources) && sh39_cc_fixture_schema(d_buffer_text(suite), selected, origin, sources, inputs, fixture);
    status made = sh28_template_create_directory(fixture.directory); valid = valid && made.ok; usize group = 0;
    while valid && group < 2 {
        usize index = 0; usize length = sources.count; if group == 1 { length = inputs.count; }
        while valid && index < length {
            text name = sh39_content_gate_set_at(sources, index); if group == 1 { name = sh39_content_gate_set_at(inputs, index); }
            valid = sh39_content_gate_path_safe(origin, name); if group == 0 { valid = valid && cli_release_has_suffix(name, ".p"); }
            text target = sh39_resources_join(fixture.directory, name); valid = valid && cli_release_ensure_directory(path.directory(target)) && sh39_content_gate_copy(sh39_resources_join(origin, name), target) && cli_release_files_equal(sh39_resources_join(origin, name), target); index = index + 1;
        }
        group = group + 1;
    }
    DBuffer staged = d_buffer_create(2097152); d_put(staged, "{\"modules\":"); d_put(staged, sh39_json_field(d_buffer_text(project), "modules"));
    text[5] fields = {"name", "version", "edition", "profile", "target"}; usize field_index = 0;
    while field_index < 5 { text raw = sh39_json_field(d_buffer_text(project), fields[field_index]); if raw != "" { d_put(staged, ","); cli_json_text(staged, fields[field_index]); d_put(staged, ":"); d_put(staged, raw); } field_index = field_index + 1; }
    d_put(staged, ",\"standard_library_directory\":"); cli_json_text(staged, sh39_resources_join(gate.root, "standard_library")); d_put(staged, ",\"runtime_directory\":"); cli_json_text(staged, sh39_resources_join(gate.root, "runtime"));
    d_put(staged, ",\"output_directory\":"); cli_json_text(staged, sh39_resources_join(fixture.directory, "build")); d_put(staged, "}\n");
    fixture.project = sh39_resources_join(fixture.directory, "openc.project.json"); valid = valid && staged.ok && sh39_content_gate_write(fixture.project, d_buffer_text(staged));
    text[2] names = {"source/report.p", "source/score.p"}; text[2] declarations = {"\nstruct PublicationLayout { i32 value; usize stamp; }\n", "\nstruct PublicationCode { i16 value; i64 wide; }\n"}; field_index = 0;
    while valid && field_index < 2 { text filename = sh39_resources_join(fixture.directory, names[field_index]); DBuffer bytes = d_buffer_create(2097152); valid = sh39_content_gate_read(filename, 1048576, bytes); d_put(bytes, declarations[field_index]); valid = valid && bytes.ok && sh39_content_gate_write(filename, d_buffer_text(bytes)); d_buffer_destroy(bytes); field_index = field_index + 1; }
    sh39_content_gate_assert(gate, valid, "exactly one medium_audit fixture, full selected suite/schema/input/edit/output/comparator/limit validation, all declared inputs copied and named publication types appended");
    d_buffer_destroy(suite); d_buffer_destroy(project); d_buffer_destroy(staged); return valid;
}
