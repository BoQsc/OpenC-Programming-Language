import system.memory;
import system.text;
import system.io;

unsafe bool sh39_hosted_windows_pair(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson inputs, Sh39HostedWindowsCase fixture, ref Sh39ReferenceGateNames calls, ref Sh39ReferenceGateNames aliases) {
    DBuffer source = d_buffer_create(131072); d_put(source, sh39_jget(inputs, 0, "imports"));
    bool ready = inputs.ok && fixture.name != "";
    if fixture.alias != "" { ready = sh39_hosted_declaration(gate.root, fixture.alias, source) && ready; }
    if fixture.alias == "ocw_buffer_free" { d_put(source, sh39_jget(inputs, 0, "foundation")); }
    d_put(source, "unsafe void probe(){\n"); d_put(source, fixture.body); d_put(source, "\n}\nunsafe i32 main(){probe();return 0;}\n");
    bool paired = ready && source.ok; usize mode = 0;
    while mode < 2 {
        bool script = mode == 1; text suffix = "-native"; if script { suffix = "-script"; }
        text id = text.concat(fixture.name, suffix); DBuffer command = d_buffer_create(32768);
        bool prepared = ready && sh39_gate_prepare(gate, id, "", d_buffer_text(source), false, false, script, false, command);
        text directory = sh39_reference_path(gate.output, id);
        DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304); bool observed = false;
        if fixture.dialog {
            Sh39Capture captured = sh39_capture_create(4194304);
            Sh39HostedWindowsDialog dialog = Sh39HostedWindowsDialog{pid = 0, completed = false, valid = true, titles = d_buffer_create(32768), windows_seen = 0, empty_enumerations = 0};
            bool ran = prepared && sh39_hosted_windows_private(d_buffer_text(command), directory, captured, dialog);
            observed = sh39_gate_record(gate, text.concat(id, ":execute"), d_buffer_text(command), directory, 0, captured, output, errors) && ran && dialog.completed && dialog.valid;
            sh39_gate_row_begin(gate, text.concat(id, ":private-desktop-dialog-completed"), observed && dialog.windows_seen != 0);
            d_put(gate.rows, ",\"owned_pid\":"); d_put_usize(gate.rows, dialog.pid); d_put(gate.rows, ",\"windows_seen\":"); d_put_usize(gate.rows, dialog.windows_seen);
            d_put(gate.rows, ",\"empty_enumerations_before_completion\":"); d_put_usize(gate.rows, dialog.empty_enumerations); d_put_byte(gate.rows, 125);
            sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); d_buffer_destroy(dialog.titles);
        } else { observed = prepared && sh39_gate_run(gate, text.concat(id, ":execute"), command, directory, "", 0, 60000, output, errors); }
        DBuffer normalized = d_buffer_create(output.length + 1);
        bool exact = sh39_ref_normalize(output, normalized) && sh39_gate_text_equal(normalized, fixture.expected) && errors.length == 0;
        paired = observed && exact && paired;
        sh39_gate_assert(gate, text.concat(id, ":exact-output"), observed && exact);
        d_buffer_destroy(normalized); d_buffer_destroy(output); d_buffer_destroy(errors); d_buffer_destroy(command); mode = mode + 1;
    }
    if paired {
        Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(source)); usize token = 0;
        while unit.ok && token + 3 < unit.tokens.length {
            text module = sh39_hosted_token(unit, token);
            if (module == "foundation" || module == "window") && sh39_commands_token(unit, token + 1, ".") && sh39_commands_token(unit, token + 3, "(") {
                paired = sh39_gate_name_add(calls, text.concat(text.concat(module, "."), sh39_hosted_token(unit, token + 2))) && paired;
            }
            token = token + 1;
        }
        paired = unit.ok && paired; sh39_unit_destroy(unit);
        if fixture.alias != "" { paired = native_contains(fixture.body, "abi_probe(") && sh39_gate_name_add(aliases, fixture.alias) && paired; }
    }
    bool passed = sh39_gate_case(gate, fixture.name, paired);
    io.print("SH39 Windows "); io.print(fixture.name); if passed { io.println(": PASS"); } else { io.println(": FAIL"); }
    d_buffer_destroy(source); return passed;
}

unsafe bool sh39_hosted_windows_inventory(ref Sh39ReferenceGate gate, ref Sh39ReferenceGateNames calls, ref Sh39ReferenceGateNames aliases) {
    usize module_index = 0; bool valid = true; usize signatures = 0;
    while module_index < 2 {
        text module = "foundation"; if module_index == 1 { module = "window"; }
        text relative = text.concat(text.concat("standard_library/windows.", module), text.concat("/source/", text.concat(module, ".p")));
        bool bound = sh39_gate_bind(gate, relative); DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304);
        Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(raw)); d_buffer_destroy(raw); usize token = 0;
        while unit.ok && token + 3 < unit.tokens.length {
            if sh39_commands_token(unit, token, "export") {
                usize name = token + 2; if sh39_commands_token(unit, token + 1, "unsafe") { name = name + 1; }
                if sh39_commands_token(unit, name + 1, "(") {
                    text identifier = text.concat(text.concat(module, "."), sh39_hosted_token(unit, name)); signatures = signatures + 1;
                    DBuffer id = d_buffer_create(1024); d_put(id, "public-export:"); d_put(id, identifier); d_put_byte(id, 58); d_put_usize(id, signatures);
                    valid = sh39_gate_assert(gate, d_buffer_text(id), sh39_gate_name_find(calls, identifier) < calls.records.length) && valid; d_buffer_destroy(id);
                }
            }
            if token + 5 < unit.tokens.length && sh39_commands_token(unit, token, "external") && sh39_commands_token(unit, token + 2, "c") {
                DBuffer alias = d_buffer_create(1024); bool parsed = sh39_json_string(sh39_hosted_token(unit, token + 4), alias);
                valid = sh39_gate_assert(gate, text.concat("direct-abi:", d_buffer_text(alias)), parsed && sh39_gate_name_find(aliases, d_buffer_text(alias)) < aliases.records.length) && valid;
                d_buffer_destroy(alias);
            }
            token = token + 1;
        }
        valid = unit.ok && bound && valid; sh39_unit_destroy(unit); module_index = module_index + 1;
    }
    return valid && signatures != 0 && aliases.records.length == 10;
}

unsafe bool sh39_hosted_gate_windows(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "hosted-windows", false);
    sh39_gate_assert(gate, "completed-dialog-callback-ignores-destroyed-handle-64-times", sh39_hosted_windows_completed_contract());
    sh39_gate_assert(gate, "retained-public-windows-authority", sh39_gate_bind(gate, "compiler/selfhost/verify_sh28_eval_windows.py"));
    Sh39ReferenceGateNames calls = sh39_gate_names_create(); Sh39ReferenceGateNames aliases = sh39_gate_names_create();
    DBuffer error = d_buffer_create(32768); bool formatted = sh39_hosted_windows_error(error); d_put_byte(error, 10);
    sh39_gate_assert(gate, "independent-Windows-error-message", formatted);
    Sh39ReferenceJson inputs = sh39_hosted_windows_inputs(root);
    sh39_gate_assert(gate, "hosted-windows-fixture-inputs-authenticated", inputs.ok);
    usize index = 0;
    while inputs.ok && index < 19 { sh39_hosted_windows_pair(gate, inputs, sh39_hosted_windows_fixture(inputs, index, d_buffer_text(error)), calls, aliases); index = index + 1; }
    index = 0;
    while index < 3 {
        DBuffer title = d_buffer_create(8192); if index == 1 { d_put(title, "Imported Україна 世界 🙂"); }
        if index == 2 { usize character = 0; while character < 4096 { d_put_byte(title, 88); character = character + 1; } }
        usize window = sh39_hosted_windows_hidden(d_buffer_text(title)); DBuffer body = d_buffer_create(16384); DBuffer name = d_buffer_create(128);
        d_put(name, "public-hidden-window-title-"); d_put_usize(name, index);
        d_put(body, "window.Window value=window.Window{value="); d_put_usize(body, window);
        d_put(body, "}; foundation.OwnedText title; status got=window.title(value,out title); if !got.ok {return;} scope foundation.text_destroy(title); unsafe {io.println(foundation.view(title));}");
        DBuffer expected = d_buffer_create(title.length + 2); d_put(expected, d_buffer_text(title)); d_put_byte(expected, 10);
        sh39_gate_assert(gate, text.concat(d_buffer_text(name), ":invisible-window-owned"), window != 0);
        Sh39HostedWindowsCase fixture = Sh39HostedWindowsCase{name = d_buffer_text(name), body = d_buffer_text(body), expected = d_buffer_text(expected), alias = "", dialog = false};
        sh39_hosted_windows_pair(gate, inputs, fixture, calls, aliases);
        if index == 1 {
            body.length = 0; d_put(body, "ptr byte data; usize length; status got=abi_probe("); d_put_usize(body, window);
            d_put(body, ",out data,out length); if !got.ok {return;} foundation.OwnedText value=foundation.OwnedText{own data=data,length=length}; scope foundation.text_destroy(value); unsafe {io.println(foundation.view(value));}");
            fixture = Sh39HostedWindowsCase{name = "abi-ocw_window_title", body = d_buffer_text(body), expected = d_buffer_text(expected), alias = "ocw_window_title", dialog = false};
            sh39_hosted_windows_pair(gate, inputs, fixture, calls, aliases);
        }
        sh39_gate_assert(gate, text.concat(d_buffer_text(name), ":owned-window-destroyed"), sh39_hosted_windows_destroy(window));
        d_buffer_destroy(title); d_buffer_destroy(body); d_buffer_destroy(name); d_buffer_destroy(expected); index = index + 1;
    }
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, compiler); d_put(command, " repl");
    DBuffer output_text = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool ran = sh39_gate_run(gate, "public-windows-cross-cell-resource:execute", command, output, sh39_jget(inputs, 0, "retained_cell"), 0, 60000, output_text, errors);
    DBuffer normalized = d_buffer_create(output_text.length + 1);
    sh39_gate_case(gate, "public-windows-cross-cell-resource", ran && sh39_ref_normalize(output_text, normalized) && sh39_gate_text_equal(normalized, "retained 🙂\nreset\n") && errors.length == 0);
    sh39_hosted_windows_inventory(gate, calls, aliases); sh39_gate_assert(gate, "original-12MiB-image-limit", gate.compiler_bytes <= 12582912);
    sh39_gate_assert(gate, "hosted-windows-fixture-inputs-fully-consumed", inputs.ok);
    bool passed = sh39_gate_finish(gate, 24, report);
    d_buffer_destroy(normalized); d_buffer_destroy(command); d_buffer_destroy(output_text); d_buffer_destroy(errors); d_buffer_destroy(error); sh39_jdestroy(inputs);
    sh39_gate_names_destroy(calls); sh39_gate_names_destroy(aliases); sh39_gate_destroy(gate); return passed;
}
