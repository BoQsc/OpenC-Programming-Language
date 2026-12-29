import system.memory;
import system.text;

text sh39_release_publish_test_request() {
    return "{\"schema\":\"openc.sh39.release_request.v1\",\"operation\":\"publish\",\"intent\":\"intent.json\",\"intent_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"qualification_sha256\":\"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\",\"authenticated\":true,\"notes\":\"notes.md\",\"notes_sha256\":\"cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc\"}";
}

unsafe void sh39_release_publish_test_remote(ref DBuffer release, ref DBuffer expected, usize profile) {
    d_put(release, "{\"id\":42,\"tag_name\":\"v1.0.1\",\"draft\":true,\"assets\":["); d_put_byte(expected, 123); usize index = 0;
    while index < 16 {
        text name = sh39_release_asset_name(index, "1.0.1");
        if index != 0 { d_put_byte(expected, 44); } cli_json_text(expected, name); d_put(expected, ":{\"bytes\":7,\"sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}");
        if profile != 1 && !(profile == 2 && index == 15) {
            if index != 0 { d_put_byte(release, 44); } d_put(release, "{\"id\":"); usize identifier = index + 1; if profile == 3 && index == 15 { identifier = 1; } d_put_usize(release, identifier);
            d_put(release, ",\"name\":"); if profile == 4 && index == 15 { name = sh39_release_asset_name(0, "1.0.1"); } if profile == 5 && index == 15 { name = "unknown.exe"; } cli_json_text(release, name); d_put_byte(release, 125);
        }
        index = index + 1;
    }
    d_put(release, "]}"); d_put_byte(expected, 125);
}

unsafe void sh39_release_publish_tests(ref Sh39ReferenceGate gate) {
    sh39_gate_assert(gate, "publisher-implementation-and-contracts-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_publish.p") && sh39_gate_bind(gate, "compiler/selfhost/source/sh39_release_publish_tests.p"));
    text request = sh39_release_publish_test_request(); sh39_gate_case(gate, "publication-requires-exact-eight-field-pinned-explicit-request", sh39_release_publish_shape(request));
    text[6] before = {"\"authenticated\":true", "\"authenticated\":true", "\"notes\":\"notes.md\"", "\"notes_sha256\":\"cccc", "\"operation\":\"publish\"", "\"authenticated\":true"};
    text[6] after = {"\"authenticated\":false", "\"authenticated\":\"true\"", "\"notes\":\"../notes.md\"", "\"notes_sha256\":\"zzzz", "\"operation\":\"candidate\"", "\"authenticated\":true,\"authenticated\":true"};
    DBuffer changed = d_buffer_create(65536); bool refused = true; usize index = 0;
    while index < 6 { changed.length = 0; sh39_library_replace(changed, request, before[index], after[index]); refused = changed.ok && !sh39_release_publish_shape(d_buffer_text(changed)) && refused; index = index + 1; }
    sh39_gate_case(gate, "publication-refuses-anonymous-string-boolean-unpinned-notes-traversal-and-duplicates", refused);
    text owner = "{\"status\":\"AUTHORIZED\",\"authorized_by\":\"OpenC project owner\",\"authorized_utc\":\"2026-01-02T03:04:05Z\"}";
    text commit = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; text original = "{\"z\":7,\"release_commit\":\"old\",\"authorization\":{},\"released\":false,\"published_utc\":null}";
    DBuffer record = d_buffer_create(65536); bool serialized = sh39_release_publish_record(original, owner, commit, record);
    sh39_gate_case(gate, "published-record-uses-owner-time-master-and-keeps-payload-fields", serialized && sh39_library_raw(d_buffer_text(record), "z") == "7" && sh39_library_field(d_buffer_text(record), "release_commit") == commit && sh39_library_raw(d_buffer_text(record), "released") == "true" &&
        sh39_library_field(d_buffer_text(record), "published_utc") == "2026-01-02T03:04:05Z" && sh39_library_field(sh39_library_raw(d_buffer_text(record), "authorization"), "status") == "AUTHORIZED");
    text golden = "{\n  \"authorization\": {\n    \"authorized_by\": \"OpenC project owner\",\n    \"authorized_utc\": \"2026-01-02T03:04:05Z\",\n    \"status\": \"AUTHORIZED\"\n  },\n  \"published_utc\": \"2026-01-02T03:04:05Z\",\n  \"release_commit\": \"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\n  \"released\": true,\n  \"z\": 7\n}\n";
    sh39_gate_case(gate, "published-record-exact-sorted-two-space-LF-serialization", serialized && d_buffer_text(record) == golden);
    record.length = 0; sh39_gate_case(gate, "published-record-refuses-unauthorized-owner-and-invalid-commit", !sh39_release_publish_record(original, "{}", commit, record) && !sh39_release_publish_record(original, owner, "main", record));
    DBuffer release = d_buffer_create(65536); DBuffer expected = d_buffer_create(65536); usize mask = 0;
    sh39_release_publish_test_remote(release, expected, 0);
    sh39_gate_case(gate, "all-sixteen-distinct-remote-assets-required-before-publication", release.ok && expected.ok && sh39_release_publish_remote_shape(d_buffer_text(release), d_buffer_text(expected), true, mask) && mask == 65535);
    release.length = 0; expected.length = 0; sh39_release_publish_test_remote(release, expected, 1);
    sh39_gate_case(gate, "empty-draft-admitted-only-as-preupload-subset", sh39_release_publish_remote_shape(d_buffer_text(release), d_buffer_text(expected), false, mask) && mask == 0 && !sh39_release_publish_remote_shape(d_buffer_text(release), d_buffer_text(expected), true, mask));
    refused = true; index = 2;
    while index < 6 { release.length = 0; expected.length = 0; sh39_release_publish_test_remote(release, expected, index); refused = release.ok && expected.ok && !sh39_release_publish_remote_shape(d_buffer_text(release), d_buffer_text(expected), true, mask) && refused; index = index + 1; }
    sh39_gate_case(gate, "missing-duplicate-id-duplicate-name-and-extra-remote-assets-rejected", refused);
    Sh39ReleaseHttpOptions options = sh39_release_api_options("/repos/BoQsc/OpenC-Programming-Language/releases/assets/123"); options.asset_download = true; options.expected_status = 0;
    sh39_gate_case(gate, "binary-asset-transport-explicitly-admits-200-or-manual-302", sh39_release_exchange_policy(options, "owned.bin"));
    refused = true; options.redirects = true; refused = !sh39_release_exchange_policy(options, "owned.bin") && refused; options.redirects = false;
    options.expected_status = 200; refused = !sh39_release_exchange_policy(options, "owned.bin") && refused; options.expected_status = 0;
    options.request_path = "/repos/BoQsc/OpenC-Programming-Language/releases/assets/0"; refused = !sh39_release_exchange_policy(options, "owned.bin") && refused;
    options.request_path = "/repos/BoQsc/OpenC-Programming-Language/releases/assets/123?other=1"; refused = !sh39_release_exchange_policy(options, "owned.bin") && refused;
    options.request_path = "/repos/another/releases/assets/123"; refused = !sh39_release_exchange_policy(options, "owned.bin") && refused;
    options.request_path = "/repos/BoQsc/OpenC-Programming-Language/releases/assets/123"; options.host = "github.com"; refused = !sh39_release_exchange_policy(options, "owned.bin") && refused;
    sh39_gate_case(gate, "binary-asset-transport-refuses-path-host-id-status-and-redirect-substitutions", refused);
    text root = sh39_library_join(gate.output, "unqualified-publication-root"); text output = sh39_library_join(gate.output, "unqualified-publication");
    DBuffer receipt = d_buffer_create(1048576); bool prepared = sh39_library_mkdir(root);
    sh39_gate_case(gate, "actual-unqualified-publication-stops-before-credentials-git-or-network", prepared && !sh39_release_publish_request(root, request, output, receipt) &&
        sh39_library_field(d_buffer_text(receipt), "status") == "FAIL" && sh39_library_field(d_buffer_text(receipt), "phase") == "explicit-owner-intent-and-pinned-notes" && sh39_library_raw(d_buffer_text(receipt), "remote_mutation_attempted") == "false" && sh39_library_raw(d_buffer_text(receipt), "http_observations") == "[]" && sh39_library_raw(d_buffer_text(receipt), "git_commands") == "[]");
    sh28_platform_release_text(root); sh28_platform_release_text(output); d_buffer_destroy(receipt); d_buffer_destroy(changed); d_buffer_destroy(record); d_buffer_destroy(release); d_buffer_destroy(expected);
}
