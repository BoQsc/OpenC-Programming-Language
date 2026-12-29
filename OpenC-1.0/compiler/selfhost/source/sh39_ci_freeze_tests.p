import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_ci_freeze_digest_contracts() {
    DBuffer input = d_buffer_create(65537); DBuffer portable = d_buffer_create(65); DBuffer accelerated = d_buffer_create(65);
    usize cursor = 0;
    while cursor < 65537 { d_put_byte(input, cast(u8, (cursor * 197 + 31) & 255)); cursor = cursor + 1; }
    usize[4] sizes = {4095, 4096, 4097, 65537}; usize index = 0; bool valid = input.ok;
    while valid && index < 4 {
        portable.length = 0; accelerated.length = 0;
        winmd_sha256_hex(input.data, sizes[index], portable); module_cache_digest(input.data, sizes[index], accelerated);
        valid = portable.ok && accelerated.ok && portable.length == 64 && sh39_gate_bytes_equal(portable, accelerated);
        index = index + 1;
    }
    d_buffer_destroy(input); d_buffer_destroy(portable); d_buffer_destroy(accelerated); return valid;
}

unsafe bool sh39_ci_freeze_contracts(text output) {
    if sh39_library_attributes(output) != 4294967295 || !cli_release_ensure_directory(output) { return false; }
    text repository = sh39_workflow_join(output, "repository"); text project = sh39_workflow_join(repository, "project");
    text first = sh39_workflow_join(repository, ".github/workflows/first.yml"); text second = sh39_workflow_join(repository, ".github/workflows/second.yml");
    text script = sh39_workflow_join(repository, ".github/scripts/helper.p"); text action = sh39_workflow_join(repository, ".github/actions/check/action.yml");
    text receipt = sh39_workflow_join(repository, ".github/bootstrap/admission.json");
    text checkout_policy = sh39_workflow_join(repository, ".gitattributes");
    text nested = project;
    while text.byte_length(nested) < 280 { nested = sh39_workflow_join(nested, "long-path-inventory"); }
    text nested_file = sh39_workflow_join(nested, "leaf.p");
    text large_path = sh39_workflow_join(project, "large.bin"); DBuffer large = d_buffer_create(8193); usize position = 0;
    while position < 8193 { d_put_byte(large, cast(u8, (position * 13 + 19) & 255)); position = position + 1; }
    bool prepared = sh39_ci_freeze_digest_contracts() && sh39_gate_write(nested_file, "long-path-source") && large.ok && sh39_gate_write_bytes(large_path, large) &&
        sh39_gate_write(sh39_workflow_join(project, "data.txt"), "source") && sh39_gate_write(first, "first") && sh39_gate_write(second, "second") &&
        sh39_gate_write(script, "helper") && sh39_gate_write(action, "action") && sh39_gate_write(receipt, "{}") && sh39_gate_write(checkout_policy, "*.p text eol=lf\n");
    DBuffer baseline = d_buffer_create(1048576); DBuffer changed = d_buffer_create(1048576); bool valid = prepared && sh39_source_inventory(project, baseline);
    valid = valid && native_contains(d_buffer_text(baseline), ".github/workflows/first.yml") && native_contains(d_buffer_text(baseline), ".github/workflows/second.yml") &&
        native_contains(d_buffer_text(baseline), ".github/scripts/helper.p") && native_contains(d_buffer_text(baseline), ".github/actions/check/action.yml") &&
        native_contains(d_buffer_text(baseline), ".github/bootstrap/admission.json") && native_contains(d_buffer_text(baseline), "\"path\":\".gitattributes\"");
    valid = valid && native_contains(d_buffer_text(baseline), "long-path-inventory") && native_contains(d_buffer_text(baseline), "leaf.p");
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    bool opened = sh39_directory_api(api); DBuffer registered = d_buffer_create(65536);
    valid = opened && sh39_register_walk(project, "", 0, api, registered) && registered.ok && native_contains(d_buffer_text(registered), "leaf.p") && valid;
    if api.library != 0 { sh28_platform_library_close(api.library); } d_buffer_destroy(registered);
    text[5] paths = {second, script, action, checkout_policy, nested_file}; text[5] original = {"second", "helper", "action", "*.p text eol=lf\n", "long-path-source"}; usize index = 0;
    while valid && index < 5 {
        changed.length = 0; valid = sh39_gate_write(paths[index], "changed") && sh39_source_inventory(project, changed) && !sh39_gate_bytes_equal(baseline, changed);
        changed.length = 0; valid = sh39_gate_write(paths[index], original[index]) && sh39_source_inventory(project, changed) && sh39_gate_bytes_equal(baseline, changed) && valid;
        index = index + 1;
    }
    u8 original_byte = cast(u8, *(large.data + 4096)); *(large.data + 4096) = cast(byte, original_byte ^ 128);
    changed.length = 0; valid = valid && sh39_gate_write_bytes(large_path, large) && sh39_source_inventory(project, changed) && !sh39_gate_bytes_equal(baseline, changed);
    *(large.data + 4096) = cast(byte, original_byte);
    changed.length = 0; valid = sh39_gate_write_bytes(large_path, large) && sh39_source_inventory(project, changed) && sh39_gate_bytes_equal(baseline, changed) && valid;
    changed.length = 0; valid = valid && sh39_library_remove(first) && sh39_source_inventory(project, changed) && !sh39_gate_bytes_equal(baseline, changed);
    d_buffer_destroy(large); d_buffer_destroy(baseline); d_buffer_destroy(changed); return valid;
}

unsafe i32 sh39_ci_freeze_check() {
    if process.argument_count() != 3 || !cli_has_prefix(process.argument(2), "--output=") { return 64; }
    text output = cli_remove_prefix(process.argument(2), "--output="); if output == "" { return 64; }
    if !sh39_ci_freeze_contracts(output) { return 1; }
    io.println("ci-freeze-all-workflows-actions-scripts-tamper-ok"); return 0;
}
