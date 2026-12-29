import system.file;
import system.memory;
import system.text;

struct Sh39CacheAttempt { Sh39CacheBuild artifact; DBuffer output; DBuffer errors; i32 exit_code; }
unsafe Sh39CacheAttempt sh39_cc_attempt() {
    return Sh39CacheAttempt{artifact = sh39_cc_build_result(), output = d_buffer_create(1048576), errors = d_buffer_create(1048576), exit_code = 0};
}
unsafe void sh39_cc_attempt_destroy(ptr byte owner) {
    ref Sh39CacheAttempt attempt = *reinterpret(ptr Sh39CacheAttempt, owner);
    d_buffer_destroy(attempt.artifact.timings); d_buffer_destroy(attempt.artifact.hash); d_buffer_destroy(attempt.output); d_buffer_destroy(attempt.errors);
}

unsafe bool sh39_cc_attempt_build(ref Sh39ContentGate gate, text tool, text project, text name, bool cached, usize partitions,
    text prefix, bool accept, usize timeout, ref Sh39CacheAttempt result) {
    result.artifact.timings.length = 0; result.artifact.hash.length = 0; result.output.length = 0; result.errors.length = 0; result.exit_code = 0;
    text output = sh39_resources_join(gate.output, text.concat(name, ".exe")); text timing = sh39_resources_join(gate.output, text.concat(name, ".json"));
    bool fresh = sh39_cc_attributes(output) == 4294967295 && sh39_cc_attributes(timing) == 4294967295;
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, tool); d_put(command, " artifact --source-chunks=4");
    text kind = "exe"; if cached { kind = "cached-exe"; }
    sh39_content_gate_named(command, "--kind=", kind); sh39_content_gate_named(command, "--project=", project);
    sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", timing);
    if cached {
        sh39_content_gate_named(command, "--cache-prefix=", prefix);
        if partitions != 0 { DBuffer number = d_buffer_create(32); d_put_usize(number, partitions); sh39_content_gate_named(command, "--source-partitions=", d_buffer_text(number)); d_buffer_destroy(number); }
    }
    i32 expected = -2147483647; if accept { expected = 0; }
    bool built = fresh && sh39_cc_run_observed(gate, command, expected, timeout, 268435456, result.output, result.errors, result.exit_code);
    bool image = sh39_cc_attributes(output) != 4294967295;
    if accept { built = built && image && sh39_cc_image_hash(output, result.artifact.hash) && sh39_content_gate_read(timing, 2097152, result.artifact.timings) && sh39_json_valid(d_buffer_text(result.artifact.timings)); }
    else {
        text diagnostics = text.concat(d_buffer_text(result.output), d_buffer_text(result.errors));
        built = built && !image && (native_contains(diagnostics, "ERROR ") || native_contains(diagnostics, "ACCEPTANCE_ERROR") || native_contains(diagnostics, "SEMANTIC_ERROR") || native_contains(diagnostics, "OPENC-BACKEND-SYNTAX"));
        if sh39_cc_attributes(timing) != 4294967295 { built = built && sh39_content_gate_read(timing, 2097152, result.artifact.timings) && sh39_json_valid(d_buffer_text(result.artifact.timings)); }
    }
    if gate.assertions != 0 { d_put(gate.observations, ","); }
    d_put(gate.observations, "{\"build\":"); cli_json_text(gate.observations, name); d_put(gate.observations, ",\"passed\":"); native_put_bool(gate.observations, built);
    d_put(gate.observations, ",\"accepted\":"); native_put_bool(gate.observations, accept); d_put(gate.observations, ",\"image_published\":"); native_put_bool(gate.observations, image);
    d_put(gate.observations, ",\"sha256\":"); cli_json_text(gate.observations, d_buffer_text(result.artifact.hash)); d_put(gate.observations, ",\"timings\":");
    if result.artifact.timings.length != 0 { d_put(gate.observations, d_buffer_text(result.artifact.timings)); } else { d_put(gate.observations, "null"); }
    d_put(gate.observations, "}"); gate.assertions = gate.assertions + 1; if !built { gate.failures = gate.failures + 1; }
    d_buffer_destroy(command); return built;
}

unsafe bool sh39_cc_program_output_at(ref Sh39ContentGate gate, text filename, text working_directory, i32 expected, text output, usize timeout) {
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, filename);
    DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576);
    i32 actual = 0;
    bool valid = sh39_cc_run_observed_at(gate, command, expected, timeout, 134217728, working_directory, stdout, stderr, actual) && stderr.length == 0 && d_buffer_text(stdout) == output;
    sh39_content_gate_assert(gate, valid, "only accepted executable runs: exact exit/stdout/empty stderr with retained 128MiB private and 64MiB working-set guards");
    d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr); return valid;
}

unsafe bool sh39_cc_program_output(ref Sh39ContentGate gate, text filename, i32 expected, text output, usize timeout) {
    return sh39_cc_program_output_at(gate, filename, gate.output, expected, output, timeout);
}

unsafe bool sh39_cc_attempt_diagnostics(ref Sh39CacheAttempt cached, ref Sh39CacheAttempt fresh) {
    DBuffer cached_stdout = d_buffer_create(1048576); DBuffer cached_stderr = d_buffer_create(1048576);
    DBuffer fresh_stdout = d_buffer_create(1048576); DBuffer fresh_stderr = d_buffer_create(1048576);
    sh39_cc_diagnostic_normalize(d_buffer_text(cached.output), true, cached_stdout); sh39_cc_diagnostic_normalize(d_buffer_text(cached.errors), false, cached_stderr);
    sh39_cc_diagnostic_normalize(d_buffer_text(fresh.output), true, fresh_stdout); sh39_cc_diagnostic_normalize(d_buffer_text(fresh.errors), false, fresh_stderr);
    bool same = cached.exit_code != 0 && cached.exit_code == fresh.exit_code && sh39_cc_same(cached_stdout, fresh_stdout) && sh39_cc_same(cached_stderr, fresh_stderr);
    d_buffer_destroy(cached_stdout); d_buffer_destroy(cached_stderr); d_buffer_destroy(fresh_stdout); d_buffer_destroy(fresh_stderr); return same;
}

text sh39_cc_edges_alpha() { return "export i32 helper(i32 x) { return x + 1; }\nexport struct Pair { i32 x; i32 y; }\n"; }

unsafe bool sh39_cc_frontend_edges(ref Sh39ContentGate gate) {
    text project = sh39_resources_join(gate.output, "edges.project.json"); text alpha = sh39_resources_join(gate.output, "a.p");
    text cache = sh39_resources_join(gate.output, "cache"); status made = sh28_template_create_directory(cache); text prefix = sh39_resources_join(cache, "objects");
    bool prepared = made.ok && sh39_content_gate_write(alpha, sh39_cc_edges_alpha()) &&
        sh39_content_gate_write(sh39_resources_join(gate.output, "b.p"), "export Pair make_pair(i32 x) { return Pair{ x = x, y = x + 1 }; }\n") &&
        sh39_content_gate_write(sh39_resources_join(gate.output, "c.p"), "export i32 spare() { return 1; }\n") &&
        sh39_content_gate_write(sh39_resources_join(gate.output, "d.p"), "import alpha; import beta;\ni32 main() { alpha.Pair p = alpha.make_pair(3); return cast(i32, p.x) + p.y + alpha.helper(1) + beta.spare() + cast(i32, size_of(alpha.Pair)) + cast(i32, align_of(alpha.Pair)); }\n") &&
        sh39_content_gate_write(project, "{\"name\":\"frontend-edges\",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"alpha\":[\"a.p\",\"b.p\"],\"beta\":[\"c.p\"],\"zapp\":[\"d.p\"]}}\n");
    text[5] names = {"cold", "warm", "body", "shifted-named-span", "field-layout"}; i32[5] exits = {22,22,23,22,34};
    bool valid = prepared; usize index = 0;
    while valid && index < 5 {
        DBuffer source = d_buffer_create(4096);
        if index < 2 { d_put(source, sh39_cc_edges_alpha()); }
        if index == 2 { valid = sh39_cc_replace(sh39_cc_edges_alpha(), "x + 1", "x + 2", source); }
        if index == 3 { valid = sh39_cc_replace(sh39_cc_edges_alpha(), "x + 1;", "x + 1; /* larger body */", source); }
        if index == 4 { valid = sh39_cc_replace(sh39_cc_edges_alpha(), "i32 x;", "i64 x;", source); }
        valid = valid && source.ok && sh39_content_gate_write(alpha, d_buffer_text(source)); d_buffer_destroy(source);
        text cached_name = text.concat(names[index], "-cached"); text fresh_name = text.concat(names[index], "-fresh");
        Sh39CacheAttempt cached = sh39_cc_attempt(); Sh39CacheAttempt fresh = sh39_cc_attempt();
        ptr byte cached_owner = reinterpret(ptr byte, &cached); ptr byte fresh_owner = reinterpret(ptr byte, &fresh); scope sh39_cc_attempt_destroy(cached_owner); scope sh39_cc_attempt_destroy(fresh_owner);
        valid = valid && sh39_cc_attempt_build(gate, gate.compiler, project, cached_name, true, 0, prefix, true, 60000, cached) &&
            sh39_cc_attempt_build(gate, gate.compiler, project, fresh_name, false, 0, prefix, true, 60000, fresh) && sh39_cc_same(cached.artifact.hash, fresh.artifact.hash) &&
            sh39_cc_program_output(gate, sh39_resources_join(gate.output, text.concat(cached_name, ".exe")), exits[index], "", 10000) &&
            sh39_cc_program_output(gate, sh39_resources_join(gate.output, text.concat(fresh_name, ".exe")), exits[index], "", 10000);
        if index == 1 { valid = valid && sh39_cc_counter(cached.artifact, "frontend_cache", "resolution_hits", "4"); }
        if index == 2 { valid = valid && sh39_cc_counter(cached.artifact, "frontend_cache", "resolution_hits", "3"); }
        if index == 3 { valid = valid && sh39_cc_counter(cached.artifact, "object_cache", "hits", "3"); }
        if index == 4 { valid = valid && sh39_cc_counter(cached.artifact, "object_cache", "hits", "0"); }
        sh39_content_gate_assert(gate, valid, "complete retained frontend cold/warm/body/span/layout replay: exact image equality, two runtime exits and cache counters"); index = index + 1;
    }
    DBuffer before = d_buffer_create(2097152); valid = valid && sh39_cc_file_map(cache, before); usize rejected = 0;
    text[3] rejection_names = {"rejected-provider-rename", "rejected-type-rename", "rejected-import-use"};
    while valid && rejected < 3 {
        DBuffer source = d_buffer_create(4096);
        if rejected == 0 { valid = sh39_cc_replace(sh39_cc_edges_alpha(), "helper", "helpex", source); }
        if rejected == 1 { valid = sh39_cc_replace(sh39_cc_edges_alpha(), "Pair", "Paar", source); }
        if rejected == 2 { d_put(source, "import missing;\n"); valid = sh39_cc_replace(sh39_cc_edges_alpha(), "return x + 1;", "return missing.value(x);", source); }
        valid = valid && source.ok && sh39_content_gate_write(alpha, d_buffer_text(source)); d_buffer_destroy(source);
        Sh39CacheAttempt cached = sh39_cc_attempt(); Sh39CacheAttempt fresh = sh39_cc_attempt();
        ptr byte cached_owner = reinterpret(ptr byte, &cached); ptr byte fresh_owner = reinterpret(ptr byte, &fresh); scope sh39_cc_attempt_destroy(cached_owner); scope sh39_cc_attempt_destroy(fresh_owner);
        valid = valid && sh39_cc_attempt_build(gate, gate.compiler, project, text.concat(rejection_names[rejected], "-cached"), true, 0, prefix, false, 60000, cached) &&
            sh39_cc_attempt_build(gate, gate.compiler, project, text.concat(rejection_names[rejected], "-fresh"), false, 0, prefix, false, 60000, fresh) && sh39_cc_attempt_diagnostics(cached, fresh);
        DBuffer after = d_buffer_create(2097152); valid = valid && sh39_cc_file_map(cache, after) && sh39_cc_same(before, after); d_buffer_destroy(after);
        sh39_content_gate_assert(gate, valid, "retained benign provider/type/import rejection: exact cached/fresh diagnostics and exit, no executable publication, complete cache inventory unchanged; never executed"); rejected = rejected + 1;
    }
    d_buffer_destroy(before); sh39_content_gate_assert(gate, valid && index == 5 && rejected == 3, "all eight retained frontend edge scenarios completed"); return valid && index == 5 && rejected == 3;
}
