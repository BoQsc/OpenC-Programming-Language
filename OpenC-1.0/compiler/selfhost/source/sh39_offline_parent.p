import system.memory;
import system.text;

struct MiOfflineGuard { DBuffer name; DBuffer digest; DBuffer body; text program; text directory; text request; text output; bool prepared; bool authorized; }

unsafe bool mi_guard_name(ref DBuffer target) {
    usize library; status opened = sh28_platform_library_open("ole32.dll", out library); if !opened.ok { return false; } scope sh28_platform_library_close(library);
    usize create; status found = sh28_platform_symbol(library, "CoCreateGuid", out create); if !found.ok { return false; }
    usize[2] value = {0, 0}; usize[1] arguments = {sh28_address(reinterpret(ptr byte, &value))};
    if (sh28_platform_call(create, reinterpret(ptr byte, &arguments), 1) & 4294967295) != 0 { return false; }
    d_put(target, "OpenC-SH28-Offline-"); usize index = 0;
    while index < 16 {
        u8 digit = cast(u8, *(reinterpret(ptr byte, &value) + index));
        d_put_byte(target, byte_at_or_zero("0123456789abcdef", cast(usize, digit >> 4)));
        d_put_byte(target, byte_at_or_zero("0123456789abcdef", cast(usize, digit & 15))); index = index + 1;
    }
    return target.ok && mi_provider_rule_name(d_buffer_text(target));
}

unsafe MiOfflineGuard mi_guard_new(ref Sh39ContentGate gate, text program, text directory) {
    MiOfflineGuard guard = MiOfflineGuard{name = d_buffer_create(64), digest = d_buffer_create(65), body = d_buffer_create(32768), program = program, directory = directory,
        request = "", output = sh39_resources_join(gate.output, "offline"), prepared = false, authorized = false};
    guard.request = sh39_resources_join(guard.output, "request.json");
    bool prepared = sh39_library_mkdir(guard.output) && mi_guard_name(guard.name) && cli_workflow_sha256(program, guard.digest) &&
        sh39_hash_matches(gate.compiler, d_buffer_text(guard.digest));
    d_put(guard.body, "{\"rule_name\":"); cli_json_text(guard.body, d_buffer_text(guard.name));
    d_put(guard.body, ",\"program\":"); cli_json_text(guard.body, program); d_put(guard.body, ",\"owned_directory\":"); cli_json_text(guard.body, directory);
    d_put(guard.body, ",\"sha256\":"); cli_json_text(guard.body, d_buffer_text(guard.digest)); d_put(guard.body, "}\n");
    guard.prepared = prepared && guard.body.ok && sh39_write_new(guard.request, d_buffer_text(guard.body));
    return guard;
}
unsafe void mi_guard_destroy(ptr byte owner) {
    ref MiOfflineGuard guard = *reinterpret(ptr MiOfflineGuard, owner);
    d_buffer_destroy(guard.name); d_buffer_destroy(guard.digest); d_buffer_destroy(guard.body);
}
unsafe bool mi_guard_identity(ref Sh39ReferenceJson document, ref MiOfflineGuard guard) {
    return document.ok && sh39_jget(document, 0, "rule_name") == d_buffer_text(guard.name) &&
        sh39_jget(document, 0, "sha256") == d_buffer_text(guard.digest) &&
        mi_provider_path_equal(sh39_jget(document, 0, "program"), guard.program);
}
unsafe bool mi_guard_actor(ref Sh39ContentGate gate, ref MiOfflineGuard guard, text operation) {
    if !guard.prepared { return false; }
    text output = sh39_resources_join(guard.output, operation);
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " tool offline-rule");
    text request = guard.request; text input = "";
    if operation == "remove" { request = "-"; input = d_buffer_text(guard.body); }
    sh39_content_gate_named(command, "--operation=", operation); sh39_content_gate_named(command, "--request=", request);
    sh39_content_gate_named(command, "--output=", output);
    DBuffer stdout = d_buffer_create(2097152); DBuffer stderr = d_buffer_create(65536);
    bool ran = sh39_content_gate_run(gate, command, gate.root, input, 0, 60000, stdout, stderr);
    text filename = sh39_resources_join(output, "report.json"); DBuffer raw = sh39_gate_read(filename, 2097152);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(raw));
    bool complete = ran && stderr.length == 0 && raw.ok && document.ok &&
        sh39_jget(document, 0, "schema") == "openc.sh39.native_offline_rule.v1" && mi_guard_identity(document, guard) &&
        sh39_jget(document, 0, "operation") == operation && sh39_jget(document, 0, "status") == "PASS" &&
        sh39_jget(document, 0, "error") == "" && sh39_jraw(document, sh39_jfield(document, 0, "finished")) == "true" &&
        sh39_jraw(document, sh39_jfield(document, 0, "test_fault_backend")) == "false" &&
        sh39_jraw(document, sh39_jfield(document, 0, "foreign_runtime_invoked")) == "false";
    if operation == "remove" { complete = complete && sh39_jraw(document, sh39_jfield(document, 0, "absence_verified")) == "true"; }
    else { complete = complete && sh39_hash_matches(guard.program, d_buffer_text(guard.digest)); }
    usize rows = sh39_jfield(document, 0, "observations"); usize index = 0; bool active = false; bool persistent_absent = false; bool active_absent = false;
    while document.ok && index < sh39_jcount(document, rows) {
        usize row = sh39_jat(document, rows, index);
        bool observed = sh39_jraw(document, sh39_jfield(document, row, "native_provider_observed")) == "true" &&
            sh39_jraw(document, sh39_jfield(document, row, "count_is_complete")) == "true" && sh39_jnumber(document, row, "mi_result") == 0;
        text phase = sh39_jget(document, row, "phase"); text store = sh39_jget(document, row, "store");
        if observed && phase == "active-rule" && store == "ActiveStore" && sh39_jnumber(document, row, "count") == 1 && sh39_jnumber(document, row, "policy_state") == 2 { active = true; }
        if observed && phase == "owned-name-absence" && sh39_jnumber(document, row, "count") == 0 {
            if store == "PersistentStore" { persistent_absent = true; } if store == "ActiveStore" { active_absent = true; }
        }
        index = index + 1;
    }
    if operation == "remove" { complete = complete && persistent_absent && active_absent; }
    else { complete = complete && active; }
    complete = complete && document.ok;
    if operation == "create" {
        guard.authorized = (complete && persistent_absent && active_absent &&
            sh39_jraw(document, sh39_jfield(document, 0, "mutation_attempted")) == "true") || mi_guard_authorized(guard);
    }
    sh39_content_gate_assert(gate, complete, text.concat("identity-bound native offline operation: ", operation));
    sh39_jdestroy(document); d_buffer_destroy(raw); d_buffer_destroy(stdout); d_buffer_destroy(stderr); d_buffer_destroy(command); return complete;
}
unsafe bool mi_guard_authorized(ref MiOfflineGuard guard) {
    if guard.authorized { return true; }
    text filename = sh39_resources_join(guard.output, "create/report.json.creation-authorized.json");
    DBuffer raw = sh39_gate_read(filename, 32768); Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(raw));
    bool valid = raw.ok && document.ok && sh39_jget(document, 0, "schema") == "openc.sh39.offline_creation_authorized.v1" &&
        mi_guard_identity(document, guard) && mi_provider_path_equal(sh39_jget(document, 0, "owned_directory"), guard.directory) &&
        sh39_jraw(document, sh39_jfield(document, 0, "both_stores_proven_absent")) == "true" &&
        sh39_jraw(document, sh39_jfield(document, 0, "test_fault_backend")) == "false";
    sh39_jdestroy(document); d_buffer_destroy(raw); return valid;
}
unsafe bool mi_guard_close(ref Sh39ContentGate gate, ref MiOfflineGuard guard) {
    if !mi_guard_authorized(guard) {
        sh39_content_gate_assert(gate, false, "no native pre-mutation ownership authorization; offline isolation cannot pass"); return false;
    }
    return mi_guard_actor(gate, guard, "remove");
}
