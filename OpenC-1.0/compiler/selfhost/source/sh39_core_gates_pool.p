import system.memory;
import system.text;

struct Sh39CorePoolSample { Sh39Capture capture; DBuffer hash; DBuffer timings; text binary; bool captured; }
unsafe Sh39CorePoolSample sh39_core_pool_sample() { return Sh39CorePoolSample{capture = sh39_capture_create(2097152), hash = d_buffer_create(65), timings = d_buffer_create(2097152), binary = "", captured = false}; }
unsafe void sh39_core_pool_sample_destroy(ptr byte owner) { ref Sh39CorePoolSample sample = *reinterpret(ptr Sh39CorePoolSample, owner); sh39_capture_destroy_owner(reinterpret(ptr byte, &sample.capture)); d_buffer_destroy(sample.hash); d_buffer_destroy(sample.timings); }

unsafe bool sh39_core_pool_build(text compiler, text project, text directory, text chunks, bool cached, ref Sh39CorePoolSample sample, ref Sh39CoreRun run) {
    bool fresh = sh39_library_mkdir(directory); sample.binary = sh39_library_join(directory, "program.exe"); text timing = sh39_library_join(directory, "timings.json");
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " artifact"); sh39_library_arg(command, text.concat("--project=", project));
    text kind = "exe"; if cached { kind = "cached-exe"; } sh39_library_arg(command, text.concat("--kind=", kind)); sh39_library_arg(command, text.concat("--source-chunks=", chunks)); sh39_library_arg(command, text.concat("--output=", sample.binary)); sh39_library_arg(command, text.concat("--timings=", timing));
    if cached { sh39_library_arg(command, text.concat("--cache-prefix=", sh39_library_join(directory, "cache/objects"))); }
    sample.captured = fresh && sh39_core_run(command, directory, 60000, 268435456, 67108864, 2097152, sample.capture, run.observations); d_buffer_destroy(command);
    DBuffer record = sh39_library_read(timing, 2097152); if record.ok { d_put_raw(sample.timings, record.data, record.length); } d_buffer_destroy(record);
    if sh39_library_attributes(sample.binary) != 4294967295 { cli_workflow_sha256(sample.binary, sample.hash); }
    return sample.captured && sample.capture.exit_code == 0 && sample.hash.length == 64 && sample.hash.ok;
}

unsafe void sh39_core_pool_diagnostic(ref Sh39Capture capture, ref DBuffer diagnostic) {
    if capture.exit_code < 0 { d_put_byte(diagnostic, 45); d_put_usize(diagnostic, cast(usize, -cast(i64, capture.exit_code))); } else { d_put_usize(diagnostic, cast(usize, capture.exit_code)); }
    d_put_byte(diagnostic, 0); text source = d_buffer_text(capture.output); usize cursor = 0; usize lines = 0;
    while cursor < text.byte_length(source) {
        usize start = cursor; while cursor < text.byte_length(source) && byte_at_or_zero(source, cursor) != 10 && byte_at_or_zero(source, cursor) != 13 { cursor = cursor + 1; }
        text line = sh39_library_slice(source, start, cursor - start); if cursor < text.byte_length(source) { u8 last = byte_at_or_zero(source, cursor); cursor = cursor + 1; if last == 13 && byte_at_or_zero(source, cursor) == 10 { cursor = cursor + 1; } }
        if starts_with_ascii(line, 0, "OpenC Windows artifact:") { continue; } if lines != 0 { d_put_byte(diagnostic, 10); } d_put(diagnostic, line); lines = lines + 1;
    }
    d_put_byte(diagnostic, 0); d_put_raw(diagnostic, capture.errors.data, capture.errors.length);
}

unsafe bool sh39_core_pool_fallback(text name, text timing, bool cached) {
    bool good = true; if starts_with_ascii(name, 0, "missing-") || starts_with_ascii(name, 0, "flow-") { good = sh39_library_raw(timing, "flow_threads_launched") == "false"; }
    if starts_with_ascii(name, 0, "missing-") || starts_with_ascii(name, 0, "native-") { good = sh39_library_raw(sh39_library_raw(timing, "native_parallel_profile"), "launch_completed") == "false" && good; }
    if cached {
        bool cold = starts_with_ascii(name, 0, "publication-") || starts_with_ascii(name, 0, "identity-"); bool publish = !(starts_with_ascii(name, 0, "missing-") || starts_with_ascii(name, 0, "publication-"));
        bool frontend = publish || cold; bool identity = !(starts_with_ascii(name, 0, "missing-") || starts_with_ascii(name, 0, "identity-"));
        text objects = sh39_library_raw(timing, "object_cache"); text front = sh39_library_raw(timing, "frontend_cache");
        good = good && sh39_library_raw(objects, "prepare_parallel") == sh39_platform_bool(cold) && sh39_library_raw(objects, "publish_parallel") == sh39_platform_bool(publish) && sh39_library_raw(front, "prepare_parallel") == sh39_platform_bool(frontend) && sh39_library_raw(front, "identity_parallel") == sh39_platform_bool(identity);
    }
    return good;
}

unsafe bool sh39_core_pool_control(text compiler, text output, usize profile, text valid_project, text invalid_project, ref DBuffer hash, ref DBuffer diagnostic, ref Sh39CoreRun run) {
    text label = "parse-flow2"; if profile == 1 { label = "flow4"; }
    Sh39CorePoolSample serial = sh39_core_pool_sample(); Sh39CorePoolSample parallel = sh39_core_pool_sample(); Sh39CorePoolSample invalid = sh39_core_pool_sample();
    bool first = sh39_core_pool_build(compiler, valid_project, sh39_library_join(output, text.concat(label, "-serial")), "1", false, serial, run);
    bool second = sh39_core_pool_build(compiler, valid_project, sh39_library_join(output, text.concat(label, "-parallel")), "4", false, parallel, run);
    sh39_core_pool_build(compiler, invalid_project, sh39_library_join(output, text.concat(label, "-invalid-control")), "4", false, invalid, run);
    bool exact = first && second && sh39_library_same(serial.hash, parallel.hash); sh39_platform_check(run.checks, text.concat(label, "_controls_build_with_exact_bytes"), exact);
    text timing = d_buffer_text(parallel.timings); usize workers = 2; if profile == 1 { workers = 4; }
    bool launched = second && sh39_json_integer(timing, "parallel_source_chunks") == 4 && sh39_json_integer(timing, "parallel_flow_workers") == workers && sh39_library_raw(sh39_library_raw(timing, "native_parallel_profile"), "launch_completed") == "true" && sh39_library_raw(timing, "flow_threads_launched") == "true";
    sh39_platform_check(run.checks, text.concat(label, "_normal_chunk_and_flow_launches_completed"), launched);
    bool rejected = invalid.captured && invalid.capture.exit_code != 0 && invalid.hash.length == 0 && native_contains(d_buffer_text(invalid.capture.output), "SEMANTIC_ERROR"); sh39_platform_check(run.checks, text.concat(label, "_invalid_control_rejects_without_artifact"), rejected);
    d_put_raw(hash, serial.hash.data, serial.hash.length); sh39_core_pool_diagnostic(invalid.capture, diagnostic);
    sh39_core_pool_sample_destroy(reinterpret(ptr byte, &serial)); sh39_core_pool_sample_destroy(reinterpret(ptr byte, &parallel)); sh39_core_pool_sample_destroy(reinterpret(ptr byte, &invalid)); return exact && launched && rejected && hash.ok && diagnostic.ok;
}

unsafe bool sh39_core_pool_mutation(ref DBuffer original, ref Sh39PlatformPe image, usize variant, ptr byte sites, ref DBuffer mutated, ref DBuffer recipe) {
    d_put_raw(mutated, original.data, original.length); bool changed = false;
    if variant < 8 {
        usize rdata = sh39_platform_section(original, image, ".rdata"); usize start = sh39_platform_number(original, rdata + 20, 4); usize length = sh39_platform_number(original, rdata + 16, 4);
        if rdata == original.length || !sh39_platform_span(original, start, length) { return false; }
        DBuffer name = d_buffer_create(128); d_put(name, sh39_core_pool_api(variant / 2)); d_put_byte(name, 0); usize cursor = 0;
        d_put(recipe, "{\"rdata_name_offsets\":["); usize count = 0;
        while cursor + name.length <= length {
            usize hit = sh39_library_find_bytes(original.data + start + cursor, length - cursor, name); if hit == length - cursor { break; }
            usize offset = start + cursor + hit; *(mutated.data + offset) = cast(byte, 90); if count != 0 { d_put_byte(recipe, 44); } d_put_usize(recipe, offset); count = count + 1; cursor = cursor + hit + name.length;
        }
        d_put(recipe, "]}"); changed = count != 0; d_buffer_destroy(name);
    } else {
        usize slot = sh39_core_pool_site(variant); if slot >= 20 { return false; } usize offset = memory.load_usize(sites + slot * 8);
        if offset > original.length { return false; }
        usize span = sh39_core_pool_call_span(original, offset, original.length - offset); if span == 0 { return false; }
        *(mutated.data + offset) = cast(byte, 49); *(mutated.data + offset + 1) = cast(byte, 192); usize index = 2;
        while index < span { *(mutated.data + offset + index) = cast(byte, 144); index = index + 1; }
        d_put(recipe, "{\"file_offset\":"); d_put_usize(recipe, offset); d_put(recipe, ",\"original_hex\":\""); index = 0;
        while index < span { usize value = cast(usize, cast(u8, *(original.data + offset + index))); d_put(recipe, project_hex_digit(value / 16)); d_put(recipe, project_hex_digit(value % 16)); index = index + 1; }
        d_put(recipe, "\",\"replacement_hex\":\""); index = 0;
        while index < span { usize value = cast(usize, cast(u8, *(mutated.data + offset + index))); d_put(recipe, project_hex_digit(value / 16)); d_put(recipe, project_hex_digit(value % 16)); index = index + 1; }
        d_put(recipe, "\"}"); changed = true;
    }
    Sh39PlatformPe after = sh39_platform_pe(mutated); return changed && mutated.ok && recipe.ok && after.valid && mutated.length == original.length && after.optional_offset == image.optional_offset && after.sections == image.sections;
}

unsafe bool sh39_core_pool_fault_profile(text compiler, text output, text name, text profile, text valid_project, text invalid_project, text chunks, bool cached, ref DBuffer expected_hash, ref DBuffer expected_diagnostic, ref Sh39CoreRun run) {
    text prefix = text.concat(text.concat(name, "-"), profile); Sh39CorePoolSample valid = sh39_core_pool_sample(); Sh39CorePoolSample invalid = sh39_core_pool_sample();
    bool built = sh39_core_pool_build(compiler, valid_project, sh39_library_join(output, text.concat(prefix, "-valid")), chunks, cached, valid, run);
    sh39_core_pool_build(compiler, invalid_project, sh39_library_join(output, text.concat(prefix, "-invalid")), chunks, cached, invalid, run);
    DBuffer diagnostic = d_buffer_create(2097152); sh39_core_pool_diagnostic(invalid.capture, diagnostic); bool rejected = invalid.captured && invalid.capture.exit_code != 0 && invalid.hash.length == 0 && sh39_library_same(diagnostic, expected_diagnostic); d_buffer_destroy(diagnostic);
    Sh39Capture execution = sh39_capture_create(2097152); bool executed = false; if built { executed = sh39_core_execute(valid.binary, output, 60000, 268435456, 67108864, 2097152, execution, run.observations); }
    bool fallback = sh39_core_pool_fallback(name, d_buffer_text(valid.timings), cached);
    bool passed = built && sh39_library_same(valid.hash, expected_hash) && rejected && fallback && executed && execution.exit_code == 0 && d_buffer_text(execution.output) == "pool-ok\n" && execution.errors.length == 0;
    sh39_platform_check(run.checks, prefix, passed); sh39_core_pool_sample_destroy(reinterpret(ptr byte, &valid)); sh39_core_pool_sample_destroy(reinterpret(ptr byte, &invalid)); sh39_capture_destroy_owner(reinterpret(ptr byte, &execution)); return passed;
}

unsafe bool sh39_core_pool_gate(text compiler, text root, text output, text source_project, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh27_worker_pool.py", "ee25e0d7a83f531992c60922da4c0286458ecd0cd864c095d881c04de2fce89e", "sh39_core_gates_pool.p"); ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    bool inventory_bound = sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates_pool_inventory.p", run.bindings) && sh39_platform_bind(root, "compiler/selfhost/source/sh39_core_gates_snapshot.p", run.bindings);
    DBuffer image_bytes = sh39_library_read(compiler, 16777216); ptr byte image_owner = reinterpret(ptr byte, &image_bytes); scope d_buffer_destroy_owner(image_owner); Sh39PlatformPe image = sh39_platform_pe(image_bytes);
    bool size = image_bytes.ok && image_bytes.length <= 16777216 && image.valid; sh39_platform_check(run.checks, "original_16MiB_fault_corpus_image_limit_and_amd64_pe", size);
    usize[20] sites = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}; bool mapped = run.disk && inventory_bound && size && sh39_core_pool_map(compiler, source_project, image_bytes, image, reinterpret(ptr byte, &sites), run);
    text[2] profiles = {"parse-flow2", "flow4"}; text[2] valid_projects = {"", ""}; text[2] invalid_projects = {"", ""}; usize profile = 0; bool prepared = mapped;
    while mapped && profile < 2 {
        text valid_directory = sh39_library_join(output, text.concat(profiles[profile], "-valid")); text invalid_directory = sh39_library_join(output, text.concat(profiles[profile], "-invalid"));
        prepared = sh39_core_pool_fixture(valid_directory, profile, false, run) && sh39_core_pool_fixture(invalid_directory, profile, true, run) && prepared;
        valid_projects[profile] = sh39_library_join(valid_directory, "openc.project.json"); invalid_projects[profile] = sh39_library_join(invalid_directory, "openc.project.json"); profile = profile + 1;
    }
    DBuffer hash_two = d_buffer_create(65); DBuffer hash_four = d_buffer_create(65); DBuffer diagnostic_two = d_buffer_create(2097152); DBuffer diagnostic_four = d_buffer_create(2097152);
    bool controls = prepared; if prepared { controls = sh39_core_pool_control(compiler, output, 0, valid_projects[0], invalid_projects[0], hash_two, diagnostic_two, run); controls = sh39_core_pool_control(compiler, output, 1, valid_projects[1], invalid_projects[1], hash_four, diagnostic_four, run) && controls; }
    sh39_platform_check(run.checks, "controls_build_launch_and_reject_with_exact_bytes", controls);
    usize variant = 0; usize passed = 0; bool retired = true;
    while controls && retired && variant < 28 {
        DBuffer name = d_buffer_create(128); d_put(name, sh39_core_pool_group(variant)); if variant < 8 { d_put(name, sh39_core_pool_api(variant / 2)); } else { d_put_usize(name, sh39_core_pool_ordinal(variant)); }
        DBuffer mutated = d_buffer_create(image_bytes.length); DBuffer recipe = d_buffer_create(16384); bool mutation = sh39_core_pool_mutation(image_bytes, image, variant, reinterpret(ptr byte, &sites), mutated, recipe);
        text binary = sh39_library_join(output, "owned-fault-compiler.exe"); bool written = mutation && sh39_library_attributes(binary) == 4294967295 && sh39_library_write(binary, mutated); d_buffer_destroy(mutated);
        DBuffer digest = d_buffer_create(65); bool hashed = written && cli_workflow_sha256(binary, digest); if run.observations.length != 0 { d_put_byte(run.observations, 44); }
        d_put(run.observations, "{\"variant\":"); sh39_library_json(run.observations, d_buffer_text(name)); d_put(run.observations, ",\"owned_valid_pe_sha256\":"); sh39_library_json(run.observations, d_buffer_text(digest)); d_put(run.observations, ",\"mutation\":"); if recipe.ok && recipe.length != 0 { d_put_raw(run.observations, recipe.data, recipe.length); } else { d_put(run.observations, "null"); } d_put_byte(run.observations, 125); d_buffer_destroy(digest); d_buffer_destroy(recipe);
        bool cached = sh39_core_pool_cached(variant); text chunks = "4"; if variant == 18 || variant == 23 || variant == 24 { chunks = "2"; }
        bool both = hashed; bool four_profile = variant >= 12 && variant <= 14;
        if hashed && !four_profile { both = sh39_core_pool_fault_profile(binary, output, d_buffer_text(name), profiles[0], valid_projects[0], invalid_projects[0], chunks, cached, hash_two, diagnostic_two, run) && both; }
        if hashed && (four_profile || (variant < 8 && variant % 2 == 0)) { both = sh39_core_pool_fault_profile(binary, output, d_buffer_text(name), profiles[1], valid_projects[1], invalid_projects[1], chunks, cached, hash_four, diagnostic_four, run) && both; }
        if both { passed = passed + 1; } retired = !written || sh39_library_remove(binary); d_buffer_destroy(name); variant = variant + 1;
    }
    sh39_platform_check(run.checks, "owned_fault_image_retired_without_redundant_compiler_copies", retired);
    sh39_platform_check(run.checks, "all_twenty_eight_fault_variants_pass", controls && variant == 28 && passed == 28);
    d_buffer_destroy(hash_two); d_buffer_destroy(hash_four); d_buffer_destroy(diagnostic_two); d_buffer_destroy(diagnostic_four); return sh39_core_finish(run, "native-worker-pool", report);
}
