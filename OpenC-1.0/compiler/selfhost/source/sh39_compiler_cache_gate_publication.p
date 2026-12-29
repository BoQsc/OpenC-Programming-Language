import system.file;
import system.memory;
import system.path;
import system.text;

text sh39_cc_publication_link_anchor() {
    return "publication.written = native_write_image_options_consuming(\n        context, objects, publication.output_path, options);";
}

text sh39_cc_publication_prepare_anchor() {
    return "context.type_data, semantic_types, context.symbol_data, context.detail_data, context.symbols);";
}

bool sh39_cc_unique_anchor(text source, text needle) {
    if text.byte_length(needle) == 0 { return false; }
    usize first; status found = text.find(source, needle, 0, out first);
    if !found.ok { return false; }
    usize second; status repeated = text.find(source, needle, first + text.byte_length(needle), out second);
    return !repeated.ok;
}

unsafe bool sh39_cc_publication_source_contract(text root) {
    bool tested = sh39_cc_unique_anchor("prefix:target:suffix", "target") && sh39_cc_unique_anchor("target", "target") &&
        !sh39_cc_unique_anchor("targettarget", "target") && !sh39_cc_unique_anchor("tar", "target") &&
        !sh39_cc_unique_anchor("", "target") && !sh39_cc_unique_anchor("target", "");
    DBuffer source = sh39_library_read(sh39_library_join(root, "compiler/selfhost/source/backend_native_object_cache.p"), 262144);
    bool valid = tested && source.ok && sh39_cc_unique_anchor(d_buffer_text(source), sh39_cc_publication_link_anchor()) &&
        sh39_cc_unique_anchor(d_buffer_text(source), sh39_cc_publication_prepare_anchor());
    d_buffer_destroy(source); return valid;
}

unsafe bool sh39_cc_publication_clean(ref Sh39ContentGate gate, text cache) {
    DBuffer files = d_buffer_create(65536); DBuffer directories = d_buffer_create(65536); DBuffer marker = d_buffer_create(128);
    bool valid = sh39_content_gate_listing(cache, files, directories); usize count = 0; usize group = 0;
    while valid && group < 2 {
        text rows = d_buffer_text(files); if group == 1 { rows = d_buffer_text(directories); } usize cursor = 0;
        while cursor < text.byte_length(rows) {
            usize start = cursor; while cursor < text.byte_length(rows) && byte_at_or_zero(rows, cursor) != 10 { cursor = cursor + 1; }
            text name = project_slice(rows, start, cursor - start);
            if native_contains(name, ".tmp.") { count = count + 1; valid = valid && group == 0 && name == "objects.frontend.tmp.foreign"; }
            if cursor < text.byte_length(rows) { cursor = cursor + 1; }
        }
        group = group + 1;
    }
    valid = valid && count == 1 && sh39_content_gate_read(sh39_resources_join(cache, "objects.frontend.tmp.foreign"), 128, marker) && d_buffer_text(marker) == "not owned by this compilation\n";
    sh39_content_gate_assert(gate, valid, "all owned frontend publication temporaries removed; unrelated foreign temporary and exact contents preserved");
    d_buffer_destroy(files); d_buffer_destroy(directories); d_buffer_destroy(marker); return valid;
}

unsafe bool sh39_cc_publication_locked(ref Sh39ContentGate gate, text project, text prefix, ref Sh39CacheAttempt result) {
    ptr byte wide = sh28_platform_utf16(text.concat(prefix, ".frontend")); if wide == null { return false; }
    usize handle = sh39_capture_open(wide, 2147483648, 1, null, 3, 128, 0); memory.free(wide);
    if handle == 0 || handle == ~cast(usize,0) { return false; }
    bool built = sh39_cc_attempt_build(gate, gate.compiler, project, "locked-frontend", true, 2, prefix, true, 120000, result);
    bool closed = sh39_capture_close(handle) != 0; return built && closed;
}

unsafe bool sh39_cc_publication_reorder(text filename) {
    DBuffer bundle = d_buffer_create(33554432); bool valid = sh39_content_gate_read(filename, 33554432, bundle) && bundle.length >= 288;
    valid = valid && cli_zip_read_u32(bundle.data, bundle.length, 0, valid) == 1112425295 &&
        cli_zip_read_u32(bundle.data, bundle.length, 4, valid) == 1 && cli_zip_read_u32(bundle.data, bundle.length, 8, valid) == 2;
    usize offset = cli_zip_read_u32(bundle.data, bundle.length, 280, valid); usize length = cli_zip_read_u32(bundle.data, bundle.length, 284, valid);
    valid = valid && offset <= bundle.length && length <= bundle.length - offset && length >= 16;
    usize cursor = 16; usize first_end = 0; usize second_end = 0; usize records = 0;
    while valid && cursor < length {
        usize code = cli_zip_read_u32(bundle.data + offset, length, cursor + 8, valid);
        usize unwind = cli_zip_read_u32(bundle.data + offset, length, cursor + 12, valid);
        usize relocations = cli_zip_read_u32(bundle.data + offset, length, cursor + 16, valid);
        usize constants = cli_zip_read_u32(bundle.data + offset, length, cursor + 20, valid);
        usize end = cursor + 24 + code + unwind + relocations * 8 + constants;
        valid = valid && end > cursor && end <= length; records = records + 1;
        if records == 1 { first_end = end; } else if records == 2 { second_end = end; } else { valid = false; }
        cursor = end;
    }
    valid = valid && records == 2 && cursor == length && second_end == length &&
        cli_zip_read_u32(bundle.data + offset, length, 16, valid) > cli_zip_read_u32(bundle.data + offset, length, first_end, valid);
    DBuffer damaged = d_buffer_create(length + 1); DBuffer digest = d_buffer_create(65);
    if valid {
        d_put_raw(damaged, bundle.data + offset, 16); d_put_raw(damaged, bundle.data + offset + first_end, second_end - first_end);
        d_put_raw(damaged, bundle.data + offset + 16, first_end - 16);
        winmd_sha256_hex(damaged.data, damaged.length, digest); valid = damaged.ok && damaged.length == length && digest.ok && digest.length == 64;
        if valid {
            text.copy_utf8_unchecked(bundle.data + 216, d_buffer_text(digest));
            usize copied = 0; while copied < length { *(bundle.data + offset + copied) = *(damaged.data + copied); copied = copied + 1; }
            valid = sh39_content_gate_write(filename, d_buffer_text(bundle));
        }
    }
    d_buffer_destroy(bundle); d_buffer_destroy(damaged); d_buffer_destroy(digest); return valid;
}

unsafe bool sh39_cc_publication_fault(ref Sh39ContentGate gate, text source_project, ref text compiler) {
    text directory = sh39_resources_join(gate.output, "compiler-input"); DBuffer project = d_buffer_create(2097152); usize sources = 0;
    bool copied = sh39_cc_snapshot(gate, source_project, directory, project, sources); d_buffer_destroy(project);
    text filename = sh39_resources_join(directory, "source/backend_native_object_cache.p");
    text link = sh39_cc_publication_link_anchor();
    text prepare = sh39_cc_publication_prepare_anchor();
    bool changed = copied && sh39_cc_mutate(filename, link, "publication.written = status{code = 1};") &&
        sh39_cc_mutate(filename, prepare, text.concat(prepare, "\n    if frontend.pending.claimed { io.println(\"OPENC-TEST-FRONTEND-PREPARED\"); }"));
    DBuffer original = d_buffer_create(2097152); DBuffer modified = d_buffer_create(2097152); d_put(modified, "import system.io;\n");
    changed = changed && sh39_content_gate_read(filename, 2097152, original); d_put(modified, d_buffer_text(original));
    changed = changed && modified.ok && sh39_content_gate_write(filename, d_buffer_text(modified)); d_buffer_destroy(original); d_buffer_destroy(modified);
    sh39_content_gate_assert(gate, changed, "only private owned compiler snapshot faulted: exact PE-write failure and frontend-prepared marker anchors each occur once");
    DBuffer fixed_hash = d_buffer_create(65); bool fixed = changed && sh39_cc_fault_chain(gate, sh39_resources_join(directory, "openc.project.json"), "publication-fault", true, compiler, fixed_hash);
    d_buffer_destroy(fixed_hash); return fixed;
}

unsafe bool sh39_cc_publication_failed_link(ref Sh39ContentGate gate, text compiler, text project, text prefix, ref Sh39CacheAttempt result) {
    result.artifact.timings.length = 0; result.artifact.hash.length = 0; result.output.length = 0; result.errors.length = 0; result.exit_code = 0;
    text output = sh39_resources_join(gate.output, "failed-link.exe"); text timing = sh39_resources_join(gate.output, "failed-link.json");
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, compiler); d_put(command, " artifact --kind=cached-exe --source-chunks=4 --source-partitions=2");
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", output);
    sh39_content_gate_named(command, "--timings=", timing); sh39_content_gate_named(command, "--cache-prefix=", prefix);
    bool rejected = sh39_cc_attributes(output) == 4294967295 && sh39_cc_run_observed(gate, command, 1, 120000, 268435456, result.output, result.errors, result.exit_code) &&
        sh39_cc_attributes(output) == 4294967295 && native_contains(d_buffer_text(result.output), "OPENC-TEST-FRONTEND-PREPARED\n") &&
        sh39_content_gate_read(timing, 2097152, result.artifact.timings) && sh39_json_valid(d_buffer_text(result.artifact.timings)) &&
        sh39_cc_counter(result.artifact, "frontend_cache", "prepare_parallel", "true");
    sh39_content_gate_assert(gate, rejected, "owned fault compiler observes a genuinely prepared frontend temporary, fails PE publication with exit1 and emits no executable; never executed");
    d_buffer_destroy(command); return rejected;
}

unsafe bool sh39_cc_frontend_publication(ref Sh39ContentGate gate, text source_project) {
    Sh39PublicationFixture fixture = Sh39PublicationFixture{directory = sh39_resources_join(gate.output, "app"), project = "", edit_path = "", old = "", replacement = "", expected = "", edited_expected = ""};
    bool staged = sh39_cc_publication_fixture(gate, fixture); text cache = sh39_resources_join(gate.output, "cache"); status made = sh28_template_create_directory(cache); text prefix = sh39_resources_join(cache, "objects");
    Sh39CacheAttempt baseline = sh39_cc_attempt(); Sh39CacheAttempt current = sh39_cc_attempt();
    ptr byte baseline_owner = reinterpret(ptr byte, &baseline); ptr byte current_owner = reinterpret(ptr byte, &current); scope sh39_cc_attempt_destroy(baseline_owner); scope sh39_cc_attempt_destroy(current_owner);
    bool valid = staged && made.ok && sh39_cc_attempt_build(gate, gate.compiler, fixture.project, "direct", false, 0, prefix, true, 120000, baseline) &&
        sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "direct.exe"), fixture.directory, 0, fixture.expected, 30000) &&
        sh39_cc_attempt_build(gate, gate.compiler, fixture.project, "cold", true, 2, prefix, true, 120000, current) && sh39_cc_same(baseline.artifact.hash, current.artifact.hash) &&
        sh39_cc_counter(current.artifact, "frontend_cache", "prepare_parallel", "true") && sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "cold.exe"), fixture.directory, 0, fixture.expected, 30000);
    text frontend = text.concat(prefix, ".frontend"); DBuffer original = d_buffer_create(65);
    valid = valid && sh39_cc_hash(frontend, 33554432, original) && sh39_content_gate_write(sh39_resources_join(cache, "objects.frontend.tmp.foreign"), "not owned by this compilation\n") && sh39_cc_publication_clean(gate, cache);
    valid = valid && sh39_cc_mutate(sh39_resources_join(fixture.directory, fixture.edit_path), fixture.old, fixture.replacement) &&
        sh39_cc_attempt_build(gate, gate.compiler, fixture.project, "edited-direct", false, 0, prefix, true, 120000, baseline) &&
        sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "edited-direct.exe"), fixture.directory, 0, fixture.edited_expected, 30000);
    DBuffer locked_hash = d_buffer_create(65);
    valid = valid && sh39_cc_publication_locked(gate, fixture.project, prefix, current) && sh39_cc_same(baseline.artifact.hash, current.artifact.hash) &&
        sh39_cc_counter(current.artifact, "object_cache", "hits", "1") && sh39_cc_counter(current.artifact, "object_cache", "misses", "1") &&
        sh39_cc_counter(current.artifact, "frontend_cache", "prepare_parallel", "true") && sh39_cc_counter(current.artifact, "frontend_cache", "publish_failures", "1") &&
        sh39_cc_hash(frontend, 33554432, locked_hash) && sh39_cc_same(original, locked_hash) &&
        sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "locked-frontend.exe"), fixture.directory, 0, fixture.edited_expected, 30000) && sh39_cc_publication_clean(gate, cache);
    sh39_content_gate_assert(gate, valid, "locked frontend commits no snapshot, records exactly one failed publication and one cache hit/miss, yet produces exact edited image");
    text[2] recovery = {"unlocked", "warm"}; usize index = 0;
    while valid && index < 2 {
        valid = sh39_cc_attempt_build(gate, gate.compiler, fixture.project, recovery[index], true, 2, prefix, true, 120000, current) && sh39_cc_same(baseline.artifact.hash, current.artifact.hash) &&
            sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, text.concat(recovery[index], ".exe")), fixture.directory, 0, fixture.edited_expected, 30000);
        if index == 1 { valid = valid && sh39_cc_counter(current.artifact, "object_cache", "hits", "2") && sh39_cc_counter(current.artifact, "frontend_cache", "resolution_hits", "4") && sh39_cc_counter(current.artifact, "frontend_cache", "prepare_parallel", "false"); }
        valid = valid && sh39_cc_publication_clean(gate, cache); index = index + 1;
    }
    valid = valid && sh39_cc_publication_reorder(text.concat(prefix, ".bundle")) &&
        sh39_cc_attempt_build(gate, gate.compiler, fixture.project, "authenticated-wrong-source-order", true, 2, prefix, true, 120000, current) &&
        sh39_cc_same(baseline.artifact.hash, current.artifact.hash) && sh39_cc_counter(current.artifact, "object_cache", "hits", "1") && sh39_cc_counter(current.artifact, "object_cache", "misses", "1") &&
        sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "authenticated-wrong-source-order.exe"), fixture.directory, 0, fixture.edited_expected, 30000) && sh39_cc_publication_clean(gate, cache);
    sh39_content_gate_assert(gate, valid, "authenticated reversed source-order cache is rejected and rebuilt before running only the exact independently compiled image");
    text fault_compiler = ""; DBuffer before_failure = d_buffer_create(65); DBuffer after_failure = d_buffer_create(65);
    valid = valid && sh39_cc_publication_fault(gate, source_project, fault_compiler) && sh39_cc_hash(frontend, 33554432, before_failure) &&
        sh39_cc_publication_failed_link(gate, fault_compiler, fixture.project, prefix, current) && sh39_cc_hash(frontend, 33554432, after_failure) &&
        sh39_cc_same(before_failure, after_failure) && sh39_cc_publication_clean(gate, cache);
    valid = valid && sh39_cc_attempt_build(gate, gate.compiler, fixture.project, "after-failed-link", true, 2, prefix, true, 120000, current) &&
        sh39_cc_same(baseline.artifact.hash, current.artifact.hash) && sh39_cc_program_output_at(gate, sh39_resources_join(gate.output, "after-failed-link.exe"), fixture.directory, 0, fixture.edited_expected, 30000) && sh39_cc_publication_clean(gate, cache);
    sh39_content_gate_assert(gate, valid && index == 2, "full retained frontend publication transaction, fault-chain fixed point, failed-commit nonpublication and final recovery completed without touching foreign temporary");
    d_buffer_destroy(original); d_buffer_destroy(locked_hash); d_buffer_destroy(before_failure); d_buffer_destroy(after_failure); return valid && index == 2;
}
