import system.file;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_programs38_document_plain(ref Sh39Programs38Suite suite) {
    bool ok = true; usize scenario = 0;
    while scenario < 4 {
        text name = "transaction-save"; i32 code = 0; text output = "revision=2 bytes=14\n"; text diagnostic = "";
        if scenario == 1 { name = "not-found"; code = 4; output = ""; diagnostic = "Text not found\n"; }
        if scenario == 2 { name = "existing"; code = 5; output = ""; diagnostic = "Could not save new destination; existing files are not replaced\n"; }
        if scenario == 3 { name = "invalid"; code = 3; output = ""; diagnostic = "Could not load UTF-8 document\n"; }
        text directory = sh39_programs38_case_directory(suite, 4, name);
        text source = sh39_reference_path(directory, "input.txt"); text destination = sh39_reference_path(directory, "output.txt");
        bool fixtures = true;
        if scenario == 3 {
            DBuffer invalid = d_buffer_create(1); d_put_byte(invalid, 255); fixtures = sh39_gate_write_bytes(source, invalid); d_buffer_destroy(invalid);
        } else { fixtures = sh39_gate_write(source, "Hello 世界🙂!"); }
        if scenario == 2 { fixtures = sh39_gate_write(destination, "preserve destination") && fixtures; }
        sh39_programs38_effect(suite, 4, text.concat(name, ":fixtures"), fixtures);
        DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, source); sh39_gate_arg(arguments, destination);
        text needle = "Hello"; if scenario == 1 { needle = "missing"; }
        sh39_gate_arg(arguments, needle); sh39_gate_arg(arguments, "Hi");
        bool ran = sh39_programs38_run(suite, 4, name, directory, d_buffer_text(arguments), "", "", code, false, output, diagnostic, 0);
        bool effect = sh39_links_attributes(destination) == 4294967295;
        if scenario == 0 { effect = sh39_programs38_file_equal(destination, "Hi 世界🙂!"); }
        if scenario == 2 { effect = sh39_programs38_file_equal(destination, "preserve destination"); }
        effect = sh39_programs38_no_stages(directory, "*.openc-save") && effect;
        bool checked = sh39_programs38_effect(suite, 4, text.concat(name, ":effects"), fixtures && effect);
        ok = ran && checked && ok; d_buffer_destroy(arguments); scenario = scenario + 1;
    }
    text usage_directory = sh39_programs38_case_directory(suite, 4, "usage");
    bool usage = sh39_programs38_run(suite, 4, "usage", usage_directory, "", "", "", 2, false, "", "usage: live-document INPUT OUTPUT NEEDLE REPLACEMENT\n", 0);
    return usage && ok;
}

unsafe bool sh39_programs38_document_json(ref Sh39Programs38Suite suite) {
    text original = " { \"name\" : \"old\", \"count\":1 }\n"; text expected = "{\"name\":\"世界🙂\",\"count\":1}";
    bool ok = true; usize scenario = 0;
    while scenario < 5 {
        text name = "json-transaction-undo-stale"; text contents = original; i32 code = 0; text diagnostic = "";
        DBuffer expected_output = d_buffer_create(256); d_put(expected_output, "json revision=4 bytes="); d_put_usize(expected_output, text.byte_length(expected)); d_put(expected_output, " stale=4 node-stale=5 undo=restored\n");
        if scenario == 1 { name = "json-invalid"; contents = "{\"name\":}"; code = 6; diagnostic = "Could not parse JSON document\n"; }
        if scenario == 2 { name = "json-missing"; contents = "{\"other\":\"old\"}"; code = 7; diagnostic = "JSON string member not found\n"; }
        if scenario == 3 { name = "json-non-string"; contents = "{\"name\":3}"; code = 7; diagnostic = "JSON member must be a string\n"; }
        if scenario == 4 { name = "json-existing"; code = 5; diagnostic = "Could not save new destination; existing files are not replaced\n"; }
        if scenario != 0 { expected_output.length = 0; }
        text directory = sh39_programs38_case_directory(suite, 4, name);
        text source = sh39_reference_path(directory, "input 世界🙂.json"); text destination = sh39_reference_path(directory, "output 世界🙂.json");
        bool fixtures = sh39_gate_write(source, contents);
        if scenario == 4 { fixtures = sh39_gate_write(destination, "preserve destination") && fixtures; }
        sh39_programs38_effect(suite, 4, text.concat(name, ":fixtures"), fixtures);
        DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, "--json"); sh39_gate_arg(arguments, source); sh39_gate_arg(arguments, destination);
        sh39_gate_arg(arguments, "name"); sh39_gate_arg(arguments, "世界🙂");
        bool ran = sh39_programs38_run(suite, 4, name, directory, d_buffer_text(arguments), "", "", code, false, d_buffer_text(expected_output), diagnostic, 0);
        bool effect = sh39_links_attributes(destination) == 4294967295;
        if scenario == 0 { effect = sh39_programs38_file_equal(destination, expected) && sh39_programs38_file_equal(source, original); }
        if scenario == 4 { effect = sh39_programs38_file_equal(destination, "preserve destination"); }
        effect = sh39_programs38_no_stages(directory, "*.openc-save") && effect;
        bool checked = sh39_programs38_effect(suite, 4, text.concat(name, ":effects"), fixtures && effect);
        ok = ran && checked && ok; d_buffer_destroy(arguments); d_buffer_destroy(expected_output); scenario = scenario + 1;
    }
    text usage_directory = sh39_programs38_case_directory(suite, 4, "json-usage");
    bool usage = sh39_programs38_run(suite, 4, "json-usage", usage_directory, " --json", "", "", 2, false, "", "usage: live-document --json INPUT OUTPUT MEMBER VALUE\n", 0);
    return usage && ok;
}

unsafe bool sh39_programs38_document_checked(ref Sh39Programs38Suite suite) {
    text initial = "Hello 世界🙂!"; text external_text = "Other 世界🙂!"; text ready = "Ready to save; press Enter after any external edits.\n";
    bool ok = true; usize scenario = 0;
    while scenario < 4 {
        text name = "checked-save"; i32 code = 0; text expected_output = text.concat(ready, "checked revision=2 bytes=14 stale=4\n"); text diagnostic = "";
        if scenario == 1 { name = "checked-conflict"; code = 8; expected_output = ready; diagnostic = "External file conflict; external contents preserved\n"; }
        if scenario == 2 { name = "checked-deleted"; code = 8; expected_output = ready; diagnostic = "External file conflict; external contents preserved\n"; }
        if scenario == 3 { name = "checked-no-confirmation"; code = 9; expected_output = ready; diagnostic = "Save cancelled: no confirmation\n"; }
        text directory = sh39_programs38_case_directory(suite, 4, name); text filename = sh39_reference_path(directory, "checked 世界🙂.txt");
        bool fixture = sh39_gate_write(filename, initial); sh39_programs38_effect(suite, 4, text.concat(name, ":fixtures"), fixture);
        DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, "--checked"); sh39_gate_arg(arguments, filename); sh39_gate_arg(arguments, "Hello"); sh39_gate_arg(arguments, "Hi");
        text command = sh39_programs38_command(suite, 4, d_buffer_text(arguments)); text id = text.concat("SH38_LIVE_DOCUMENT:", name);
        Sh39Programs38Host host = sh39_programs38_host_create();
        bool started = suite.prepared[4] && fixture && sh39_programs38_host_start(command, directory, 90000, true, host);
        bool good = started; bool prompt = false; usize began = process.monotonic_milliseconds();
        while good && !prompt && !host.child.observed && process.monotonic_milliseconds() - began < 60000 {
            good = sh39_programs38_host_step(host); prompt = sh39_gate_text_equal(host.child.output, ready);
            if good && !prompt { sh39_capture_sleep(1); }
        }
        bool original_preserved = prompt && !host.child.observed && sh39_programs38_file_equal(filename, initial);
        bool actor = original_preserved;
        if actor && scenario == 1 { actor = text.byte_length(external_text) == text.byte_length(initial) && sh39_gate_write(filename, external_text); }
        if actor && scenario == 2 { actor = sh39_library_remove(filename); }
        bool sent = false;
        if good && prompt && actor {
            text input = "\n"; if scenario == 3 { input = ""; }
            sent = sh39_programs38_input(host, ready, input);
        }
        if host.input_write != 0 { sh39_capture_close_handle(host.input_write); host.input_write = 0; }
        bool waited = false; if started { waited = sh39_programs38_wait(host); }
        bool recorded = sh39_programs38_record(suite.gate, id, command, directory, host, code, false);
        bool streams = sh39_gate_text_equal(host.child.output, expected_output) && sh39_gate_text_equal(host.child.errors, diagnostic);
        bool effect = sh39_links_attributes(filename) == 4294967295;
        if scenario == 0 { effect = sh39_programs38_file_equal(filename, "Hi 世界🙂!"); }
        if scenario == 1 { effect = sh39_programs38_file_equal(filename, external_text); }
        if scenario == 3 { effect = sh39_programs38_file_equal(filename, initial); }
        effect = sh39_programs38_no_stages(directory, "*.openc-save") && effect;
        bool case_ok = sh39_gate_case(suite.gate, id, started && good && prompt && original_preserved && actor && sent && host.prompt_before_input && waited && recorded && streams && effect);
        sh39_programs38_effect(suite, 4, text.concat(name, ":stale-save-preserved-file-before-confirmation"), original_preserved);
        sh39_programs38_effect(suite, 4, text.concat(name, ":external-effects"), actor && effect);
        ok = case_ok && ok; sh39_programs38_host_close(reinterpret(ptr byte, &host)); d_buffer_destroy(arguments); scenario = scenario + 1;
    }
    text usage_directory = sh39_programs38_case_directory(suite, 4, "checked-usage");
    bool usage = sh39_programs38_run(suite, 4, "checked-usage", usage_directory, " --checked", "", "", 2, false, "", "usage: live-document --checked PATH NEEDLE REPLACEMENT\n", 0);
    return usage && ok;
}

unsafe bool sh39_programs38_documents(ref Sh39Programs38Suite suite) {
    bool plain = sh39_programs38_document_plain(suite); bool json = sh39_programs38_document_json(suite); bool checked = sh39_programs38_document_checked(suite);
    return plain && json && checked;
}
