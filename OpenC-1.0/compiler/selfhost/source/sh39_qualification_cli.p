import system.file;
import system.memory;
import system.text;

unsafe status sh39_script_cli_rename(text source, text target) {
    ptr byte from = sh28_platform_utf16(source);
    ptr byte to = sh28_platform_utf16(target);
    if from == null || to == null { memory.free(from); memory.free(to); return status{code = 3}; }
    scope memory.free(from); scope memory.free(to);
    usize[3] arguments = {sh28_address(from), sh28_address(to), 0};
    usize returned = 0;
    status moved = sh39_host_call("MoveFileExW", reinterpret(ptr byte, &arguments), 3, returned);
    if !moved.ok || returned == 0 { return status{code = 3}; }
    return status{code = 0};
}

text sh39_script_cli_name(usize index) {
    text names = "expression\0short-circuit\0production-owner-cleanup\0script-unicode-arguments\0persistent-no-replay\0failed-cell-does-not-execute\0duplicate-does-not-commit\0cross-cell-ref\0type-never-executes\0multiline\0incomplete-eof\0cleanup-after-failure-and-reset\0export-session\0export-fresh-equivalence\0load-save\0saved-fresh-equivalence\0build-file\0run-file\0generated-program-tool-absent\0";
    if index >= 19 { return ""; } return sh39_ci_table_value(names, index);
}

text sh39_script_cli_expected(usize index) {
    text values = "3\n\0false\n\0done3\n\0Україна 世界\n2\0once\n2\ni32\nx : i32 = 2\n2\n\02\n\02\n\09\n\0i32\n2\n\042\n\0\0now\nbye\n\0start\n6\0start\n6\0loaded\n17\n17\n\0loaded\n\0\0native 世界\n\0native 世界\n\0";
    if index >= 19 { return ""; } return sh39_ci_table_value(values, index);
}

unsafe text sh39_script_cli_input(usize index, text directory) {
    if index == 4 { return "i32 x=1; io.println(\"once\");\nx=x+1; x\n:type x+2\n:vars\nx\n:quit\n"; }
    if index == 5 { return "i32 x=2;\nio.print(\"bad\"); i32 wrong=true;\nx\n:quit\n"; }
    if index == 6 { return "i32 x=2;\ni32 x=3;\nx\n:quit\n"; }
    if index == 7 { return "i32 x=2;\nref i32 r=x;\nr=9;\nx\n:quit\n"; }
    if index == 8 { return "i32 x=2;\n:type x=x+1\nx\n:quit\n"; }
    if index == 9 { return "i32 twice(i32 x){\nreturn x*2;\n}\ntwice(21)\n:quit\n"; }
    if index == 10 { return "i32 twice(i32 x){\n"; }
    if index == 11 { return "void bye(){io.println(\"bye\");} scope bye(); io.println(\"now\");\ni32 bad=true;\n:reset\n:quit\n"; }
    if index == 12 { return text.concat("void emit(i32 n){io.print(n);} io.println(\"start\"); i32 x=5;\nx=x+1; emit(x);\n:export ", text.concat(sh39_workflow_join(directory, "exported.p"), "\n:quit\n")); }
    if index == 14 { return text.concat(":load ", text.concat(sh39_workflow_join(directory, "load.p"), text.concat("\nloaded\n:save ", text.concat(sh39_workflow_join(directory, "saved.p"), "\n:quit\n")))); }
    return "";
}

unsafe bool sh39_script_cli_environment(text directory, ref DBuffer environment) {
    DBuffer restricted = d_buffer_create(65536);
    ptr byte owner = reinterpret(ptr byte, &restricted); scope d_buffer_destroy_owner(owner);
    if !sh39_migration_environment(directory, restricted) { return false; }
    usize cursor = 0;
    while cursor + 2 < restricted.length {
        usize start = cursor;
        while cursor + 1 < restricted.length && (*(restricted.data + cursor) != cast(byte, 0) || *(restricted.data + cursor + 1) != cast(byte, 0)) { cursor = cursor + 2; }
        if cursor + 1 >= restricted.length || cursor == start { return false; }
        bool path_entry = cursor - start >= 10 && sh39_host_number(restricted.data, start, 2) == 80 &&
            sh39_host_number(restricted.data, start + 2, 2) == 65 && sh39_host_number(restricted.data, start + 4, 2) == 84 &&
            sh39_host_number(restricted.data, start + 6, 2) == 72 && sh39_host_number(restricted.data, start + 8, 2) == 61;
        if !path_entry { d_put_raw(environment, restricted.data + start, cursor - start + 2); }
        cursor = cursor + 2;
    }
    ptr byte system = memory.alloc(65536); if system == null { return false; } scope memory.free(system);
    usize returned = 0; usize[2] arguments = {sh28_address(system), 32768};
    status found = sh39_host_call("GetSystemDirectoryW", reinterpret(ptr byte, &arguments), 2, returned);
    if !found.ok || returned == 0 || returned >= 32768 { return false; }
    ptr byte wide = sh28_platform_utf16("PATH="); if wide == null { return false; }
    d_put_raw(environment, wide, 10); memory.free(wide); d_put_raw(environment, system, (returned + 1) * 2);
    d_put_byte(environment, 0); d_put_byte(environment, 0);
    return environment.ok && sh39_capture_environment_valid(environment.data);
}

unsafe bool sh39_script_cli_stream(ref DBuffer actual, text expected) {
    DBuffer normalized = d_buffer_create(actual.length + 1);
    bool valid = sh39_ref_normalize(actual, normalized) && d_buffer_text(normalized) == expected;
    d_buffer_destroy(normalized); return valid;
}

unsafe void sh39_script_cli_case(ref Sh39RetainedRun run, usize index, text copied, text directory,
    ref DBuffer environment, bool ready, ref DBuffer report) {
    DBuffer command = d_buffer_create(32768); text action = "repl"; text input = sh39_script_cli_input(index, directory);
    if index < 3 { action = "eval"; }
    if index == 3 || index == 13 || index == 15 { action = "script"; }
    if index == 16 { action = "build"; } if index == 17 { action = "run"; }
    if index == 18 { action = ""; }
    text executable = copied; if index == 18 { executable = sh39_workflow_join(directory, "independent.exe"); }
    sh39_scripting_command(command, executable, action);
    if index == 0 { sh39_scripting_argument(command, "1 + 2"); }
    if index == 1 { sh39_scripting_argument(command, "false && (1 / 0 == 0)"); }
    if index == 2 { sh39_scripting_argument(command, "void done(){io.print(\"done\");} scope done(); 1+2"); }
    if index == 3 {
        sh39_scripting_argument(command, sh39_workflow_join(directory, "arguments.p")); d_put(command, " --");
        sh39_scripting_argument(command, "Україна 世界"); sh39_scripting_argument(command, "two words");
    }
    if index == 13 { sh39_scripting_argument(command, sh39_workflow_join(directory, "exported.p")); }
    if index == 15 { sh39_scripting_argument(command, sh39_workflow_join(directory, "saved.p")); }
    if index == 16 || index == 17 { sh39_scripting_argument(command, sh39_workflow_join(directory, "hello.p")); }
    if index == 16 { cli_workflow_command_named_argument(command, "--output=", sh39_workflow_join(directory, "independent.exe")); d_put(command, " --no-cache"); }
    text withheld = sh39_workflow_join(directory, "tool-withheld.bin"); bool hidden = false;
    if ready && index == 18 { status renamed = sh39_script_cli_rename(copied, withheld); hidden = renamed.ok; ready = hidden; }
    Sh39Capture capture = sh39_capture_create(4194304);
    bool observed = ready && command.ok && environment.ok && sh39_process_capture_extended(d_buffer_text(command), directory, input,
        120000, 268435456, 268435456, 67108864, false, environment.data, null, capture);
    bool restored = index != 18;
    if hidden { status renamed = sh39_script_cli_rename(withheld, copied); restored = renamed.ok; }
    i32 code = 0; if index == 10 { code = 1; }
    bool diagnostic = capture.errors.length == 0;
    if index == 5 || index == 6 || index == 11 { diagnostic = native_contains(d_buffer_text(capture.errors), "OPENC-") || native_contains(d_buffer_text(capture.errors), "SH28-CHECK"); }
    if index == 10 { diagnostic = native_contains(d_buffer_text(capture.errors), "SH28-INCOMPLETE"); }
    bool completed = observed && sh39_eval_completed(capture);
    bool passed = completed && capture.exit_code == code && sh39_script_cli_stream(capture.output, sh39_script_cli_expected(index)) && diagnostic && restored;
    sh39_retained_row(run, sh39_script_cli_name(index), command, capture, completed, passed, report);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); sh28_platform_release_text(withheld);
    if index == 18 { sh28_platform_release_text(executable); }
    if index == 12 || index == 14 { sh28_platform_release_text(input); }
}

unsafe bool sh39_script_cli_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "script-cli", "compiler/selfhost/verify_sh28_script_cli.py",
        "487a556b57c3349c9764302010602ce3168b95cf78c73f74767c63b797e730bd", 22, report);
    ptr byte owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(owner);
    text directory = sh39_workflow_join(output, "foreign workbench 世界"); text copied = sh39_workflow_join(directory, "openc.exe");
    bool ready = run.admitted && cli_release_ensure_directory(directory) && sh39_content_gate_copy(compiler, copied) &&
        sh39_hash_matches(copied, d_buffer_text(run.compiler_hash)) && sh39_content_gate_only(directory, "openc.exe\n");
    Sh39Capture empty = sh39_capture_create(1); DBuffer command = d_buffer_create(1);
    sh39_retained_row(run, "fresh-package-contains-only-exact-executable", command, empty, ready, ready, report);
    ready = ready && sh39_write_new(sh39_workflow_join(directory, "arguments.p"), "import system.process; import system.io; io.println(process.argument(0)); io.print(process.argument_count());") &&
        sh39_write_new(sh39_workflow_join(directory, "load.p"), "io.println(\"loaded\"); i32 loaded=17; loaded") &&
        sh39_write_new(sh39_workflow_join(directory, "hello.p"), "import system.io; i32 main(){io.println(\"native 世界\");return 0;}");
    DBuffer environment = d_buffer_create(65536); bool restricted = ready && sh39_script_cli_environment(directory, environment);
    sh39_retained_row(run, "explicit-system32-only-child-environment-no-OPENC-root", command, empty, restricted, restricted, report);
    usize index = 0; while index < 19 { sh39_script_cli_case(run, index, copied, directory, environment, restricted, report); index = index + 1; }
    bool unchanged = ready && sh39_hash_matches(compiler, d_buffer_text(run.compiler_hash)) && sh39_hash_matches(copied, d_buffer_text(run.compiler_hash));
    sh39_retained_row(run, "original-and-restored-copied-compiler-unchanged", command, empty, unchanged, unchanged, report);
    d_buffer_destroy(command); d_buffer_destroy(environment); sh39_capture_destroy_owner(reinterpret(ptr byte, &empty));
    sh28_platform_release_text(directory); sh28_platform_release_text(copied); return sh39_retained_finish(run, 22, report);
}

unsafe bool sh39_qualification_ci_exit_contract() {
    Sh39Capture sample = sh39_capture_create(1); DBuffer result = d_buffer_create(8192); bool valid = true;
    usize index = 0;
    while index < 5 {
        result.length = 0; sample.launched = index != 0; sample.exit_observed = index >= 2;
        if index == 2 { sample.exit_code = -2147483647 - 1; } if index == 3 { sample.exit_code = -1; } if index == 4 { sample.exit_code = 0; }
        sh39_ci_capture_json(result, sample);
        text expected = "null"; if index == 2 { expected = "-2147483648"; } if index == 3 { expected = "-1"; } if index == 4 { expected = "0"; }
        if index == 0 { valid = valid && d_buffer_text(result) == "null"; }
        else { valid = valid && sh39_json_field(d_buffer_text(result), "exit_code") == expected; }
        index = index + 1;
    }
    d_buffer_destroy(result); sh39_capture_destroy_owner(reinterpret(ptr byte, &sample)); return valid;
}

unsafe bool sh39_qualification_ci_request(ref Sh39ReferenceGate gate, text id, text source, i32 expected) {
    text filename = sh39_workflow_join(gate.output, text.concat(id, ".json"));
    bool written = sh39_write_new(filename, source);
    DBuffer command = d_buffer_create(32768); sh39_scripting_command(command, gate.compiler, "tool ci"); sh39_scripting_argument(command, filename);
    DBuffer output = d_buffer_create(4194304); DBuffer errors = d_buffer_create(4194304);
    bool passed = written && sh39_gate_run(gate, text.concat(id, ":command"), command, gate.root, "", expected, 900000, output, errors);
    if expected == 64 { passed = passed && output.length == 0 && native_contains(d_buffer_text(errors), "invalid declarative CI request"); }
    d_buffer_destroy(command); d_buffer_destroy(output); d_buffer_destroy(errors); sh28_platform_release_text(filename); return passed;
}

unsafe bool sh39_qualification_ci_operation(ref Sh39ReferenceGate gate, text operation, text baseline, bool reject_binding, bool reject_workflow) {
    text id = operation; if reject_binding { id = "compiler-identity-mismatch"; } if reject_workflow { id = "workflow-rejects-invalid-freeze-before-recursion"; }
    text destination = sh39_workflow_join(gate.output, text.concat(id, "-output"));
    DBuffer request = d_buffer_create(32768); d_put(request, "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":"); cli_json_text(request, operation);
    d_put(request, ",\"root\":"); cli_json_text(request, gate.root); d_put(request, ",\"output\":"); cli_json_text(request, destination);
    if reject_workflow {
        text invalid_freeze = sh39_workflow_join(gate.output, "invalid-freeze.json");
        bool written = sh39_write_new(invalid_freeze, "{}\n");
        if !written { request.ok = false; }
        d_put(request, ",\"source_freeze\":"); cli_json_text(request, invalid_freeze);
        d_put(request, ",\"baseline\":"); cli_json_text(request, baseline); sh28_platform_release_text(invalid_freeze);
        if !sh39_hash_matches(baseline, sh39_retention_baseline_digest()) { request.ok = false; }
    } else {
        d_put(request, ",\"compiler\":"); cli_json_text(request, gate.compiler);
        d_put(request, ",\"compiler_sha256\":");
        text digest = d_buffer_text(gate.compiler_sha);
        if reject_binding { digest = "0000000000000000000000000000000000000000000000000000000000000000"; }
        cli_json_text(request, digest);
    }
    d_put(request, "}"); i32 expected = 0; if reject_binding || reject_workflow { expected = 1; }
    bool observed = request.ok && sh39_qualification_ci_request(gate, id, d_buffer_text(request), expected);
    text report_path = sh39_workflow_join(destination, "ci.json"); DBuffer result = sh39_library_read(report_path, 131072); text document = d_buffer_text(result);
    bool valid = observed && result.ok && sh39_json_valid(document) && sh39_json_field(document, "schema") == "\"openc.sh39.ci_result.v1\"" &&
        sh39_qualification_text_field(document, "operation", operation) && sh39_json_field(document, "qualification_claimed") == "false" &&
        sh39_json_field(document, "foreign_workflow_runtime_invoked") == "false" &&
        sh39_qualification_text_field(document, "controller_sha256", d_buffer_text(gate.compiler_sha)) &&
        sh39_qualification_text_field(document, "input_compiler_sha256", d_buffer_text(gate.compiler_sha));
    if reject_binding || reject_workflow {
        valid = valid && sh39_json_field(document, "status") == "\"FAIL\"" && sh39_json_field(document, "captured_operation") == "null";
    } else if operation == "freeze" {
        valid = valid && sh39_json_field(document, "status") == "\"PASS\"" && sh39_json_field(document, "captured_operation") == "null" &&
            sh39_frozen_matches(gate.root, sh39_workflow_join(destination, "source-freeze.json"));
    } else {
        text captured = sh39_json_field(document, "captured_operation");
        valid = valid && sh39_json_field(document, "status") == "\"PASS\"" && sh39_json_field(captured, "launched") == "true" &&
            sh39_json_field(captured, "guarded_before_execution") == "true" && sh39_json_field(captured, "complete") == "true" &&
            sh39_json_field(captured, "exit_observed") == "true" && sh39_json_field(captured, "exit_code") == "0" &&
            sh39_json_field(captured, "timed_out") == "false" && sh39_json_field(captured, "memory_exceeded") == "false" &&
            sh39_json_field(captured, "output_exceeded") == "false" && sh39_json_field(captured, "root_only_process_limit") == "false" &&
            sh39_json_integer(captured, "private_limit_bytes") == 268435456 && sh39_json_integer(captured, "job_private_limit_bytes") == 268435456 &&
            sh39_json_integer(captured, "working_set_limit_bytes") == 67108864 && sh39_json_integer(captured, "sample_interval_ms") == 5;
    }
    if operation == "releasepublic" && !reject_binding && !reject_workflow {
        text public_path = sh39_workflow_join(destination, "public-release/report.json");
        text transport_path = sh39_workflow_join(destination, "public-release/transport.json");
        DBuffer publication = sh39_library_read(public_path, 65536); DBuffer transport = sh39_library_read(transport_path, 16384);
        valid = valid && publication.ok && transport.ok &&
            sh39_library_field(d_buffer_text(publication), "schema") == "openc.sh27_public_release_verification.v1" &&
            sh39_library_field(d_buffer_text(publication), "status") == "PASS" && sh39_json_integer(d_buffer_text(publication), "assets_verified") == 15 &&
            sh39_library_raw(d_buffer_text(publication), "publication_attempted") == "false" &&
            sh39_library_field(d_buffer_text(transport), "schema") == "openc.sh39.release_transport_contract.v1" &&
            sh39_library_field(d_buffer_text(transport), "status") == "PASS" &&
            sh39_library_raw(d_buffer_text(transport), "locked_cleanup_failure_rejected_and_prior_failure_does_not_skip_removal") == "true" &&
            sh39_json_integer(d_buffer_text(transport), "oversized_body_http_status") == 200 && sh39_json_integer(d_buffer_text(transport), "missing_release_http_status") == 404;
        d_buffer_destroy(publication); d_buffer_destroy(transport); sh28_platform_release_text(public_path); sh28_platform_release_text(transport_path);
    }
    if operation == "releaseapi" && !reject_binding && !reject_workflow {
        text api_path = sh39_workflow_join(destination, "api-response/report.json");
        DBuffer api = sh39_library_read(api_path, 16384); text body = d_buffer_text(api);
        valid = valid && api.ok && sh39_library_field(body, "schema") == "openc.sh39.release_api_contract.v1" &&
            sh39_library_field(body, "status") == "PASS" && sh39_library_field(body, "executing_tool_sha256") == d_buffer_text(gate.compiler_sha) &&
            sh39_json_integer(body, "anonymous_http_status") == 200 && sh39_json_integer(body, "invalid_bearer_http_status") == 401 &&
            sh39_json_integer(body, "redirect_http_status") == 302 && sh39_library_raw(body, "credential_environment_read") == "false" &&
            sh39_library_raw(body, "mutating_http_request_sent") == "false" && sh39_library_raw(body, "publication_attempted") == "false";
        d_buffer_destroy(api); sh28_platform_release_text(api_path);
    }
    sh39_gate_case(gate, id, valid);
    if operation == "freeze" && !reject_binding && !reject_workflow {
        DBuffer digest = d_buffer_create(65); bool hashed = cli_workflow_sha256(report_path, digest);
        bool rejected = request.ok && sh39_qualification_ci_request(gate, "freeze-reused-output", d_buffer_text(request), 1);
        sh39_gate_case(gate, "reused-CI-output-rejected-without-report-overwrite", hashed && rejected && sh39_hash_matches(report_path, d_buffer_text(digest)));
        d_buffer_destroy(digest);
    }
    d_buffer_destroy(request); d_buffer_destroy(result); sh28_platform_release_text(destination); sh28_platform_release_text(report_path); return valid;
}

unsafe bool sh39_qualification_ci_gate(text compiler, text root, text output, text baseline, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-ci-controller", false);
    sh39_gate_assert(gate, "CI-controller-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci.p"));
    sh39_gate_assert(gate, "CI-build-receipt-and-size-contracts", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_build_check.p") && sh39_ci_build_contracts());
    sh39_gate_assert(gate, "CI-exact-binary-release-contracts", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_release.p") &&
        sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_release_inspect.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_release_publish.p") &&
        sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_release_tests.p") && sh39_ci_release_contracts());
    sh39_gate_assert(gate, "CI-native-gate-contract-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_gate_requests.p"));
    sh39_gate_assert(gate, "CI-all-inputs-freeze-contract-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_ci_freeze_tests.p"));
    sh39_gate_assert(gate, "CI-public-release-implementation-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_public.p"));
    sh39_gate_assert(gate, "CI-public-transport-implementation-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_http.p"));
    sh39_gate_assert(gate, "CI-release-api-implementation-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_api.p"));
    sh39_gate_assert(gate, "CI-release-assembly-implementation-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_assembly.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_assembly_tests.p"));
    DBuffer assembly_report = d_buffer_create(1048576);
    bool assembled = sh39_release_assembly_tests(compiler, root, sh39_reference_path(gate.output, "release-assembly"), assembly_report);
    sh39_gate_case(gate, "52-native-release-assembly-manifests-Unicode-ZIP64-source-references-and-failure-regressions", assembled &&
        sh39_library_field(d_buffer_text(assembly_report), "status") == "PASS" && sh39_json_integer(d_buffer_text(assembly_report), "cases_total") == 52 &&
        sh39_json_integer(d_buffer_text(assembly_report), "cases_passed") == 52 && sh39_json_integer(d_buffer_text(assembly_report), "failures") == 0);
    d_buffer_destroy(assembly_report);
    DBuffer release_contracts = d_buffer_create(1048576);
    bool release_tested = sh39_release_contract_tests(compiler, root, sh39_reference_path(gate.output, "release-contracts"), release_contracts);
    sh39_gate_case(gate, "350-native-release-evidence-policy-io-archive-set-cli-and-git-intent-regressions", release_tested &&
        sh39_library_field(d_buffer_text(release_contracts), "status") == "PASS" && sh39_json_integer(d_buffer_text(release_contracts), "cases_total") == 9 &&
        sh39_json_integer(d_buffer_text(release_contracts), "cases_passed") == 9 && sh39_json_integer(d_buffer_text(release_contracts), "failures") == 0);
    d_buffer_destroy(release_contracts);
    DBuffer hosted_contracts = d_buffer_create(1048576);
    bool hosted_tested = sh39_release_hosted_tests(compiler, root, sh39_reference_path(gate.output, "release-hosted"), hosted_contracts);
    sh39_gate_case(gate, "75-native-hosted-provenance-archive-upload-cache-reuse-and-fail-closed-regressions", hosted_tested &&
        sh39_library_field(d_buffer_text(hosted_contracts), "status") == "PASS" && sh39_json_integer(d_buffer_text(hosted_contracts), "cases_total") == 75 &&
        sh39_json_integer(d_buffer_text(hosted_contracts), "cases_passed") == 75 && sh39_json_integer(d_buffer_text(hosted_contracts), "failures") == 0);
    d_buffer_destroy(hosted_contracts);
    sh39_gate_case(gate, "all-nine-positive-and-43-negative-parser-contracts", sh39_ci_positive_count() == 9 && sh39_ci_negative_count() == 43 &&
        sh39_ci_contract_tests() && sh39_workflow_qualification_profile_contract_tests());
    sh39_gate_case(gate, "three-valid-and-seventeen-invalid-native-gate-request-contracts", sh39_ci_gate_request_contracts());
    sh39_gate_case(gate, "all-workflows-actions-scripts-bound-and-tampering-rejected", sh39_ci_freeze_contracts(sh39_reference_path(gate.output, "freeze-contracts")));
    sh39_gate_case(gate, "null-and-signed-process-exit-metadata", sh39_qualification_ci_exit_contract());
    usize index = 0;
    while index < 43 {
        DBuffer id = d_buffer_create(64); d_put(id, "invalid-request-"); d_put_usize(id, index);
        bool rejected = sh39_qualification_ci_request(gate, d_buffer_text(id), sh39_ci_negative_request(index), 64);
        sh39_gate_case(gate, d_buffer_text(id), rejected); d_buffer_destroy(id); index = index + 1;
    }
    text[7] operations = {"freeze", "referencecheck", "assetscheck", "resourcescheck", "registrationcheck", "releasepublic", "releaseapi"}; index = 0;
    while index < 7 { sh39_qualification_ci_operation(gate, operations[index], baseline, false, false); index = index + 1; }
    sh39_qualification_ci_operation(gate, "assetscheck", baseline, true, false);
    sh39_qualification_ci_operation(gate, "workflow", baseline, false, true);
    sh39_qualification_ci_native_operation(gate, false); sh39_qualification_ci_native_operation(gate, true);
    DBuffer match_report = d_buffer_create(16384);
    sh39_gate_assert(gate, "audit-matcher-implementation-and-contracts-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_audit_match.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_audit_match_tests.p"));
    sh39_gate_case(gate, "single-pass-dependency-census-retains-naive-full-name-import-overlap-and-bounds", sh39_audit_match_contracts(match_report)); d_buffer_destroy(match_report);
    DBuffer controller_report = d_buffer_create(1048576);
    bool controller_checked = sh39_release_controller_tests(compiler, root, sh39_reference_path(gate.output, "release-controller"), controller_report);
    sh39_gate_case(gate, "forty-six-native-release-controller-approved-artifact-legacy-and-publication-regressions", controller_checked &&
        sh39_library_field(d_buffer_text(controller_report), "status") == "PASS" && sh39_json_integer(d_buffer_text(controller_report), "cases_total") == 46 &&
        sh39_json_integer(d_buffer_text(controller_report), "cases_passed") == 46 && sh39_json_integer(d_buffer_text(controller_report), "failures") == 0);
    d_buffer_destroy(controller_report);
    DBuffer parallel_report = d_buffer_create(1048576);
    bool parallel_checked = sh39_parallel_tests(compiler, root, sh39_reference_path(gate.output, "parallel-controller"), parallel_report);
    sh39_gate_case(gate, "twenty-one-native-parallel-request-statistics-and-actual-paired-build-contracts", parallel_checked && sh39_library_field(d_buffer_text(parallel_report), "status") == "PASS" &&
        sh39_json_integer(d_buffer_text(parallel_report), "cases_total") == 21 && sh39_json_integer(d_buffer_text(parallel_report), "cases_passed") == 21 && sh39_json_integer(d_buffer_text(parallel_report), "failures") == 0);
    d_buffer_destroy(parallel_report);
    sh39_gate_case(gate, "twenty-one-native-worker-memory-boundary-and-malformed-proof-contracts", sh39_worker_tradeoff_contracts());
    sh39_gate_case(gate, "native-source-worker-request-current-policy-timing-and-exact-diagnostic-stream-contracts", sh39_chunks_accounting_contracts() && sh39_chunks_request_contracts() && sh39_chunks_protocol_contracts());
    DBuffer order_report = d_buffer_create(1048576); bool order_checked = sh39_object_order_tests(compiler, root, sh39_reference_path(gate.output, "object-order"), order_report);
    sh39_gate_case(gate, "canonical-link-input-order-permutations-failures-and-four-actual-build-modes", order_checked && sh39_library_field(d_buffer_text(order_report), "status") == "PASS" && sh39_json_integer(d_buffer_text(order_report), "cases_total") == 3 && sh39_json_integer(d_buffer_text(order_report), "cases_passed") == 3 && sh39_json_integer(d_buffer_text(order_report), "failures") == 0);
    sh39_gate_case(gate, "native-flow-request-regression-limit-statistics-and-all-1024-acceptance-combinations", sh39_flow_shape(sh39_flow_test_request()) && sh39_flow_limit_contracts() && sh39_flow_accept_contracts() && sh39_flow_statistics_contracts());
    sh39_gate_case(gate, "advisory-policy-all-128-decisions-six-proofs-and-strict-workflow-request-shapes", sh39_assessment_contracts() && sh39_assessment_worker_contracts() && sh39_assessment_request_contracts());
    sh39_gate_case(gate, "primary-production-source-translation-and-explicit-cache-mode-contracts", sh39_production_contracts());
    sh39_gate_case(gate, "deferred-research-pinned-catalog-preserved-workflows-no-product-waiver-and-tamper-rejection", sh39_deferred_contracts(root) && sh39_tool_review_contracts(root));
    sh39_gate_case(gate, "native-release-workflow-strict-request-and-owner-mode-contracts", sh39_release_workflow_contracts());
    DBuffer demo_report = d_buffer_create(8388608); bool demos = sh39_demos_gate(compiler, root, sh39_reference_path(output, "demos"), false, demo_report);
    sh39_gate_case(gate, "all-six-maintained-demos-public-cli-check-and-run-exact-output", demos && sh39_json_integer(d_buffer_text(demo_report), "cases_total") == 12 && sh39_json_integer(d_buffer_text(demo_report), "cases_passed") == 12);
    sh39_gate_case(gate, "native-release-workflow-actual-intent-and-preserved-github-mode-output", sh39_release_workflow_e2e(output));
    d_buffer_destroy(demo_report); d_buffer_destroy(order_report); bool passed = sh39_gate_finish(gate, 75, report); sh39_gate_destroy(gate); return passed;
}

unsafe bool sh39_qualification_ci_native_operation(ref Sh39ReferenceGate gate, bool reject_binding) {
    text id = "native-runtime-gate"; if reject_binding { id = "native-gate-wrong-identity-before-launch"; }
    text destination = sh39_reference_path(gate.output, text.concat(id, "-output"));
    text freeze = sh39_reference_path(gate.output, "freeze-output/source-freeze.json");
    DBuffer request = d_buffer_create(32768); d_put(request, "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":\"gate\",\"gate\":\"sh39-compiler-runtime\",\"root\":");
    sh39_json_text(request, gate.root); d_put(request, ",\"output\":"); sh39_json_text(request, destination); d_put(request, ",\"source_freeze\":"); sh39_json_text(request, freeze);
    d_put(request, ",\"compiler\":"); sh39_json_text(request, gate.compiler); d_put(request, ",\"compiler_sha256\":");
    text digest = d_buffer_text(gate.compiler_sha); if reject_binding { digest = "0000000000000000000000000000000000000000000000000000000000000000"; }
    sh39_json_text(request, digest); d_put_byte(request, 125); i32 expected = 0; if reject_binding { expected = 1; }
    bool observed = request.ok && sh39_qualification_ci_request(gate, id, d_buffer_text(request), expected);
    DBuffer receipt = sh39_gate_read(sh39_reference_path(destination, "ci.json"), 131072); text result = d_buffer_text(receipt);
    bool valid = observed && receipt.ok && sh39_json_valid(result) && sh39_qualification_text_field(result, "operation", "gate") &&
        sh39_qualification_text_field(result, "gate", "sh39-compiler-runtime") && sh39_json_field(result, "qualification_claimed") == "false" &&
        sh39_json_field(result, "foreign_workflow_runtime_invoked") == "false" && sh39_qualification_text_field(result, "controller_sha256", d_buffer_text(gate.compiler_sha)) &&
        sh39_qualification_text_field(result, "input_compiler_sha256", d_buffer_text(gate.compiler_sha));
    text captured = sh39_json_field(result, "captured_operation");
    if reject_binding { valid = valid && sh39_qualification_text_field(result, "status", "FAIL") && captured == "null"; }
    else {
        valid = valid && sh39_qualification_text_field(result, "status", "PASS") && sh39_json_field(captured, "launched") == "true" &&
            sh39_json_field(captured, "complete") == "true" && sh39_json_field(captured, "guarded_before_execution") == "true" && sh39_json_field(captured, "exit_observed") == "true" &&
            sh39_json_integer(captured, "exit_code") == 0 && sh39_json_integer(captured, "private_limit_bytes") == 268435456 &&
            sh39_json_integer(captured, "job_private_limit_bytes") == 268435456 && sh39_json_integer(captured, "working_set_limit_bytes") == 67108864 &&
            sh39_json_integer(captured, "sample_interval_ms") == 5 && sh39_json_field(captured, "root_only_process_limit") == "false" &&
            sh39_json_field(captured, "timed_out") == "false" && sh39_json_field(captured, "memory_exceeded") == "false" && sh39_json_field(captured, "output_exceeded") == "false";
    }
    sh39_gate_case(gate, id, valid); d_buffer_destroy(request); d_buffer_destroy(receipt); return valid;
}

text sh39_cli_case_name(usize index) {
    if index == 0 { return "help"; }
    if index == 1 { return "version"; }
    if index == 2 { return "target"; }
    if index == 3 { return "explain_active_rule"; }
    if index == 4 { return "explain_historical_diagnostic"; }
    if index == 5 { return "explain_unknown_rule"; }
    if index == 6 { return "check_valid"; }
    if index == 7 { return "check_lexical_diagnostic"; }
    if index == 8 { return "check_flow_diagnostic"; }
    if index == 9 { return "check_semantic_diagnostic"; }
    if index == 10 { return "run_demo"; }
    if index == 11 { return "run_program_arguments"; }
    return "";
}

unsafe text sh39_retained_trim(text value) {
    usize first = 0; usize last = text.byte_length(value);
    while first < last && byte_at_or_zero(value, first) <= 32 { first = first + 1; }
    while last > first && byte_at_or_zero(value, last - 1) <= 32 { last = last - 1; }
    return project_slice(value, first, last - first);
}

unsafe bool sh39_cli_record(text filename, usize index) {
    text source; status loaded = file.read_text(filename, out source);
    if !loaded.ok { return false; }
    scope sh28_platform_release_text(source);
    if !sh39_json_valid(source) { return false; }
    if index == 6 {
        text stages = sh39_json_field(source, "stages");
        return sh39_json_field(source, "schema") == "\"openc.check.v1\"" && sh39_json_field(source, "status") == "\"PASS\"" &&
            sh39_json_integer(stages, "project") == 0 && sh39_json_integer(stages, "flow") == 0 && sh39_json_integer(stages, "semantic_ir") == 0;
    }
    text diagnostics = sh39_json_field(source, "machine_diagnostics");
    text field = "project"; text expected = "ERROR OPENC-LEX-COMMENT-001";
    if index == 8 { field = "flow"; expected = "OPENC-SAFE-INIT-001"; }
    if index == 9 { field = "semantic_ir"; expected = "SEMANTIC_ERROR"; }
    text stream = sh39_decoded_field(diagnostics, field);
    bool valid = native_contains(stream, expected);
    if index == 7 { valid = valid && sh39_json_field(source, "status") == "\"FAIL\""; }
    if stream != "" { sh28_platform_release_text(stream); }
    return valid;
}

unsafe bool sh39_cli_case(ref Sh39RetainedRun run, usize index, ref DBuffer command, ref Sh39Capture capture) {
    text operation = "help";
    if index == 1 { operation = "version"; } if index == 2 { operation = "target"; }
    if index >= 3 && index <= 5 { operation = "explain"; }
    if index >= 6 && index <= 9 { operation = "check"; }
    if index >= 10 { operation = "run"; }
    sh39_scripting_command(command, run.compiler, operation);
    if index == 3 { sh39_scripting_argument(command, "OPENC-LEX-COMMENT-001"); }
    if index == 4 { sh39_scripting_argument(command, "OPENC-SAFE-INIT-001"); }
    if index == 5 { sh39_scripting_argument(command, "OPENC-NOT-A-RULE-001"); }
    text record = sh39_workflow_join(run.output, text.concat(sh39_cli_case_name(index), ".json"));
    if index >= 6 {
        text project = "demos/hello/openc.project.json";
        if index == 7 { project = "conformance/fixtures/native-projects/invalid__unterminated_block_comment.json"; }
        if index == 8 { project = "conformance/fixtures/native-projects/invalid__read_uninitialized.json"; }
        if index == 9 { project = "conformance/fixtures/native-projects/invalid__text_index.json"; }
        if index == 11 { project = "programs/D_HOSTED_CLI/openc.project.json"; }
        text project_path = sh39_workflow_join(run.root, project);
        cli_workflow_command_named_argument(command, "--project=", project_path); sh28_platform_release_text(project_path);
        if index <= 9 { cli_workflow_command_named_argument(command, "--output=", record); }
        if index == 11 { d_put(command, " --"); sh39_scripting_argument(command, "alpha"); sh39_scripting_argument(command, "two words"); }
    }
    bool completed = false;
    if run.admitted { completed = sh39_retained_observe(command, run.root, "", 120000, capture); }
    if !completed { sh28_platform_release_text(record); return false; }
    i32 expected_exit = 0; if index == 5 { expected_exit = 2; } if index >= 7 && index <= 9 { expected_exit = 1; }
    bool passed = capture.exit_code == expected_exit;
    text stdout = d_buffer_text(capture.output); text stderr = d_buffer_text(capture.errors);
    if index == 0 { passed = passed && native_contains(stdout, "openc check") && native_contains(stdout, "openc run") && native_contains(stdout, "openc explain"); }
    if index == 1 {
        text version; status loaded = file.read_text(sh39_workflow_join(run.root, "VERSION"), out version);
        if !loaded.ok { sh28_platform_release_text(record); return false; }
        DBuffer prefix = d_buffer_create(1024); d_put(prefix, "OpenC "); d_put(prefix, sh39_retained_trim(version)); d_put(prefix, "\ncompiler: OpenC self-hosted native\n");
        DBuffer executable = d_buffer_create(32768); sh39_scripting_windows_path(executable, run.compiler);
        passed = passed && prefix.ok && executable.ok && starts_with_ascii(stdout, 0, d_buffer_text(prefix)) &&
            native_contains(stdout, "build-sha256: ") && native_contains(stdout, d_buffer_text(executable));
        sh28_platform_release_text(version); d_buffer_destroy(prefix); d_buffer_destroy(executable);
    }
    if index == 2 { passed = passed && native_contains(stdout, "target: windows-x86_64-hosted\n") && native_contains(stdout, "pointer-width: 64\n") && native_contains(stdout, "backend: openc-x64-pe32\n"); }
    if index == 3 { passed = passed && native_contains(stdout, "title: Comments do not affect token meaning\n") && native_contains(stdout, "phase: lexical\n"); }
    if index == 4 { passed = passed && native_contains(stdout, "status: historical_compatibility_disclosed\n"); }
    if index == 5 { passed = passed && native_contains(stderr, "unknown OpenC rule"); }
    if index == 6 { passed = passed && stdout == "OpenC check: PASS\n"; }
    if index == 7 { passed = passed && native_contains(stderr, "error[OPENC-LEX-COMMENT-001]"); }
    if index == 8 { passed = passed && native_contains(stderr, "error[OPENC-SAFE-INIT-001]"); }
    if index == 9 { passed = passed && native_contains(stderr, "semantic acceptance rejected the project"); }
    if index >= 6 && index <= 9 { passed = passed && sh39_cli_record(record, index); }
    if index == 10 { passed = passed && stdout == "Hello, OpenC!\nWelcome to the OpenC programming language.\nThis is a demo of the Hosted I/O system.\n" && stderr == ""; }
    if index == 11 { passed = passed && stdout == "arguments: 2\n0: alpha\n1: two words\n"; }
    sh28_platform_release_text(record); return passed;
}

unsafe bool sh39_cli_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "cli-regression", "scripts/verify_sh9_cli.py",
        "84da791c1caccfadd242396763f136639eb49abd124b28566647b0bd58980b29", 12, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    usize index = 0;
    while index < 12 {
        DBuffer command = d_buffer_create(32768); Sh39Capture capture = sh39_capture_create(4194304);
        bool passed = sh39_cli_case(run, index, command, capture);
        bool completed = capture.complete && capture.exit_observed && capture.guarded_before_execution && !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded;
        sh39_retained_row(run, sh39_cli_case_name(index), command, capture, completed, passed, report);
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); index = index + 1;
    }
    return sh39_cli_case_name(index) == "" && sh39_retained_finish(run, index, report);
}
