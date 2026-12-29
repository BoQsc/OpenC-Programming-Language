import system.file;
import system.memory;
import system.text;

text sh39_benchmark_portfolio_base() { return "bf6c9114fef0c2396125ea76ec789f2e9bda7d43"; }
text sh39_benchmark_portfolio_baseline_hash() { return "f97d4610573391cb4d8f5d4acd71b38a5a2337462e5992c2568413cb8a06a44d"; }

text sh39_benchmark_portfolio_field(usize index) {
    if index == 0 { return "source/backend_native_object_cache.p"; }
    if index == 1 { return "source/backend_c_parallel_state.p"; }
    if index == 2 { return "source/backend_native_frontend_cache.p"; }
    if index == 3 { return "source/backend_emit.p"; }
    if index == 4 { return "source/backend.p"; }
    if index == 5 { return "source/backend_c_build.p"; }
    if index == 6 { return "source/backend_native_scalar_intrinsic.p"; }
    return "";
}

text sh39_benchmark_portfolio_design(usize index) {
    if index == 0 { return "baseline"; }
    if index == 1 { return "async-identity"; }
    if index == 2 { return "serial-control"; }
    return "";
}

text sh39_benchmark_portfolio_authority(usize index) {
    if index == 0 { return ".github/workflows/openc-cache-portfolio.yml"; }
    if index == 1 { return ".github/scripts/sh27_cache_portfolio.py"; }
    if index == 2 { return "OpenC-1.0/compiler/selfhost/benchmark_native_object_cache.py"; }
    if index == 3 { return "OpenC-1.0/compiler/selfhost/run_with_memory_guard.py"; }
    if index == 4 { return "OpenC-1.0/compiler/selfhost/windows_process_measure.py"; }
    if index == 5 { return "OpenC-1.0/compiler/selfhost/benchmark_sh27_production.py"; }
    return "";
}

text sh39_benchmark_portfolio_authority_hash(usize index) {
    if index == 0 { return "373b291e01e47429077fd9d80ef66124060b967341631f9a081f0d9f216688a8"; }
    if index == 1 { return "fdbcb7a2707a6ae62cba1894b677f23b423d900b1ed74fbb309e816e2c9a2e84"; }
    if index == 2 { return "4361f32d6117f3f571ddeeab271ba58cf1cf80ed3a33dc58401cc70604b6a3be"; }
    if index == 3 { return "b4421fe9e2ad05ea2bb8ebba402f7ddf767d921c28fc7fea245c67b291e9301e"; }
    if index == 4 { return "0f4ea55d2ed830779c82b8e4518d44e9b7e31cf94c10e2b4fdcdba6db249ba8c"; }
    if index == 5 { return "253303caea3ee1099b74647a905596cba4a5458d433c5330660bbaaa1da85dcd"; }
    return "";
}

unsafe bool sh39_benchmark_portfolio_pin_policy(text root, ref DBuffer evidence) {
    d_put(evidence, "["); usize index = 0; bool passed = true;
    while index < 6 {
        text relative = sh39_benchmark_portfolio_authority(index);
        text filename = sh39_resources_join(root, relative);
        DBuffer digest = d_buffer_create(65);
        bool matched = sh39_content_gate_path_safe(root, relative) && cli_workflow_sha256(filename, digest) &&
            d_buffer_text(digest) == sh39_benchmark_portfolio_authority_hash(index);
        if index != 0 { d_put_byte(evidence, 44); }
        d_put(evidence, "{\"path\":"); sh39_json_text(evidence, relative);
        d_put(evidence, ",\"expected_sha256\":"); sh39_json_text(evidence, sh39_benchmark_portfolio_authority_hash(index));
        d_put(evidence, ",\"actual_sha256\":"); sh39_json_text(evidence, d_buffer_text(digest));
        d_put(evidence, ",\"matched\":"); native_put_bool(evidence, matched); d_put_byte(evidence, 125);
        passed = matched && passed; d_buffer_destroy(digest); sh28_platform_release_text(filename); index = index + 1;
    }
    d_put_byte(evidence, 93); return passed && evidence.ok;
}

unsafe bool sh39_benchmark_portfolio_allowed(text changed) {
    usize cursor = 0;
    while cursor < text.byte_length(changed) {
        usize start = cursor;
        while cursor < text.byte_length(changed) && byte_at_or_zero(changed, cursor) != 10 { cursor = cursor + 1; }
        usize length = cursor - start;
        if length > 0 && byte_at_or_zero(changed, start + length - 1) == 13 { length = length - 1; }
        text filename = project_slice(changed, start, length); cursor = cursor + 1;
        bool found = false; usize index = 0;
        while index < 7 {
            text field = sh39_benchmark_portfolio_field(index);
            if cli_has_prefix(filename, "OpenC-1.0/compiler/selfhost/") &&
                cli_remove_prefix(filename, "OpenC-1.0/compiler/selfhost/") == field { found = true; }
            index = index + 1;
        }
        if !found { return false; }
    }
    return true;
}

unsafe bool sh39_benchmark_guard_valid(ref Sh39Capture capture, usize private_limit, usize working_limit) {
    return capture.launched && capture.complete && capture.guarded_before_execution && capture.exit_observed &&
        !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded &&
        capture.private_limit == private_limit && capture.job_private_limit == private_limit &&
        capture.working_set_limit == working_limit && capture.peak_private > 0 && capture.peak_private <= private_limit &&
        capture.peak_working_set > 0 && capture.peak_working_set <= working_limit &&
        capture.peak_job_private <= private_limit && !capture.root_only_process_limit && capture.sample_interval_ms == 10;
}

unsafe bool sh39_benchmark_portfolio_capture_valid(ref Sh39Capture capture, usize private_limit, usize working_limit) {
    return capture.exit_code == 0 && sh39_benchmark_guard_valid(capture, private_limit, working_limit);
}

unsafe bool sh39_benchmark_portfolio_serial(text source, ref DBuffer output) {
    text marker = "native_frontend_begin_identity(frontend);";
    usize length = text.byte_length(source); usize width = text.byte_length(marker); usize cursor = 0; usize count = 0;
    while cursor < length {
        if cursor + width <= length && span_equals_ascii(source, cursor, width, marker) {
            d_put(output, "// serial identity control"); cursor = cursor + width; count = count + 1;
        } else {
            u8 value = byte_at_or_zero(source, cursor); cursor = cursor + 1;
            if value == 13 { if byte_at_or_zero(source, cursor) == 10 { cursor = cursor + 1; } value = 10; }
            d_put_byte(output, value);
        }
    }
    return output.ok && count == 1;
}

unsafe bool sh39_benchmark_portfolio_remove_tree(text root, text relative, usize depth) {
    if depth > 32 || !sh39_relative_safe(relative) { return false; }
    text directory = sh39_resources_join(root, relative);
    usize attributes = sh39_library_attributes(directory);
    if attributes == 4294967295 { sh28_platform_release_text(directory); return true; }
    if (attributes & 1040) != 16 { sh28_platform_release_text(directory); return false; }
    DBuffer files = d_buffer_create(1048576); DBuffer directories = d_buffer_create(1048576);
    bool passed = sh39_content_gate_listing(directory, files, directories); usize cursor = 0;
    while passed && cursor < files.length {
        usize first = cursor; while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(files), first, cursor - first); cursor = cursor + 1;
        text member = sh39_resources_join(relative, name); text filename = sh39_resources_join(root, member);
        passed = sh39_content_gate_path_safe(root, member) && sh39_library_remove(filename);
        sh28_platform_release_text(member); sh28_platform_release_text(filename);
    }
    cursor = 0;
    while passed && cursor < directories.length {
        usize first = cursor; while cursor < directories.length && *(directories.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(directories), first, cursor - first); cursor = cursor + 1;
        text child = sh39_resources_join(relative, name);
        passed = sh39_benchmark_portfolio_remove_tree(root, child, depth + 1); sh28_platform_release_text(child);
    }
    if passed {
        ptr byte wide = sh28_platform_utf16(directory); usize returned = 0;
        if wide == null { passed = false; }
        else {
            usize[1] arguments = {sh28_platform_word(wide)};
            status removed = sh39_host_call("RemoveDirectoryW", reinterpret(ptr byte, &arguments), 1, returned);
            passed = removed.ok && returned != 0; memory.free(wide);
        }
    }
    sh28_platform_release_text(directory); d_buffer_destroy(files); d_buffer_destroy(directories); return passed;
}
