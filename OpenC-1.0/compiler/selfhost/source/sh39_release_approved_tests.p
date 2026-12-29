import system.file;
import system.memory;
import system.text;

unsafe bool sh39_release_approved_test_zip(text filename, usize count, bool duplicate) {
    CliZipWriter writer = cli_zip_writer_create(filename, "", false); bool valid = true; usize index = 0;
    text data = "owned candidate extraction fixture\n"; ptr byte bytes = memory.alloc(text.byte_length(data) + 1); if bytes == null { cli_zip_writer_destroy(writer); return false; } scope memory.free(bytes); text.copy_utf8_unchecked(bytes, data);
    while valid && index < count {
        text name = "publication-set-verification.json"; text owned_name = text.from_utf8(null, 0);
        if index != 0 { owned_name = text.concat("release-assets/", sh39_release_asset_name(index - 1, "1.0.1")); name = owned_name; }
        if duplicate && index == count - 1 { name = "publication-set-verification.json"; }
        valid = cli_zip_add_data(writer, name, bytes, text.byte_length(data), false); sh28_platform_release_text(owned_name); index = index + 1;
    }
    valid = valid && cli_zip_writer_finish(writer); cli_zip_writer_destroy(writer); return valid;
}

unsafe void sh39_release_approved_tests(ref Sh39ReferenceGate gate) {
    sh39_gate_assert(gate, "approved-candidate-implementation-and-contracts-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_approved.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_approved_tests.p"));
    text approved = "{\"id\":9,\"run_id\":8,\"attempt\":2,\"release_commit\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\"}";
    text metadata = "{\"id\":9,\"expired\":false,\"size_in_bytes\":17,\"digest\":\"sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\",\"name\":\"OpenC-1.0.1-release-candidate-8-2\",\"workflow_run\":{\"id\":8,\"head_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}}";
    text attempt = "{\"id\":8,\"run_attempt\":2,\"head_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"status\":\"completed\",\"conclusion\":\"success\"}";
    sh39_gate_case(gate, "approved-artifact-id-run-attempt-commit-digest-and-live-metadata-positive", sh39_release_approved_metadata(approved, metadata, attempt));
    text[14] before = {"\"id\":9", "\"expired\":false", "\"size_in_bytes\":17", "\"size_in_bytes\":17", "sha256:bbbb", "candidate-8-2", "\"id\":8", "aaaaaaaa", "\"id\":8", "\"run_attempt\":2", "aaaaaaaa", "completed", "success", "\"run_attempt\":2"};
    text[14] after = {"\"id\":10", "\"expired\":true", "\"size_in_bytes\":0", "\"size_in_bytes\":536870913", "sha256:cccc", "candidate-8-3", "\"id\":7", "cccccccc", "\"id\":7", "\"run_attempt\":3", "cccccccc", "in_progress", "failure", "\"run_attempt\":\"2\""};
    bool rejected = true; usize index = 0; DBuffer mutation = d_buffer_create(4096);
    while index < 14 {
        mutation.length = 0; text source = metadata; if index >= 8 { source = attempt; }
        sh39_library_replace(mutation, source, before[index], after[index]);
        bool admitted = false; if index < 8 { admitted = sh39_release_approved_metadata(approved, d_buffer_text(mutation), attempt); }
        else { admitted = sh39_release_approved_metadata(approved, metadata, d_buffer_text(mutation)); }
        rejected = mutation.ok && !admitted && rejected; index = index + 1;
    }
    sh39_gate_case(gate, "all-fourteen-approved-provenance-identity-type-and-state-mutations-rejected", rejected); d_buffer_destroy(mutation);
    sh39_gate_case(gate, "approved-member-allowlist-rejects-traversal-payloads-and-unknown-directories", sh39_release_approved_member("release-assets", true) && sh39_release_approved_member("publication-set-verification.json", false) &&
        sh39_release_approved_member(text.concat("release-assets/", sh39_release_asset_name(0, "1.0.1")), false) && !sh39_release_approved_member("../publication-set-verification.json", false) &&
        !sh39_release_approved_member("release-assets/other.exe", false) && !sh39_release_approved_member("release-assets", false) && !sh39_release_approved_member("other", true));
    text archive = sh39_library_join(gate.output, "approved-positive.zip"); text destination = sh39_library_join(gate.output, "approved-positive");
    DBuffer errors = d_buffer_create(65536); bool prepared = sh39_release_approved_test_zip(archive, 17, false);
    bool extracted = prepared && sh39_release_approved_extract(archive, destination, errors);
    text member = sh39_library_join(destination, "publication-set-verification.json"); DBuffer actual = sh39_library_read(member, 4096);
    sh39_gate_case(gate, "approved-streaming-ZIP-extracts-all-seventeen-files-and-exact-bytes", extracted && actual.ok && d_buffer_text(actual) == "owned candidate extraction fixture\n");
    DBuffer digest = d_buffer_create(65); bool hashed = cli_workflow_sha256(member, digest);
    sh39_gate_case(gate, "approved-existing-extraction-never-overwrites-owned-evidence", extracted && hashed && !sh39_release_approved_extract(archive, destination, errors) && sh39_hash_matches(member, d_buffer_text(digest)));
    sh28_platform_release_text(member); sh28_platform_release_text(archive); sh28_platform_release_text(destination); d_buffer_destroy(actual); d_buffer_destroy(digest);
    archive = sh39_library_join(gate.output, "approved-missing.zip"); destination = sh39_library_join(gate.output, "approved-missing");
    prepared = sh39_release_approved_test_zip(archive, 16, false);
    sh39_gate_case(gate, "approved-missing-asset-coverage-rejected", prepared && !sh39_release_approved_extract(archive, destination, errors));
    sh28_platform_release_text(archive); sh28_platform_release_text(destination);
    archive = sh39_library_join(gate.output, "approved-duplicate.zip"); destination = sh39_library_join(gate.output, "approved-duplicate");
    prepared = sh39_release_approved_test_zip(archive, 17, true);
    sh39_gate_case(gate, "approved-duplicate-archive-member-rejected-before-overwrite", prepared && !sh39_release_approved_extract(archive, destination, errors));
    sh28_platform_release_text(archive); sh28_platform_release_text(destination); d_buffer_destroy(errors);
}
