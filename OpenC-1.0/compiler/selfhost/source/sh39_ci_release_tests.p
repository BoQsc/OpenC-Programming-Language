import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_ci_release_provenance_contracts() {
    text request = "{\"source_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"release_tag\":\"v1.5.0-rc.1\",\"run_id\":12,\"run_attempt\":3,\"artifact_id\":45,\"artifact_sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"}";
    text run = "{\"id\":12,\"run_attempt\":3,\"head_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"status\":\"in_progress\",\"conclusion\":null,\"event\":\"push\",\"head_branch\":\"v1.5.0-rc.1\",\"repository\":{\"full_name\":\"BoQsc/OpenC-Programming-Language\"},\"head_repository\":{\"full_name\":\"BoQsc/OpenC-Programming-Language\"}}";
    text artifact = "{\"id\":45,\"expired\":false,\"size_in_bytes\":30000000,\"digest\":\"sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\",\"name\":\"qualified-stage20-12-3\",\"workflow_run\":{\"id\":12,\"head_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}}";
    bool valid = sh39_ci_release_metadata(request, run, artifact) && sh39_ci_release_trigger("push", "refs/tags/v1.5.0-rc.1", "v1.5.0-rc.1") && sh39_ci_release_trigger("workflow_dispatch", "refs/heads/master", "v1.5.0-rc.1");
    text events = "pull_request\npull_request_target\nworkflow_call\npush\npush\nworkflow_dispatch\nworkflow_dispatch\n";
    text refs = "refs/tags/v1.5.0-rc.1\nrefs/tags/v1.5.0-rc.1\nrefs/tags/v1.5.0-rc.1\nrefs/heads/master\nrefs/tags/v1.5.0-rc.2\nrefs/heads/codex/test\nrefs/tags/v1.5.0-rc.1\n";
    DBuffer changed = d_buffer_create(4096); ptr byte changed_owner = reinterpret(ptr byte, &changed); scope d_buffer_destroy_owner(changed_owner); usize index = 0;
    while index < 7 { valid = valid && !sh39_ci_release_trigger(sh39_ci_table_name(events, index), sh39_ci_table_name(refs, index), "v1.5.0-rc.1"); index = index + 1; }
    text before = "\"id\":12\n\"run_attempt\":3\naaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n\"in_progress\"\n\"push\"\n\"v1.5.0-rc.1\"\nBoQsc/OpenC-Programming-Language\n\"conclusion\":null\n";
    text after = "\"id\":13\n\"run_attempt\":4\ncccccccccccccccccccccccccccccccccccccccc\n\"queued\"\n\"pull_request\"\n\"codex/untrusted\"\nfork/OpenC-Programming-Language\n\"conclusion\":\"failure\",\"status\":\"completed\"\n";
    index = 0; while index < 8 { changed.length = 0; sh39_library_replace(changed, run, sh39_ci_table_name(before, index), sh39_ci_table_name(after, index)); valid = valid && changed.ok && !sh39_ci_release_metadata(request, d_buffer_text(changed), artifact); index = index + 1; }
    text artifact_before = "\"id\":45\n\"expired\":false\n30000000\nsha256:bbbb\nqualified-stage20-12-3\naaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n\"id\":12\n";
    text artifact_after = "\"id\":46\n\"expired\":true\n0\nsha256:cccc\nqualified-stage20-12-2\ncccccccccccccccccccccccccccccccccccccccc\n\"id\":13\n";
    index = 0; while index < 7 { changed.length = 0; sh39_library_replace(changed, artifact, sh39_ci_table_name(artifact_before, index), sh39_ci_table_name(artifact_after, index)); valid = valid && changed.ok && !sh39_ci_release_metadata(request, run, d_buffer_text(changed)); index = index + 1; }
    return valid;
}

unsafe bool sh39_ci_release_matrix_contracts() {
    text hash = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    DBuffer report = d_buffer_create(65536); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    sh39_qualification_header(report, false);
    d_put(report, ",\"status\":\"PASS\",\"same_binary_orchestration\":true,\"fast_lanes_joined_before_serial\":true,\"passed_gates\":87,\"unsupported_first_party_ports\":0,\"unverified_first_party_ports\":0,\"compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"controller_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"source_freeze_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"gates\":["); usize index = 0;
    while index < 87 {
        if index != 0 { d_put_byte(report, 44); } d_put(report, "{\"name\":"); cli_json_text(report, sh39_qualification_gate_name(index)); d_put(report, ",\"status\":\"PASS\",\"reused_legacy_row\":false,\"compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"source_fingerprint\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}"); index = index + 1;
    }
    d_put(report, "]}"); bool valid = report.ok && sh39_qualification_complete_report(d_buffer_text(report), hash, hash);
    text before = "\"partial\":false\n\"inventory_only\":false\n\"passed_gates\":87\n\"unsupported_first_party_ports\":0\n\"unverified_first_party_ports\":0\n\"status\":\"PASS\"\n\"reused_legacy_row\":false\nnative-conformance\n";
    text after = "\"partial\":true\n\"inventory_only\":true\n\"passed_gates\":86\n\"unsupported_first_party_ports\":1\n\"unverified_first_party_ports\":1\n\"status\":\"UNVERIFIED_PORT\"\n\"reused_legacy_row\":true\nnot-a-required-gate\n";
    DBuffer changed = d_buffer_create(65536); ptr byte changed_owner = reinterpret(ptr byte, &changed); scope d_buffer_destroy_owner(changed_owner); index = 0;
    while index < 8 { changed.length = 0; sh39_library_replace(changed, d_buffer_text(report), sh39_ci_table_name(before, index), sh39_ci_table_name(after, index)); valid = valid && changed.ok && !sh39_qualification_complete_report(d_buffer_text(changed), hash, hash); index = index + 1; }
    return valid && !sh39_qualification_complete_report(d_buffer_text(report), "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", hash);
}

unsafe bool sh39_ci_release_contracts() {
    text request = "{\"schema\":\"openc.ci_release_request.v1\",\"operation\":\"inspect\",\"root\":\".\",\"artifact_root\":\"missing-ci-release-artifact\",\"output\":\"fresh-ci-release-output\",\"source_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"release_tag\":\"\"}";
    bool valid = sh39_ci_release_shape(request) && !sh39_ci_release_tag("v1.0.1") && !sh39_ci_release_tag("v1.0.1-rc.1") && sh39_ci_release_tag("v1.5.0-rc.1");
    text before = "\"inspect\"\n\"root\":\".\"\n\"root\":\".\"\n\"artifact_root\":\"missing-ci-release-artifact\"\n\"output\":\"fresh-ci-release-output\"\n\"release_tag\":\"\"\n\"schema\":\naaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n";
    text after = "\"publish\"\n\"root\":false\n\"root\":\".\",\"root\":\".\"\n\"artifact_root\":null\n\"output\":\"\"\n\"release_tag\":true\n\"unknown\":0,\"schema\":\nAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n";
    DBuffer changed = d_buffer_create(4096); ptr byte changed_owner = reinterpret(ptr byte, &changed); scope d_buffer_destroy_owner(changed_owner); usize index = 0;
    while index < 8 { changed.length = 0; sh39_library_replace(changed, request, sh39_ci_table_name(before, index), sh39_ci_table_name(after, index)); valid = valid && changed.ok && !sh39_ci_release_shape(d_buffer_text(changed)); index = index + 1; }
    return valid && sh39_ci_release_provenance_contracts() && sh39_ci_release_matrix_contracts();
}

unsafe bool sh39_ci_release_check_shape(text request) {
    text required = sh39_library_raw(request, "publication_required"); text tag = sh39_library_field(request, "release_tag");
    if !sh39_release_object(request, "\nschema\noutput\nrelease_tag\npublication_required\n", 4) ||
        sh39_library_field(request, "schema") != "openc.ci_release_check.v1" || (required != "true" && required != "false") ||
        byte_at_or_zero(sh39_library_raw(request, "release_tag"), 0) != 34 || ((required == "true" || tag != "") && !sh39_ci_release_tag(tag)) { return false; }
    text decoded = sh39_decoded_field(request, "output"); text absolute = sh39_workflow_absolute(decoded);
    bool valid = decoded != "" && absolute != ""; sh28_platform_release_text(decoded); sh39_ci_release_free(absolute); return valid;
}

unsafe i32 sh39_ci_release_check_command() {
    if process.argument_count() != 3 { return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 65536); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner);
    if !request.ok || !sh39_ci_release_check_shape(d_buffer_text(request)) { io.error("error[OPENC-CI-RELEASE-CHECK]: invalid request or RC tag; no contracts or qualification started\n"); return 64; }
    text output = sh39_decoded_field(d_buffer_text(request), "output"); scope sh28_platform_release_text(output);
    if sh39_library_attributes(output) != 4294967295 || !cli_release_ensure_directory(path.directory(output)) || !sh39_library_mkdir(output) {
        io.error("error[OPENC-CI-OUTPUT]: output must be fresh and its parent directory writable\n"); return 1;
    }
    bool release = sh39_ci_release_contracts(); bool build = sh39_ci_build_contracts(); bool valid = release && build;
    DBuffer report = d_buffer_create(1024); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.ci_release_contract.v1\",\"offline\":true,\"credential_environment_read\":false,\"publication_attempted\":false,\"qualification_claimed\":false,\"release_contracts\":"); native_put_bool(report, release); d_put(report, ",\"build_contracts\":"); native_put_bool(report, build); d_put(report, ",\"status\":"); sh39_put_status(report, valid); d_put(report, "}\n");
    text filename = sh39_library_join(output, "report.json"); scope sh28_platform_release_text(filename); bool written = report.ok && sh39_write_new(filename, d_buffer_text(report)); io.print(d_buffer_text(report));
    if valid && written { return 0; } return 1;
}
