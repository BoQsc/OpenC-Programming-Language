import system.io;
import system.memory;
import system.process;
import system.text;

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

unsafe i32 main() {
    if process.argument_count() != 2 && process.argument_count() != 3 { return 64; } text root = process.argument(0); text output = process.argument(1);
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
    usize required = 32; bool cli_complete = true;
    if process.argument_count() == 3 { required = 48; cli_complete = sh39_release_local_test_cli(root, output, process.argument(2), report, count, passed); }
    DBuffer final_hashes = d_buffer_create(449); bool immutable = sh39_release_local_test_sources(root, final_hashes) && d_buffer_text(final_hashes) == d_buffer_text(initial) &&
        sh39_library_hash(inventory_path, "351d387501e72c1ac1cc5606eaab7346e032b8676e8964b5874abff24602871d"); d_buffer_destroy(initial); d_buffer_destroy(final_hashes);
    bool complete = admitted && !state.failed && count == required && passed == required && cli_complete && immutable && report.ok;
    d_put(report, "],\"required\":"); d_put_usize(report, required); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool report_written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if complete && report_written { return 0; } return 1;
}
