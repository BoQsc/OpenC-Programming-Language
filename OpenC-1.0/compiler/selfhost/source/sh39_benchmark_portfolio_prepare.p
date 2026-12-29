import system.file;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_benchmark_portfolio_git(text root, text verb, text argument, text suffix, ref DBuffer output) {
    DBuffer command = d_buffer_create(65536); sh39_host_quote(command, "git");
    d_put(command, " -c core.quotepath=false "); d_put(command, verb);
    d_put_byte(command, 32); sh39_host_quote(command, argument); d_put(command, suffix);
    Sh39Capture capture = sh39_capture_create(2097152); capture.sample_interval_ms = 10;
    bool passed = command.ok && sh39_process_capture(d_buffer_text(command), root, "", 30000, capture) &&
        sh39_benchmark_portfolio_capture_valid(capture, 268435456, 67108864) && sh28_utf8_valid(d_buffer_text(capture.output));
    if passed { d_put(output, d_buffer_text(capture.output)); }
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); return passed && output.ok;
}

unsafe bool sh39_benchmark_portfolio_walk(text root, text relative, usize depth, ref Sh39ContentSet members) {
    if depth > 32 || !sh39_relative_safe(relative) { return false; }
    text directory = sh39_resources_join(root, relative);
    usize attributes = sh39_library_attributes(directory);
    DBuffer files = d_buffer_create(1048576); DBuffer directories = d_buffer_create(1048576);
    bool passed = attributes != 4294967295 && (attributes & 1040) == 16 &&
        sh39_content_gate_listing(directory, files, directories); usize cursor = 0;
    while passed && cursor < files.length {
        usize first = cursor; while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(files), first, cursor - first); cursor = cursor + 1;
        text member = sh39_resources_join(relative, name);
        passed = sh39_content_gate_path_safe(root, member) && sh39_content_gate_add(members, member);
        sh28_platform_release_text(member);
    }
    cursor = 0;
    while passed && cursor < directories.length {
        usize first = cursor; while cursor < directories.length && *(directories.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(directories), first, cursor - first); cursor = cursor + 1;
        text child = sh39_resources_join(relative, name);
        passed = sh39_benchmark_portfolio_walk(root, child, depth + 1, members); sh28_platform_release_text(child);
    }
    sh28_platform_release_text(directory); d_buffer_destroy(files); d_buffer_destroy(directories); return passed;
}

unsafe bool sh39_benchmark_portfolio_catalog(text root, ref Sh39ContentSet members, ref DBuffer catalog) {
    sh39_content_gate_set_sort(members); d_put_byte(catalog, 91); usize index = 0; bool passed = true;
    while passed && index < members.count {
        text relative = sh39_content_gate_set_at(members, index); text filename = sh39_resources_join(root, relative);
        DBuffer digest = d_buffer_create(65);
        passed = sh39_content_gate_path_safe(root, relative) && cli_workflow_sha256(filename, digest);
        if index != 0 { d_put_byte(catalog, 44); }
        d_put(catalog, "{\"path\":"); sh39_json_text(catalog, relative);
        d_put(catalog, ",\"sha256\":"); sh39_json_text(catalog, d_buffer_text(digest)); d_put_byte(catalog, 125);
        d_buffer_destroy(digest); sh28_platform_release_text(filename); index = index + 1;
    }
    d_put_byte(catalog, 93); return passed && catalog.ok;
}

unsafe bool sh39_benchmark_portfolio_project(text original, text scripts, ref DBuffer output) {
    Sh39ReferenceJson document = sh39_jcreate(original);
    bool passed = document.ok && sh39_jkind(document, 0, 1);
    usize count = sh39_jcount(document, 0); usize index = 0;
    bool runtime = false; bool standard = false; bool directory = false;
    d_put_byte(output, 123);
    while passed && index < count {
        usize key = sh39_jat(document, 0, index); text name = sh39_jstr(document, key);
        passed = passed && sh39_jfield(document, 0, name) == key + 1 && document.ok;
        if index != 0 { d_put_byte(output, 44); }
        sh39_json_text(output, name); d_put_byte(output, 58);
        if name == "output_directory" { sh39_json_text(output, "build"); directory = true; }
        else if name == "runtime_directory" || name == "standard_library_directory" {
            text relative = sh39_jstr(document, key + 1); text joined = sh39_workflow_join(scripts, relative);
            text absolute = sh39_workflow_absolute(joined); passed = relative != "" && absolute != "";
            sh39_json_text(output, absolute); sh28_platform_release_text(joined); sh28_platform_release_text(absolute);
            if name == "runtime_directory" { runtime = true; } else { standard = true; }
        } else { d_put(output, sh39_jraw(document, key + 1)); }
        index = index + 1;
    }
    if !directory { if count != 0 { d_put_byte(output, 44); } d_put(output, "\"output_directory\":\"build\""); }
    d_put(output, "}\n"); passed = passed && runtime && standard && document.ok && output.ok;
    sh39_jdestroy(document); return passed;
}

unsafe bool sh39_benchmark_portfolio_snapshot(text root, text scripts, text folder, usize design,
    ref Sh39ContentSet members, text project, ref DBuffer catalog) {
    bool passed = sh39_library_mkdir(folder);
    usize index = 0;
    while passed && index < members.count {
        text relative = sh39_content_gate_set_at(members, index);
        text source = sh39_resources_join(scripts, relative); text target = sh39_resources_join(folder, relative);
        cli_release_ensure_directory(path.directory(target));
        passed = sh39_content_gate_path_safe(scripts, relative) && sh39_content_gate_copy(source, target);
        sh28_platform_release_text(source); sh28_platform_release_text(target); index = index + 1;
    }
    index = 0;
    while passed && design == 0 && index < 7 {
        text field = sh39_benchmark_portfolio_field(index);
        DBuffer revision = d_buffer_create(1024); DBuffer source = d_buffer_create(2097152);
        d_put(revision, sh39_benchmark_portfolio_base()); d_put(revision, ":OpenC-1.0/compiler/selfhost/"); d_put(revision, field);
        text target = sh39_resources_join(folder, field);
        passed = revision.ok && sh39_benchmark_portfolio_git(root, "show", d_buffer_text(revision), "", source);
        if passed { status written = file.write_bytes(target, source.data, source.length); passed = written.ok; }
        sh28_platform_release_text(target); d_buffer_destroy(revision); d_buffer_destroy(source); index = index + 1;
    }
    if passed && design == 2 {
        text target = sh39_resources_join(folder, "source/backend_emit.p");
        DBuffer original = d_buffer_create(2097152); DBuffer serial = d_buffer_create(2097152);
        passed = sh39_content_gate_read(target, 2097152, original) &&
            sh39_benchmark_portfolio_serial(d_buffer_text(original), serial);
        if passed { status written = file.write_bytes(target, serial.data, serial.length); passed = written.ok; }
        sh28_platform_release_text(target); d_buffer_destroy(original); d_buffer_destroy(serial);
    }
    text manifest = sh39_resources_join(folder, "openc.project.json");
    passed = passed && sh39_write_new(manifest, project); sh28_platform_release_text(manifest);
    Sh39ContentSet snapshot_members = sh39_content_gate_set();
    passed = passed && sh39_benchmark_portfolio_walk(folder, "source", 0, snapshot_members) &&
        sh39_benchmark_portfolio_catalog(folder, snapshot_members, catalog);
    sh39_content_gate_set_destroy(reinterpret(ptr byte, &snapshot_members));
    return passed;
}
