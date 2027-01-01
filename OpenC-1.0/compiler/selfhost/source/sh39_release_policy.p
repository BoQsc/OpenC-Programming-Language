import system.memory;
import system.text;

struct Sh39ReleaseContext {
    text version; text source_commit; text release_commit; text master_commit; text compiler_hash;
    text corpus_hash; text function_scale_hash; text file_scale_hash; text changes; text prior_schema; text schema;
}

unsafe usize sh39_release_member_count(text document) {
    if !sh39_release_object(document, "", 0) { return ~cast(usize, 0); }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(document, state, 123) { return ~cast(usize, 0); } usize count = 0;
    while !state.failed {
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; }
        project_json_string(document, state); if !project_json_take(document, state, 58) || !sh39_json_value(document, state, 1) { return ~cast(usize, 0); } count = count + 1;
        project_json_skip_space(document, state); if byte_at_or_zero(document, state.cursor) == 125 { break; } if !project_json_take(document, state, 44) { return ~cast(usize, 0); }
    } if state.failed { return ~cast(usize, 0); } return count;
}

unsafe bool sh39_release_json_equal(text left, text right, text location, bool upgrade, usize depth) {
    if depth > 64 { return false; }
    if upgrade && location == "/properties/gates/items/properties/id/pattern" {
        return sh39_library_decode(left) == "^G([1-9]|1[0-9])$" && sh39_library_decode(right) == "^G([1-9]|1[0-9]|2[0-9])$";
    }
    if left == right { return true; } u8 first = byte_at_or_zero(left, 0); if first != byte_at_or_zero(right, 0) { return false; }
    if first == 34 { return sh39_library_decode(left) == sh39_library_decode(right); }
    if first == 91 {
        usize array_count = sh39_release_array_count(left); if array_count == ~cast(usize, 0) || sh39_release_array_count(right) != array_count { return false; }
        JsonState left_state = JsonState{cursor = 0, failed = false}; JsonState right_state = JsonState{cursor = 0, failed = false}; usize index = 0;
        while index < array_count {
            text left_value = sh39_library_next(left, left_state); text right_value = sh39_library_next(right, right_state);
            if !sh39_release_json_equal(left_value, right_value, text.concat(location, "/[]"), upgrade, depth + 1) { return false; } index = index + 1;
        } return !left_state.failed && !right_state.failed;
    }
    if first != 123 { return false; }
    usize count = sh39_release_member_count(left); if count == ~cast(usize, 0) || sh39_release_member_count(right) != count { return false; }
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(left, state, 123) { return false; }
    while !state.failed {
        project_json_skip_space(left, state); if byte_at_or_zero(left, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(left, state); text name = sh39_library_slice(left, key.start, key.length);
        if !project_json_take(left, state, 58) { return false; } project_json_skip_space(left, state); usize start = state.cursor;
        if !sh39_json_value(left, state, 1) { return false; } text value = sh39_library_slice(left, start, state.cursor - start);
        if !sh39_release_json_equal(value, sh39_library_raw(right, name), text.concat(text.concat(location, "/"), name), upgrade, depth + 1) { return false; }
        project_json_skip_space(left, state); if byte_at_or_zero(left, state.cursor) == 125 { break; } if !project_json_take(left, state, 44) { return false; }
    } return project_json_take(left, state, 125) && !state.failed;
}

unsafe bool sh39_release_schema_upgrade(text previous, text current) {
    text original = sh39_library_raw(sh39_library_raw(sh39_library_raw(sh39_library_raw(sh39_library_raw(previous, "properties"), "gates"), "items"), "properties"), "id");
    text changed = sh39_library_raw(sh39_library_raw(sh39_library_raw(sh39_library_raw(sh39_library_raw(current, "properties"), "gates"), "items"), "properties"), "id");
    return sh39_release_object(previous, "", 0) && sh39_release_object(current, "", 0) &&
        sh39_library_field(original, "pattern") == "^G([1-9]|1[0-9])$" && sh39_library_field(changed, "pattern") == "^G([1-9]|1[0-9]|2[0-9])$" &&
        sh39_release_json_equal(previous, current, "", true, 0);
}

unsafe bool sh39_release_utc(text value) {
    if text.byte_length(value) != 20 { return false; } usize index = 0;
    while index < 20 {
        u8 digit = byte_at_or_zero(value, index);
        if index == 4 || index == 7 { if digit != 45 { return false; } }
        else if index == 10 { if digit != 84 { return false; } }
        else if index == 13 || index == 16 { if digit != 58 { return false; } }
        else if index == 19 { if digit != 90 { return false; } }
        else if digit < 48 || digit > 57 { return false; } index = index + 1;
    } return true;
}

unsafe bool sh39_release_protected(text name, bool pins) {
    text roots = "OpenC-1.0/compiler\0OpenC-1.0/runtime\0OpenC-1.0/standard_library\0OpenC-1.0/conformance\0OpenC-1.0/benchmarks/sh27\0OpenC-1.0/tests\0OpenC-1.0/standard/core\0OpenC-1.0/schemas\0";
    usize index = 0; while index < 8 { if name == sh39_ci_table_value(roots, index) || cli_has_prefix(name, text.concat(sh39_ci_table_value(roots, index), "/")) { return true; } index = index + 1; }
    return name == "OpenC-1.0/VERSION" || name == "OpenC-1.0/SOURCE_COMPLETENESS_CONTRACT.json" || name == "OpenC-1.0/release/SH21_NATIVE_RELEASE_PLAN.tsv" ||
        (pins && (name == ".github/production-toolchain-pins.json" || name == ".github/representative-toolchain-pins.json"));
}

unsafe bool sh39_release_source_policy(text base, text commit, text changes, bool schema_upgrade, text previous, text current, bool pins, ref DBuffer errors) {
    if !sh39_release_issue(sh39_release_hex(base, 40) && sh39_release_hex(commit, 40), "proof source commit is invalid", errors) { return false; }
    usize cursor = 0;
    while cursor < text.byte_length(changes) {
        usize first = cursor; while cursor < text.byte_length(changes) && byte_at_or_zero(changes, cursor) != 10 { cursor = cursor + 1; }
        usize last = cursor; if last > first && byte_at_or_zero(changes, last - 1) == 13 { last = last - 1; } if cursor < text.byte_length(changes) { cursor = cursor + 1; }
        text name = sh39_library_slice(changes, first, last - first); if name == "" { continue; }
        if native_contains(name, "\\") || native_contains(name, "..") || native_contains(name, "\0") { return sh39_release_issue(false, "invalid source change path", errors); }
        if !sh39_release_protected(name, pins) { continue; }
        if name == "OpenC-1.0/tests/SH21_NATIVE_REPOSITORY_AUDIT_PLAN.tsv" || (cli_has_prefix(name, "OpenC-1.0/compiler/selfhost/") && sh39_audit_suffix(name, ".md")) { continue; }
        if name == "OpenC-1.0/schemas/RELEASE_RECORD.schema.json" && schema_upgrade && sh39_release_schema_upgrade(previous, current) { continue; }
        return sh39_release_issue(false, "functional inputs changed after certification", errors);
    } return true;
}

unsafe bool sh39_release_intent_v2(text intent, text qualification, ref const Sh39ReleaseContext context, bool publish, ref DBuffer errors) {
    if !sh39_release_issue(sh39_release_hex(context.corpus_hash, 64) && sh39_release_hex(context.function_scale_hash, 64) && sh39_release_hex(context.file_scale_hash, 64), "checkout corpus identities invalid", errors) { return false; }
    if !sh39_release_issue(sh39_release_object(intent, "", 0) && sh39_release_object(qualification, "", 0) &&
        sh39_library_field(intent, "schema") == "openc.github_release_intent.v2", "wrong 1.0.1 intent schema", errors) ||
        !sh39_release_issue(sh39_library_field(intent, "version") == "1.0.1" && sh39_library_field(intent, "tag") == "v1.0.1" && context.version == "1.0.1", "only canonical new 1.0.1 tag is allowed", errors) ||
        !sh39_release_issue(sh39_library_field(intent, "release_scope") == "windows_x86_64_hosted", "release scope differs", errors) { return false; }
    text state = sh39_library_field(intent, "status"); text expected = sh39_library_field(intent, "expected_compiler_sha256");
    text bootstrap = sh39_library_raw(intent, "bootstrap"); text source = sh39_library_field(qualification, "compiler_source_commit");
    if !sh39_release_issue((state == "AUTHORIZED" || state == "CANDIDATE_RELEASE_READY") &&
        sh39_library_field(intent, "qualification") == ".github/release-evidence/v1.0.1/qualification.json", "intent state or qualification path differs", errors) ||
        !sh39_release_issue(sh39_release_hex(expected, 64) && sh39_library_field(qualification, "compiler_sha256") == expected, "qualified and release compiler differ", errors) ||
        !sh39_release_issue(sh39_library_field(qualification, "corpus_sha256") == context.corpus_hash && sh39_library_field(qualification, "function_scale_sha256") == context.function_scale_hash &&
            sh39_library_field(qualification, "file_scale_sha256") == context.file_scale_hash, "qualified corpora differ", errors) ||
        !sh39_release_issue(sh39_library_field(bootstrap, "path") == ".github/bootstrap/openc-stage0.exe" &&
            sh39_library_field(bootstrap, "sha256") == "eadbef1f065261385c2c36d524624347f7e5cd3c021a4a1db9ccfcaf7c191087", "bootstrap continuity pin differs", errors) ||
        !sh39_release_issue(source == context.source_commit && sh39_release_source_policy(source, context.release_commit, context.changes, true, context.prior_schema, context.schema, false, errors), "certified functional inputs differ", errors) { return false; }
    if !publish { return true; }
    if !sh39_release_issue(state == "AUTHORIZED" && sh39_library_field(intent, "authorized_by") == "OpenC project owner" &&
        sh39_release_utc(sh39_library_field(intent, "authorized_utc")), "explicit owner publication authorization required", errors) { return false; }
    text artifact = sh39_library_raw(intent, "candidate_artifact");
    if !sh39_release_issue(sh39_release_object(artifact, "", 0) && sh39_release_hex(sh39_library_field(artifact, "release_commit"), 40) &&
        sh39_release_hex(sh39_library_field(artifact, "sha256"), 64) && sh39_release_hex(sh39_library_field(artifact, "payload_manifest_sha256"), 64), "approved candidate identity invalid", errors) { return false; }
    text[3] identifiers = {"id", "run_id", "attempt"}; usize index = 0;
    while index < 3 {
        usize value; status parsed = sh39_release_uint(sh39_library_raw(artifact, identifiers[index]), out value);
        if parsed.ok { if value == 0 { return sh39_release_issue(false, "approved candidate IDs must be positive integers", errors); } }
        else { return sh39_release_issue(false, "approved candidate IDs must be positive integers", errors); } index = index + 1;
    } return true;
}

unsafe status sh39_release_select(text lookup, text listing, text tag, out text result) {
    text selected = ""; if lookup != "null" && lookup != "" { selected = lookup; }
    else {
        if sh39_release_array_count(listing) > 100 { return status{code = 2}; }
        JsonState state = JsonState{cursor = 0, failed = false}; usize matches = 0;
        while !state.failed {
            text candidate = sh39_library_next(listing, state); if candidate == "" { break; }
            if !sh39_release_object(candidate, "", 0) { return status{code = 2}; }
            if sh39_library_field(candidate, "tag_name") == tag { selected = candidate; matches = matches + 1; }
        } if state.failed || matches > 1 { return status{code = 2}; }
    }
    if selected != "" {
        if !sh39_release_object(selected, "", 0) || sh39_library_field(selected, "tag_name") != tag { return status{code = 2}; }
        usize identifier; status parsed = sh39_release_uint(sh39_library_raw(selected, "id"), out identifier); if !parsed.ok { return parsed; } if identifier == 0 { return status{code = 2}; }
    } result = selected; return status{code = 0};
}

unsafe bool sh39_release_gate_id(text value) {
    if byte_at_or_zero(value, 0) != 71 { return false; } usize number;
    status parsed = sh39_release_uint(sh39_library_slice(value, 1, text.byte_length(value) - 1), out number);
    if parsed.ok { return number >= 1 && number <= 29; } return false;
}

unsafe bool sh39_release_intent_v1(text intent, text development, ref const Sh39ReleaseContext context, ref DBuffer errors) {
    text accepted = sh39_library_raw(sh39_library_raw(development, "self_hosting"), "sh25_acceptance");
    text expected = sh39_library_field(intent, "expected_compiler_sha256"); text bootstrap = sh39_library_raw(intent, "bootstrap");
    if !sh39_release_issue(sh39_release_object(intent, "", 0) && sh39_library_field(intent, "schema") == "openc.github_release_intent.v1" &&
        sh39_library_field(intent, "version") == "1.0.0" && sh39_library_field(intent, "tag") == "v1.0.0" && context.version == "1.0.0", "wrong canonical 1.0.0 intent", errors) ||
        !sh39_release_issue(sh39_library_field(intent, "status") == "AUTHORIZED" && sh39_library_field(intent, "authorized_by") == "OpenC project owner" &&
            sh39_release_utc(sh39_library_field(intent, "authorized_utc")) && sh39_library_raw(intent, "publish_on_push") == "true", "1.0.0 owner intent missing", errors) ||
        !sh39_release_issue(sh39_library_field(intent, "release_scope") == "windows_x86_64_hosted" && sh39_release_hex(expected, 64), "1.0.0 scope or compiler pin invalid", errors) ||
        !sh39_release_issue(sh39_library_field(accepted, "status") == "PASS_COMPLETE" && sh39_library_field(accepted, "native_compiler_sha256") == expected &&
            sh39_library_raw(accepted, "open_p0") == "0" && sh39_library_raw(accepted, "open_p1") == "0", "SH25 acceptance or blockers differ", errors) ||
        !sh39_release_issue(sh39_library_field(bootstrap, "role") == "pinned_previous_openc_compiler_for_bootstrap_continuity" &&
            sh39_library_field(bootstrap, "sha256") == expected, "bootstrap continuity differs", errors) { return false; }
    return sh39_release_issue(context.release_commit == "" || (sh39_release_hex(context.release_commit, 40) && context.release_commit == context.master_commit), "release commit is not fetched canonical master", errors);
}

unsafe bool sh39_release_record_policy(text record, text intent, text commit, bool published, ref DBuffer errors) {
    text version = sh39_library_field(intent, "version"); usize gates = 29; if version == "1.0.0" { gates = 19; }
    if !sh39_release_issue((version == "1.0.0" || version == "1.0.1") && sh39_release_hex(commit, 40) && sh39_release_object(record, "", 0) &&
        sh39_library_field(record, "schema") == "openc.release_record.v2" && sh39_library_field(record, "version") == version &&
        sh39_library_field(record, "release_commit") == commit && sh39_library_field(record, "release_scope") == "windows_x86_64_hosted" &&
        sh39_library_field(intent, "release_scope") == "windows_x86_64_hosted", "release record identity differs", errors) { return false; }
    text expected = "false"; text authorization = "CANDIDATE_RELEASE_READY"; if published { expected = "true"; authorization = "AUTHORIZED"; }
    text owner = sh39_library_raw(record, "authorization");
    if !sh39_release_issue(sh39_library_raw(record, "released") == expected && sh39_library_field(owner, "status") == authorization, "publication state or authority differs", errors) { return false; }
    if published {
        if !sh39_release_issue(sh39_library_field(owner, "authorized_by") == "OpenC project owner" && sh39_release_utc(sh39_library_field(owner, "authorized_utc")) &&
            sh39_library_field(owner, "authorized_utc") == sh39_library_field(intent, "authorized_utc") && sh39_release_utc(sh39_library_field(record, "published_utc")), "publication authorization timestamps differ", errors) { return false; }
    }
    text rows = sh39_library_raw(record, "gates"); if sh39_release_array_count(rows) != gates { return sh39_release_issue(false, "release gates incomplete", errors); }
    JsonState state = JsonState{cursor = 0, failed = false}; usize index = 1;
    while index <= gates {
        text row = sh39_library_next(rows, state); DBuffer identifier = d_buffer_create(16); d_put(identifier, "G"); d_put_usize(identifier, index);
        bool valid = sh39_release_object(row, "\nid\nstatus\n", 2) && sh39_library_field(row, "id") == d_buffer_text(identifier) && sh39_library_field(row, "status") == "PASS";
        d_buffer_destroy(identifier); if !valid { return sh39_release_issue(false, "release gate IDs/order/PASS differ", errors); } index = index + 1;
    } return !state.failed;
}
