import system.memory;
import system.path;
import system.process;

struct MiOfflineRequest { text name; text program; text directory; text digest; }
struct MiOfflineEngine {
    ptr byte state; MiOfflineRequest request; DBuffer rows; DBuffer error; DBuffer raw; text response_path; text operation; ptr byte fixture;
    usize observations; usize outcome; usize mask; usize started; usize policy_started; usize attempt;
    bool mutation_attempted; bool rollback_attempted; bool rollback_verified; bool absence_verified; bool context_changed;
}

unsafe MiOfflineEngine mi_engine_new(MiOfflineRequest request) {
    ptr byte state = memory.alloc(104); if state != null { sh39_network_clear(state, 104); }
    return MiOfflineEngine{own state = state, request = request, rows = d_buffer_create(1048576), error = d_buffer_create(4096), raw = d_buffer_create(262144), response_path = "", operation = "", fixture = null,
        observations = 0, outcome = 1, mask = 0, started = process.monotonic_milliseconds(), policy_started = 0, attempt = 0,
        mutation_attempted = false, rollback_attempted = false, rollback_verified = false, absence_verified = false, context_changed = false};
}

unsafe void mi_engine_destroy(ptr byte owner) {
    ref MiOfflineEngine engine = *reinterpret(ptr MiOfflineEngine, owner);
    d_buffer_destroy(engine.rows); d_buffer_destroy(engine.error); d_buffer_destroy(engine.raw);
    if engine.state != null { mi_probe_close(engine.state); engine.state = null; }
}

unsafe bool mi_engine_fail(ref MiOfflineEngine engine, text message) {
    if engine.error.length == 0 { d_put(engine.error, message); } return false;
}

unsafe bool mi_engine_record(ref MiOfflineEngine engine, text phase, text store, bool observed, usize count, usize policy) {
    if engine.observations != 0 { d_put_byte(engine.rows, 44); }
    d_put(engine.rows, "{\"phase\":"); cli_json_text(engine.rows, phase); d_put(engine.rows, ",\"store\":"); cli_json_text(engine.rows, store);
    d_put(engine.rows, ",\"native_provider_observed\":"); native_put_bool(engine.rows, observed && engine.fixture == null);
    d_put(engine.rows, ",\"count\":"); d_put_usize(engine.rows, count); d_put(engine.rows, ",\"mi_result\":"); d_put_usize(engine.rows, engine.outcome);
    d_put(engine.rows, ",\"count_is_complete\":"); native_put_bool(engine.rows, observed);
    d_put(engine.rows, ",\"elapsed_ms\":"); d_put_usize(engine.rows, process.monotonic_milliseconds() - engine.started);
    d_put(engine.rows, ",\"policy_elapsed_ms\":");
    if engine.policy_started != 0 { d_put_usize(engine.rows, process.monotonic_milliseconds() - engine.policy_started); } else { d_put(engine.rows, "null"); }
    d_put(engine.rows, ",\"attempt\":"); d_put_usize(engine.rows, engine.attempt);
    d_put(engine.rows, ",\"active_profile_mask\":"); d_put_usize(engine.rows, engine.mask);
    d_put(engine.rows, ",\"policy_state\":"); d_put_usize(engine.rows, policy); d_put(engine.rows, ",\"raw\":");
    d_put_byte(engine.rows, 91); if engine.raw.length != 0 { d_put(engine.rows, d_buffer_text(engine.raw)); } d_put_byte(engine.rows, 93);
    d_put_byte(engine.rows, 125); engine.raw.length = 0;
    engine.observations = engine.observations + 1;
    return engine.rows.ok && engine.raw.ok && engine.observations <= 512 && mi_engine_save(engine, false, false);
}

unsafe bool mi_engine_identity(ref MiOfflineEngine engine) {
    DBuffer actual = d_buffer_create(65); bool matched = cli_workflow_sha256(engine.request.program, actual) && d_buffer_text(actual) == engine.request.digest;
    d_buffer_destroy(actual); engine.outcome = 0;
    if !mi_engine_record(engine, "executable-sha256", "", matched, 0, 0) { return mi_engine_fail(engine, "offline identity observation exceeded its bound"); }
    if !matched { return mi_engine_fail(engine, "copied executable SHA-256 differs or the complete file cannot be read"); } return true;
}

unsafe bool mi_engine_absent(ref MiOfflineEngine engine, text store) {
    ptr byte owner = memory.alloc(8); if owner == null { return mi_engine_fail(engine, "offline query allocation failed"); }
    memory.store_usize(owner, 0); scope memory.free(owner); scope mi_probe_instance_close(owner);
    usize count = 0; bool observed = mi_engine_query(engine, store, owner, count);
    if count == 1 && !mi_journal_rule(engine.raw, sh28_platform_pointer(memory.load_usize(owner))) { return mi_engine_fail(engine, "native rule raw evidence could not be retained"); }
    if !mi_engine_record(engine, "owned-name-absence", store, observed, count, 0) { return mi_engine_fail(engine, "offline query observation exceeded its bound"); }
    if !observed {
        if engine.outcome == 2 { return mi_engine_fail(engine, "administrator access is required to query firewall rule policy; absence is not proven"); }
        return mi_engine_fail(engine, "native firewall rule query failed; zero returned rows do not prove absence");
    }
    if count != 0 { return mi_engine_fail(engine, "exact owned firewall rule name already exists in policy"); } return true;
}

unsafe bool mi_engine_context(ref MiOfflineEngine engine, text phase) {
    usize mask = 0; bool observed = mi_engine_profiles(engine, mask); if observed { engine.mask = mask; }
    usize count = 0; if observed { count = 3; }
    if !mi_engine_record(engine, phase, "ActiveStore", observed, count, 0) { return mi_engine_fail(engine, "offline context observation exceeded its bound"); }
    if !observed { return mi_engine_fail(engine, "running MpsSvc, enabled Domain/Private/Public profiles and a valid enabled non-excluded active COM context are required"); }
    return true;
}

unsafe bool mi_engine_rule_identity(ptr byte instance, text expected) {
    ptr byte property = memory.alloc(160); if property == null { return false; } scope memory.free(property);
    return mi_probe_get(instance, "InstanceID", property) && sh39_host_number(property, 128, 4) == 13 &&
        (sh39_host_number(property, 136, 4) & 536870912) == 0 && mi_probe_wide_ascii(sh28_platform_pointer(memory.load_usize(property)), expected);
}

unsafe bool mi_engine_remove(ref MiOfflineEngine engine) {
    ptr byte owner = memory.alloc(8); if owner == null { return mi_engine_fail(engine, "offline removal allocation failed"); }
    memory.store_usize(owner, 0); scope memory.free(owner); scope mi_probe_instance_close(owner);
    usize count = 0; bool observed = mi_engine_query(engine, "PersistentStore", owner, count);
    bool journal = true;
    if count == 1 { journal = mi_journal_rule(engine.raw, sh28_platform_pointer(memory.load_usize(owner))); }
    bool recorded = mi_engine_record(engine, "remove-before", "PersistentStore", observed, count, 0); journal = journal && recorded;
    if !observed { return mi_engine_fail(engine, "persistent owned rule query failed; cleanup is not proven"); }
    if count == 1 {
        ptr byte instance = sh28_platform_pointer(memory.load_usize(owner));
        bool matches = mi_engine_rule_identity(instance, engine.request.name) && mi_engine_program(engine, instance, "PersistentStore");
        recorded = mi_engine_record(engine, "remove-program-filter", "PersistentStore", matches, count, 0); journal = journal && recorded;
        if !matches { return mi_engine_fail(engine, "owned rule program filter differs; refusing to remove it"); }
        bool removed = mi_engine_mutate(engine, instance, false);
        recorded = mi_engine_record(engine, "remove-instance", "PersistentStore", removed, count, 0); journal = journal && recorded;
        if !removed { return mi_engine_fail(engine, "native owned firewall rule deletion failed"); }
    }
    bool persistent_absent = mi_engine_absent(engine, "PersistentStore"); bool active_absent = mi_engine_absent(engine, "ActiveStore");
    engine.absence_verified = persistent_absent && active_absent;
    if !journal { mi_engine_fail(engine, "owned cleanup attempted but its journal could not be retained; no passing evidence claimed"); }
    return engine.absence_verified && engine.rows.ok && journal;
}

unsafe bool mi_engine_verify(ref MiOfflineEngine engine) {
    if !mi_engine_identity(engine) || !mi_engine_context(engine, "initial-profile-context") { return false; }
    usize started = process.monotonic_milliseconds(); usize attempt = 0; engine.policy_started = started;
    while attempt < 26 {
        attempt = attempt + 1;
        engine.attempt = attempt;
        if !mi_engine_context(engine, "active-profile-context") { return false; }
        usize observed_mask = engine.mask;
        if engine.context_changed {
            if !mi_engine_record(engine, "active-profile-changed-revalidation", "ActiveStore", true, 3, 0) { return false; }
            if process.monotonic_milliseconds() - started >= 5000 || attempt >= 26 { break; }
            sh39_capture_sleep(200); continue;
        }
        ptr byte owner = memory.alloc(8); if owner == null { return mi_engine_fail(engine, "active rule allocation failed"); }
        memory.store_usize(owner, 0);
        usize count = 0; bool observed = mi_engine_query(engine, "ActiveStore", owner, count);
        usize policy = 0; bool terminal_failure = false;
        if !observed { terminal_failure = true; mi_engine_fail(engine, "effective ActiveStore owned rule query failed"); }
        if observed && count == 1 {
            ptr byte instance = sh28_platform_pointer(memory.load_usize(owner));
            bool matches = mi_engine_rule_identity(instance, engine.request.name) && mi_engine_program(engine, instance, "ActiveStore");
            if !matches { terminal_failure = true; mi_engine_fail(engine, "effective owned rule does not have the exact executable application filter"); }
            else {
                policy = mi_provider_rule_status(instance, engine.request.name, observed_mask);
                if policy == 1 { terminal_failure = true; mi_engine_fail(engine, "owned outbound block has incorrect attributes, denied enforcement or invalid primary status"); }
            }
        }
        if observed && count == 1 && !mi_journal_rule(engine.raw, sh28_platform_pointer(memory.load_usize(owner))) { terminal_failure = true; mi_engine_fail(engine, "native effective rule raw evidence could not be retained"); }
        mi_probe_instance_close(owner); memory.free(owner);
        if !mi_engine_record(engine, "active-rule", "ActiveStore", observed, count, policy) { return mi_engine_fail(engine, "offline rule observation exceeded its bound"); }
        if terminal_failure { return false; }
        if policy == 2 {
            if !mi_engine_context(engine, "active-profile-confirmation") { return false; }
            if !engine.context_changed && engine.mask == observed_mask && process.monotonic_milliseconds() - started <= 5000 { return true; }
            if !mi_engine_record(engine, "active-profile-changed-revalidation", "ActiveStore", true, count, policy) { return false; }
        }
        if process.monotonic_milliseconds() - started >= 5000 || attempt >= 26 { break; }
        sh39_capture_sleep(200);
    }
    return mi_engine_fail(engine, "full enforcement on a stable active profile mask was not proven within 5000 ms / 26 attempts");
}

unsafe bool mi_engine_create(ref MiOfflineEngine engine) {
    if !mi_engine_absent(engine, "PersistentStore") || !mi_engine_absent(engine, "ActiveStore") || !mi_engine_identity(engine) { return false; }
    ptr byte owner = memory.alloc(8); if owner == null { return mi_engine_fail(engine, "native rule construction allocation failed"); }
    memory.store_usize(owner, 0); scope memory.free(owner); scope mi_probe_instance_close(owner);
    if !mi_provider_new_rule(engine.state, owner, engine.request.name) { return mi_engine_fail(engine, "native owned rule instance construction failed"); }
    if !mi_engine_authorize(engine) { return mi_engine_fail(engine, "owned creation authorization journal could not be published; no mutation attempted"); }
    engine.mutation_attempted = true;
    if !mi_engine_save(engine, false, false) { return mi_engine_fail(engine, "pre-mutation journal could not be persisted"); }
    bool created = mi_engine_mutate(engine, sh28_platform_pointer(memory.load_usize(owner)), true);
    bool recorded = mi_engine_record(engine, "create-instance", "PersistentStore", created, 0, 0);
    if !created { mi_engine_fail(engine, "native owned firewall rule creation failed"); }
    bool verified = created && recorded && mi_engine_verify(engine);
    if !verified {
        engine.rollback_attempted = true; engine.rollback_verified = mi_engine_remove(engine); return false;
    }
    return true;
}

unsafe bool mi_engine_run(ref MiOfflineEngine engine, text operation) {
    if engine.state == null || !engine.rows.ok || !engine.error.ok || !engine.raw.ok { return false; }
    if !mi_provider_rule_name(engine.request.name) || !sh39_digest_valid(engine.request.digest) || engine.request.program == "" || engine.request.directory == "" ||
        (operation != "create" && operation != "verify" && operation != "remove") { return mi_engine_fail(engine, "invalid offline request or operation"); }
    if !mi_provider_ordinary_path(engine.request.program) || !mi_provider_ordinary_path(engine.request.directory) {
        return mi_engine_fail(engine, "offline requests require ordinary Windows paths, not device namespace spellings");
    }
    text program = sh39_workflow_absolute(engine.request.program); text directory = sh39_workflow_absolute(engine.request.directory);
    if program == "" || directory == "" {
        if program != "" { sh28_platform_release_text(program); } if directory != "" { sh28_platform_release_text(directory); }
        return mi_engine_fail(engine, "offline request requires ordinary absolute Windows paths");
    }
    scope sh28_platform_release_text(program); scope sh28_platform_release_text(directory);
    bool paths = mi_provider_path_equal(program, engine.request.program) && mi_provider_path_equal(directory, engine.request.directory) &&
        mi_provider_path_equal(path.directory(program), directory) && mi_provider_path_equal(sh39_cc_basename(program), "openc.exe");
    if !paths { return mi_engine_fail(engine, "offline rule must target the exact absolute owned directory/openc.exe path"); }
    if memory.load_usize(engine.state + 16) == 0 {
        if !mi_provider_begin(engine.state) { return mi_engine_fail(engine, "native Windows MI initialization or local WMIDCOM session failed"); }
    }
    if memory.load_usize(engine.state + 40) == 0 { return mi_engine_fail(engine, "native Windows MI session is unavailable"); }
    if operation == "create" { return mi_engine_create(engine); }
    if operation == "verify" { return mi_engine_verify(engine); }
    return mi_engine_remove(engine);
}
