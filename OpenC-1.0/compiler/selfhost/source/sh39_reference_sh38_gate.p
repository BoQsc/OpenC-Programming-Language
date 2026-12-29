import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

// Retained SH38 scaffold contracts. These are unit observations, never a
// compiler, networking or milestone qualification certificate.
unsafe bool sh39_contract38_case(ref Sh39ReferenceGate gate, text name, bool passed) {
    return sh39_gate_case(gate, text.concat("contract38:", name), passed);
}

unsafe text sh39_contract38_get(ref Sh39ReferenceJson document, usize object, text name) {
    usize node = sh39_jfield(document, object, name);
    if node >= document.nodes.length || !sh39_jkind(document, node, 3) { return ""; }
    return sh39_jstr(document, node);
}

unsafe bool sh39_contract38_has(ref Sh39ReferenceJson document, usize array, text value) {
    usize index = 0;
    while index < sh39_jcount(document, array) {
        if sh39_jstr(document, sh39_jat(document, array, index)) == value { return true; }
        index = index + 1;
    }
    return false;
}

unsafe bool sh39_contract38_unique(ref Sh39ReferenceJson document, usize array, text field) {
    Sh39ReferenceGateNames seen = sh39_gate_names_create();
    bool ok = document.ok && sh39_jkind(document, array, 2); usize index = 0;
    while ok && index < sh39_jcount(document, array) {
        usize entry = sh39_jat(document, array, index); text value = "";
        if field == "" { value = sh39_jstr(document, entry); } else { value = sh39_jget(document, entry, field); }
        ok = value != "" && sh39_gate_name_find(seen, value) == seen.records.length && sh39_gate_name_add(seen, value);
        index = index + 1;
    }
    sh39_gate_names_destroy(seen); return ok;
}

unsafe bool sh39_contract38_equal(ref Sh39ReferenceJson document, usize first, usize second) {
    DBuffer a = d_buffer_create(4194304); DBuffer b = d_buffer_create(4194304);
    sh39_jemit(document, first, a, false, true, 0); sh39_jemit(document, second, b, false, true, 0);
    bool ok = document.ok && sh39_gate_bytes_equal(a, b);
    d_buffer_destroy(a); d_buffer_destroy(b); return ok;
}

unsafe usize sh39_contract38_group(ref Sh39ReferenceJson contract, text name) {
    usize groups = sh39_jfield(contract, 0, "new_groups"); usize index = 0;
    while index < sh39_jcount(contract, groups) {
        usize group = sh39_jat(contract, groups, index);
        if sh39_jget(contract, group, "name") == name { return group; }
        index = index + 1;
    }
    return contract.nodes.length;
}

unsafe Sh39ReferenceJson sh39_contract38_read(ref Sh39ReferenceGate gate, text relative) {
    bool bound = sh39_gate_bind(gate, relative);
    DBuffer bytes = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(bytes)); document.ok = document.ok && bound && bytes.ok;
    d_buffer_destroy(bytes); return document;
}

unsafe bool sh39_contract38_source(ref Sh39ReferenceGate gate, text relative, text needle) {
    bool bound = sh39_gate_bind(gate, relative);
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304);
    bool ok = bound && raw.ok && native_contains(d_buffer_text(raw), needle); d_buffer_destroy(raw); return ok;
}

unsafe bool sh39_contract38_before(ref Sh39ReferenceGate gate, text relative, text first, text second) {
    bool bound = sh39_gate_bind(gate, relative);
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304);
    usize a = native_find(d_buffer_text(raw), first); usize b = native_find(d_buffer_text(raw), second);
    bool ok = bound && raw.ok && a < b && b < raw.length; d_buffer_destroy(raw); return ok;
}

unsafe usize sh39_contract38_fixture(ref Sh39ReferenceJson fixtures, text id) {
    usize cases = sh39_jfield(fixtures, 0, "cases"); usize index = 0;
    while index < sh39_jcount(fixtures, cases) {
        usize row = sh39_jat(fixtures, cases, index);
        if sh39_jget(fixtures, row, "id") == id { return row; }
        index = index + 1;
    }
    return fixtures.nodes.length;
}

unsafe usize sh39_contract38_modes(ref Sh39ReferenceJson fixtures, usize row) {
    if sh39_contract38_get(fixtures, row, "scope") == "core" { return 1; }
    usize modes = sh39_jfield(fixtures, row, "modes");
    if modes < fixtures.nodes.length { return sh39_jcount(fixtures, modes); }
    return 3;
}

unsafe text sh39_contract38_mode(ref Sh39ReferenceJson fixtures, usize row, usize index) {
    if sh39_contract38_get(fixtures, row, "scope") == "core" { return "core"; }
    usize modes = sh39_jfield(fixtures, row, "modes");
    if modes < fixtures.nodes.length { return sh39_jstr(fixtures, sh39_jat(fixtures, modes, index)); }
    if index == 0 { return "eval"; } if index == 1 { return "script"; } return "native-script";
}

unsafe bool sh39_contract38_fixture_valid(ref Sh39ReferenceJson document) {
    if !document.ok || sh39_jget(document, 0, "schema") != "openc.sh38.scripting_fixtures.v1" { return false; }
    Sh39ReferenceGateNames ids = sh39_gate_names_create(); bool ok = true; usize collection = 0;
    while ok && collection < 2 {
        text name = "cases"; if collection == 1 { name = "sessions"; }
        usize rows = sh39_jfield(document, 0, name); usize index = 0;
        ok = sh39_jkind(document, rows, 2) && sh39_jcount(document, rows) > 0;
        while ok && index < sh39_jcount(document, rows) {
            usize row = sh39_jat(document, rows, index); text id = sh39_jget(document, row, "id");
            text kind = sh39_contract38_get(document, row, "kind"); text target = sh39_contract38_get(document, row, "scope");
            ok = sh39_scripting_identity(id) && sh39_gate_name_find(ids, id) == ids.records.length && sh39_gate_name_add(ids, id) &&
                sh39_jkind(document, sh39_jfield(document, row, "stdout"), 3) &&
                (kind == "" || kind == "success" || kind == "compile-error" || kind == "runtime-error") &&
                (target == "" || target == "script" || target == "core");
            usize modes = sh39_jfield(document, row, "modes");
            if modes < document.nodes.length {
                ok = ok && (sh39_jfield(document, row, "module_overrides") < document.nodes.length || sh39_jraw(document, sh39_jfield(document, row, "legacy_builtin_providers")) == "true") &&
                    sh39_jcount(document, modes) == 2 && sh39_jstr(document, sh39_jat(document, modes, 0)) == "script" && sh39_jstr(document, sh39_jat(document, modes, 1)) == "native-script";
            }
            usize overrides = sh39_jfield(document, row, "module_overrides"); usize member = 0;
            while ok && member < sh39_jcount(document, overrides) {
                usize key = sh39_jat(document, overrides, member);
                ok = sh39_jstr(document, key) == "system.script" && sh39_jkind(document, key + 1, 3) && sh39_jstr(document, key + 1) != "";
                member = member + 1;
            }
            if sh39_jfield(document, row, "sdk_copy_suffix") < document.nodes.length { ok = ok && sh39_jget(document, overrides, "system.script") == "@sdk-copy"; }
            if collection == 0 {
                DBuffer source = d_buffer_create(2097152); DBuffer expected = d_buffer_create(2097152);
                ok = ok && sh39_scripting_source(sh39_jraw(document, row), source, expected);
                usize call = sh39_jfield(document, row, "native_callsite");
                if call < document.nodes.length { ok = ok && kind == "runtime-error" && sh39_jkind(document, call, 3) && sh39_jstr(document, call) != "" && native_contains(d_buffer_text(source), sh39_jstr(document, call)); }
                d_buffer_destroy(source); d_buffer_destroy(expected);
            } else { ok = ok && sh39_jkind(document, sh39_jfield(document, row, "stdin"), 3); }
            usize field = 0;
            while ok && field < 3 {
                text field_name = "files_before"; if field == 1 { field_name = "files_after"; } if field == 2 { field_name = "files_absent"; }
                usize paths = sh39_jfield(document, row, field_name); usize path_index = 0;
                while ok && path_index < sh39_jcount(document, paths) { ok = sh39_relative_safe(sh39_jstr(document, sh39_jat(document, paths, path_index))); path_index = path_index + 1; }
                field = field + 1;
            }
            index = index + 1;
        }
        collection = collection + 1;
    }
    sh39_gate_names_destroy(ids); return ok;
}

unsafe bool sh39_contract38_replace(ref Sh39ReferenceJson source, usize node, text value, ref DBuffer output) {
    if !source.ok || node >= source.nodes.length { return false; }
    usize start = read_record_field(source.data, node, 1); usize length = read_record_field(source.data, node, 2);
    d_put_slice(output, d_buffer_text(source.source), 0, start); d_put(output, value);
    d_put_slice(output, d_buffer_text(source.source), start + length, source.source.length - start - length); return output.ok;
}

unsafe bool sh39_contract38_rejected_fixture(ref Sh39ReferenceJson source, usize node, text value) {
    DBuffer changed = d_buffer_create(4194304); bool ok = sh39_contract38_replace(source, node, value, changed);
    Sh39ReferenceJson invalid = sh39_jcreate(d_buffer_text(changed)); ok = ok && invalid.ok && !sh39_contract38_fixture_valid(invalid);
    sh39_jdestroy(invalid); d_buffer_destroy(changed); return ok;
}

unsafe void sh39_contract38_proposal(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson contract) {
    Sh39ReferenceJson metadata = sh39_contract38_read(gate, "proposals/0002-friendly-scripting/metadata.json");
    Sh39ReferenceJson rules = sh39_contract38_read(gate, "proposals/0002-friendly-scripting/rule_patch.json");
    text state = sh39_jget(metadata, 0, "implementation_state"); text status_value = sh39_jget(metadata, 0, "status"); text evidence = sh39_jget(metadata, 0, "evidence_state");
    bool honest = metadata.ok && rules.ok && (status_value == "draft" || status_value == "experimental" || status_value == "accepted") &&
        (state == "implementation-in-progress" || state == "integrated-pending-qualification" || state == "integrated") &&
        (evidence == "AUTHORED_NOT_QUALIFIED" || evidence == "INTEGRATED_NOT_QUALIFIED") && sh39_jraw(metadata, sh39_jfield(metadata, 0, "qualified")) == "false";
    if state == "integrated-pending-qualification" || state == "integrated" { honest = honest && status_value == "accepted" && evidence == "INTEGRATED_NOT_QUALIFIED"; }
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0}; DBuffer template_names = d_buffer_create(65536);
    bool inventory = sh39_directory_api(api) && sh39_register_walk(sh39_reference_path(gate.root, "proposals/TEMPLATE"), "", 0, api, template_names);
    NativeCursor cursor = NativeCursor{value = 0};
    while inventory && cursor.value < template_names.length {
        TextSpan line = native_next_line(d_buffer_text(template_names), cursor); text name = text.from_utf8(template_names.data + line.start, line.length);
        inventory = sh39_links_attributes(sh39_reference_path(sh39_reference_path(gate.root, "proposals/0002-friendly-scripting"), name)) != 4294967295;
    }
    if api.library != 0 { sh28_platform_library_close(api.library); } d_buffer_destroy(template_names);
    usize ids = sh39_jfield(metadata, 0, "rule_ids"); Sh39ReferenceGateNames changed = sh39_gate_names_create(); usize list_index = 0;
    while list_index < 2 {
        text field = "add"; if list_index == 1 { field = "rewrite"; } usize entries = sh39_jfield(rules, 0, field); usize entry_index = 0;
        while entry_index < sh39_jcount(rules, entries) { usize entry = sh39_jat(rules, entries, entry_index); text id = sh39_jget(rules, entry, "id"); if sh39_jkind(rules, entry, 3) { id = sh39_jstr(rules, entry); } honest = sh39_gate_name_add(changed, id) && honest; entry_index = entry_index + 1; }
        list_index = list_index + 1;
    }
    honest = honest && sh39_jcount(metadata, ids) == changed.records.length && sh39_jcount(rules, sh39_jfield(rules, 0, "retire")) == 0;
    usize index = 0; while index < sh39_jcount(metadata, ids) { honest = honest && sh39_gate_name_find(changed, sh39_jstr(metadata, sh39_jat(metadata, ids, index))) < changed.records.length; index = index + 1; }
    sh39_contract38_case(gate, "test_packet_matches_template_and_honest_state", honest && inventory); sh39_gate_names_destroy(changed);
    usize programs = sh39_jfield(contract, 0, "acceptance_programs"); usize native_args = sh39_jfield(contract, 0, "native_script_arguments");
    sh39_contract38_case(gate, "test_fixed_limits_and_canonical_constructor", contract.ok && sh39_jnumber(contract, 0, "hard_limit_bytes") == 12582912 &&
        sh39_jnumber(contract, 0, "compiler_private_bytes") == 268435456 && sh39_jnumber(contract, 0, "compiler_working_set_bytes") == 67108864 &&
        sh39_jget(contract, 0, "canonical_text_constructor") == "text" && sh39_jnumber(contract, 0, "maximum_text_parts") == 256 && sh39_jnumber(contract, 0, "maximum_text_result_bytes") == 1048576 &&
        sh39_jcount(contract, native_args) == 2 && sh39_jstr(contract, sh39_jat(contract, native_args, 0)) == "build" && sh39_jstr(contract, sh39_jat(contract, native_args, 1)) == "--script" &&
        sh39_jget(contract, 0, "script_facade") == "system.script" && sh39_jcount(contract, programs) == 7 && sh39_contract38_unique(contract, programs, ""));
    Sh39ReferenceJson change = sh39_contract38_read(gate, text.concat(sh39_jget(metadata, 0, "change_path"), "/metadata.json"));
    sh39_contract38_case(gate, "test_accepted_packet_keeps_existing_core_authority", metadata.ok && change.ok && sh39_jnumber(metadata, 0, "active_core_rule_count") == 466 &&
        sh39_jnumber(metadata, 0, "core_grammar_production_count") == 174 && sh39_jcount(metadata, sh39_jfield(metadata, 0, "grammar_productions")) == 0 && sh39_jcount(metadata, ids) == 3 &&
        sh39_contract38_has(metadata, ids, "OPENC-LEX-TYPEQUALIFIER-001") && sh39_contract38_has(metadata, ids, "OPENC-CALL-COUNT-001") && sh39_contract38_has(metadata, ids, "OPENC-TEXT-CONVERT-001") &&
        sh39_jget(change, 0, "proposal_id") == sh39_jget(metadata, 0, "id") && sh39_jcount(change, sh39_jfield(change, 0, "added_core_rules")) == 0 &&
        sh39_jcount(change, sh39_jfield(change, 0, "retired_core_rules")) == 0 && sh39_jcount(change, sh39_jfield(change, 0, "added_grammar_productions")) == 0 && sh39_jraw(change, sh39_jfield(change, 0, "qualified")) == "false");
    sh39_jdestroy(change); sh39_jdestroy(metadata); sh39_jdestroy(rules);
    DBuffer facade_raw = sh39_gate_read(sh39_reference_path(gate.root, "standard_library/system.script/source/script.p"), 4194304);
    DBuffer prelude_raw = sh39_gate_read(sh39_reference_path(gate.root, "compiler/selfhost/source/sh38_prelude.p"), 131072);
    Sh39MetadataUnit facade = sh39_unit_create(d_buffer_text(facade_raw)); Sh39ReferenceGateNames exports = sh39_gate_names_create(); Sh39ReferenceGateNames admissions = sh39_gate_names_create();
    bool names_ok = facade_raw.ok && prelude_raw.ok && facade.ok; index = 0;
    while index + 3 < facade.tokens.length {
        if sh39_commands_token(facade, index, "export") && sh39_commands_token(facade, index + 3, "(") {
            names_ok = sh39_gate_name_add(exports, project_slice(d_buffer_text(facade.source), read_record_field(facade.token_data, index + 2, 1), read_record_field(facade.token_data, index + 2, 2))) && names_ok;
        }
        index = index + 1;
    }
    text prelude = d_buffer_text(prelude_raw); usize offset = 0;
    while offset < prelude_raw.length {
        if starts_with_ascii(prelude, offset, "name == \"") { usize start = offset + 9; usize end = start; while end < prelude_raw.length && byte_at_or_zero(prelude, end) != 34 { end = end + 1; } names_ok = sh39_gate_name_add(admissions, project_slice(prelude, start, end - start)) && names_ok; offset = end; }
        offset = offset + 1;
    }
    names_ok = names_ok && exports.records.length == admissions.records.length; index = 0;
    while index < exports.records.length { names_ok = names_ok && sh39_gate_name_find(admissions, sh39_gate_name(exports, index)) < admissions.records.length; index = index + 1; }
    names_ok = names_ok && sh39_gate_bind(gate, "standard_library/system.script/source/script.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh38_prelude.p");
    sh39_contract38_case(gate, "test_lazy_prelude_inventory_matches_facade", names_ok);
    sh39_unit_destroy(facade); d_buffer_destroy(facade_raw); d_buffer_destroy(prelude_raw); sh39_gate_names_destroy(exports); sh39_gate_names_destroy(admissions);
    sh39_contract38_case(gate, "test_prelude_prefix_preserves_retained_symbol_positions", text.byte_length("import system.script;\n") == text.byte_length("                     \n") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh38_script_build.p", "if friendly_prelude { d_put(output, \"import system.script;\\n\"); }") &&
        sh39_contract38_source(gate, "compiler/selfhost/source/sh38_script_build.p", "else { d_put(output, \"                     \\n\"); }"));
}

unsafe bool sh39_reference_sh38_contract_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh38-contract-tests", false);
    sh39_gate_assert(gate, "retained-contract-unit-authority-bound", sh39_gate_bind(gate, "tests/test_sh38_contract.py") &&
        sh39_gate_bind(gate, "tests/sh28_core_differential/test_diagnostic_evidence.py") && sh39_gate_bind(gate, "docs/sh38/test_harness_memory.py"));
    Sh39ReferenceJson contract = sh39_contract38_read(gate, "proposals/0002-friendly-scripting/qualification.json");
    Sh39ReferenceJson fixtures = sh39_contract38_read(gate, "proposals/0002-friendly-scripting/fixtures/scripting.json");
    sh39_contract38_proposal(gate, contract);
    sh39_contract38_fixtures(gate, fixtures);
    sh39_contract38_matrix(gate, contract);
    sh39_contract38_resources(gate, contract);
    sh39_contract38_packaging(gate);
    sh39_contract38_evidence(gate, contract);
    sh39_contract38_diagnostics(gate);
    sh39_contract38_memory(gate);
    usize before_diagnostics = gate.failures;
    cd_retained_diagnostic_suite(gate);
    sh39_contract38_case(gate, "test_retained_diagnostic_unit_suite", gate.failures == before_diagnostics);
    sh39_gate_assert(gate, "all-sixty-four-top-level-and-seventy-seven-nested-contracts-bound", sh39_contract38_authority_inventory(gate));
    bool passed = sh39_gate_finish(gate, sh39_contract38_required_cases(), report);
    sh39_jdestroy(contract); sh39_jdestroy(fixtures); sh39_gate_destroy(gate); return passed;
}
