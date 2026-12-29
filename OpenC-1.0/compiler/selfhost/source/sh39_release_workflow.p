import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_release_workflow_shape(text source) {
    bool action = sh39_library_raw(source, "action") != ""; usize fields = 4; if action { fields = 5; }
    if !sh39_release_object(source, "\nschema\nroot\noutput\nrequest\naction\n", fields) ||
        sh39_library_field(source, "schema") != "openc.sh39.release_workflow_request.v1" ||
        sh39_library_field(source, "root") == "" || sh39_library_field(source, "output") == "" { return false; }
    text request = sh39_library_raw(source, "request");
    if !sh39_release_object(request, "", 0) || sh39_library_field(request, "schema") != "openc.sh39.release_request.v1" { return false; }
    text operation = sh39_library_field(request, "operation");
    if action { text value = sh39_library_field(source, "action"); return operation == "validate-intent" && (value == "auto" || value == "verify" || value == "publish"); }
    return operation == "candidate" || operation == "publish" || operation == "validate-legacy-intent" || operation == "legacy-build" || operation == "legacy-package";
}

text sh39_release_workflow_mode(text action, bool authorized, bool publish_on_push) {
    if action == "verify" { return "verify"; }
    if action == "publish" { if authorized { return "publish"; } return ""; }
    if action == "auto" { if authorized && publish_on_push { return "publish"; } return "verify"; }
    return "";
}

unsafe bool sh39_release_workflow_output(text mode) {
    text filename = sh39_benchmark_revision_environment("GITHUB_OUTPUT");
    if filename == "" { return true; } scope sh28_platform_release_text(filename);
    DBuffer previous = sh39_library_read(filename, 65536); DBuffer output = d_buffer_create(65600);
    bool valid = previous.ok; if valid { d_put(output, d_buffer_text(previous)); if output.length != 0 && byte_at_or_zero(d_buffer_text(output), output.length - 1) != 10 { d_put_byte(output, 10); } }
    d_put(output, "mode="); d_put(output, mode); d_put_byte(output, 10);
    status written = status{code = 1}; if valid && output.ok { written = file.write_text(filename, d_buffer_text(output)); }
    d_buffer_destroy(previous); d_buffer_destroy(output); return valid && written.ok;
}

unsafe bool sh39_release_workflow_run(text source) {
    if !sh39_release_workflow_shape(source) { return false; }
    text root_input = sh39_decoded_field(source, "root"); text output_input = sh39_decoded_field(source, "output");
    text root = sh39_workflow_absolute(root_input); text output = sh39_workflow_absolute(output_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(output_input);
    if root == "" || output == "" { return false; } scope sh28_platform_release_text(root); scope sh28_platform_release_text(output);
    text control = text.concat(output, ".controller"); scope sh28_platform_release_text(control);
    bool ready = sh39_library_attributes(output) == 4294967295 && sh39_library_attributes(control) == 4294967295 && cli_release_ensure_directory(control);
    text request = sh39_library_raw(source, "request"); DBuffer selected = d_buffer_create(1048576); text mode = "";
    if sh39_library_raw(source, "action") != "" {
        text intent_path = sh39_release_input(root, sh39_library_field(request, "intent")); DBuffer intent = sh39_library_read(intent_path, 1048576);
        ready = ready && intent.ok && sh39_library_hash(intent_path, sh39_library_field(request, "intent_sha256"));
        mode = sh39_release_workflow_mode(sh39_library_field(source, "action"), sh39_library_field(d_buffer_text(intent), "status") == "AUTHORIZED", sh39_library_raw(d_buffer_text(intent), "publish_on_push") == "true");
        ready = ready && mode != "" && sh39_release_object(request, "\nschema\noperation\nintent\nintent_sha256\nqualification_sha256\nfor_publication\n", 6) && sh39_library_raw(request, "for_publication") == "false";
        d_put(selected, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"validate-intent\"");
        text[3] names = {"intent", "intent_sha256", "qualification_sha256"}; usize index = 0;
        while index < 3 { d_put_byte(selected, 44); cli_json_text(selected, names[index]); d_put_byte(selected, 58); d_put(selected, sh39_library_raw(request, names[index])); index = index + 1; }
        d_put(selected, ",\"for_publication\":"); native_put_bool(selected, mode == "publish"); d_put_byte(selected, 125);
        d_buffer_destroy(intent); sh28_platform_release_text(intent_path);
    } else { d_put(selected, request); }
    text request_path = sh39_reference_path(control, "request.json"); scope sh28_platform_release_text(request_path);
    ready = ready && selected.ok && sh39_write_new(request_path, d_buffer_text(selected));
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.executable_path()); d_put(command, " tool release");
    sh39_gate_named(command, "--root=", root); sh39_gate_named(command, "--request=", request_path); sh39_gate_named(command, "--output=", output);
    Sh39Capture capture = sh39_capture_create(4194304); DBuffer observations = d_buffer_create(16777216);
    bool ran = ready && command.ok && sh39_core_run(command, root, 2700000, 536870912, 268435456, 4194304, capture, observations) && capture.exit_code == 0;
    DBuffer receipt = d_buffer_create(16777216);
    d_put(receipt, "{\"schema\":\"openc.sh39.release_workflow_receipt.v1\",\"foreign_runtime_invoked\":false,\"controller_private_limit_bytes\":536870912,\"controller_working_set_limit_bytes\":268435456,\"controller_deadline_ms\":2700000,\"commands\":["); d_put(receipt, d_buffer_text(observations)); d_put(receipt, "],\"mode\":"); cli_json_text(receipt, mode);
    bool exported = mode == ""; if ran && mode != "" { exported = sh39_release_workflow_output(mode); }
    bool passed = ran && exported && receipt.ok;
    d_put(receipt, ",\"mode_exported_after_validation\":"); native_put_bool(receipt, ran && mode != "" && exported); d_put(receipt, ",\"status\":"); sh39_put_status(receipt, passed); d_put(receipt, "}\n");
    bool written = ready && receipt.ok && sh39_write_new(sh39_reference_path(control, "receipt.json"), d_buffer_text(receipt));
    io.print(d_buffer_text(capture.output)); io.error(d_buffer_text(capture.errors));
    d_buffer_destroy(selected); d_buffer_destroy(command); d_buffer_destroy(observations); d_buffer_destroy(receipt); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); return passed && written;
}

unsafe bool sh39_release_workflow_contracts() {
    text valid = "{\"schema\":\"openc.sh39.release_workflow_request.v1\",\"root\":\".\",\"output\":\"fresh\",\"action\":\"verify\",\"request\":{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"validate-intent\"}}";
    DBuffer changed = d_buffer_create(4096); bool passed = sh39_release_workflow_shape(valid);
    text[7] before = {"\"action\":\"verify\"", "\"root\":\".\"", "\"output\":\"fresh\"", "\"operation\":\"validate-intent\"", "\"request\":{", "\"root\":\".\"", "\"action\":\"verify\""};
    text[7] after = {"\"action\":\"yes\"", "\"root\":null", "\"output\":\"\"", "\"operation\":\"publish\"", "\"request\":{\"schema\":null,", "\"root\":\".\",\"root\":\"other\"", "\"action\":true"}; usize index = 0;
    while index < 7 { changed.length = 0; sh39_library_replace(changed, valid, before[index], after[index]); passed = passed && changed.ok && !sh39_release_workflow_shape(d_buffer_text(changed)); index = index + 1; }
    passed = passed && sh39_release_workflow_mode("auto", true, true) == "publish" && sh39_release_workflow_mode("auto", false, true) == "verify" && sh39_release_workflow_mode("auto", true, false) == "verify" && sh39_release_workflow_mode("publish", false, true) == "" && sh39_release_workflow_mode("verify", true, true) == "verify" && sh39_release_workflow_mode("unknown", true, true) == "";
    d_buffer_destroy(changed); return passed;
}

unsafe i32 sh39_release_workflow_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer source = sh39_library_read(process.argument(2), 1048576);
    if !source.ok { d_buffer_destroy(source); io.error("error[OPENC-RELEASE-WORKFLOW-INPUT]: request is missing, unreadable or larger than 1 MiB\n"); return 1; }
    if !sh39_release_workflow_shape(d_buffer_text(source)) { d_buffer_destroy(source); io.error("error[OPENC-RELEASE-WORKFLOW-REQUEST]: invalid declarative release request; no release action performed\n"); return 64; }
    bool passed = sh39_release_workflow_run(d_buffer_text(source)); d_buffer_destroy(source);
    if passed { return 0; }
    io.error("error[OPENC-RELEASE-WORKFLOW]: release validation failed; inspect retained controller and release receipts\n"); return 1;
}

unsafe bool sh39_release_workflow_e2e(text output) {
    text fixture = sh39_reference_path(output, "release-contracts/intent-fixture/repository/OpenC-1.0");
    text intent_path = sh39_release_input(fixture, "@repository/.github/release-intent-1.0.1.json");
    text qualification_path = sh39_release_input(fixture, "@repository/.github/release-evidence/v1.0.1/qualification.json");
    DBuffer intent_hash = d_buffer_create(65); DBuffer qualification_hash = d_buffer_create(65);
    bool ready = cli_workflow_sha256(intent_path, intent_hash) && cli_workflow_sha256(qualification_path, qualification_hash);
    Sh39FilesHost host = sh39_files_host(); DBuffer prior = d_buffer_create(65536); bool existed = false;
    bool saved = host.ok && sh39_files_environment_get(host, "GITHUB_OUTPUT", prior, existed);
    text mode_file = sh39_reference_path(output, "release-workflow-mode.txt");
    ready = ready && saved && sh39_write_new(mode_file, "preceding=preserved\n"); ptr byte selected = sh28_platform_utf16(mode_file);
    bool configured = ready && selected != null && sh39_files_environment_set(host, "GITHUB_OUTPUT", selected); memory.free(selected);
    DBuffer request = d_buffer_create(32768); d_put(request, "{\"schema\":\"openc.sh39.release_workflow_request.v1\",\"root\":"); cli_json_text(request, fixture);
    d_put(request, ",\"output\":"); cli_json_text(request, sh39_reference_path(output, "release-workflow-positive"));
    d_put(request, ",\"action\":\"verify\",\"request\":{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"validate-intent\",\"intent\":\"@repository/.github/release-intent-1.0.1.json\",\"intent_sha256\":"); cli_json_text(request, d_buffer_text(intent_hash));
    d_put(request, ",\"qualification_sha256\":"); cli_json_text(request, d_buffer_text(qualification_hash)); d_put(request, ",\"for_publication\":false}}");
    bool ran = configured && request.ok && sh39_release_workflow_run(d_buffer_text(request));
    DBuffer actual = sh39_library_read(mode_file, 1024); bool preserved = actual.ok && d_buffer_text(actual) == "preceding=preserved\nmode=verify\n";
    bool restored = !configured || sh39_files_environment_restore(host, "GITHUB_OUTPUT", prior, existed);
    sh39_files_host_destroy(reinterpret(ptr byte, &host)); d_buffer_destroy(prior); d_buffer_destroy(intent_hash); d_buffer_destroy(qualification_hash); d_buffer_destroy(request); d_buffer_destroy(actual);
    sh28_platform_release_text(fixture); sh28_platform_release_text(intent_path); sh28_platform_release_text(qualification_path); sh28_platform_release_text(mode_file); return ran && preserved && restored;
}
