import system.file;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_cc_object_edits(ref Sh39ContentGate gate, text project, text prefix, text main, ref DBuffer original, text baseline_hash, usize sources) {
    text old = "return value >= 48 && value <= 57;";
    text[4] replacements = {"return value > 47 && value < 58;  ", "return value >= 48 && value <= 57; /* body length */", "usize sh27_new_local = 0; return value >= 48 && value <= 57;", ""};
    text[4] names = {"body-edit", "body-length-edit", "local-id-change", "interface-edit"}; text[4] fresh_names = {"body-fresh", "body-length-fresh", "local-id-fresh", "interface-fresh"};
    bool valid = true; usize index = 0;
    while valid && index < 4 {
        DBuffer changed = d_buffer_create(original.length + 4096); bool edited = true;
        if index < 3 { edited = sh39_cc_replace(d_buffer_text(original), old, replacements[index], changed); }
        else { d_put_raw(changed, original.data, original.length); d_put(changed, "\ni32 sh27_new_api() { return 0; }\n"); edited = changed.ok; }
        if index == 0 { edited = edited && text.byte_length(old) == text.byte_length(replacements[index]) && changed.length == original.length && sh39_cc_preserve_times_write(main, changed); }
        else { status written = file.write_bytes(main, changed.data, changed.length); edited = edited && written.ok; }
        sh39_content_gate_assert(gate, edited, "retained unique body/interface edit authored; equal-length first edit preserves original timestamps"); d_buffer_destroy(changed);
        Sh39CacheBuild cached = sh39_cc_build_result(); Sh39CacheBuild fresh = sh39_cc_build_result();
        bool built = edited && sh39_cc_artifact(gate, gate.compiler, project, names[index], true, 32, prefix, cached) && sh39_cc_artifact(gate, gate.compiler, project, fresh_names[index], false, 32, prefix, fresh);
        bool exact = built && d_buffer_text(cached.hash) == d_buffer_text(fresh.hash);
        if index < 2 { exact = exact && sh39_cc_counter(cached, "object_cache", "hits", "31") && sh39_cc_counter(cached, "object_cache", "misses", "1"); }
        else { exact = exact && sh39_cc_counter(cached, "object_cache", "hits", "0"); if index == 2 { exact = exact && sh39_cc_counter(cached, "object_cache", "misses", "32"); } }
        if index == 0 {
            DBuffer expected = d_buffer_create(32); d_put_usize(expected, sources - 1); text frontend = sh39_json_field(d_buffer_text(cached.timings), "frontend_cache"); text objects = sh39_json_field(d_buffer_text(cached.timings), "object_cache");
            usize skipped = 0; exact = exact && sh39_cc_number(sh39_json_field(objects, "flow_sources_skipped"), skipped) && skipped > 0 && sh39_json_field(frontend, "predeclare_hits") == d_buffer_text(expected) &&
                sh39_json_field(frontend, "resolution_hits") == sh39_json_field(frontend, "predeclare_hits") && d_buffer_text(cached.hash) != baseline_hash; d_buffer_destroy(expected);
        }
        sh39_content_gate_assert(gate, exact, "body/local-ID/interface edits preserve exact direct image with original partition/frontend invalidation counts");
        ptr byte cached_owner = reinterpret(ptr byte, &cached); ptr byte fresh_owner = reinterpret(ptr byte, &fresh); sh39_cc_build_destroy(cached_owner); sh39_cc_build_destroy(fresh_owner);
        valid = valid && exact; index = index + 1;
    }
    status restored = file.write_bytes(main, original.data, original.length); return valid && restored.ok && index == 4;
}

unsafe void sh39_cc_diagnostic_normalize(text source, bool remove_header, ref DBuffer output) {
    usize cursor = 0; bool wrote = false;
    while cursor < text.byte_length(source) {
        usize start = cursor; while cursor < text.byte_length(source) && byte_at_or_zero(source, cursor) != 10 && byte_at_or_zero(source, cursor) != 13 { cursor = cursor + 1; }
        text line = project_slice(source, start, cursor - start);
        if !remove_header || !starts_with_ascii(line, 0, "OpenC Windows artifact:") { if wrote { d_put_byte(output, 10); } d_put(output, line); wrote = true; }
        if cursor < text.byte_length(source) { if byte_at_or_zero(source, cursor) == 13 && byte_at_or_zero(source, cursor + 1) == 10 { cursor = cursor + 1; } cursor = cursor + 1; }
    }
}

unsafe bool sh39_cc_object_diagnostics(ref Sh39ContentGate gate, text project, text prefix, text main, ref DBuffer original, text expected_hash) {
    text block = sh39_resources_join(gate.output, "blocked"); bool obstruction = sh39_content_gate_write(block, "not a directory\n");
    Sh39CacheBuild unavailable = sh39_cc_build_result(); bool unavailable_ok = obstruction && sh39_cc_artifact(gate, gate.compiler, project, "unavailable-storage", true, 32, sh39_resources_join(block, "objects"), unavailable) &&
        sh39_cc_counter(unavailable, "object_cache", "publish_failures", "32") && d_buffer_text(unavailable.hash) == expected_hash;
    sh39_content_gate_assert(gate, unavailable_ok, "unavailable cache storage reports exactly 32 publication failures without changing complete direct image"); ptr byte owner = reinterpret(ptr byte, &unavailable); sh39_cc_build_destroy(owner);
    if !unavailable_ok { return false; }
    DBuffer invalid = d_buffer_create(original.length + 1024); bool edited = sh39_cc_replace(d_buffer_text(original), "return value >= 48 && value <= 57;", "return sh27_missing_name;", invalid);
    status written = file.write_bytes(main, invalid.data, invalid.length); edited = edited && written.ok; d_buffer_destroy(invalid);
    DBuffer before = d_buffer_create(2097152); DBuffer after = d_buffer_create(2097152); bool mapped = edited && sh39_cc_file_map(path.directory(prefix), before);
    DBuffer first_stdout = d_buffer_create(1048576); DBuffer first_stderr = d_buffer_create(1048576); bool all = mapped; usize index = 0;
    while all && index < 2 {
        text filename = "invalid-direct.exe"; text kind = "exe"; if index == 1 { filename = "invalid-cache.exe"; kind = "cached-exe"; }
        text output = sh39_resources_join(gate.output, filename); DBuffer command = d_buffer_create(65536); native_put_quoted(command, gate.compiler); d_put(command, " artifact --source-chunks=4");
        sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--kind=", kind); sh39_content_gate_named(command, "--output=", output);
        if index == 1 { d_put(command, " --source-partitions=32"); sh39_content_gate_named(command, "--cache-prefix=", prefix); }
        DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576); bool rejected = sh39_cc_run(gate, command, -2147483647, 120000, 268435456, stdout, stderr) && sh39_cc_attributes(output) == 4294967295;
        DBuffer normalized_stdout = d_buffer_create(1048576); DBuffer normalized_stderr = d_buffer_create(1048576); sh39_cc_diagnostic_normalize(d_buffer_text(stdout), true, normalized_stdout); sh39_cc_diagnostic_normalize(d_buffer_text(stderr), false, normalized_stderr);
        if index == 0 { d_put(first_stdout, d_buffer_text(normalized_stdout)); d_put(first_stderr, d_buffer_text(normalized_stderr)); }
        else { rejected = rejected && sh39_cc_same(first_stdout, normalized_stdout) && sh39_cc_same(first_stderr, normalized_stderr); }
        sh39_content_gate_assert(gate, rejected, "invalid direct/cached body has identical normalized diagnostics, nonzero exit and no published EXE");
        d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr); d_buffer_destroy(normalized_stdout); d_buffer_destroy(normalized_stderr); all = all && rejected; index = index + 1;
    }
    bool unchanged = sh39_cc_file_map(path.directory(prefix), after) && sh39_cc_same(before, after); sh39_content_gate_assert(gate, unchanged, "invalid body compilation leaves entire cache directory name/SHA mapping unchanged");
    status restored = file.write_bytes(main, original.data, original.length); d_buffer_destroy(first_stdout); d_buffer_destroy(first_stderr); d_buffer_destroy(before); d_buffer_destroy(after); return all && unchanged && restored.ok && index == 2;
}

unsafe bool sh39_cc_object_manifest(ref Sh39ContentGate gate, text project, text prefix, text baseline_hash) {
    DBuffer document = d_buffer_create(2097152); bool valid = sh39_content_gate_read(project, 2097152, document); text manifest = sh39_decoded_field(d_buffer_text(document), "windows_manifest"); d_buffer_destroy(document);
    if !valid || manifest == "" { return valid; }
    DBuffer original = d_buffer_create(1048576); DBuffer changed = d_buffer_create(2097152);
    valid = sh39_content_gate_read(manifest, 1048576, original) && sh39_cc_replace(d_buffer_text(original), "</assembly>", "<!-- SH37 cache relink -->\n</assembly>", changed) && !sh39_cc_same(original, changed);
    status written = file.write_bytes(manifest, changed.data, changed.length); valid = valid && written.ok;
    Sh39CacheBuild cached = sh39_cc_build_result(); Sh39CacheBuild fresh = sh39_cc_build_result();
    bool edit = valid && sh39_cc_artifact(gate, gate.compiler, project, "manifest-edit", true, 32, prefix, cached) && sh39_cc_artifact(gate, gate.compiler, project, "manifest-fresh", false, 32, prefix, fresh) &&
        sh39_cc_counter(cached, "object_cache", "hits", "32") && d_buffer_text(cached.hash) == d_buffer_text(fresh.hash) && d_buffer_text(cached.hash) != baseline_hash;
    sh39_content_gate_assert(gate, edit, "manifest-only edit relinks all 32 cached objects to exact fresh PE and changes complete image"); status restored = file.write_bytes(manifest, original.data, original.length);
    Sh39CacheBuild result = sh39_cc_build_result(); bool recovered = restored.ok && edit && sh39_cc_artifact(gate, gate.compiler, project, "manifest-restored", true, 32, prefix, result) && d_buffer_text(result.hash) == baseline_hash;
    sh39_content_gate_assert(gate, recovered, "restoring manifest restores original complete PE bytes");
    ptr byte cached_owner = reinterpret(ptr byte, &cached); ptr byte fresh_owner = reinterpret(ptr byte, &fresh); ptr byte result_owner = reinterpret(ptr byte, &result);
    sh39_cc_build_destroy(cached_owner); sh39_cc_build_destroy(fresh_owner); sh39_cc_build_destroy(result_owner); d_buffer_destroy(original); d_buffer_destroy(changed); return recovered;
}
