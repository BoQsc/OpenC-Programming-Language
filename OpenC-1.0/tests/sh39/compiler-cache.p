import system.memory;
import system.text;
import system.io;
import system.process;

unsafe i32 sh39_cc_component_test(text mode, text input, text root, text output) {
    status made = sh28_template_create_directory(output); if !made.ok { return 1; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = input, root = root, output = output, observations = d_buffer_create(16777216), assertions = 0, failures = 0, commands = 0};
    bool passed = false;
    if mode == "--hash-component" { passed = sh39_cc_hash_prepare(gate) && sh39_cc_hash_probe(gate, input, "mapped", true); }
    else if mode == "--frontend-capacity-component" { passed = sh39_cc_frontend_capacity(gate); }
    else if mode == "--frontend-cache-655-component" { passed = sh39_cc_frontend_655(gate); }
    else if mode == "--publication-cwd-component" {
        Sh39PublicationFixture fixture = Sh39PublicationFixture{directory = sh39_resources_join(output, "app"), project = "", edit_path = "", old = "", replacement = "", expected = "", edited_expected = ""};
        Sh39CacheAttempt built = sh39_cc_attempt(); ptr byte built_owner = reinterpret(ptr byte, &built); scope sh39_cc_attempt_destroy(built_owner);
        bool staged = sh39_cc_publication_fixture(gate, fixture);
        text executable = sh39_resources_join(output, "cwd-direct.exe");
        bool accepted = staged && sh39_cc_attempt_build(gate, input, fixture.project, "cwd-direct", false, 0, "", true, 120000, built);
        passed = accepted && sh39_cc_program_output_at(gate, executable, output, 2, "", 30000) &&
            sh39_cc_program_output_at(gate, executable, fixture.directory, 0, fixture.expected, 30000);
        sh39_content_gate_assert(gate, passed, "accepted medium_audit app rejects a missing relative input in the wrong directory and matches its unchanged stdout golden in the staged project directory");
    }
    else if mode == "--writers-component" {
        Sh39CacheCoff fixture = sh39_cc_coff_create(sh39_resources_join(output, "fixture")); ptr byte owner = reinterpret(ptr byte, &fixture); scope sh39_cc_coff_destroy(owner);
        bool built = sh39_cc_coff_build(gate, fixture, sh39_cc_alpha(), sh39_cc_beta(), false, true);
        text race = sh39_resources_join(output, "race"); status race_directory = sh28_template_create_directory(race); Sh39CacheBuild direct = sh39_cc_build_result();
        built = built && sh39_cc_artifact(gate, input, sh39_resources_join(fixture.directory, "openc.project.json"), "direct", false, 32, sh39_resources_join(race, "objects"), direct);
        passed = built && race_directory.ok && sh39_cc_writers(gate, sh39_resources_join(fixture.directory, "openc.project.json"), sh39_resources_join(race, "objects"), d_buffer_text(direct.hash)); ptr byte direct_owner = reinterpret(ptr byte, &direct); sh39_cc_build_destroy(direct_owner);
    }
    else {
        DBuffer project = d_buffer_create(2097152); usize count = 0;
        passed = sh39_cc_snapshot(gate, input, sh39_resources_join(output, "snapshot"), project, count); d_buffer_destroy(project);
        sh39_content_gate_assert(gate, passed && count != 0, "all actual declared sources snapshotted without running a compiler bootstrap");
    }
    DBuffer report = d_buffer_create(16777216); bool written = sh39_content_gate_finish(gate, mode, report); io.println(d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(gate.observations); if passed && written { return 0; } return 1;
}

unsafe bool sh39_cc_unit_tests() {
    DBuffer normalized = d_buffer_create(1024); sh39_cc_diagnostic_normalize("OpenC Windows artifact: FAIL\r\n\r\nERROR example\r\n", true, normalized);
    bool normalization_exact = d_buffer_text(normalized) == "\nERROR example";
    normalized.length = 0; sh39_cc_diagnostic_normalize("\r\n\r\n", false, normalized); normalization_exact = normalization_exact && d_buffer_text(normalized) == "\n"; d_buffer_destroy(normalized);
    Sh39CacheAttempt cached = sh39_cc_attempt(); Sh39CacheAttempt fresh = sh39_cc_attempt(); cached.exit_code = 1; fresh.exit_code = 1;
    d_put(cached.output, "OpenC Windows artifact: FAIL\r\nERROR example\r\n"); d_put(fresh.output, "ERROR example\n"); d_put(cached.errors, "same\r\n"); d_put(fresh.errors, "same\n");
    bool diagnostics_exact = sh39_cc_attempt_diagnostics(cached, fresh); d_put(fresh.errors, "different\n"); diagnostics_exact = diagnostics_exact && !sh39_cc_attempt_diagnostics(cached, fresh);
    fresh.errors.length = 0; d_put(fresh.errors, "same\n"); fresh.exit_code = 2; diagnostics_exact = diagnostics_exact && !sh39_cc_attempt_diagnostics(cached, fresh);
    ptr byte cached_owner = reinterpret(ptr byte, &cached); ptr byte fresh_owner = reinterpret(ptr byte, &fresh); sh39_cc_attempt_destroy(cached_owner); sh39_cc_attempt_destroy(fresh_owner);
    DBuffer object = d_buffer_create(128); usize index = 0; while index < 128 { d_put_byte(object, 0); index = index + 1; }
    *(object.data) = cast(byte, 100); *(object.data + 1) = cast(byte, 134); sh28_u32(object.data, 8, 20); sh28_u32(object.data, 12, 1);
    sh28_u32(object.data, 24, 4); *(object.data + 32) = cast(byte, 1); *(object.data + 36) = cast(byte, 2);
    sh28_u32(object.data, 38, 15); text name = "$openc$abc"; index = 0;
    while index < text.byte_length(name) { *(object.data + 42 + index) = cast(byte, byte_at_or_zero(name, index)); index = index + 1; }
    Sh39ContentSet names = sh39_content_gate_set(); ptr byte owner = reinterpret(ptr byte, &names); scope sh39_content_gate_set_destroy(owner);
    bool valid = sh39_cc_symbols(object, 1, names) && names.count == 1 && sh39_content_gate_set_at(names, 0) == name;
    sh28_u32(object.data, 24, 1000); bool bad_name = !sh39_cc_symbols(object, 1, names); sh28_u32(object.data, 24, 4);
    *(object.data + 37) = cast(byte, 1); bool bad_auxiliary = !sh39_cc_symbols(object, 1, names); *(object.data + 37) = cast(byte, 0);
    sh28_u32(object.data, 12, 4294967295); bool bad_count = !sh39_cc_symbols(object, 1, names); d_buffer_destroy(object);
    DBuffer changed = d_buffer_create(256); bool replaced = sh39_cc_replace("abc needle xyz", "needle", "replacement", changed) && d_buffer_text(changed) == "abc replacement xyz";
    changed.length = 0; bool missing = !sh39_cc_replace("abc", "needle", "x", changed); changed.length = 0; bool duplicate = !sh39_cc_replace("needle needle", "needle", "x", changed);
    DBuffer sha = d_buffer_create(1024); text original_api = "";
    bool recognized = sh39_cc_sha_fault("call(\"bcrypt.dll\", \t\"BCryptHash\");", sha, original_api) && original_api == "BCryptHash" && d_buffer_text(sha) == "call(\"bcrypt.dll\", \t\"OpenC_SH27_MissingHash\");";
    sha.length = 0; bool absent_sha = !sh39_cc_sha_fault("\"bcrypt.dll\",\"other\"", sha, original_api);
    sha.length = 0; bool ambiguous_sha = !sh39_cc_sha_fault("\"bcrypt.dll\",\"BCryptHash\"; \"crypt32.dll\",\"CryptHashCertificate2\"", sha, original_api);
    d_buffer_destroy(sha); d_buffer_destroy(changed); return normalization_exact && diagnostics_exact && valid && bad_name && bad_auxiliary && bad_count && replaced && missing && duplicate && recognized && absent_sha && ambiguous_sha;
}

unsafe bool sh39_cc_frontend_capacity(ref Sh39ContentGate gate) {
    usize maximum = native_frontend_source_limit();
    usize fixed = 176 + 19 * record_stride();
    usize row_bytes = cast(usize, 655) * 232;
    usize width = 232 + size_of(usize);
    sh39_content_gate_assert(gate, maximum * width + fixed <= native_frontend_snapshot_limit() &&
        (maximum + 1) * width + fixed > native_frontend_snapshot_limit(), "source admission derives from bounded dynamic row and order-index bytes, not a source-count literal");
    sh39_content_gate_assert(gate, native_frontend_source_budget(655, module_cache_source_limit()) &&
        native_frontend_source_budget(maximum, 0) && !native_frontend_source_budget(maximum + 1, 0), "655 and the exact derived source boundary are admitted; the next source is rejected");
    sh39_content_gate_assert(gate, !native_frontend_source_budget(0, 0) && !native_frontend_source_budget(1, 0) &&
        !native_frontend_source_budget(4294967295, 0) && !native_frontend_source_budget(~cast(usize, 0), 0) &&
        !native_frontend_source_budget(655, module_cache_source_limit() + 1), "empty, serial-only, format-width, machine-overflow and aggregate-source overflow are rejected");
    usize limit = native_frontend_snapshot_limit();
    usize exact_projection = limit - (176 + row_bytes + 19 * record_stride());
    sh39_content_gate_assert(gate, native_frontend_encoded_size(655, module_cache_source_limit(), exact_projection, 19, 0) == limit &&
        native_frontend_encoded_size(655, module_cache_source_limit(), exact_projection + 1, 19, 0) == limit + 1,
        "exact 8MiB serialized layout fits; one extra aggregate byte rejects before allocation");
    sh39_content_gate_assert(gate, native_frontend_encoded_size(655, 0, 2, 19, 0) == limit + 1 &&
        native_frontend_encoded_size(655, 0, 0, 18, 0) == limit + 1 &&
        native_frontend_encoded_size(655, 0, 0, 16385, 0) == limit + 1 &&
        native_frontend_encoded_size(655, 0, 0, 19, module_cache_symbol_limit() + 1) == limit + 1 &&
        native_frontend_encoded_size(655, 0, 0, ~cast(usize, 0), ~cast(usize, 0)) == limit + 1,
        "projection, semantic type and symbol bounds remain unchanged and products cannot overflow");
    BuildTimings timings = build_timings_empty();
    usize before = compiler_live_allocation_bytes();
    NativeFrontendState oversized = native_frontend_open("", "", "unused", maximum + 1, 0, 4, 1, null, null, timings);
    sh39_content_gate_assert(gate, !oversized.enabled && oversized.rows.data == null && oversized.source_order == null &&
        !timings.frontend_cache_enabled && compiler_live_allocation_bytes() == before, "oversize source inventory fails before cache allocation or enablement");
    native_frontend_destroy(oversized);
    ptr byte sources = memory.alloc(655 * record_stride()); scope memory.free(sources);
    ptr byte modules = memory.alloc(record_stride()); scope memory.free(modules);
    ptr byte type_data = memory.alloc(19 * record_stride()); scope memory.free(type_data);
    if sources == null || modules == null || type_data == null { return false; }
    write_record_field(modules, 0, 2, 0); write_record_field(modules, 0, 3, 655);
    text prefix = sh39_resources_join(gate.output, "capacity");
    NativeFrontendState state = native_frontend_open("", "", prefix, 655, 0, 4, 1, sources, modules, timings);
    ptr byte state_owner = reinterpret(ptr byte, &state); scope native_frontend_destroy_owner(state_owner);
    bool ordered = state.enabled && state.deferred && timings.frontend_cache_enabled &&
        state.rows.length == row_bytes && state.rows.capacity == row_bytes && state.source_order != null;
    usize source = 0;
    while ordered && source < 655 { ordered = read_usize(state.source_order, source * size_of(usize)) == source; source = source + 1; }
    sh39_content_gate_assert(gate, ordered, "real 655-row frontend allocation preserves every ordered source index beyond 512");
    if !ordered { return false; }
    state.predecl_count = 19;
    state.identity.length = 64;
    source = 0; while source < 64 { *(state.identity.data + source) = cast(byte, 97); source = source + 1; }
    text filename = text.concat(prefix, ".frontend");
    text sentinel = "retained frontend sentinel\n";
    bool retained = sh39_content_gate_write(filename, sentinel);
    PackedBuffer types = PackedBuffer{length = 19, capacity = 19};
    PackedBuffer symbols = PackedBuffer{length = 0, capacity = 0};
    usize scenario = 0;
    while scenario < 6 {
        types.length = 19; symbols.length = 0; state.rows.length = row_bytes; state.projections.length = 0;
        if scenario == 0 { types.length = ~cast(usize, 0); }
        else if scenario == 1 { symbols.length = ~cast(usize, 0); }
        else if scenario == 2 { state.projections.length = ~cast(usize, 0); }
        else if scenario == 3 { state.rows.length = ~cast(usize, 0); }
        else if scenario == 4 { state.predecl_count = 18; }
        else { state.source_count = maximum + 1; }
        before = compiler_live_allocation_bytes();
        bool rejected = native_frontend_publication_size(state, types.length, symbols.length) == limit + 1 &&
            !native_frontend_prepare_publish(state, prefix, type_data, types, null, null, symbols) && !state.pending.claimed &&
            compiler_live_allocation_bytes() == before;
        sh39_content_gate_assert(gate, rejected, "invalid counts/metadata return an over-budget sentinel and cannot claim a publication transaction");
        if !rejected { return false; }
        state.publish_prepared = false; state.predecl_count = 19; state.source_count = 655;
        scenario = scenario + 1;
    }
    types.length = 19; symbols.length = 0; state.rows.length = row_bytes; state.projections.length = 0;
    DBuffer original = d_buffer_create(128); retained = retained && sh39_content_gate_read(filename, 128, original) && d_buffer_text(original) == sentinel;
    d_buffer_destroy(original);
    sh39_content_gate_assert(gate, retained, "all rejected publication attempts leave the prior frontend file byte-exact");
    if !retained { return false; }
    source = 0;
    while source < 655 {
        pe32_patch_u32(state.rows, source * 232 + 192, 19);
        pe32_patch_u32(state.rows, source * 232 + 200, 19);
        source = source + 1;
    }
    usize size = native_frontend_publication_size(state, 19, 0);
    bool published = size == 112 + row_bytes + 19 * record_stride() + 64 &&
        native_frontend_publish(state, prefix, type_data, types, null, null, symbols) && !state.pending.claimed;
    state.saved = d_buffer_create(size);
    published = published && sh39_content_gate_read(filename, size, state.saved) && native_frontend_saved_valid(state, 1);
    sh39_content_gate_assert(gate, published, "the unchanged v1 writer publishes and reader validates all 655 bounded rows");
    if !published { return false; }
    pe32_patch_u32(state.saved, 8, 4294967295);
    bool invalid = !native_frontend_saved_valid(state, 1); pe32_patch_u32(state.saved, 8, 655);
    pe32_patch_u32(state.saved, 12, 4294967295); invalid = invalid && !native_frontend_saved_valid(state, 1); pe32_patch_u32(state.saved, 12, 19);
    pe32_patch_u32(state.saved, 16, 4294967295); invalid = invalid && !native_frontend_saved_valid(state, 1); pe32_patch_u32(state.saved, 16, 0);
    pe32_patch_u32(state.saved, 40, 4294967295); invalid = invalid && !native_frontend_saved_valid(state, 1); pe32_patch_u32(state.saved, 40, 0);
    sh39_content_gate_assert(gate, invalid && native_frontend_saved_valid(state, 1), "reader safely rejects format-width counts and aggregate projection overflow without executing cache data");
    usize last = 112 + cast(usize, 654) * 232 + 192;
    pe32_patch_u32(state.saved, last, 20);
    bool bad_order = sh39_cc_rehash_tail(state.saved) && !native_frontend_saved_valid(state, 1);
    pe32_patch_u32(state.saved, last, 19);
    bool restored = sh39_cc_rehash_tail(state.saved) && native_frontend_saved_valid(state, 1);
    sh39_content_gate_assert(gate, bad_order && restored, "authenticated inconsistent contribution at source 654 is rejected and exact restoration validates");
    state.saved.length = limit + 1;
    sh39_content_gate_assert(gate, !native_frontend_saved_valid(state, 1), "oversized reader length rejects before checksum or row access");
    state.saved.length = size;
    return gate.failures == 0;
}

unsafe bool sh39_cc_frontend_655(ref Sh39ContentGate gate) {
    text directory = sh39_resources_join(gate.output, "project"); status made = sh28_template_create_directory(directory);
    DBuffer project = d_buffer_create(65536); DBuffer entry = d_buffer_create(65536); DBuffer source = d_buffer_create(4096); DBuffer name = d_buffer_create(64);
    d_put(project, "{\"name\":\"frontend-655\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app\":[\"main.p\"");
    d_put(entry, "i32 main() { usize total = 0;\n");
    bool staged = made.ok; usize ordinal = 1; usize bytes = 0;
    while staged && ordinal < 655 {
        name.length = 0; d_put(name, "source-"); d_put_usize(name, ordinal); d_put(name, ".p");
        d_put(project, ","); cli_json_text(project, d_buffer_text(name)); source.length = 0;
        if ordinal == 654 { d_put(source, "struct HighSourceType { usize value; }\n"); }
        d_put(source, "usize source_"); d_put_usize(source, ordinal); d_put(source, "() { ");
        if ordinal == 654 { d_put(source, "HighSourceType item = HighSourceType{value = 1}; return item.value; }\n"); }
        else { d_put(source, "return 1; }\n"); }
        d_put(source, "/*"); usize padding = 0; while padding < 512 { d_put_byte(source, 120); padding = padding + 1; } d_put(source, "*/\n");
        staged = source.ok && sh39_content_gate_write(sh39_resources_join(directory, d_buffer_text(name)), d_buffer_text(source));
        bytes = bytes + source.length;
        d_put(entry, "total = total + source_"); d_put_usize(entry, ordinal); d_put(entry, "();\n"); ordinal = ordinal + 1;
    }
    d_put(entry, "if total != 654 { return 1; } return 0; }\n"); d_put(project, "]}}\n"); bytes = bytes + entry.length;
    text project_path = sh39_resources_join(directory, "openc.project.json");
    staged = staged && project.ok && entry.ok && bytes >= 196608 && bytes <= module_cache_source_limit() &&
        sh39_content_gate_write(sh39_resources_join(directory, "main.p"), d_buffer_text(entry)) && sh39_content_gate_write(project_path, d_buffer_text(project));
    d_buffer_destroy(project); d_buffer_destroy(entry); d_buffer_destroy(source); d_buffer_destroy(name);
    sh39_content_gate_assert(gate, staged, "real 655-source retained fixture includes a used named type at source 654 and calls every source");
    if !staged { return false; }
    text cache = sh39_resources_join(gate.output, "cache"); status cache_made = sh28_template_create_directory(cache); text prefix = sh39_resources_join(cache, "objects");
    Sh39CacheBuild direct = sh39_cc_build_result(); Sh39CacheBuild cold = sh39_cc_build_result(); Sh39CacheBuild warm = sh39_cc_build_result();
    ptr byte direct_owner = reinterpret(ptr byte, &direct); scope sh39_cc_build_destroy(direct_owner);
    ptr byte cold_owner = reinterpret(ptr byte, &cold); scope sh39_cc_build_destroy(cold_owner);
    ptr byte warm_owner = reinterpret(ptr byte, &warm); scope sh39_cc_build_destroy(warm_owner);
    bool built = cache_made.ok && sh39_cc_artifact(gate, gate.compiler, project_path, "direct", false, 32, prefix, direct) &&
        sh39_cc_artifact(gate, gate.compiler, project_path, "cold", true, 32, prefix, cold) &&
        sh39_cc_artifact(gate, gate.compiler, project_path, "warm", true, 32, prefix, warm);
    bool exact = built && d_buffer_text(direct.hash) == d_buffer_text(cold.hash) && d_buffer_text(direct.hash) == d_buffer_text(warm.hash);
    sh39_content_gate_assert(gate, exact, "655-source direct/cold/warm accepted images are byte-exact under original 256MiB/64MiB compiler guards");
    bool counts = built && sh39_cc_counter(cold, "object_cache", "hits", "0") && sh39_cc_counter(cold, "object_cache", "misses", "32") &&
        sh39_cc_counter(cold, "object_cache", "publish_failures", "0") && sh39_cc_counter(warm, "object_cache", "hits", "32") &&
        sh39_cc_counter(warm, "object_cache", "misses", "0") && sh39_cc_counter(warm, "frontend_cache", "predeclare_hits", "655") &&
        sh39_cc_counter(warm, "frontend_cache", "resolution_hits", "655") && sh39_cc_counter(warm, "object_cache", "flow_sources_skipped", "655") &&
        sh39_cc_counter(warm, "object_cache", "acceptance_sources_skipped", "655");
    sh39_content_gate_assert(gate, counts, "cold 32 misses and warm all-32 hits include all 655 frontend, flow and acceptance source contributions");
    bool executed = exact && counts && sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "direct.exe"), directory, 0, "", 30000) &&
        sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "cold.exe"), directory, 0, "", 30000) &&
        sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "warm.exe"), directory, 0, "", 30000);
    return exact && counts && executed;
}
