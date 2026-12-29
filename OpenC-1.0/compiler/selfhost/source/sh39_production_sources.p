import system.memory;
import system.path;
import system.text;

text sh39_production_tool(usize index) {
    if index == 0 { return "openc"; } if index == 1 { return "msvc"; } if index == 2 { return "clang"; } if index == 3 { return "ldc"; } return "dmd";
}

unsafe text sh39_production_filename(usize index, usize language) {
    DBuffer name = d_buffer_create(64); d_put(name, "source_"); sh39_retention_pad(name, index, 4);
    if language == 0 { d_put(name, ".p"); } else if language == 1 { d_put(name, ".c"); } else { d_put(name, ".d"); }
    return d_buffer_text(name);
}

unsafe bool sh39_production_translate(text source, usize language, ref DBuffer target) {
    if language != 1 && language != 2 { return false; }
    DBuffer first = d_buffer_create(text.byte_length(source) * 2 + 64); DBuffer typed = d_buffer_create(text.byte_length(source) * 2 + 64);
    text integer = "long"; if language == 1 { integer = "long long"; }
    sh39_library_replace(first, source, "i64", integer); sh39_library_replace(typed, d_buffer_text(first), "i32", "int");
    usize cursor = 0;
    while cursor < typed.length && target.ok {
        usize end = cursor; while end < typed.length && *(typed.data + end) != cast(byte, 10) { end = end + 1; }
        text line = text.from_utf8(typed.data + cursor, end - cursor); usize prefix = 0;
        if cli_has_prefix(line, "    if ") { prefix = 7; } else if cli_has_prefix(line, "    while ") { prefix = 10; }
        if prefix == 0 { d_put(target, line); }
        else {
            usize brace = prefix; while brace < text.byte_length(line) && byte_at_or_zero(line, brace) != 123 { brace = brace + 1; }
            if brace <= prefix || brace == text.byte_length(line) || byte_at_or_zero(line, brace - 1) != 32 { target.ok = false; break; }
            d_put(target, project_slice(line, 0, prefix)); d_put_byte(target, 40); d_put(target, project_slice(line, prefix, brace - prefix - 1)); d_put(target, ") "); d_put(target, project_slice(line, brace, text.byte_length(line) - brace));
        }
        if end < typed.length { d_put_byte(target, 10); } cursor = end + 1;
    }
    bool passed = first.ok && typed.ok && target.ok; d_buffer_destroy(first); d_buffer_destroy(typed); return passed;
}

unsafe bool sh39_production_generate(text openc, text output, usize workload, usize language, ref DBuffer bindings) {
    if workload >= 4 || language == 0 || language > 2 || !sh39_library_mkdir(output) { return false; }
    bool passed = true; usize index = 0;
    while passed && index < sh39_retention_files(workload) {
        text input_name = sh39_production_filename(index, 0); text output_name = sh39_production_filename(index, language);
        text input = sh39_reference_path(openc, input_name); text destination = sh39_reference_path(output, output_name);
        DBuffer source = sh39_library_read(input, 1048576); DBuffer translated = d_buffer_create(2097152);
        if language == 2 { d_put(translated, "module sh27_source_"); sh39_retention_pad(translated, index, 4); d_put(translated, ";\n\n"); }
        bool converted = source.ok && sh39_production_translate(d_buffer_text(source), language, translated);
        passed = converted && translated.ok && sh39_write_new(destination, d_buffer_text(translated)) && sh39_library_hash_input(destination, 2097152, bindings);
        d_buffer_destroy(source); d_buffer_destroy(translated); sh28_platform_release_text(input_name); sh28_platform_release_text(output_name); sh28_platform_release_text(input); sh28_platform_release_text(destination); index = index + 1;
    }
    return passed && index == sh39_retention_files(workload) && bindings.ok;
}

unsafe bool sh39_production_command(ref DBuffer command, text tool, text executable, text inputs, text output, text timing, usize workload, text chunks) {
    sh39_host_quote(command, executable);
    if tool == "openc" {
        if chunks == "default" { d_put(command, " build"); } else { d_put(command, " artifact --kind=exe"); sh39_content_gate_named(command, "--source-chunks=", chunks); }
        sh39_content_gate_named(command, "--project=", sh39_reference_path(inputs, "openc.project.json")); sh39_content_gate_named(command, "--output=", output); sh39_content_gate_named(command, "--timings=", timing); return command.ok;
    }
    usize language = 2;
    if tool == "msvc" || tool == "clang" { language = 1; d_put(command, " /nologo /O2 /std:c17 /Brepro"); }
    else if tool == "dmd" { d_put(command, " -O -release -boundscheck=off"); }
    else if tool == "ldc" { d_put(command, " -O2 -release -boundscheck=off"); }
    else { return false; }
    usize index = 0;
    while index < sh39_retention_files(workload) {
        text name = sh39_production_filename(index, language); text source = sh39_reference_path(inputs, name); d_put_byte(command, 32); sh39_host_quote(command, source); sh28_platform_release_text(name); sh28_platform_release_text(source); index = index + 1;
    }
    if language == 1 { sh39_content_gate_named(command, "/Fe:", output); }
    else { sh39_content_gate_named(command, "-of=", output); sh39_content_gate_named(command, "-od=", path.directory(output)); }
    return command.ok;
}
