import system.text;

unsafe ptr Sh39CDNode cd_load_cases(ref Sh39CD context) {
    text fixtures_root = cd_path(context, context.root, "conformance/fixtures");
    ptr Sh39CDNode manifest = cd_parse(context, cd_read(context, cd_path(context, fixtures_root, "MANIFEST.json")));
    ptr Sh39CDNode fixtures = cd_get(manifest, "fixtures");
    ptr Sh39CDNode lines = cd_split(context, cd_read(context, cd_path(context, fixtures_root, "NATIVE_PLAN.tsv")), 10);
    ptr Sh39CDNode header = cd_split(context, cd_trim(context, cd_text(cd_at(lines, 0))), 9); usize declared = cd_uint(cd_get(manifest, "fixture_count"));
    context.ok = context.ok && declared == 278 && cd_len(fixtures) == declared && cd_len(header) == 3 && cd_text(cd_at(header, 0)) == "openc.native_conformance_plan.v1" &&
        cd_text(cd_at(header, 1)) == "1" && cd_uint(cd_new(context, 2, cd_text(cd_at(header, 2)))) == declared;
    ptr Sh39CDNode cases = cd_arr(context); ptr Sh39CDNode ids = cd_arr(context); usize index = 1;
    while context.ok && index < cd_len(lines) {
        text line = cd_text(cd_at(lines, index)); index = index + 1;
        if text.byte_length(line) != 0 && byte_at_or_zero(line, text.byte_length(line) - 1) == 13 { line = cd_slice(context, line, 0, text.byte_length(line) - 1); }
        if line == "" { continue; }
        ptr Sh39CDNode fields = cd_split(context, line, 9); text name = cd_text(cd_at(fields, 0)); ptr Sh39CDNode fixture = cd_named_record(fixtures, "id", name);
        if cd_len(fields) != 9 || fixture == null || cd_has(ids, name) { context.ok = false; break; }
        cd_push(context, ids, name); ptr Sh39CDNode row = cd_obj(context);
        cd_puts(context, row, "id", name); cd_puts(context, row, "origin", "conformance"); cd_puts(context, row, "kind", cd_text(cd_at(fields, 1)));
        cd_puts(context, row, "expected", cd_text(cd_at(fields, 2))); cd_puts(context, row, "diagnostic_rule", cd_text(cd_at(fields, 3))); cd_set(context, row, "rules", cd_get(fixture, "rules"));
        ptr Sh39CDNode sources = cd_split(context, cd_text(cd_at(fields, 5)), 124); ptr Sh39CDNode paths = cd_arr(context); usize source_index = 0;
        while source_index < cd_len(sources) {
            text source = cd_text(cd_at(sources, source_index)); source_index = source_index + 1;
            if source != "" {
                if sh39_relative_safe(source) { cd_push(context, paths, cd_path(context, fixtures_root, source)); } else { context.ok = false; }
            }
        }
        cd_set(context, row, "sources", paths); text project = cd_text(cd_at(fields, 4));
        if project != "" { context.ok = sh39_relative_safe(project) && context.ok; cd_puts(context, row, "project", cd_path(context, fixtures_root, project)); }
        if cd_text(cd_at(fields, 6)) == "1" { cd_puts(context, row, "expected_stdout", cd_text(cd_at(fields, 7))); }
        cd_puts(context, row, "auxiliary", cd_text(cd_at(fields, 8)));
        text fixture_path = cd_path(context, context.root, cd_join(context, cd_s(fixture, "path"), "/fixture.json"));
        ptr Sh39CDNode details = cd_parse(context, cd_read(context, fixture_path)); text profile = cd_s(cd_get(details, "expected"), "profile"); if profile == "" { profile = "standard"; }
        cd_puts(context, row, "profile", profile); cd_set(context, row, "fixture", cd_artifact(context, fixture_path)); cd_add(context, cases, row);
    }
    context.ok = context.ok && cd_len(cases) == declared;
    text data_root = cd_path(context, context.root, "tests/sh28_core_differential");
    ptr Sh39CDNode extra = cd_parse(context, cd_read(context, cd_path(context, data_root, "cases.json"))); ptr Sh39CDNode programs = cd_get(extra, "programs"); index = 0;
    while context.ok && index < cd_len(programs) {
        ptr Sh39CDNode row = cd_copy(context, cd_at(programs, index)); index = index + 1; text source = cd_s(row, "source");
        context.ok = sh39_relative_safe(source) && !cd_has(ids, cd_s(row, "id")) && context.ok;
        cd_push(context, ids, cd_s(row, "id")); cd_puts(context, row, "origin", "supplement"); cd_puts(context, row, "kind", "runtime"); cd_puts(context, row, "diagnostic_rule", ""); cd_puts(context, row, "profile", "standard");
        if cd_get(row, "rules") == null { cd_set(context, row, "rules", cd_arr(context)); }
        ptr Sh39CDNode paths = cd_arr(context); cd_push(context, paths, cd_path(context, data_root, source)); cd_set(context, row, "sources", paths); cd_add(context, cases, row);
    }
    text hosted_path = cd_path(context, context.root, "tests/sh39/hosted-gates/cases.author.json");
    context.ok = context.ok && sh39_semantic_bound(hosted_path, sh39_hosted_fixture_digest(), 1048576);
    ptr Sh39CDNode hosted = cd_parse(context, cd_read(context, hosted_path)); ptr Sh39CDNode hosted_cases = cd_get(hosted, "cases");
    context.ok = context.ok && cd_s(hosted, "schema") == "openc.sh39.hosted_fixture_inputs.v1" && cd_len(hosted_cases) == 133;
    usize library_index = 0;
    while context.ok && library_index < 19 {
        ptr Sh39CDNode fixture = cd_at(hosted_cases, 113 + library_index); library_index = library_index + 1;
        text name = cd_s(fixture, "name"); if starts_with_ascii(name, 0, "sh37-") { name = cd_slice(context, name, 5, text.byte_length(name) - 5); }
        if name == "invalid-input" || name == "environment" { continue; }
        ptr Sh39CDNode row = cd_obj(context); cd_puts(context, row, "id", cd_join(context, "sh37/", name)); cd_puts(context, row, "origin", "supplement"); cd_puts(context, row, "kind", "runtime");
        cd_puts(context, row, "expected", "accept"); cd_puts(context, row, "profile", "standard"); cd_puts(context, row, "diagnostic_rule", ""); cd_set(context, row, "rules", cd_arr(context));
        text expected_stdout = cd_s(fixture, "stdout"); text stdout_hex = cd_s(fixture, "stdout_hex");
        if stdout_hex != "" { expected_stdout = cd_decode_hex_path(context, stdout_hex); }
        text input = cd_decode_hex_path(context, cd_s(fixture, "input_hex"));
        if name == "line-limit" {
            DBuffer limit_input = d_buffer_create(65538); usize character = 0;
            while character < 65537 { d_put_byte(limit_input, 120); character = character + 1; } d_put_byte(limit_input, 10);
            input = cd_slice(context, d_buffer_text(limit_input), 0, limit_input.length); d_buffer_destroy(limit_input);
        }
        cd_puts(context, row, "expected_stdout", expected_stdout); cd_puts(context, row, "stdin", input); cd_putn(context, row, "return", 0);
        cd_putb(context, row, "required_libraries", true); cd_putb(context, row, "terminates_process", name == "process-exit");
        ptr Sh39CDNode paths = cd_arr(context); cd_push(context, paths, cd_path(context, data_root, cd_join(context, cd_join(context, "sh37_", name), ".p"))); cd_set(context, row, "sources", paths);
        context.ok = !cd_has(ids, cd_s(row, "id")) && context.ok; cd_push(context, ids, cd_s(row, "id")); cd_add(context, cases, row);
    }
    ptr Sh39CDNode policies = cd_parse(context, cd_read(context, cd_path(context, data_root, "policies.json"))); index = 0;
    while context.ok && index < cd_len(cases) {
        ptr Sh39CDNode row = cd_at(cases, index); index = index + 1; text name = cd_s(row, "id");
        cd_putb(context, row, "budget_policy", cd_has(cd_get(policies, "native_timeout_vm_budget"), name));
        cd_putb(context, row, "link_incomplete_fixture", cd_has(cd_get(policies, "link_incomplete_canonical_fixtures"), name));
        ptr Sh39CDNode expected = cd_get(cd_get(policies, "expected_terminating_returns"), name); if expected != null { cd_set(context, row, "return", expected); }
    }
    ptr Sh39CDNode sessions = cd_get(extra, "sessions"); index = 0;
    while index < cd_len(sessions) {
        text name = cd_join(context, "session/", cd_s(cd_at(sessions, index), "id")); index = index + 1;
        context.ok = !cd_has(ids, name) && context.ok; cd_push(context, ids, name);
    }
    ptr Sh39CDNode result = cd_obj(context); cd_set(context, result, "cases", cases); cd_set(context, result, "sessions", sessions); cd_set(context, result, "policies", policies);
    context.ok = context.ok && cd_len(programs) == 48 && cd_len(cases) == 343 && cd_len(sessions) == 16 && cd_len(ids) == 359; return result;
}

unsafe void sh39_cd_case_inventory_checks(ref Sh39ReferenceGate gate) {
    Sh39CD context = cd_context(gate.compiler, gate.root, gate.output);
    ptr Sh39CDNode inventory = cd_load_cases(context); ptr Sh39CDNode cases = cd_get(inventory, "cases");
    text prefix = cd_join(context, cd_path(context, gate.root, ""), "/"); usize index = 0; bool bound = true;
    while context.ok && index < cd_len(cases) {
        ptr Sh39CDNode row = cd_at(cases, index); index = index + 1; ptr Sh39CDNode paths = cd_copy(context, cd_get(row, "sources"));
        if cd_s(row, "project") != "" { cd_push(context, paths, cd_s(row, "project")); }
        if cd_get(row, "fixture") != null { cd_push(context, paths, cd_s(cd_get(row, "fixture"), "path")); }
        usize source_index = 0;
        while source_index < cd_len(paths) {
            text filename = cd_text(cd_at(paths, source_index)); source_index = source_index + 1;
            bool local = starts_with_ascii(filename, 0, prefix);
            if local {
                text relative = cd_slice(context, filename, text.byte_length(prefix), text.byte_length(filename) - text.byte_length(prefix));
                bound = sh39_relative_safe(relative) && sh39_gate_bind(gate, relative) && bound;
            } else { bound = false; }
        }
    }
    sh39_gate_assert(gate, "core-differential-complete-343-program-16-session-inventory", context.ok && bound && cd_len(cases) == 343 && cd_len(cd_get(inventory, "sessions")) == 16);
    cd_destroy(reinterpret(ptr byte, &context));
}
