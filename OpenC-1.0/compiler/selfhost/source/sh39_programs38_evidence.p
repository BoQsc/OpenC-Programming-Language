import system.memory;
import system.text;

unsafe usize sh39_programs38_missing_inputs(text root) {
    usize missing = 0; usize program_index = 0; text[3] names = {"main.p", "openc.project.json", "README.md"};
    while program_index < 7 {
        usize member = 0;
        while member < 3 {
            text filename = sh39_reference_path(sh39_reference_path(root, text.concat("programs/", sh39_programs38_name(program_index))), names[member]);
            usize bytes; status sized = sh39_file_size(filename, out bytes);
            if !sized.ok { missing = missing + 1; } else if bytes == 0 { missing = missing + 1; }
            member = member + 1;
        }
        program_index = program_index + 1;
    }
    return missing;
}

unsafe bool sh39_programs38_source_inventory(text bindings) {
    usize program_index = 0; text[3] names = {"main.p", "openc.project.json", "README.md"};
    while program_index < 7 {
        usize member = 0;
        while member < 3 {
            text wanted = text.concat(text.concat("programs/", sh39_programs38_name(program_index)), text.concat("/", names[member]));
            JsonState state = JsonState{cursor = 0, failed = false}; usize found = 0;
            while !state.failed { text row = sh39_scripting_next(bindings, state); if row == "" { break; } if sh39_qualification_text_field(row, "path", wanted) { found = found + 1; } }
            if state.failed || found != 1 { return false; } member = member + 1;
        }
        program_index = program_index + 1;
    }
    return true;
}

unsafe bool sh39_programs38_case_inventory(text report, bool script) {
    text execution = "native"; if script { execution = "cli-script"; }
    if !sh39_json_valid(report) || !sh39_qualification_text_field(report, "execution", execution) ||
        !sh39_programs38_source_inventory(sh39_json_field(report, "source_bindings")) { return false; }
    usize[7] counts = {0, 0, 0, 0, 0, 0, 0}; bool[7] prepared = {false, false, false, false, false, false, false};
    bool[7] completed = {false, false, false, false, false, false, false};
    Sh39ReferenceGateNames seen = sh39_gate_names_create(); JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(report, "rows"); bool valid = true;
    while valid && !state.failed {
        text row = sh39_scripting_next(rows, state); if row == "" { break; }
        text id = sh39_library_field(row, "id");
        valid = id != "" && sh39_json_field(row, "passed") == "true" && sh39_gate_name_find(seen, id) == seen.records.length && sh39_gate_name_add(seen, id);
        bool retained = sh39_json_field(row, "kind") == "\"retained-case\""; usize program_index = 0; usize matches = 0;
        while program_index < 7 {
            text prefix = text.concat(sh39_programs38_name(program_index), ":");
            if starts_with_ascii(id, 0, prefix) {
                if retained { counts[program_index] = counts[program_index] + 1; matches = matches + 1; }
                if id == text.concat(prefix, "required-preparation") { prepared[program_index] = true; valid = valid && !retained; }
                if id == text.concat(prefix, "complete-program") { completed[program_index] = true; valid = valid && !retained; }
            }
            program_index = program_index + 1;
        }
        if retained && matches != 1 { valid = false; }
    }
    usize index = 0;
    while valid && index < 7 { valid = counts[index] == sh39_programs38_required(index) && prepared[index] && completed[index]; index = index + 1; }
    sh39_gate_names_destroy(seen); return valid && !state.failed;
}

unsafe bool sh39_programs38_inventory_contract() {
    usize mode = 0;
    while mode < 2 {
        DBuffer report = d_buffer_create(65536); d_put(report, "{\"unit_fixture_not_qualification\":true,\"execution\":");
        text execution = "native"; if mode == 1 { execution = "cli-script"; } cli_json_text(report, execution); d_put(report, ",\"source_bindings\":[");
        usize program_index = 0; text[3] files = {"main.p", "openc.project.json", "README.md"};
        while program_index < 7 {
            usize member = 0;
            while member < 3 {
                if program_index != 0 || member != 0 { d_put_byte(report, 44); }
                d_put(report, "{\"path\":"); cli_json_text(report, text.concat(text.concat("programs/", sh39_programs38_name(program_index)), text.concat("/", files[member]))); d_put_byte(report, 125); member = member + 1;
            }
            program_index = program_index + 1;
        }
        d_put(report, "],\"rows\":["); program_index = 0;
        while program_index < 7 {
            if program_index != 0 { d_put_byte(report, 44); }
            text prefix = text.concat(sh39_programs38_name(program_index), ":");
            d_put(report, "{\"id\":"); cli_json_text(report, text.concat(prefix, "required-preparation")); d_put(report, ",\"passed\":true},");
            d_put(report, "{\"id\":"); cli_json_text(report, text.concat(prefix, "complete-program")); d_put(report, ",\"passed\":true}");
            usize trial = 0;
            while trial < sh39_programs38_required(program_index) {
                DBuffer id = d_buffer_create(128); d_put(id, prefix); d_put(id, "usage-"); d_put_usize(id, trial);
                d_put(report, ",{\"id\":"); cli_json_text(report, d_buffer_text(id)); d_put(report, ",\"kind\":\"retained-case\",\"passed\":true}"); d_buffer_destroy(id); trial = trial + 1;
            }
            program_index = program_index + 1;
        }
        d_put(report, "]}");
        if !report.ok || !sh39_programs38_case_inventory(d_buffer_text(report), mode == 1) { d_buffer_destroy(report); return false; }
        usize mutation = 0;
        while mutation < 8 {
            Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
            ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report)); ptr Sh39CDNode rows = cd_get(changed, "rows");
            if mutation == 0 { cd_puts(context, changed, "execution", "wrong-mode"); }
            if mutation == 1 { cd_set(context, changed, "source_bindings", cd_arr(context)); }
            if mutation == 2 { (*rows).child = (*(*rows).child).next; }
            if mutation == 3 { cd_putb(context, cd_at(rows, 1), "passed", false); }
            if mutation == 4 { cd_puts(context, cd_at(rows, 2), "id", "usage"); }
            if mutation == 5 { cd_puts(context, cd_at(rows, 3), "id", cd_s(cd_at(rows, 2), "id")); }
            if mutation == 6 { cd_puts(context, cd_at(rows, 1), "id", "unrelated:complete-program"); }
            if mutation == 7 { cd_puts(context, cd_at(rows, 2), "kind", "assertion"); }
            DBuffer raw = d_buffer_create(65536); cd_emit(changed, raw);
            bool rejected = context.ok && raw.ok && !sh39_programs38_case_inventory(d_buffer_text(raw), mode == 1); d_buffer_destroy(raw);
            if !rejected { d_buffer_destroy(report); return false; } mutation = mutation + 1;
        }
        d_buffer_destroy(report); mode = mode + 1;
    }
    return true;
}
