import system.file;
import system.io;
import system.path;
import system.process;
import system.text;

unsafe i32 sh39_ci_fixture_main() {
    if process.argument_count() == 3 && process.argument(0) == "tool" && process.argument(1) == "ci" { return sh39_ci_command(); }
    if process.argument_count() == 4 && process.argument(0) == "tool" && process.argument(1) == "assets" { return -2147483647 - 1; }
    if process.argument_count() != 1 { return 64; }
    if !sh39_ci_contract_tests() { io.error("CI parser contract failed\n"); return 1; }
    DBuffer metadata = d_buffer_create(4096);
    Sh39Capture sample = sh39_capture_create(1);
    sh39_ci_capture_json(metadata, sample);
    bool honest_exit = d_buffer_text(metadata) == "null";
    metadata.length = 0; sample.launched = true;
    sh39_ci_capture_json(metadata, sample);
    honest_exit = honest_exit && sh39_json_field(d_buffer_text(metadata), "exit_code") == "null";
    metadata.length = 0; sample.exit_observed = true; sample.exit_code = -2147483647 - 1;
    sh39_ci_capture_json(metadata, sample);
    honest_exit = honest_exit && sh39_json_field(d_buffer_text(metadata), "exit_code") == "-2147483648";
    metadata.length = 0; sample.exit_code = -1; sh39_ci_capture_json(metadata, sample);
    honest_exit = honest_exit && sh39_json_field(d_buffer_text(metadata), "exit_code") == "-1";
    metadata.length = 0; sample.exit_code = 0; sh39_ci_capture_json(metadata, sample);
    honest_exit = honest_exit && sh39_json_field(d_buffer_text(metadata), "exit_code") == "0";
    d_buffer_destroy(metadata); d_buffer_destroy(sample.output); d_buffer_destroy(sample.errors);
    if !honest_exit { io.error("CI signed/null exit metadata failed\n"); return 10; }
    text output = sh39_workflow_absolute(process.argument(0));
    cli_release_ensure_directory(path.directory(output));
    status created = sh28_template_create_directory(output);
    if !created.ok { return 2; }
    text root = sh39_workflow_join(output, "source-root");
    status root_created = sh28_template_create_directory(root);
    if !root_created.ok || !sh39_write_new(sh39_workflow_join(root, "main.p"), "i32 main() { return 0; }\n") { return 3; }
    text operation_output = sh39_workflow_join(output, "freeze-operation");
    text request_path = sh39_workflow_join(output, "freeze-request.json");
    DBuffer request = d_buffer_create(32768);
    d_put(request, "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":"); cli_json_text(request, root);
    d_put(request, ",\"output\":"); cli_json_text(request, operation_output); d_put(request, "}");
    if !request.ok || !sh39_write_new(request_path, d_buffer_text(request)) { d_buffer_destroy(request); return 4; }
    d_buffer_destroy(request);
    DBuffer command = d_buffer_create(32768);
    sh39_scripting_command(command, cli_self_executable(), "tool ci"); sh39_scripting_argument(command, request_path);
    Sh39Capture capture = sh39_capture_create(1048576);
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), process.current_directory(), "", 30000, capture);
    bool passed = ran && capture.complete && capture.exit_observed && capture.guarded_before_execution && capture.exit_code == 0 && !capture.timed_out &&
        !capture.memory_exceeded && !capture.output_exceeded && sh39_frozen_matches(root, sh39_workflow_join(operation_output, "source-freeze.json"));
    d_buffer_destroy(capture.output); d_buffer_destroy(capture.errors); d_buffer_destroy(command);
    if !passed { return 5; }
    text result;
    status loaded = file.read_text(sh39_workflow_join(operation_output, "ci.json"), out result);
    if !loaded.ok { return 6; }
    bool scoped = sh39_json_valid(result) && sh39_json_field(result, "status") == "\"PASS\"" &&
        sh39_json_field(result, "qualification_claimed") == "false" && sh39_json_field(result, "operation") == "\"freeze\"" &&
        sh39_json_field(result, "captured_operation") == "null";
    sh28_platform_release_text(result);
    if !scoped { return 7; }
    DBuffer signed_request = d_buffer_create(32768);
    d_put(signed_request, "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"assetscheck\",\"root\":"); cli_json_text(signed_request, root);
    text signed_output = sh39_workflow_join(output, "signed-exit-operation");
    d_put(signed_request, ",\"output\":"); cli_json_text(signed_request, signed_output); d_put(signed_request, "}");
    text signed_path = sh39_workflow_join(output, "signed-exit-request.json");
    bool signed_written = signed_request.ok && sh39_write_new(signed_path, d_buffer_text(signed_request)); d_buffer_destroy(signed_request);
    DBuffer signed_command = d_buffer_create(32768);
    sh39_scripting_command(signed_command, cli_self_executable(), "tool ci"); sh39_scripting_argument(signed_command, signed_path);
    Sh39Capture signed_capture = sh39_capture_create(1048576);
    bool signed_ran = signed_written && signed_command.ok && sh39_process_capture(d_buffer_text(signed_command), process.current_directory(), "", 30000, signed_capture);
    bool signed_failed = signed_ran && signed_capture.complete && signed_capture.exit_observed && signed_capture.exit_code == 1 &&
        signed_capture.guarded_before_execution && !signed_capture.timed_out && !signed_capture.memory_exceeded && !signed_capture.output_exceeded;
    d_buffer_destroy(signed_capture.output); d_buffer_destroy(signed_capture.errors); d_buffer_destroy(signed_command);
    if !signed_failed { return 11; }
    text signed_result;
    status signed_loaded = file.read_text(sh39_workflow_join(signed_output, "ci.json"), out signed_result);
    if !signed_loaded.ok { return 12; }
    text signed_observation = sh39_json_field(signed_result, "captured_operation");
    bool signed_recorded = sh39_json_valid(signed_result) && sh39_json_field(signed_result, "status") == "\"FAIL\"" &&
        sh39_json_field(signed_result, "qualification_claimed") == "false" && sh39_json_field(signed_observation, "exit_observed") == "true" &&
        sh39_json_field(signed_observation, "exit_code") == "-2147483648";
    sh28_platform_release_text(signed_result);
    if !signed_recorded { return 13; }
    usize index = 0;
    while index < sh39_ci_negative_count() {
        DBuffer filename = d_buffer_create(text.byte_length(output) + 64); d_put(filename, output); d_put(filename, "/invalid-"); d_put_usize(filename, index); d_put(filename, ".json");
        if !sh39_write_new(d_buffer_text(filename), sh39_ci_negative_request(index)) { d_buffer_destroy(filename); return 8; }
        DBuffer invalid_command = d_buffer_create(32768); sh39_scripting_command(invalid_command, cli_self_executable(), "tool ci"); sh39_scripting_argument(invalid_command, d_buffer_text(filename));
        Sh39Capture rejected = sh39_capture_create(65536);
        bool observed = invalid_command.ok && sh39_process_capture(d_buffer_text(invalid_command), process.current_directory(), "", 10000, rejected);
        bool correctly_rejected = observed && rejected.complete && rejected.exit_observed && rejected.guarded_before_execution && rejected.exit_code == 64 &&
            !rejected.timed_out && !rejected.memory_exceeded && !rejected.output_exceeded;
        d_buffer_destroy(rejected.output); d_buffer_destroy(rejected.errors); d_buffer_destroy(invalid_command); d_buffer_destroy(filename);
        if !correctly_rejected { io.print("CI invalid request failed at "); io.println(index); return 9; }
        index = index + 1;
    }
    io.println("sh39-ci-9-valid-43-invalid-freeze-signed-exit-cli-ok");
    return 0;
}
