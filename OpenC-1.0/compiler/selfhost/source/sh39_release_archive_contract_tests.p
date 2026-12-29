import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;


unsafe bool sh39_release_intent_test_git(text command, text cwd, text expected, ref DBuffer observations) {
    Sh39Capture capture = sh39_capture_create(1048576);
    bool ran = sh39_process_capture(command, cwd, "", 30000, capture);
    bool passed = ran && sh39_gate_capture_ok(capture) && capture.exit_code == 0 && sh39_retained_trim(d_buffer_text(capture.output)) == expected;
    if observations.length != 0 { d_put_byte(observations, 44); }
    d_put(observations, "{\"command\":"); cli_json_text(observations, command);
    d_put(observations, ",\"measurement\":"); sh39_capture_report(observations, capture); d_put_byte(observations, 125);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); return passed && observations.ok;
}

unsafe i32 sh39_release_intent_actor_command() {
    if process.argument_count() != 5 { return 64; }
    DBuffer request = sh39_library_read(process.argument(3), 1048576); DBuffer receipt = d_buffer_create(1048576);
    bool passed = request.ok && sh39_release_intent_request(process.argument(2), d_buffer_text(request), process.argument(4), receipt);
    d_buffer_destroy(request); d_buffer_destroy(receipt); if passed { return 0; } return 1;
}

unsafe i32 sh39_release_intent_test_run(text image, text root, text output) {
    text fixture = text.concat(output, "-fixture"); scope sh28_platform_release_text(fixture);
    if sh39_library_attributes(output) != 4294967295 || sh39_library_attributes(fixture) != 4294967295 || !sh39_library_mkdir(fixture) { return 1; }
    text repository = sh39_library_join(fixture, "repository"); text product = sh39_library_join(repository, "OpenC-1.0");
    scope sh28_platform_release_text(repository); scope sh28_platform_release_text(product);
    DBuffer commands = d_buffer_create(1048576); DBuffer command = d_buffer_create(65536);
    ptr byte commands_owner = reinterpret(ptr byte, &commands); scope d_buffer_destroy_owner(commands_owner);
    ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    sh39_release_git_program(command); d_put(command, " --no-pager -c core.hooksPath=NUL -c core.autocrlf=false clone --shared --no-checkout --template= -- ");
    native_put_quoted(command, path.directory(root)); d_put_byte(command, 32); native_put_quoted(command, repository);
    bool ready = command.ok && sh39_release_intent_test_git(d_buffer_text(command), root, "", commands);
    text sparse = sh39_library_join(repository, ".git/info/sparse-checkout"); scope sh28_platform_release_text(sparse);
    ready = ready && cli_release_ensure_directory(path.directory(sparse)) && sh39_write_new(sparse,
        "/.github/release-intent-1.0.1.json\n/.github/release-evidence/v1.0.1/qualification.json\n/OpenC-1.0/VERSION\n/OpenC-1.0/README.md\n/OpenC-1.0/compiler/selfhost/README.md\n/OpenC-1.0/compiler/selfhost/source/main.p\n/OpenC-1.0/benchmarks/sh27/CORPUS.json\n/OpenC-1.0/benchmarks/sh27/FUNCTION_SCALE.json\n/OpenC-1.0/benchmarks/sh27/FILE_SCALE.json\n/OpenC-1.0/schemas/RELEASE_RECORD.schema.json\n");
    command.length = 0; sh39_release_git_program(command); d_put(command, " --no-pager -c core.hooksPath=NUL -C "); native_put_quoted(command, repository);
    usize prefix = command.length; d_put(command, " config core.sparseCheckout true");
    ready = ready && command.ok && sh39_release_intent_test_git(d_buffer_text(command), root, "", commands);
    command.length = prefix; d_put(command, " -c core.autocrlf=false checkout --detach 06cdba3e0e4ba5e2539e45bd7f7d142d532347b4");
    ready = ready && command.ok && sh39_release_intent_test_git(d_buffer_text(command), root, "", commands);
    command.length = prefix; d_put(command, " rev-parse --verify HEAD");
    ready = ready && command.ok && sh39_release_intent_test_git(d_buffer_text(command), root, "06cdba3e0e4ba5e2539e45bd7f7d142d532347b4", commands);
    DBuffer intent_hash = d_buffer_create(65); DBuffer qualified_hash = d_buffer_create(65); DBuffer request = d_buffer_create(1024);
    text intent = sh39_release_input(product, "@repository/.github/release-intent-1.0.1.json");
    text qualification = sh39_release_input(product, "@repository/.github/release-evidence/v1.0.1/qualification.json");
    ready = ready && cli_workflow_sha256(intent, intent_hash) && cli_workflow_sha256(qualification, qualified_hash);
    d_put(request, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"validate-intent\",\"intent\":\"@repository/.github/release-intent-1.0.1.json\",\"intent_sha256\":");
    cli_json_text(request, d_buffer_text(intent_hash)); d_put(request, ",\"qualification_sha256\":"); cli_json_text(request, d_buffer_text(qualified_hash));
    d_put(request, ",\"for_publication\":false}");
    text filename = sh39_library_join(fixture, "request.json"); scope sh28_platform_release_text(filename);
    ready = ready && request.ok && sh39_write_new(filename, d_buffer_text(request));
    DBuffer setup = d_buffer_create(commands.length + 4096);
    d_put(setup, "{\"schema\":\"openc.sh39.intent_fixture.v1\",\"external_dependency\":\"Git local object and revision reader\",\"commit\":\"06cdba3e0e4ba5e2539e45bd7f7d142d532347b4\",\"network_accessed\":false,\"working_tree_mutated\":false,\"commands\":[");
    d_put(setup, d_buffer_text(commands)); d_put(setup, "],\"status\":"); sh39_put_status(setup, ready); d_put(setup, "}\n");
    bool saved = setup.ok && sh39_write_new(sh39_library_join(fixture, "fixture.json"), d_buffer_text(setup));
    d_buffer_destroy(setup); d_buffer_destroy(intent_hash); d_buffer_destroy(qualified_hash); d_buffer_destroy(request);
    sh28_platform_release_text(intent); sh28_platform_release_text(qualification);
    if !ready || !saved { return 1; } return sh39_release_intent_test_cases(image, product, filename, output);
}
unsafe bool sh39_release_intent_test_replace(ref DBuffer target, text needle, text replacement) {
    text changed; status edited = text.replace_all(d_buffer_text(target), needle, replacement, 1048576, out changed);
    if !edited.ok { return false; } bool different = changed != d_buffer_text(target);
    target.length = 0; d_put(target, changed); sh28_platform_release_text(changed); return different && target.ok;
}

unsafe i32 sh39_release_intent_test_cases(text image, text root, text request_file, text output) {
    if sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return 1; }
    DBuffer original_request = sh39_library_read(request_file, 1048576); DBuffer rows = d_buffer_create(1048576);
    if !original_request.ok { d_buffer_destroy(original_request); d_buffer_destroy(rows); return 1; }
    text[27] names = {"positive", "publication-eligibility", "unknown-field", "duplicate-field", "string-boolean", "traversal", "missing-qualification-hash", "wrong-intent-hash", "wrong-qualification-hash", "candidate-state-local", "candidate-state-publish", "wrong-version", "protected-source-edit", "compiler-markdown-edit", "qualified-compiler-mismatch", "unknown-source-commit", "corpus-drift", "wrong-schema-upgrade", "wrong-owner", "wrong-authorization-time", "noninteger-artifact-id", "malformed-json", "unprotected-document-edit", "empty-qualification", "empty-source-commit", "missing-publication-mode", "positive-after-restore"};
    text intent_path = sh39_release_input(root, "@repository/.github/release-intent-1.0.1.json");
    text qualified_path = sh39_release_input(root, "@repository/.github/release-evidence/v1.0.1/qualification.json");
    usize index = 0; usize passed = 0; bool restored_all = true;
    while restored_all && index < 27 {
        bool expected = index == 0 || index == 1 || index == 9 || index == 13 || index == 22 || index == 26;
        DBuffer request = d_buffer_create(1048576); d_put(request, d_buffer_text(original_request));
        text mutation_path = "";
        if index == 9 || index == 10 || index == 18 || index == 19 || index == 20 { mutation_path = intent_path; }
        if index == 11 { mutation_path = sh39_resources_join(root, "VERSION"); }
        if index == 12 { mutation_path = sh39_resources_join(root, "compiler/selfhost/source/main.p"); }
        if index == 13 { mutation_path = sh39_resources_join(root, "compiler/selfhost/README.md"); }
        if index == 14 || index == 15 || index == 23 || index == 24 { mutation_path = qualified_path; }
        if index == 16 { mutation_path = sh39_resources_join(root, "benchmarks/sh27/CORPUS.json"); }
        if index == 17 { mutation_path = sh39_resources_join(root, "schemas/RELEASE_RECORD.schema.json"); }
        if index == 22 { mutation_path = sh39_resources_join(root, "README.md"); }
        DBuffer original = d_buffer_create(1); DBuffer changed_file = d_buffer_create(4194304); bool prepared = true; bool mutated = false;
        if mutation_path != "" { d_buffer_destroy(original); original = sh39_library_read(mutation_path, 4194304); d_put(changed_file, d_buffer_text(original)); prepared = original.ok; }
        if index == 1 || index == 10 || index == 18 || index == 19 || index == 20 { prepared = sh39_release_intent_test_replace(request, "\"for_publication\":false", "\"for_publication\":true") && prepared; }
        if index == 2 { prepared = sh39_release_intent_test_replace(request, "\"for_publication\":false", "\"unexpected\":1,\"for_publication\":false") && prepared; }
        if index == 3 { prepared = sh39_release_intent_test_replace(request, "\"for_publication\":false", "\"for_publication\":false,\"for_publication\":false") && prepared; }
        if index == 4 { prepared = sh39_release_intent_test_replace(request, "\"for_publication\":false", "\"for_publication\":\"false\"") && prepared; }
        if index == 5 { prepared = sh39_release_intent_test_replace(request, "@repository/.github/release-intent-1.0.1.json", "../.github/release-intent-1.0.1.json") && prepared; }
        if index == 6 { prepared = sh39_release_intent_test_replace(request, text.concat(text.concat(",\"qualification_sha256\":\"", sh39_library_field(d_buffer_text(request), "qualification_sha256")), "\""), "") && prepared; }
        if index == 7 || index == 8 { text key = "intent_sha256"; if index == 8 { key = "qualification_sha256"; } prepared = sh39_release_intent_test_replace(request, sh39_library_field(d_buffer_text(request), key), "0000000000000000000000000000000000000000000000000000000000000000") && prepared; }
        if index == 9 || index == 10 { prepared = sh39_release_intent_test_replace(changed_file, "\"status\": \"AUTHORIZED\"", "\"status\": \"CANDIDATE_RELEASE_READY\"") && prepared; }
        if index == 11 { prepared = sh39_release_intent_test_replace(changed_file, "1.0.1", "1.0.2") && prepared; }
        if index == 12 || index == 13 || index == 16 || index == 22 { d_put(changed_file, "\n// owned native release-intent regression\n"); prepared = changed_file.ok && prepared; }
        if index == 14 { prepared = sh39_release_intent_test_replace(changed_file, sh39_library_field(d_buffer_text(original), "compiler_sha256"), "0000000000000000000000000000000000000000000000000000000000000000") && prepared; }
        if index == 15 || index == 24 { text replacement = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; if index == 24 { replacement = ""; } prepared = sh39_release_intent_test_replace(changed_file, sh39_library_field(d_buffer_text(original), "compiler_source_commit"), replacement) && prepared; }
        if index == 17 { prepared = sh39_release_intent_test_replace(changed_file, "^G([1-9]|1[0-9]|2[0-9])$", "^G.*$") && prepared; }
        if index == 18 { prepared = sh39_release_intent_test_replace(changed_file, "OpenC project owner", "not the owner") && prepared; }
        if index == 19 { prepared = sh39_release_intent_test_replace(changed_file, sh39_library_field(d_buffer_text(original), "authorized_utc"), "2026-01-01") && prepared; }
        if index == 20 { prepared = sh39_release_intent_test_replace(changed_file, text.concat("\"id\": ", sh39_json_field(sh39_json_field(d_buffer_text(original), "candidate_artifact"), "id")), "\"id\": 1.5") && prepared; }
        if index == 21 { request.length = 0; d_put(request, "{"); }
        if index == 23 { changed_file.length = 0; d_put(changed_file, "{}\n"); }
        if index == 25 { prepared = sh39_release_intent_test_replace(request, ",\"for_publication\":false", "") && prepared; }
        if mutation_path != "" && prepared {
            status written = file.write_text(mutation_path, d_buffer_text(changed_file)); mutated = written.ok; prepared = written.ok;
            if mutation_path == intent_path || mutation_path == qualified_path {
                DBuffer hash = d_buffer_create(65); text key = "intent_sha256"; if mutation_path == qualified_path { key = "qualification_sha256"; }
                prepared = cli_workflow_sha256(mutation_path, hash) && sh39_release_intent_test_replace(request, sh39_library_field(d_buffer_text(request), key), d_buffer_text(hash)) && prepared; d_buffer_destroy(hash);
            }
        }
        text case_output = sh39_resources_join(output, names[index]); text request_path = text.concat(case_output, ".json");
        prepared = request.ok && sh39_write_new(request_path, d_buffer_text(request)) && prepared;
        DBuffer command = d_buffer_create(65536); native_put_quoted(command, image); d_put(command, " tool release-intent-actor "); native_put_quoted(command, root); d_put_byte(command, 32); native_put_quoted(command, request_path); d_put_byte(command, 32); native_put_quoted(command, case_output);
        Sh39Capture capture = sh39_capture_create(1048576); bool ran = prepared && command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, capture);
        bool restored = true; if mutated { status saved = file.write_text(mutation_path, d_buffer_text(original)); DBuffer check = sh39_library_read(mutation_path, 4194304); restored = saved.ok && sh39_library_same(original, check); d_buffer_destroy(check); }
        bool accepted = false; if ran && sh39_gate_capture_ok(capture) { accepted = capture.exit_code == 0; }
        bool result = prepared && ran && sh39_gate_capture_ok(capture) && capture.output.length == 0 && capture.errors.length == 0 && capture.exit_code == 0;
        if !expected { result = prepared && ran && sh39_gate_capture_ok(capture) && capture.exit_code == 1 && capture.output.length == 0 && capture.errors.length == 0; }
        text receipt_path = sh39_resources_join(case_output, "release-receipt.json"); DBuffer case_receipt = sh39_library_read(receipt_path, 18874368);
        if expected { result = result && case_receipt.ok && sh39_library_field(d_buffer_text(case_receipt), "status") == "PASS" && sh39_json_field(d_buffer_text(case_receipt), "source_and_inputs_unchanged") == "true"; }
        if index == 2 || index == 3 || index == 4 || index == 5 || index == 6 || index == 21 || index == 25 { result = result && sh39_library_attributes(case_output) == 4294967295; }
        if case_receipt.ok { result = result && sh39_json_field(d_buffer_text(case_receipt), "publication_attempted") == "false" && sh39_json_field(d_buffer_text(case_receipt), "release_authorized") == "false"; }
        result = result && restored; restored_all = restored_all && restored; if result { passed = passed + 1; }
        if index != 0 { d_put(rows, ","); } d_put(rows, "{\"name\":"); cli_json_text(rows, names[index]); d_put(rows, ",\"expected_accept\":"); native_put_bool(rows, expected); d_put(rows, ",\"actual_accept\":"); native_put_bool(rows, accepted); d_put(rows, ",\"prepared\":"); native_put_bool(rows, prepared); d_put(rows, ",\"restored\":"); native_put_bool(rows, restored); d_put(rows, ",\"passed\":"); native_put_bool(rows, result); d_put(rows, ",\"measurement\":"); sh39_capture_report(rows, capture); d_put(rows, "}");
        d_buffer_destroy(case_receipt); d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(original); d_buffer_destroy(changed_file); d_buffer_destroy(request);
        sh28_platform_release_text(receipt_path); sh28_platform_release_text(case_output); sh28_platform_release_text(request_path);
        if mutation_path != "" && mutation_path != intent_path && mutation_path != qualified_path { sh28_platform_release_text(mutation_path); }
        index = index + 1;
    }
    DBuffer ending = d_buffer_create(65536); DBuffer status_command = d_buffer_create(32768);
    sh39_release_git_program(status_command); d_put(status_command, " --no-pager -c core.hooksPath=NUL -C "); native_put_quoted(status_command, path.directory(root));
    d_put(status_command, " status --porcelain --untracked-files=no");
    bool clean = sh39_release_intent_test_git(d_buffer_text(status_command), root, "", ending);
    d_buffer_destroy(status_command); d_buffer_destroy(ending);
    bool complete = index == 27 && passed == 27 && restored_all && rows.ok && clean;
    DBuffer report = d_buffer_create(rows.length + 4096); d_put(report, "{\"schema\":\"openc.sh39.intent_cli_contracts.v1\",\"scope\":\"embedded-cli-owned-git-fixture-not-product-qualification\",\"admitted\":true,\"required\":27,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, restored_all && clean); d_put(report, ",\"all_mutations_restored\":"); native_put_bool(report, restored_all); d_put(report, ",\"cases\":["); d_put(report, d_buffer_text(rows)); d_put(report, "],\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    text report_path = sh39_resources_join(output, "report.json"); bool report_saved = report.ok && sh39_write_new(report_path, d_buffer_text(report));
    sh28_platform_release_text(report_path); sh28_platform_release_text(intent_path); sh28_platform_release_text(qualified_path); d_buffer_destroy(original_request); d_buffer_destroy(rows); d_buffer_destroy(report);
    if complete && report_saved { return 0; } return 1;
}

unsafe usize sh39_release_local_test_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); } return 256;
}

unsafe bool sh39_release_local_test_sources(text root, ref DBuffer hashes) {
    usize index = 0;
    while index < 7 {
        text name = "sh39_release_stream.p"; if index == 1 { name = "sh39_release_inflate.p"; }
        else if index == 2 { name = "sh39_release_zip.p"; } else if index == 3 { name = "sh39_release_zip_index.p"; } else if index == 4 { name = "sh39_release_local.p"; }
        else if index == 5 { name = "sh39_release.p"; }
        text relative = sh39_library_join("compiler/selfhost/source", name); if index == 6 { relative = "tests/sh39/release-automation/local.p"; }
        if !cli_workflow_sha256(sh39_library_join(root, relative), hashes) { return false; } index = index + 1;
    }
    return hashes.ok && hashes.length == 448;
}

unsafe bool sh39_release_local_test_row(text workspace, text row) {
    text root = sh39_library_join(workspace, "source"); text github = sh39_library_join(workspace, ".github");
    text evidence = sh39_library_join(github, "release-evidence"); text version = sh39_library_join(evidence, "v1.0.1");
    if !sh39_library_mkdir(workspace) || !sh39_library_mkdir(root) || !sh39_library_mkdir(github) || !sh39_library_mkdir(evidence) || !sh39_library_mkdir(version) { return false; }
    text filename = sh39_library_join(version, "local-verification.zip"); text output = sh39_library_join(workspace, "retained");
    text hex = sh39_library_field(row, "hex"); if text.byte_length(hex) % 2 != 0 { return false; }
    DBuffer raw = d_buffer_create(text.byte_length(hex) / 2 + 1); usize cursor = 0; bool ready = true;
    while cursor < text.byte_length(hex) {
        usize high = sh39_release_local_test_digit(byte_at_or_zero(hex, cursor)); usize low = sh39_release_local_test_digit(byte_at_or_zero(hex, cursor + 1));
        if high > 15 || low > 15 { ready = false; break; } d_put_byte(raw, cast(u8, high * 16 + low)); cursor = cursor + 2;
    }
    status written = sh39_release_file_write_new(filename, raw.data, raw.length); ready = ready && raw.ok && written.ok; d_buffer_destroy(raw); if !ready { return false; }
    usize measured_size; text measured_hash; status measured = sh39_release_file_hash(filename, 16777216, out measured_size, out measured_hash); if !measured.ok { return false; }
    text variant = sh39_library_field(row, "request_variant");
    if variant == "existing-output" {
        if !sh39_library_mkdir(output) { return false; } DBuffer marker = d_buffer_create(16); d_put(marker, "unchanged");
        status marked = sh39_release_file_write_new(sh39_library_join(output, "sentinel.txt"), marker.data, marker.length); d_buffer_destroy(marker); if !marked.ok { return false; }
    }
    DBuffer qualification = d_buffer_create(2048); ptr byte qualification_owner = reinterpret(ptr byte, &qualification); scope d_buffer_destroy_owner(qualification_owner);
    d_put(qualification, "{\"schema\":\"openc.sh27.release_qualification.v1\",\"compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"local_verification\":{\"path\":");
    text path = ".github/release-evidence/v1.0.1/local-verification.zip"; if variant == "wrong-path" { path = ".github/other.zip"; } sh39_host_json(qualification, path);
    d_put(qualification, ",\"bytes\":");
    if variant == "bool-size" { d_put(qualification, "true"); }
    else if variant == "oversized-request" { d_put(qualification, "16777217"); }
    else if variant == "wrong-size" { d_put_usize(qualification, measured_size + 1); }
    else { d_put_usize(qualification, measured_size); }
    d_put(qualification, ",\"sha256\":"); text wanted_hash = measured_hash;
    if variant == "wrong-hash" { wanted_hash = "0000000000000000000000000000000000000000000000000000000000000000"; }
    sh39_host_json(qualification, wanted_hash); d_put(qualification, "}}");
    DBuffer receipt = d_buffer_create(131072); ptr byte receipt_owner = reinterpret(ptr byte, &receipt); scope d_buffer_destroy_owner(receipt_owner);
    bool accepted = sh39_release_local_verification(root, d_buffer_text(qualification), output, receipt);
    bool expected = sh39_library_raw(row, "expected") == "true";
    bool complete = receipt.ok && sh39_json_valid(d_buffer_text(receipt)) && accepted == expected && sh39_library_raw(d_buffer_text(receipt), "release_authorized") == "false" &&
        sh39_library_raw(d_buffer_text(receipt), "network_accessed") == "false" && sh39_library_raw(d_buffer_text(receipt), "publication_attempted") == "false" &&
        native_contains(sh39_library_field(d_buffer_text(receipt), "scope"), "not-new-qualification") && sh39_library_hash(filename, measured_hash);
    if expected {
        complete = complete && sh39_library_field(d_buffer_text(receipt), "status") == "PASS" && sh39_library_hash(sh39_library_join(output, "local-verification.zip"), measured_hash) &&
            sh39_release_member_count(sh39_library_raw(d_buffer_text(receipt), "members")) == sh39_json_integer(row, "members");
        DBuffer persisted = sh39_library_read(sh39_library_join(output, "local-verification-receipt.json"), 131072); complete = complete && sh39_library_same(persisted, receipt); d_buffer_destroy(persisted);
        DBuffer refused = d_buffer_create(131072); bool overwritten = sh39_release_local_verification(root, d_buffer_text(qualification), output, refused); d_buffer_destroy(refused);
        complete = complete && !overwritten && sh39_library_hash(sh39_library_join(output, "local-verification.zip"), measured_hash);
    } else {
        complete = complete && sh39_library_field(d_buffer_text(receipt), "status") == "FAIL" && native_contains(sh39_library_field(d_buffer_text(receipt), "diagnostics"), sh39_library_field(row, "diagnostic")) &&
            sh39_library_attributes(sh39_library_join(output, "local-verification.zip")) == 4294967295;
    }
    if variant == "existing-output" { DBuffer sentinel = sh39_library_read(sh39_library_join(output, "sentinel.txt"), 32); complete = complete && sentinel.ok && d_buffer_text(sentinel) == "unchanged"; d_buffer_destroy(sentinel); }
    return complete;
}

unsafe bool sh39_release_local_test_cli(text root, text output, text compiler, ref DBuffer report, ref usize count, ref usize passed) {
    text relative = "@repository/.github/release-evidence/v1.0.1/qualification.json";
    text digest = "8814deade2cc4aaefefda021df84772cfa984e5040d174fd4c42b9a67f5980b2";
    DBuffer original = d_buffer_create(1024);
    d_put(original, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"verify-local\",\"qualification\":"); sh39_library_json(original, relative);
    d_put(original, ",\"qualification_sha256\":"); sh39_library_json(original, digest); d_put_byte(original, 125);
    DBuffer compiler_hash = d_buffer_create(65); bool complete = original.ok && cli_workflow_sha256(compiler, compiler_hash);
    text[14] patterns = {"\"operation\":\"verify-local\"", "\"operation\":\"verify-local\"", digest, relative, relative, relative,
        "\"qualification_sha256\":\"", "\"qualification\":\"", "openc.sh39.release_request.v1", ",\"qualification_sha256\":\"", digest, "\"operation\":\"verify-local\"", "\"schema\":", "\"qualification\":"};
    text[14] replacements = {"\"operation\":\"verify-local\",\"operation\":\"verify-local\"", "\"operation\":\"verify-local\",\"budget\":1",
        "0000000000000000000000000000000000000000000000000000000000000000", "../escape.json", "/absolute.json", "C:/absolute.json",
        "\"qualification_sha256\":null,\"unused\":\"", "\"qualification\":null,\"unused\":\"", "invalid.schema", ",\"unknown\":\"",
        "8814DEADE2CC4AAEFefda021df84772cfa984e5040d174fd4c42b9a67f5980b2", "\"operation\":\"publish\"", "\"schema\":true,\"unused\":", "\"qualification\":false,\"unused\":"};
    usize index = 0;
    while index < 16 {
        DBuffer label = d_buffer_create(64); d_put(label, "cli-"); d_put_usize(label, index);
        text request_path = sh39_library_join(output, text.concat(d_buffer_text(label), ".json"));
        text destination = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        if index == 15 { request_path = sh39_library_join(output, "cli-0.json"); destination = sh39_library_join(output, "cli-0"); }
        DBuffer request = d_buffer_create(4096);
        if index == 0 || index == 15 { d_put(request, d_buffer_text(original)); }
        else { sh39_library_replace(request, d_buffer_text(original), patterns[index - 1], replacements[index - 1]); }
        DBuffer before = d_buffer_create(1);
        if index == 15 { d_buffer_destroy(before); before = sh39_library_read(sh39_library_join(destination, "release-receipt.json"), 131072); }
        bool prepared = request.ok;
        if index != 15 { prepared = prepared && sh39_library_write(request_path, request); }
        DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool release");
        sh39_library_arg(command, text.concat("--root=", root)); sh39_library_arg(command, text.concat("--request=", request_path)); sh39_library_arg(command, text.concat("--output=", destination));
        Sh39Capture capture = sh39_capture_create(1048576);
        bool observed = prepared && command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, capture) && sh39_library_capture_ok(capture, 268435456, 1048576);
        DBuffer receipt = sh39_library_read(sh39_library_join(destination, "release-receipt.json"), 131072); text body = d_buffer_text(receipt);
        i32 wanted_exit = 1; text wanted_status = "FAIL"; if index == 0 { wanted_exit = 0; wanted_status = "PASS"; }
        bool valid = observed && capture.exit_code == wanted_exit && receipt.ok && sh39_json_valid(body) && sh39_library_raw(body, "release_authorized") == "false" && sh39_library_raw(body, "network_accessed") == "false";
        if index == 15 {
            valid = valid && before.ok && sh39_library_same(before, receipt) && capture.output.length == 0 && native_contains(d_buffer_text(capture.errors), "output must be fresh");
        } else {
            valid = valid && capture.errors.length == 0 && d_buffer_text(capture.output) == body && sh39_library_field(body, "status") == wanted_status;
            if index != 1 && index != 12 { valid = valid && sh39_library_field(body, "schema") == "openc.sh39.release_local_request_receipt.v1" && sh39_library_raw(body, "qualification_claimed") == "false"; }
            if index == 0 { valid = valid && sh39_library_raw(body, "input_unchanged") == "true" && sh39_library_field(body, "executing_tool_sha256") == d_buffer_text(compiler_hash); }
        }
        d_put(report, ",{\"name\":\"verify-local-cli-"); d_put_usize(report, index); d_put(report, "\",\"measurement\":"); sh39_library_capture_json(report, capture);
        d_put(report, ",\"status\":"); sh39_put_status(report, valid); d_put_byte(report, 125);
        count = count + 1; if valid { passed = passed + 1; } complete = valid && complete;
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(receipt); d_buffer_destroy(before); d_buffer_destroy(command); d_buffer_destroy(request);
        index = index + 1;
    }
    complete = sh39_library_hash(compiler, d_buffer_text(compiler_hash)) && complete;
    d_buffer_destroy(original); d_buffer_destroy(compiler_hash); return complete;
}

unsafe i32 sh39_release_local_test_run(text image, text root, text output, bool announce) {

    text inventory_path = sh39_library_join(root, "tests/sh39/release-automation/local-inventory.json");
    DBuffer inventory = sh39_library_read(inventory_path, 262144); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    DBuffer initial = d_buffer_create(449); bool admitted = inventory.ok && sh39_library_hash(inventory_path, "351d387501e72c1ac1cc5606eaab7346e032b8676e8964b5874abff24602871d") && sh39_library_mkdir(output) && sh39_release_local_test_sources(root, initial);
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_local_component.v1\",\"scope\":\"local-archive-policy-and-negative-parity-not-new-qualification\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted); d_put(report, ",\"cases\":[");
    JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        DBuffer label = d_buffer_create(64); d_put(label, "case-"); d_put_usize(label, count); text workspace = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        bool case_complete = admitted && sh39_release_local_test_row(workspace, row);
        d_put(report, "{\"name\":"); sh39_host_json(report, sh39_library_field(row, "name")); d_put(report, ",\"status\":"); sh39_put_status(report, case_complete); d_put_byte(report, 125);
        count = count + 1; if case_complete { passed = passed + 1; } if count > 31 { state.failed = true; break; }
    }
    DBuffer qualification = sh39_library_read(sh39_library_join(root, "../.github/release-evidence/v1.0.1/qualification.json"), 16384);
    DBuffer receipt = d_buffer_create(131072); bool historical = admitted && qualification.ok && sh39_release_local_verification(root, d_buffer_text(qualification), sh39_library_join(output, "historical-local-policy"), receipt) &&
        sh39_library_field(d_buffer_text(receipt), "scope") == "retained-local-archive-content-policy-not-new-qualification" && sh39_release_object(sh39_library_raw(d_buffer_text(receipt), "members"), "", 30);
    d_buffer_destroy(qualification); d_buffer_destroy(receipt); d_put(report, ",{\"name\":\"immutable-historical-local-archive-policy-only\",\"status\":"); sh39_put_status(report, historical); d_put_byte(report, 125);
    count = count + 1; if historical { passed = passed + 1; }
    usize required = 48; bool cli_complete = sh39_release_local_test_cli(root, output, image, report, count, passed);
    DBuffer final_hashes = d_buffer_create(449); bool immutable = sh39_release_local_test_sources(root, final_hashes) && d_buffer_text(final_hashes) == d_buffer_text(initial) &&
        sh39_library_hash(inventory_path, "351d387501e72c1ac1cc5606eaab7346e032b8676e8964b5874abff24602871d"); d_buffer_destroy(initial); d_buffer_destroy(final_hashes);
    bool complete = admitted && !state.failed && count == required && passed == required && cli_complete && immutable && report.ok;
    d_put(report, "],\"required\":"); d_put_usize(report, required); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool report_written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if complete && report_written { return 0; } return 1;
}

unsafe bool sh39_release_fixture_asset(ref DBuffer records, ref DBuffer checksums, ref DBuffer sums, text directory, text name, ref DBuffer bytes, bool first) {
    status written = sh39_release_file_write_new(sh39_library_join(directory, name), bytes.data, bytes.length); if !written.ok { return false; }
    DBuffer hash = d_buffer_create(65); winmd_sha256_hex(bytes.data, bytes.length, hash);
    if !first { d_put_byte(records, 44); d_put_byte(checksums, 44); }
    d_put(records, "{\"path\":"); sh39_library_json(records, name); d_put(records, ",\"role\":\"native release fixture\",\"media_type\":\"application/octet-stream\",\"bytes\":"); d_put_usize(records, bytes.length);
    d_put(records, ",\"sha256\":"); sh39_library_json(records, d_buffer_text(hash)); d_put_byte(records, 125);
    d_put(checksums, "{\"path\":"); sh39_library_json(checksums, name); d_put(checksums, ",\"sha256\":"); sh39_library_json(checksums, d_buffer_text(hash)); d_put_byte(checksums, 125);
    if name != "OpenC-Core-1.0-SHA256SUMS.txt" { d_put(sums, d_buffer_text(hash)); d_put(sums, "  "); d_put(sums, name); d_put_byte(sums, 10); }
    bool okay = records.ok && checksums.ok && sums.ok && hash.ok && hash.length == 64; d_buffer_destroy(hash); return okay;
}

unsafe bool sh39_release_set_fixture(text directory, bool empty_sums) {
    if !sh39_library_mkdir(directory) { return false; }
    DBuffer names = d_buffer_create(4096); usize index = 0;
    while index < 14 { d_put(names, sh39_release_asset_name(index, "1.0.1")); d_put_byte(names, 10); index = index + 1; }
    DBuffer records = d_buffer_create(32768); DBuffer checksums = d_buffer_create(16384); DBuffer sums = d_buffer_create(4096);
    text previous = ""; bool valid = true; usize count = 0;
    while valid {
        text name = sh39_audit_next_path(d_buffer_text(names), previous); if name == "" { break; } previous = name;
        DBuffer payload = d_buffer_create(128); d_put(payload, name); d_put_byte(payload, 10);
        valid = sh39_release_fixture_asset(records, checksums, sums, directory, name, payload, count == 0) && valid; d_buffer_destroy(payload); count = count + 1;
    }
    if empty_sums { sums.length = 0; }
    DBuffer ignored = d_buffer_create(1);
    valid = sh39_release_fixture_asset(records, checksums, ignored, directory, "OpenC-Core-1.0-SHA256SUMS.txt", sums, false) && valid;
    DBuffer record = d_buffer_create(65536);
    d_put(record, "{\"schema\":\"openc.release_record.v2\",\"version\":\"1.0.1\",\"component\":\"Core_and_Hosted_reference_distribution\",\"release_scope\":\"windows_x86_64_hosted\",\"release_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"authority\":[\"OpenC project owner\"],\"authorization\":{\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":null,\"status\":\"CANDIDATE_RELEASE_READY\"},\"gates\":[");
    index = 1; while index <= 29 { if index != 1 { d_put_byte(record, 44); } d_put(record, "{\"id\":\"G"); d_put_usize(record, index); d_put(record, "\",\"status\":\"PASS\"}"); index = index + 1; }
    d_put(record, "],\"artifacts\":["); d_put(record, d_buffer_text(records)); d_put(record, "],\"checksums\":["); d_put(record, d_buffer_text(checksums));
    d_put(record, "],\"signatures\":[],\"signatures_required\":false,\"published_utc\":null,\"released\":false}\n");
    valid = count == 14 && record.ok && sh39_library_write(sh39_library_join(directory, "OpenC-Core-1.0-release-record.json"), record) && valid;
    d_buffer_destroy(record); d_buffer_destroy(ignored); d_buffer_destroy(records); d_buffer_destroy(checksums); d_buffer_destroy(sums); d_buffer_destroy(names); return valid;
}

unsafe bool sh39_release_set_rewrite(text directory, text pattern, text replacement) {
    text filename = sh39_library_join(directory, "OpenC-Core-1.0-release-record.json");
    DBuffer source = sh39_library_read(filename, 65536); DBuffer changed = d_buffer_create(source.length + 4096);
    bool found = source.ok && native_contains(d_buffer_text(source), pattern); if found { sh39_library_replace(changed, d_buffer_text(source), pattern, replacement); }
    bool written = found && changed.ok && sh39_library_write(filename, changed); d_buffer_destroy(changed); d_buffer_destroy(source); return written;
}

unsafe bool sh39_release_set_drop(text directory, text name) {
    return sh39_library_remove(sh39_library_join(directory, name));
}

unsafe void sh39_release_set_cli_request(text directory, text intent, text digest, ref DBuffer request) {
    d_put(request, "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"verify-set\",\"directory\":");
    sh39_library_json(request, directory); d_put(request, ",\"intent\":"); sh39_library_json(request, intent);
    d_put(request, ",\"intent_sha256\":"); sh39_library_json(request, digest);
    d_put(request, ",\"commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"published\":false}");
}

unsafe bool sh39_release_set_cli_observe(text compiler, text root, text output, text name, ref DBuffer request, bool expected, ref DBuffer report) {
    text request_path = sh39_library_join(output, text.concat(name, ".request.json")); text destination = sh39_library_join(output, text.concat(name, "-receipt"));
    bool prepared = request.ok && sh39_library_write(request_path, request);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool release");
    sh39_library_arg(command, text.concat("--root=", root)); sh39_library_arg(command, text.concat("--request=", request_path)); sh39_library_arg(command, text.concat("--output=", destination));
    Sh39Capture capture = sh39_capture_create(1048576); bool observed = false;
    if prepared { observed = command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, capture) && sh39_library_capture_ok(capture, 268435456, 1048576); }
    DBuffer receipt = sh39_library_read(sh39_library_join(destination, "release-receipt.json"), 65536); text body = d_buffer_text(receipt);
    i32 exit_code = 1; text state = "FAIL"; if expected { exit_code = 0; state = "PASS"; }
    bool valid = observed && capture.exit_code == exit_code && capture.errors.length == 0 && receipt.ok && d_buffer_text(capture.output) == body &&
        sh39_library_field(body, "schema") == "openc.sh39.release_set_receipt.v1" && sh39_library_field(body, "status") == state &&
        sh39_library_raw(body, "network_accessed") == "false" && sh39_library_raw(body, "publication_attempted") == "false" &&
        sh39_library_raw(body, "release_authorized") == "false" && sh39_library_raw(body, "foreign_runtime_invoked") == "false";
    if expected { valid = valid && sh39_library_raw(body, "input_unchanged") == "true" && sh39_release_member_count(sh39_library_raw(body, "assets")) == 16; }
    else { valid = valid && sh39_library_raw(body, "assets") == "null"; }
    d_put(report, ",{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command));
    d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, capture); d_put(report, ",\"status\":"); sh39_put_status(report, valid); d_put_byte(report, 125);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(receipt); d_buffer_destroy(command); return valid;
}

unsafe usize sh39_release_set_cli_tests(text compiler, text root, text output, text intent, ref DBuffer report) {
    DBuffer prefix = d_buffer_create(text.byte_length(root) + 2); DBuffer normalized = d_buffer_create(text.byte_length(output) + 1);
    ptr byte prefix_owner = reinterpret(ptr byte, &prefix); scope d_buffer_destroy_owner(prefix_owner);
    ptr byte normalized_owner = reinterpret(ptr byte, &normalized); scope d_buffer_destroy_owner(normalized_owner);
    usize cursor = 0;
    while cursor < text.byte_length(root) { u8 value = byte_at_or_zero(root, cursor); if value == 92 { value = 47; } d_put_byte(prefix, value); cursor = cursor + 1; }
    if prefix.length == 0 || *(prefix.data + prefix.length - 1) != cast(byte, 47) { d_put_byte(prefix, 47); }
    cursor = 0;
    while cursor < text.byte_length(output) { u8 value = byte_at_or_zero(output, cursor); if value == 92 { value = 47; } d_put_byte(normalized, value); cursor = cursor + 1; }
    if !prefix.ok || !normalized.ok || !cli_has_prefix(d_buffer_text(normalized), d_buffer_text(prefix)) { return 0; }
    text relative = cli_remove_prefix(d_buffer_text(normalized), d_buffer_text(prefix)); if !sh39_release_relative(relative) { return 0; }
    text intent_relative = text.concat(relative, "/intent.json");
    DBuffer digest = d_buffer_create(65); DBuffer source = d_buffer_create(1024); d_put(source, intent);
    winmd_sha256_hex(source.data, source.length, digest);
    bool ready = digest.ok && digest.length == 64 && sh39_library_write(sh39_library_join(output, "intent.json"), source);
    text[12] labels = {"valid", "tampered-vsix", "extra-file", "nested-extra-file", "missing-file", "empty-checksum-file", "digest-relabelled-empty-checksums", "missing-gate", "premature-authorization", "record-self-inclusion", "duplicate-artifact", "wrong-commit"};
    usize index = 0; usize passed = 0;
    while index < 12 {
        DBuffer request = d_buffer_create(8192); sh39_release_set_cli_request(text.concat(text.concat(relative, "/"), labels[index]), intent_relative, d_buffer_text(digest), request);
        if ready && sh39_release_set_cli_observe(compiler, root, output, text.concat("cli-", labels[index]), request, index == 0, report) { passed = passed + 1; }
        d_buffer_destroy(request); index = index + 1;
    }
    DBuffer baseline = d_buffer_create(8192); sh39_release_set_cli_request(text.concat(relative, "/valid"), intent_relative, d_buffer_text(digest), baseline);
    text[14] patterns = {"\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", "\"published\":false", d_buffer_text(digest), "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", intent_relative, intent_relative};
    text[14] replacements = {"\"published\":\"false\"", "\"published\":0", "\"published\":null", "\"published\":true", "\"published\":[]", "\"published\":{}", "\"published\":false,\"published\":false", "\"published\":false,\"extra\":true", "\"published\":false,\"directory\":\"other\"", "\"published\":false,\"commit\":\"bad\"", "0000000000000000000000000000000000000000000000000000000000000000", "bad", "../intent.json", "C:/intent.json"};
    index = 0;
    while index < 14 {
        DBuffer request = d_buffer_create(8192); sh39_library_replace(request, d_buffer_text(baseline), patterns[index], replacements[index]);
        DBuffer name = d_buffer_create(64); d_put(name, "cli-request-rejection-"); d_put_usize(name, index);
        if ready && sh39_release_set_cli_observe(compiler, root, output, d_buffer_text(name), request, false, report) { passed = passed + 1; }
        d_buffer_destroy(name); d_buffer_destroy(request); index = index + 1;
    }
    d_buffer_destroy(baseline); d_buffer_destroy(digest); d_buffer_destroy(source); return passed;
}

unsafe i32 sh39_release_set_test_run(text image, text root, text output, bool announce) {

    bool admitted = sh39_library_mkdir(output); DBuffer before = d_buffer_create(65536); text[6] sources = {"sh39_release_json.p", "sh39_release_evidence.p", "sh39_release_policy.p", "sh39_release.p", "sh39_release_io.p", "sh39_release_set.p"}; usize input_index = 0;
    while input_index < 6 { admitted = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, before) && admitted; input_index = input_index + 1; }
    DBuffer report = d_buffer_create(65536); d_put(report, "{\"schema\":\"openc.sh39.release_set_component.v1\",\"scope\":\"publication-directory-verifier-not-assembly-candidate-or-publishing\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"admitted\":");
    native_put_bool(report, admitted); d_put(report, ",\"cases\":[");
    text intent = "{\"version\":\"1.0.1\",\"release_scope\":\"windows_x86_64_hosted\"}"; text commit = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    text[12] labels = {"valid", "tampered-vsix", "extra-file", "nested-extra-file", "missing-file", "empty-checksum-file", "digest-relabelled-empty-checksums", "missing-gate", "premature-authorization", "record-self-inclusion", "duplicate-artifact", "wrong-commit"};
    DBuffer first = d_buffer_create(65536); DBuffer second = d_buffer_create(65536); usize index = 0; usize passed = 0;
    while index < 12 {
        text directory = sh39_library_join(output, labels[index]); bool ready = admitted && sh39_release_set_fixture(directory, index == 6);
        if index == 1 { ready = sh39_library_put_file(sh39_library_join(directory, "OpenC-vscode-1.0.1.vsix"), "tampered") && ready; }
        if index == 2 { ready = sh39_library_put_file(sh39_library_join(directory, "extra.bin"), "extra") && ready; }
        if index == 3 { ready = sh39_library_mkdir(sh39_library_join(directory, "nested")) && sh39_library_put_file(sh39_library_join(directory, "nested/extra.bin"), "extra") && ready; }
        if index == 4 { ready = sh39_release_set_drop(directory, "OpenC-vscode-1.0.1.vsix") && ready; }
        if index == 5 { ready = sh39_library_put_file(sh39_library_join(directory, "OpenC-Core-1.0-SHA256SUMS.txt"), "") && ready; }
        if index == 7 { ready = sh39_release_set_rewrite(directory, ",{\"id\":\"G29\",\"status\":\"PASS\"}", "") && ready; }
        if index == 8 { ready = sh39_release_set_rewrite(directory, "\"status\":\"CANDIDATE_RELEASE_READY\"", "\"status\":\"AUTHORIZED\"") && ready; }
        if index == 9 { ready = sh39_release_set_rewrite(directory, "OpenC-Core-1.0-SHA256SUMS.txt", "OpenC-Core-1.0-release-record.json") && ready; }
        if index == 10 { ready = sh39_release_set_rewrite(directory, "OpenC-Core-1.0-security.md", "OpenC-Core-1.0-standard.md") && ready; }
        if index == 11 { ready = sh39_release_set_rewrite(directory, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb") && ready; }
        DBuffer snapshot = d_buffer_create(65536); DBuffer errors = d_buffer_create(4096); bool observed = false;
        if ready { observed = sh39_release_verify_set(directory, intent, commit, false, snapshot, errors); }
        bool okay = ready && observed == (index == 0); if index == 0 && observed { d_put(first, d_buffer_text(snapshot)); }
        if index != 0 { d_put_byte(report, 44); } d_put(report, "{\"name\":"); sh39_library_json(report, labels[index]); d_put(report, ",\"observed\":"); native_put_bool(report, observed);
        d_put(report, ",\"diagnostics\":"); sh39_library_json(report, d_buffer_text(errors)); d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125);
        if okay { passed = passed + 1; } d_buffer_destroy(errors); d_buffer_destroy(snapshot); index = index + 1;
    }
    text twin = sh39_library_join(output, "twin"); DBuffer twin_errors = d_buffer_create(4096); bool twin_ready = admitted && sh39_release_set_fixture(twin, false);
    bool equal = twin_ready && sh39_release_verify_set(twin, intent, commit, false, second, twin_errors) && first.length > 0 && sh39_library_same(first, second);
    d_put(report, ",{\"name\":\"independent-directory-snapshots-equal\",\"status\":"); sh39_put_status(report, equal); d_put(report, "}"); if equal { passed = passed + 1; }
    usize required = 13;
    required = required + 26; passed = passed + sh39_release_set_cli_tests(image, root, output, intent, report);
    d_put_byte(report, 93);
    DBuffer after = d_buffer_create(65536); bool immutable = true; input_index = 0;
    while input_index < 6 { immutable = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, after) && immutable; input_index = input_index + 1; }
    immutable = sh39_library_same(before, after) && immutable; bool complete = admitted && passed == required && immutable && report.ok;
    d_put(report, ",\"required\":"); d_put_usize(report, required); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); }
    d_buffer_destroy(report); d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(first); d_buffer_destroy(second); d_buffer_destroy(twin_errors); if complete && written { return 0; } return 1;
}

unsafe bool sh39_release_command_observe(text root, text request, text output, bool duplicate, ref Sh39Capture captured) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.executable_path()); d_put(command, " tool release");
    sh39_library_arg(command, text.concat("--root=", root)); sh39_library_arg(command, text.concat("--request=", request)); sh39_library_arg(command, text.concat("--output=", output));
    if duplicate { sh39_library_arg(command, text.concat("--root=", root)); }
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, captured) && sh39_library_capture_ok(captured, 268435456, 1048576);
    d_buffer_destroy(command); return ran;
}

unsafe i32 sh39_release_command_test_run(text image, text root, text output, bool announce) {

    text manifest_path = sh39_library_join(root, "tests/sh39/release-automation/command-inventory.json");
    DBuffer spec = sh39_library_read(manifest_path, 65536); ptr byte spec_owner = reinterpret(ptr byte, &spec); scope d_buffer_destroy_owner(spec_owner);
    bool admitted = spec.ok && sh39_library_hash(manifest_path, "eda80b042106e23e306a0dffd21cde8d9ce0e4a2a22c9b44aeba5212f8495b5f") && sh39_library_mkdir(output);
    DBuffer before = d_buffer_create(65536); ptr byte before_owner = reinterpret(ptr byte, &before); scope d_buffer_destroy_owner(before_owner);
    text[4] sources = {"sh39_release_json.p", "sh39_release_evidence.p", "sh39_release_policy.p", "sh39_release.p"}; usize input_index = 0;
    while input_index < 4 { admitted = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, before) && admitted; input_index = input_index + 1; }
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_command_component.v1\",\"scope\":\"standalone-entry-not-canonical-dispatch-or-complete-release-workflows\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"frozen_sources\":"); sh39_library_bindings_json(report, before); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(d_buffer_text(spec), "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        text request = sh39_library_join(root, sh39_library_field(row, "path")); text directory = sh39_library_join(output, sh39_library_field(row, "name"));
        bool pinned = admitted && sh39_library_hash(request, sh39_library_field(row, "sha256"));
        Sh39Capture captured = sh39_capture_create(1048576); bool ran = false; if pinned { ran = sh39_release_command_observe(root, request, directory, false, captured); }
        DBuffer receipt = sh39_library_read(sh39_library_join(directory, "release-receipt.json"), 65536); text body = d_buffer_text(receipt);
        bool expected = sh39_library_raw(row, "expected") == "true"; i32 exit_code = 1; if expected { exit_code = 0; }
        text status_name = "FAIL"; if expected { status_name = "PASS"; }
        bool okay = ran && receipt.ok && sh39_json_valid(body) && captured.exit_code == exit_code && captured.errors.length == 0 &&
            d_buffer_text(captured.output) == body && sh39_library_field(body, "status") == status_name &&
            sh39_library_raw(body, "publication_attempted") == "false" && sh39_library_raw(body, "release_authorized") == "false" &&
            sh39_library_raw(body, "network_accessed") == "false" && sh39_library_raw(body, "foreign_runtime_invoked") == "false";
        d_put(report, "{\"name\":"); sh39_library_json(report, sh39_library_field(row, "name")); d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured);
        d_put(report, ",\"receipt\":"); if receipt.ok { d_put(report, body); } else { d_put(report, "null"); } d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125);
        d_buffer_destroy(receipt); sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); count = count + 1; if okay { passed = passed + 1; } if count > 13 { state.failed = true; break; }
    }
    text valid_request = sh39_library_join(root, "tests/sh39/release-automation/requests/valid-production.json");
    text existing = sh39_library_join(output, "valid-production"); text prior = sh39_library_join(existing, "release-receipt.json");
    DBuffer prior_hash = d_buffer_create(65); bool prior_exists = cli_workflow_sha256(prior, prior_hash);
    Sh39Capture repeated = sh39_capture_create(1048576); bool repeated_ran = false; if admitted { repeated_ran = sh39_release_command_observe(root, valid_request, existing, false, repeated); }
    bool unchanged = prior_exists && sh39_library_hash(prior, d_buffer_text(prior_hash));
    bool repeated_ok = repeated_ran && repeated.exit_code == 1 && repeated.output.length == 0 && native_contains(d_buffer_text(repeated.errors), "existing evidence not modified") && unchanged;
    d_put(report, ",{\"name\":\"existing-evidence-not-overwritten\",\"measurement\":"); sh39_library_capture_json(report, repeated); d_put(report, ",\"status\":"); sh39_put_status(report, repeated_ok); d_put_byte(report, 125);
    if repeated_ok { passed = passed + 1; } d_buffer_destroy(prior_hash); sh39_capture_destroy_owner(reinterpret(ptr byte, &repeated));
    Sh39Capture duplicated = sh39_capture_create(1048576); text duplicate_output = sh39_library_join(output, "duplicate-arguments"); bool duplicate_ran = false;
    if admitted { duplicate_ran = sh39_release_command_observe(root, valid_request, duplicate_output, true, duplicated); }
    bool duplicate_ok = duplicate_ran && duplicated.exit_code == 64 && sh39_library_attributes(duplicate_output) == 4294967295 && duplicated.output.length == 0;
    d_put(report, ",{\"name\":\"duplicate-cli-option-rejected-before-output\",\"measurement\":"); sh39_library_capture_json(report, duplicated); d_put(report, ",\"status\":"); sh39_put_status(report, duplicate_ok); d_put_byte(report, 125);
    if duplicate_ok { passed = passed + 1; } sh39_capture_destroy_owner(reinterpret(ptr byte, &duplicated));
    DBuffer after = d_buffer_create(65536); bool immutable = true; input_index = 0;
    while input_index < 4 { immutable = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, after) && immutable; input_index = input_index + 1; }
    immutable = sh39_library_same(before, after) && sh39_library_hash(manifest_path, "eda80b042106e23e306a0dffd21cde8d9ce0e4a2a22c9b44aeba5212f8495b5f") && immutable; d_buffer_destroy(after);
    bool complete = admitted && !state.failed && count == 13 && passed == 15 && immutable && report.ok;
    d_put(report, "],\"required\":15,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if complete && written { return 0; } return 1;
}

unsafe usize sh39_release_inflate_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); } return 256;
}

unsafe i32 sh39_release_inflate_test_run(text image, text root, text output, bool announce) {

    text inventory_path = sh39_library_join(root, "tests/sh39/release-automation/inflate-inventory.json");
    DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    bool admitted = inventory.ok && sh39_library_hash(inventory_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f") && sh39_library_mkdir(output);
    DBuffer stream_hash = d_buffer_create(65); DBuffer inflate_hash = d_buffer_create(65);
    text stream_path = sh39_library_join(root, "compiler/selfhost/source/sh39_release_stream.p");
    text inflate_path = sh39_library_join(root, "compiler/selfhost/source/sh39_release_inflate.p");
    admitted = cli_workflow_sha256(stream_path, stream_hash) && cli_workflow_sha256(inflate_path, inflate_hash) && admitted;
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_inflate_component.v1\",\"scope\":\"raw-bounded-DEFLATE-stored-fixed-dynamic-not-ZIP-policy-or-hosted-qualification\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"cases\":["); JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        if count != 0 { d_put_byte(report, 44); }
        text name = sh39_library_field(row, "name"); text archive = sh39_library_field(row, "path");
        bool expected = sh39_library_raw(row, "expected") == "true"; bool ready = admitted;
        usize compressed = sh39_json_integer(row, "compressed"); usize offset = sh39_json_integer(row, "offset");
        DBuffer label = d_buffer_create(80); d_put(label, "member-"); d_put_usize(label, count); text target = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        text filename = "";
        if archive == "" {
            text hex = sh39_library_field(row, "hex"); usize hex_length = text.byte_length(hex); compressed = hex_length / 2; offset = 0;
            DBuffer raw = d_buffer_create(compressed + 1); ready = ready && (hex_length % 2) == 0; usize cursor = 0;
            while ready && cursor < hex_length {
                usize high = sh39_release_inflate_digit(byte_at_or_zero(hex, cursor)); usize low = sh39_release_inflate_digit(byte_at_or_zero(hex, cursor + 1));
                if high > 15 || low > 15 { ready = false; break; } d_put_byte(raw, cast(u8, high * 16 + low)); cursor = cursor + 2;
            }
            filename = text.concat(target, ".deflate");
            if ready && raw.ok { status written = sh39_release_file_write_new(filename, raw.data, raw.length); ready = written.ok; } else { ready = false; }
            d_buffer_destroy(raw);
        } else {
            filename = sh39_release_input(root, archive); ready = ready && sh39_library_hash(filename, sh39_library_field(row, "archive_sha256"));
        }
        bool complete = false;
        if ready {
            text digest; status decoded = sh39_release_unpack_slice(filename, offset, compressed, sh39_json_integer(row, "bytes"), sh39_json_integer(row, "method"), sh39_json_integer(row, "crc32"), target, out digest);
            if expected {
                if decoded.ok {
                    usize actual_size; text actual_hash; status read = sh39_release_file_hash(target, 67108864, out actual_size, out actual_hash);
                    if read.ok {
                        bool verified = digest == sh39_library_field(row, "sha256") && actual_hash == digest && actual_size == sh39_json_integer(row, "bytes");
                        text refused_hash; status refused = sh39_release_unpack_slice(filename, offset, compressed, actual_size, sh39_json_integer(row, "method"), sh39_json_integer(row, "crc32"), target, out refused_hash);
                        text hash_only; status checked = sh39_release_unpack_slice(filename, offset, compressed, actual_size, sh39_json_integer(row, "method"), sh39_json_integer(row, "crc32"), "", out hash_only);
                        if checked.ok { complete = verified && refused.code == 2 && hash_only == digest; }
                    }
                }
            } else { complete = decoded.code == 2 && sh39_library_attributes(target) == 4294967295; }
        }
        d_put(report, "{\"name\":"); sh39_host_json(report, name); d_put(report, ",\"expected_accept\":"); native_put_bool(report, expected);
        d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put_byte(report, 125); count = count + 1; if complete { passed = passed + 1; }
        if count > 79 { state.failed = true; break; }
    }
    bool immutable = sh39_library_hash(stream_path, d_buffer_text(stream_hash)) && sh39_library_hash(inflate_path, d_buffer_text(inflate_hash));
    d_buffer_destroy(stream_hash); d_buffer_destroy(inflate_hash);
    immutable = immutable && sh39_library_hash(inventory_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f");
    bool all_complete = admitted && !state.failed && count == 79 && passed == 79 && immutable && report.ok;
    d_put(report, "],\"required\":79,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"status\":"); sh39_put_status(report, all_complete); d_put(report, "}\n");
    bool report_written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if all_complete && report_written { return 0; } return 1;
}

unsafe usize sh39_release_zip_test_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); } return 256;
}

unsafe bool sh39_release_zip_test_sources(text root, ref DBuffer hashes) {
    usize index = 0;
    while index < 4 {
        text name = "sh39_release_stream.p"; if index == 1 { name = "sh39_release_inflate.p"; }
        else if index == 2 { name = "sh39_release_zip.p"; } else if index == 3 { name = "sh39_release_zip_index.p"; }
        if !cli_workflow_sha256(sh39_library_join(sh39_library_join(root, "compiler/selfhost/source"), name), hashes) { return false; } index = index + 1;
    }
    return hashes.ok && hashes.length == 256;
}

unsafe bool sh39_release_zip_test_synthetic(text filename, text row) {
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(filename, zip); bool expected = sh39_library_raw(row, "expected") == "true";
    if !expected { return opened.code == 2; } if !opened.ok { return false; }
    usize required = sh39_json_integer(row, "members"); if zip.entries != required { return false; }
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize index = 0;
    while index < required {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return false; }
        if entry.name != sh39_library_field(row, "normalized") { return false; }
        text digest; status decoded = sh39_release_unpack_slice(filename, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, "", out digest);
        bool content = sh39_library_raw(row, "content_expected") == "true";
        if content { if !decoded.ok { return false; } if digest != sh39_library_field(row, "sha256") { return false; } }
        else if decoded.code != 2 { return false; } index = index + 1;
    }
    Sh39ReleaseZipEntry absent; status completed = sh39_release_zip_next(zip, names, out absent); return completed.code == 1;
}

unsafe bool sh39_release_zip_test_retained(text root, text path, text rows, ref usize members) {
    text filename = sh39_release_input(root, path); text expected_hash = ""; usize expected_count = 0;
    JsonState inventory = JsonState{cursor = 0, failed = false};
    while !inventory.failed {
        text row = sh39_library_next(rows, inventory); if row == "" { break; }
        if sh39_library_field(row, "path") == path { expected_hash = sh39_library_field(row, "archive_sha256"); expected_count = expected_count + 1; }
    }
    if inventory.failed || expected_count == 0 || !sh39_library_hash(filename, expected_hash) { return false; }
    Sh39ReleaseZip zip = sh39_release_zip_create(); ptr byte zip_owner = reinterpret(ptr byte, &zip); scope sh39_release_zip_destroy_owner(zip_owner);
    status opened = sh39_release_zip_open(filename, zip); if !opened.ok { return false; } if zip.entries != expected_count { return false; }
    DBuffer names = d_buffer_create(393212); ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    usize index = 0;
    while index < expected_count {
        Sh39ReleaseZipEntry entry; status next = sh39_release_zip_next(zip, names, out entry); if !next.ok { return false; }
        text prefix = "local-verification.zip/"; if native_contains(path, "post-publication-validation.zip") { prefix = "post-publication-validation.zip/"; }
        else if native_contains(path, "publication-verification.zip") { prefix = "publication-verification.zip/"; }
        text wanted = text.concat(prefix, entry.original); text matched = ""; usize matches = 0; JsonState search = JsonState{cursor = 0, failed = false};
        while !search.failed {
            text candidate = sh39_library_next(rows, search); if candidate == "" { break; }
            if sh39_library_field(candidate, "path") == path && sh39_library_field(candidate, "name") == wanted { matched = candidate; matches = matches + 1; }
        }
        if search.failed || matches != 1 || entry.offset != sh39_json_integer(matched, "offset") || entry.compressed != sh39_json_integer(matched, "compressed") ||
            entry.bytes != sh39_json_integer(matched, "bytes") || entry.method != sh39_json_integer(matched, "method") || entry.crc != sh39_json_integer(matched, "crc32") { return false; }
        text digest; status decoded = sh39_release_unpack_slice(filename, entry.offset, entry.compressed, entry.bytes, entry.method, entry.crc, "", out digest);
        if !decoded.ok { return false; } if digest != sh39_library_field(matched, "sha256") { return false; }
        members = members + 1; index = index + 1;
    }
    Sh39ReleaseZipEntry absent; status completed = sh39_release_zip_next(zip, names, out absent);
    return completed.code == 1 && sh39_library_hash(filename, expected_hash);
}

unsafe i32 sh39_release_zip_test_run(text image, text root, text output, bool announce) {

    text inventory_path = sh39_library_join(root, "tests/sh39/release-automation/zip-inventory.json");
    text retained_path = sh39_library_join(root, "tests/sh39/release-automation/inflate-inventory.json");
    DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    DBuffer retained = sh39_library_read(retained_path, 131072); ptr byte retained_owner = reinterpret(ptr byte, &retained); scope d_buffer_destroy_owner(retained_owner);
    DBuffer initial = d_buffer_create(257); bool admitted = inventory.ok && retained.ok && sh39_library_hash(inventory_path, "1e54513ade8281d0396afea9d396f65e6830a78ecd1092e72766ef82d1746be3") &&
        sh39_library_hash(retained_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f") && sh39_library_mkdir(output) && sh39_release_zip_test_sources(root, initial);
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_zip_component.v1\",\"scope\":\"bounded-ZIP-preflight-and-member-bytes-not-hosted-provenance-or-qualification\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        text hex = sh39_library_field(row, "hex"); DBuffer raw = d_buffer_create(text.byte_length(hex) / 2 + 1); usize cursor = 0; bool ready = admitted && text.byte_length(hex) % 2 == 0;
        while ready && cursor < text.byte_length(hex) {
            usize high = sh39_release_zip_test_digit(byte_at_or_zero(hex, cursor)); usize low = sh39_release_zip_test_digit(byte_at_or_zero(hex, cursor + 1));
            if high > 15 || low > 15 { ready = false; break; } d_put_byte(raw, cast(u8, high * 16 + low)); cursor = cursor + 2;
        }
        DBuffer label = d_buffer_create(64); d_put(label, "archive-"); d_put_usize(label, count); d_put(label, ".zip"); text filename = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        if ready && raw.ok { status written = sh39_release_file_write_new(filename, raw.data, raw.length); ready = written.ok; } else { ready = false; } d_buffer_destroy(raw);
        bool case_complete = ready && sh39_release_zip_test_synthetic(filename, row);
        d_put(report, "{\"name\":"); sh39_host_json(report, sh39_library_field(row, "name")); d_put(report, ",\"status\":"); sh39_put_status(report, case_complete); d_put_byte(report, 125);
        count = count + 1; if case_complete { passed = passed + 1; } if count > 38 { state.failed = true; break; }
    }
    usize index = 0; usize members = 0;
    while index < 3 {
        text name = "local-verification.zip"; if index == 1 { name = "post-publication-validation.zip"; } else if index == 2 { name = "publication-verification.zip"; }
        bool retained_complete = admitted && sh39_release_zip_test_retained(root, text.concat("@repository/.github/release-evidence/v1.0.1/", name), sh39_library_raw(d_buffer_text(retained), "rows"), members);
        d_put(report, ",{\"name\":"); sh39_host_json(report, name); d_put(report, ",\"status\":"); sh39_put_status(report, retained_complete); d_put_byte(report, 125);
        count = count + 1; if retained_complete { passed = passed + 1; } index = index + 1;
    }
    DBuffer final_hashes = d_buffer_create(257); bool immutable = sh39_release_zip_test_sources(root, final_hashes) && d_buffer_text(final_hashes) == d_buffer_text(initial) &&
        sh39_library_hash(inventory_path, "1e54513ade8281d0396afea9d396f65e6830a78ecd1092e72766ef82d1746be3") && sh39_library_hash(retained_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f");
    d_buffer_destroy(initial); d_buffer_destroy(final_hashes);
    bool complete = admitted && !state.failed && count == 41 && passed == 41 && members == 53 && immutable && report.ok;
    d_put(report, "],\"required\":41,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"retained_members_verified\":"); d_put_usize(report, members);
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool report_written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if complete && report_written { return 0; } return 1;
}

