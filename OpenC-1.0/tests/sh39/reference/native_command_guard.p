import system.io;
import system.process;
import system.text;

unsafe bool sh39_command_fixture_refresh(text root) {
    Sh39ReferenceBuild build = sh39_topics_create_inputs(); DBuffer descriptor = d_buffer_create(4194304);
    sh39_commands_refresh(root, build, descriptor);
    bool ok = build.ok && descriptor.ok && sh39_gate_write(sh39_reference_path(root, "docs/reference/sh29_commands.json"), d_buffer_text(descriptor));
    d_buffer_destroy(descriptor); sh39_topics_destroy(build); return ok;
}

unsafe bool sh39_command_fixture_create(text root) {
    if sh39_links_attributes(root) != 4294967295 { return false; }
    text main_path = "compiler/selfhost/source/main_driver.p";
    bool ok = sh39_gate_write(sh39_reference_path(root, main_path), "i32 dispatch(text primary_argument) { if primary_argument == \"help\" { return 0; } return 1; }\n") &&
        sh39_gate_write(sh39_reference_path(root, "compiler/selfhost/source/sh39_probe.p"), "void owned_probe() { text option = \"--fixture=\"; text usage = \"openc help\"; }\n") &&
        sh39_gate_write(sh39_reference_path(root, "compiler/selfhost/source/sh29_reference_data.p"), "void generated_help() {}\n");
    Sh39ReferenceStrings files = sh39_strings_create(); sh39_strings_add(files, "source/main_driver.p"); sh39_strings_add(files, "source/sh39_probe.p");
    sh39_strings_add(files, "source/sh29_reference_data.p"); usize index = 0;
    while ok && index < 19 {
        text relative = text.concat("source/", sh39_commands_binding_file(index)); sh39_strings_add(files, relative);
        text filename = sh39_reference_path(sh39_reference_path(root, "compiler/selfhost"), relative);
        DBuffer source = d_buffer_create(65536);
        if sh39_links_attributes(filename) != 4294967295 { DBuffer existing = sh39_gate_read(filename, 65536); ok = existing.ok; d_put(source, d_buffer_text(existing)); d_buffer_destroy(existing); }
        d_put(source, "\nvoid "); d_put(source, sh39_commands_binding_name(index)); d_put(source, "(usize key, usize action) { if key == "); d_put_usize(source, index + 10);
        d_put(source, " {} if action == "); d_put_usize(source, index + 100); d_put(source, " {} }\n");
        ok = ok && source.ok && sh39_gate_write(filename, d_buffer_text(source)); d_buffer_destroy(source); index = index + 1;
    }
    DBuffer project = d_buffer_create(65536); d_put(project, "{\"modules\":{\"openc.selfhost.main\":"); sh39_strings_json(files, project); d_put(project, "}}\n");
    ok = ok && files.bytes.ok && project.ok && sh39_gate_write(sh39_reference_path(root, "compiler/selfhost/openc.project.json"), d_buffer_text(project));
    d_buffer_destroy(project); sh39_strings_destroy(files); return ok && sh39_command_fixture_refresh(root);
}

unsafe bool sh39_command_guard_fixtures(text root) {
    if !sh39_command_fixture_create(root) { return false; }
    Sh39ReferenceCommandGuard first = sh39_commands_guard_create(root);
    bool ok = first.ok && sh39_commands_guard_check(root, first, "unchanged fixture") && sh39_commands_guard_check(root, first, "repeated unchanged fixture");
    ok = ok && sh39_gate_write(sh39_reference_path(root, "docs/FOUNDATIONS.md"), "Generated fixture document\n") &&
        sh39_gate_write(sh39_reference_path(root, "compiler/selfhost/source/sh29_reference_data.p"), "void generated_help() { text usage = \"openc generated-non-cli\"; }\n") &&
        sh39_commands_guard_check(root, first, "generated-output fixed point");
    text probe = sh39_reference_path(root, "compiler/selfhost/source/sh39_probe.p");
    text changed = "void owned_probe() { text option = \"--fixture=\"; text usage = \"openc help\"; }\nvoid changed_body() {}\n";
    ok = ok && sh39_gate_write(probe, changed) && !sh39_commands_guard_check(root, first, "changed source fixture") && sh39_gate_file_equals(probe, changed);
    ok = ok && sh39_command_fixture_refresh(root) && !sh39_commands_guard_check(root, first, "descriptor refreshed during fixture"); sh39_commands_guard_destroy(first);
    Sh39ReferenceCommandGuard second = sh39_commands_guard_create(root);
    ok = ok && second.ok && sh39_commands_guard_check(root, second, "new explicitly reviewed fixture");
    text descriptor = sh39_reference_path(root, "docs/reference/sh29_commands.json"); DBuffer original = sh39_gate_read(descriptor, 4194304);
    DBuffer reformatted = d_buffer_create(original.length + 2); d_put_raw(reformatted, original.data, original.length); d_put(reformatted, "\n");
    ok = ok && original.ok && sh39_gate_write_bytes(descriptor, reformatted) && !sh39_commands_guard_check(root, second, "descriptor-only fixture") && sh39_gate_file_equals(descriptor, d_buffer_text(reformatted));
    ok = ok && sh39_gate_write_bytes(descriptor, original) && sh39_commands_guard_check(root, second, "restored fixture descriptor");
    d_buffer_destroy(original); d_buffer_destroy(reformatted);
    text binding = sh39_reference_path(root, "compiler/selfhost/source/sh28_gui.p"); DBuffer binding_source = sh39_gate_read(binding, 65536);
    DBuffer binding_changed = d_buffer_create(65536); d_put(binding_changed, d_buffer_text(binding_source)); d_put(binding_changed, "\nvoid added_binding_helper() {}\n");
    ok = ok && binding_source.ok && sh39_gate_write_bytes(binding, binding_changed) && sh39_commands_guard_check(root, second, "unbound helper fixed point");
    text changed_binding = "void sh28_gui_key(usize key, usize action) { if key == 555 {} if action == 100 {} }\nvoid sh28_gui_action(usize key, usize action) { if key == 11 {} if action == 101 {} }\n";
    ok = ok && sh39_gate_write(binding, changed_binding) && !sh39_commands_guard_check(root, second, "bound function body fixture");
    sh39_commands_guard_destroy(second); d_buffer_destroy(binding_source); d_buffer_destroy(binding_changed);
    return ok;
}

unsafe i32 main() {
    if process.argument_count() >= 2 && process.argument(0) == "tool" && process.argument(1) == "reference" { return sh39_reference_command(); }
    if process.argument_count() == 2 && process.argument(0) == "--probe" {
        Sh39ReferenceCommandGuard guard = sh39_commands_guard_create(process.argument(1)); bool ok = guard.ok; sh39_commands_guard_destroy(guard); if !ok { return 1; } return 0;
    }
    if process.argument_count() != 1 { return 64; }
    if !sh39_command_guard_fixtures(process.argument(0)) { io.error("Native command preflight/pinned-source/readonly/fixed-point fixtures FAIL\n"); return 1; }
    io.println("Native command preflight/pinned-source/readonly/fixed-point fixtures PASS; not full pipeline qualification"); return 0;
}
