import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39CiRequest {
    Sh39Options options;
    text operation;
    text compiler_hash;
    ptr byte allocations;
    usize allocation_count;
}

unsafe Sh39CiRequest sh39_ci_request() {
    return Sh39CiRequest{options = sh39_options(), operation = "", compiler_hash = "",
        allocations = memory.alloc(256), allocation_count = 0};
}

unsafe bool sh39_ci_keep(ref Sh39CiRequest request, ptr byte allocation) {
    if request.allocations == null || request.allocation_count >= 32 || allocation == null { return false; }
    write_usize(request.allocations, request.allocation_count * 8, sh28_platform_word(allocation));
    request.allocation_count = request.allocation_count + 1;
    return true;
}

unsafe void sh39_ci_request_destroy_owner(ptr byte owner) {
    if owner == null { return; }
    ref Sh39CiRequest request = *reinterpret(ptr Sh39CiRequest, owner);
    usize index = 0;
    while index < request.allocation_count {
        memory.free(sh28_pointer(read_usize(request.allocations, index * 8)));
        index = index + 1;
    }
    memory.free(request.allocations); request.allocations = null; request.allocation_count = 0;
}

unsafe text sh39_ci_path(ref Sh39CiRequest request, text input) {
    text result = sh39_workflow_absolute(input);
    if result == "" { return ""; }
    ptr byte allocation = sh28_pointer(read_usize(reinterpret(ptr byte, &result), 0));
    if !sh39_ci_keep(request, allocation) { sh28_platform_release_text(result); return ""; }
    return result;
}

usize sh39_ci_field(text name) {
    if name == "schema" { return 1; }
    if name == "operation" { return 2; }
    if name == "root" { return 4; }
    if name == "output" { return 8; }
    if name == "source_freeze" { return 16; }
    if name == "seed" { return 32; }
    if name == "seed_sha256" { return 64; }
    if name == "compiler" { return 128; }
    if name == "compiler_sha256" { return 256; }
    if name == "baseline" { return 512; }
    if name == "gate" { return 1024; }
    if name == "source_project" { return 2048; }
    if name == "load_profile" { return 4096; }
    return 0;
}

bool sh39_ci_operation(text operation) {
    return operation == "freeze" || operation == "workflow" || operation == "referencecheck" ||
        operation == "assetscheck" || operation == "resourcescheck" || operation == "registrationcheck" || operation == "releasepublic" || operation == "releaseapi" || operation == "gate";
}

bool sh39_ci_gate_available(text name) {
    usize index = 0;
    while index < sh39_required_gate_count() {
        if sh39_qualification_gate_name(index) == name { return (index < 73 || index >= 76) && sh39_qualification_component_port(index); }
        index = index + 1;
    }
    return false;
}

unsafe bool sh39_ci_parse(text source, ref Sh39CiRequest request) {
    if request.allocations == null || request.allocation_count != 0 || text.byte_length(source) > 65536 || !sh39_json_valid(source) { return false; }
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(source, state, 123) { return false; }
    usize seen = 0;
    project_json_skip_space(source, state);
    while byte_at_or_zero(source, state.cursor) != 125 && !state.failed {
        TextSpan key = project_json_string(source, state);
        text name = project_slice(source, key.start, key.length);
        usize flag = sh39_ci_field(name);
        if flag == 0 || (seen & flag) != 0 || cli_contains_byte(name, 92) { return false; }
        seen = seen | flag;
        if !project_json_take(source, state, 58) { return false; }
        project_json_skip_space(source, state);
        usize start = state.cursor;
        if !sh39_json_value(source, state, 1) { return false; }
        DBuffer decoded = d_buffer_create(state.cursor - start + 1);
        if !sh39_json_string(project_slice(source, start, state.cursor - start), decoded) ||
            cli_contains_byte(d_buffer_text(decoded), 0) { d_buffer_destroy(decoded); return false; }
        text value = d_buffer_text(decoded);
        if flag == 1 {
            bool schema = value == "openc.sh39.ci_request.v1";
            d_buffer_destroy(decoded); if !schema { return false; }
        } else {
            if !sh39_ci_keep(request, decoded.data) { d_buffer_destroy(decoded); return false; }
            if flag == 2 { request.operation = value; }
            else if flag == 4 { request.options.root = value; }
            else if flag == 8 { request.options.output = value; }
            else if flag == 16 { request.options.freeze = value; }
            else if flag == 32 { request.options.seed = value; }
            else if flag == 64 { request.options.seed_hash = value; }
            else if flag == 128 { request.options.compiler = value; }
            else if flag == 256 { request.compiler_hash = value; }
            else if flag == 512 { request.options.baseline = value; }
            else if flag == 1024 { request.options.gate = value; }
            else if flag == 2048 { request.options.source_project = value; }
            else if flag == 4096 { request.options.network_profile = value; }
        }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return false; }
    }
    if !project_json_take(source, state, 125) { return false; }
    project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) || (seen & 15) != 15 ||
        !sh39_ci_operation(request.operation) || request.options.root == "" || request.options.output == "" ||
        (((seen & 32) != 0) != ((seen & 64) != 0)) { return false; }
    if request.operation == "workflow" {
        if (seen & 528) != 528 || request.options.freeze == "" || request.options.baseline == "" || (seen & 384) != 0 { return false; }
    } else if request.operation == "gate" {
        if (seen & 1424) != 1424 || (seen & 96) != 0 || request.options.freeze == "" || !sh39_ci_gate_available(request.options.gate) { return false; }
        if sh39_qualification_requires_project(request.options.gate) && request.options.source_project == "" { return false; }
        bool needs_baseline = request.options.gate == "native-retention" || request.options.gate == "sh39-ci-controller";
        if needs_baseline != ((seen & 512) != 0 && request.options.baseline != "") { return false; }
    } else if (seen & 608) != 0 { return false; }
    if request.operation != "gate" && (seen & 3072) != 0 { return false; }
    if (seen & 4096) != 0 && (request.options.network_profile == "" ||
        (request.operation != "workflow" && (request.operation != "gate" || request.options.gate != "sh38-network"))) { return false; }
    if (seen & 2048) != 0 && request.options.source_project == "" { return false; }
    if request.operation == "freeze" {
        if (seen & 16) != 0 || (((seen & 128) != 0) != ((seen & 256) != 0)) { return false; }
    }
    if (seen & 64) != 0 && !sh39_digest_valid(request.options.seed_hash) { return false; }
    if (seen & 256) != 0 && !sh39_digest_valid(request.compiler_hash) { return false; }
    request.options.root = sh39_ci_path(request, request.options.root);
    request.options.output = sh39_ci_path(request, request.options.output);
    request.options.compiler = sh39_ci_path(request, request.options.compiler);
    if request.options.root == "" || request.options.output == "" || request.options.compiler == "" { return false; }
    if (seen & 16) != 0 { request.options.freeze = sh39_ci_path(request, request.options.freeze); if request.options.freeze == "" { return false; } }
    if (seen & 32) != 0 { request.options.seed = sh39_ci_path(request, request.options.seed); if request.options.seed == "" { return false; } }
    if (seen & 512) != 0 { request.options.baseline = sh39_ci_path(request, request.options.baseline); if request.options.baseline == "" { return false; } }
    if (seen & 2048) != 0 { request.options.source_project = sh39_ci_path(request, request.options.source_project); if request.options.source_project == "" { return false; } }
    if (seen & 4096) != 0 { request.options.network_profile = sh39_ci_path(request, request.options.network_profile); if request.options.network_profile == "" { return false; } }
    return true;
}

unsafe void sh39_ci_capture_json(ref DBuffer report, ref Sh39Capture capture) {
    if !capture.launched { d_put(report, "null"); return; }
    d_put(report, "{\"launched\":true,\"guarded_before_execution\":"); native_put_bool(report, capture.guarded_before_execution);
    d_put(report, ",\"private_limit_bytes\":"); d_put_usize(report, capture.private_limit);
    d_put(report, ",\"job_private_limit_bytes\":"); d_put_usize(report, capture.job_private_limit);
    d_put(report, ",\"working_set_limit_bytes\":"); d_put_usize(report, capture.working_set_limit);
    d_put(report, ",\"sample_interval_ms\":"); d_put_usize(report, capture.sample_interval_ms);
    d_put(report, ",\"root_only_process_limit\":"); native_put_bool(report, capture.root_only_process_limit);
    d_put(report, ",\"private_limit_enforcement\":");
    if capture.root_only_process_limit { cli_json_text(report, "sampled-root-only"); }
    else { cli_json_text(report, "hard-inherited-process-before-resume"); }
    d_put(report, ",\"job_limit_enforcement\":\"hard-job-before-resume\"");
    d_put(report, ",\"complete\":"); native_put_bool(report, capture.complete);
    d_put(report, ",\"timed_out\":"); native_put_bool(report, capture.timed_out);
    d_put(report, ",\"memory_exceeded\":"); native_put_bool(report, capture.memory_exceeded);
    d_put(report, ",\"output_exceeded\":"); native_put_bool(report, capture.output_exceeded);
    d_put(report, ",\"exit_observed\":"); native_put_bool(report, capture.exit_observed);
    d_put(report, ",\"exit_code\":");
    if !capture.exit_observed { d_put(report, "null"); }
    else { sh39_workflow_put_i32(report, capture.exit_code); }
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, capture.peak_private);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, capture.peak_job_private);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, capture.peak_working_set);
    d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, capture.elapsed_ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, capture.ticks_per_second);
    d_put(report, ",\"elapsed_ms\":"); d_put_usize(report, capture.elapsed_ms);
    d_put(report, "}");
}

unsafe bool sh39_ci_run(ref Sh39CiRequest request, text request_hash) {
    text directory = request.options.output;
    cli_release_ensure_directory(path.directory(directory));
    status created = sh28_template_create_directory(directory);
    if !created.ok { io.error("CI requires a fresh output directory\n"); return false; }
    DBuffer controller_hash = d_buffer_create(65); DBuffer compiler_hash = d_buffer_create(65);
    bool admitted = cli_workflow_sha256(cli_self_executable(), controller_hash) && cli_workflow_sha256(request.options.compiler, compiler_hash);
    if request.compiler_hash != "" { admitted = admitted && d_buffer_text(compiler_hash) == request.compiler_hash; }
    if request.operation == "freeze" { admitted = admitted && d_buffer_text(compiler_hash) == d_buffer_text(controller_hash); }
    DBuffer baseline_hash = d_buffer_create(65);
    if request.operation == "workflow" || (request.operation == "gate" && request.options.baseline != "") {
        admitted = admitted && cli_workflow_sha256(request.options.baseline, baseline_hash) && d_buffer_text(baseline_hash) == sh39_retention_baseline_digest();
    }
    if request.options.freeze != "" { admitted = admitted && sh39_frozen_matches(request.options.root, request.options.freeze); }
    DBuffer command = d_buffer_create(32768);
    usize capture_limit = 1;
    if request.operation != "freeze" && request.operation != "workflow" { capture_limit = 4194304; }
    Sh39Capture capture = sh39_capture_create(capture_limit);
    bool passed = false;
    if admitted {
        if request.operation == "freeze" { passed = sh39_freeze_source(request.options.root, sh39_workflow_join(directory, "source-freeze.json")); }
        else if request.operation == "workflow" { passed = sh39_workflow_run(request.options); }
        else {
            text operation = "tool reference";
            if request.operation == "assetscheck" { operation = "tool assets"; }
            if request.operation == "resourcescheck" { operation = "tool resources"; }
            if request.operation == "registrationcheck" { operation = "tool register"; }
            if request.operation == "gate" { operation = "tool qualify"; }
            if request.operation == "releasepublic" { operation = "tool release-public"; }
            if request.operation == "releaseapi" { operation = "tool release-api-check"; }
            cli_workflow_command_start(command, request.options.compiler, operation);
            if request.operation != "releasepublic" && request.operation != "releaseapi" { cli_workflow_command_named_argument(command, "--root=", request.options.root); }
            if request.operation == "gate" {
                cli_workflow_command_named_argument(command, "--output=", sh39_workflow_join(directory, "gate"));
                cli_workflow_command_named_argument(command, "--gate=", request.options.gate);
                cli_workflow_command_named_argument(command, "--compiler=", request.options.compiler);
                cli_workflow_command_named_argument(command, "--source-freeze=", request.options.freeze);
                if request.options.source_project != "" { cli_workflow_command_named_argument(command, "--source-project=", request.options.source_project); }
                if request.options.baseline != "" { cli_workflow_command_named_argument(command, "--baseline=", request.options.baseline); }
                if request.options.network_profile != "" { cli_workflow_command_named_argument(command, "--load-profile=", request.options.network_profile); }
            } else if request.operation == "releasepublic" {
                cli_workflow_command_named_argument(command, "--output=", sh39_workflow_join(directory, "public-release"));
            } else if request.operation == "releaseapi" {
                cli_workflow_command_named_argument(command, "--output=", sh39_workflow_join(directory, "api-response"));
            } else { cli_workflow_command_argument(command, "--check"); }
            if request.operation == "referencecheck" { cli_workflow_command_argument(command, "--phase=all"); }
            bool captured = false;
            if command.ok { captured = sh39_process_capture(d_buffer_text(command), request.options.root, "", 900000, capture); }
            passed = captured && capture.launched && capture.complete && capture.exit_observed && capture.guarded_before_execution &&
                capture.private_limit == 268435456 && capture.job_private_limit == 268435456 &&
                !capture.root_only_process_limit &&
                capture.working_set_limit == 67108864 && capture.sample_interval_ms == 5 &&
                !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded && capture.exit_code == 0;
        }
    }
    if request.operation != "workflow" { passed = passed && sh39_hash_matches(request.options.compiler, d_buffer_text(compiler_hash)); }
    passed = passed && sh39_hash_matches(cli_self_executable(), d_buffer_text(controller_hash));
    if request.operation == "workflow" { passed = passed && sh39_hash_matches(request.options.baseline, d_buffer_text(baseline_hash)); }
    if request.options.freeze != "" { passed = passed && sh39_frozen_matches(request.options.root, request.options.freeze); }
    text stdout_path = sh39_workflow_join(directory, "operation.stdout.txt");
    text stderr_path = sh39_workflow_join(directory, "operation.stderr.txt");
    status stdout_written = file.write_bytes(stdout_path, capture.output.data, capture.output.length);
    status stderr_written = file.write_bytes(stderr_path, capture.errors.data, capture.errors.length);
    passed = passed && stdout_written.ok && stderr_written.ok;
    DBuffer report = d_buffer_create(131072);
    d_put(report, "{\"schema\":\"openc.sh39.ci_result.v1\",\"scope\":\"declarative CI operation; not a component/full-matrix substitution\",\"implementation_language\":\"OpenC\",\"operation\":");
    cli_json_text(report, request.operation);
    d_put(report, ",\"request_sha256\":"); cli_json_text(report, request_hash);
    d_put(report, ",\"controller_sha256\":"); cli_json_text(report, d_buffer_text(controller_hash));
    d_put(report, ",\"input_compiler_sha256\":"); cli_json_text(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"root\":"); cli_json_text(report, request.options.root);
    d_put(report, ",\"gate\":"); cli_json_text(report, request.options.gate);
    d_put(report, ",\"source_project\":"); cli_json_text(report, request.options.source_project);
    d_put(report, ",\"load_profile\":"); cli_json_text(report, request.options.network_profile);
    d_put(report, ",\"baseline\":"); cli_json_text(report, request.options.baseline);
    d_put(report, ",\"baseline_sha256\":"); cli_json_text(report, d_buffer_text(baseline_hash));
    d_put(report, ",\"command\":"); cli_json_text(report, d_buffer_text(command));
    d_put(report, ",\"qualification_claimed\":"); native_put_bool(report, passed && request.operation == "workflow");
    d_put(report, ",\"captured_operation\":"); sh39_ci_capture_json(report, capture);
    d_put(report, ",\"stdout\":"); cli_json_text(report, stdout_path);
    d_put(report, ",\"stderr\":"); cli_json_text(report, stderr_path);
    d_put(report, ",\"foreign_workflow_runtime_invoked\":false,\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(directory, "ci.json"), d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(command); d_buffer_destroy(controller_hash); d_buffer_destroy(compiler_hash); d_buffer_destroy(baseline_hash);
    d_buffer_destroy(capture.output); d_buffer_destroy(capture.errors);
    return passed && written;
}

unsafe i32 sh39_ci_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool ci REQUEST-FILE\n"); return 64; }
    text filename = process.argument(2);
    usize bytes;
    status sized = sh39_file_size(filename, out bytes);
    if !sized.ok { io.error("CI request cannot be measured\n"); return 64; }
    if bytes == 0 || bytes > 65536 { io.error("CI request must contain at most 64 KiB of UTF-8 JSON\n"); return 64; }
    text source;
    status loaded = file.read_text(filename, out source);
    if !loaded.ok { io.error("CI request cannot be read as UTF-8\n"); return 64; }
    Sh39CiRequest request = sh39_ci_request();
    ptr byte request_owner = reinterpret(ptr byte, &request); scope sh39_ci_request_destroy_owner(request_owner);
    bool valid = sh39_ci_parse(source, request);
    sh28_platform_release_text(source);
    if !valid { io.error("invalid declarative CI request (schema, fields, types, paths or operation)\n"); return 64; }
    DBuffer digest = d_buffer_create(65);
    bool hashed = cli_workflow_sha256(filename, digest);
    bool passed = hashed && sh39_ci_run(request, d_buffer_text(digest));
    d_buffer_destroy(digest);
    if passed { io.println("SH-39 CI operation: PASS (scope recorded; not an implicit qualification)"); return 0; }
    io.error("SH-39 CI operation: FAIL\n"); return 1;
}

usize sh39_ci_negative_count() { return 43; }
usize sh39_ci_positive_count() { return 9; }

text sh39_ci_negative_request(usize index) {
    if index == 0 { return "{}"; }
    if index == 1 { return "{\"schema\":\"wrong\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 2 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"command\":\"powershell -Command ignored\"}"; }
    if index == 3 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"out\"}"; }
    if index == 4 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":null,\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 5 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":12}"; }
    if index == 6 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"powershell\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 7 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 8 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"seed\":\"seed.exe\",\"baseline\":\"baseline.exe\"}"; }
    if index == 9 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"seed_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\",\"baseline\":\"baseline.exe\"}"; }
    if index == 10 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"seed\":\"seed.exe\",\"seed_sha256\":\"wrong\",\"baseline\":\"baseline.exe\"}"; }
    if index == 11 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\"\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 12 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"\"}"; }
    if index == 13 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":false,\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 14 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":{},\"baseline\":\"baseline.exe\"}"; }
    if index == 15 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"oper\\u0061tion\":\"freeze\",\"root\":\".\",\"output\":\"out\"}"; }
    if index == 16 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\"} trailing"; }
    if index == 17 { return "{\"schema\":{},\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 18 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"f\",\"seed\":2,\"seed_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\",\"baseline\":\"baseline.exe\"}"; }
    if index == 19 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"resourcescheck\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"compiler_sha256\":\"short\"}"; }
    if index == 20 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"compiler\":\"openc.exe\"}"; }
    if index == 21 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"f\",\"compiler\":\"openc.exe\",\"baseline\":\"baseline.exe\"}"; }
    if index == 22 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\"bad\\u0000path\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 23 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\"\\ud83c\",\"output\":\"out\"}"; }
    if index == 24 { return "[]"; }
    if index == 25 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",}"; }
    if index == 26 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"root\":\".\",\"output\":\"out\"}"; }
    if index == 27 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\"bad\\\"quoted-path\",\"output\":\"build-output/sh39-ci-contract-output\"}"; }
    if index == 28 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\"}"; }
    if index == 29 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":\"\"}"; }
    if index == 30 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":null}"; }
    if index == 31 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":\"bad\\u0000path\"}"; }
    if index == 32 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":\"baseline.exe\",\"baseline\":\"other.exe\"}"; }
    if index == 33 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"ba\\u0073eline\":\"baseline.exe\"}"; }
    if index == 34 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"baseline\":\"baseline.exe\"}"; }
    if index == 35 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"resourcescheck\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"baseline\":\"baseline.exe\"}"; }
    if index == 36 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"assetscheck\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"baseline\":\"baseline.exe\"}"; }
    if index == 37 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":\"bad\\\"input.exe\"}"; }
    if index == 38 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":\"\\ud83c\"}"; }
    if index == 39 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"workflow\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"source_freeze\":\"freeze.json\",\"baseline\":\"bad*input.exe\"}"; }
    if index == 40 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"referencecheck\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"baseline\":\"baseline.exe\"}"; }
    if index == 41 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"registrationcheck\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"baseline\":\"baseline.exe\"}"; }
    if index == 42 { return "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"freeze\",\"root\":\".\",\"output\":\"build-output/sh39-ci-contract-output\",\"compiler_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\"}"; }
    return "";
}

unsafe bool sh39_ci_contract_tests() {
    usize index = 0;
    while index < sh39_ci_negative_count() {
        Sh39CiRequest request = sh39_ci_request();
        ptr byte request_owner = reinterpret(ptr byte, &request); scope sh39_ci_request_destroy_owner(request_owner);
        if sh39_ci_parse(sh39_ci_negative_request(index), request) { return false; }
        index = index + 1;
    }
    if sh39_ci_negative_request(index) != "" { return false; }
    index = 0;
    while index < sh39_ci_positive_count() {
        text operation = "freeze";
        if index == 1 { operation = "workflow"; }
        if index == 2 { operation = "referencecheck"; }
        if index == 3 { operation = "assetscheck"; }
        if index == 4 { operation = "resourcescheck"; }
        if index == 5 { operation = "registrationcheck"; }
        if index == 6 { operation = "workflow"; }
        if index == 7 { operation = "resourcescheck"; }
        if index == 8 { operation = "freeze"; }
        DBuffer source = d_buffer_create(4096);
        d_put(source, "{\"schema\":\"openc.sh39.ci_request.v1\",\"root\":\".\",\"output\":\"build-output/ci-contract-output\",\"operation\":");
        cli_json_text(source, operation);
        if index == 1 || index == 6 { d_put(source, ",\"source_freeze\":\"build-output/frozen.json\",\"baseline\":\"qualification-inputs/baseline.exe\""); }
        if index == 6 { d_put(source, ",\"seed\":\"qualification-inputs/seed.exe\",\"seed_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\""); }
        if index == 7 || index == 8 { d_put(source, ",\"compiler\":\"qualification-inputs/compiler.exe\",\"compiler_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\""); }
        d_put(source, "}");
        Sh39CiRequest request = sh39_ci_request();
        ptr byte request_owner = reinterpret(ptr byte, &request); scope sh39_ci_request_destroy_owner(request_owner);
        bool accepted = source.ok && sh39_ci_parse(d_buffer_text(source), request);
        if operation == "workflow" { accepted = accepted && request.options.baseline != ""; }
        else { accepted = accepted && request.options.baseline == ""; }
        d_buffer_destroy(source);
        if !accepted { return false; }
        index = index + 1;
    }
    return true;
}
