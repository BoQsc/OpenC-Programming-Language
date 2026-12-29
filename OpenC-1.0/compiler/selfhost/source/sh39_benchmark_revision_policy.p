import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39BenchmarkRevisionOptions {
    text root; text seed; text baseline; text output; text workload; usize pairs;
    bool allow_difference; bool require_gain; usize started;
}

text sh39_benchmark_revision_authority(usize index) {
    if index == 0 { return ".github/workflows/openc-performance-paired.yml"; }
    if index == 1 { return "OpenC-1.0/compiler/selfhost/benchmark_sh27_paired_revision.py"; }
    if index == 2 { return "OpenC-1.0/compiler/selfhost/benchmark_sh27_production.py"; }
    if index == 3 { return "OpenC-1.0/compiler/selfhost/windows_process_measure.py"; }
    return "OpenC-1.0/benchmarks/sh27/CORPUS.json";
}
text sh39_benchmark_revision_authority_hash(usize index) {
    if index == 0 { return "b4278701b7b417ec1162ff99938419676888ce11ef3fcde39a01484909145265"; }
    if index == 1 { return "6faff0bc68101ef719bdcf60ca5edad7eb8b8eb4ab047c401da411b0b7e09d97"; }
    if index == 2 { return "253303caea3ee1099b74647a905596cba4a5458d433c5330660bbaaa1da85dcd"; }
    if index == 3 { return "0f4ea55d2ed830779c82b8e4518d44e9b7e31cf94c10e2b4fdcdba6db249ba8c"; }
    return "ac35a710344f247454efdd039c13e6a84809fc97e9dc96cd49cd70b42361ef61";
}

unsafe text sh39_benchmark_revision_environment(text name) {
    ptr byte wide = sh28_platform_utf16(name); ptr byte data = memory.alloc(65536);
    if wide == null || data == null { memory.free(wide); memory.free(data); return ""; }
    scope memory.free(wide); scope memory.free(data);
    usize returned = 0; usize[3] arguments = {sh28_address(wide), sh28_address(data), 32768};
    status queried = sh39_host_call("GetEnvironmentVariableW", reinterpret(ptr byte, &arguments), 3, returned);
    if !queried.ok || returned == 0 || returned >= 32768 { return ""; }
    Sh28Bytes decoded = sh28_bytes(returned * 4 + 1); sh28_from_wide(decoded, data, returned);
    if !decoded.ok { sh28_free(decoded); return ""; } return sh28_view(decoded);
}

unsafe bool sh39_benchmark_revision_parse_count(text value, ref usize count) {
    if value == "" || text.byte_length(value) > 2 { return false; } count = 0; usize index = 0;
    while index < text.byte_length(value) {
        u8 digit = byte_at_or_zero(value, index); if !is_digit(digit) { return false; }
        count = count * 10 + cast(usize, digit - 48); index = index + 1;
    }
    return sh39_benchmark_revision_count(count);
}

unsafe bool sh39_benchmark_revision_options(ref Sh39BenchmarkRevisionOptions options) {
    options.baseline = sh39_benchmark_revision_environment("SH27_BASELINE_REF");
    text pairs = sh39_benchmark_revision_environment("SH27_PAIRS");
    options.workload = sh39_benchmark_revision_environment("SH27_WORKLOAD");
    if options.workload == "" { options.workload = "large_functions"; }
    if pairs == "" { options.pairs = 11; } else if !sh39_benchmark_revision_parse_count(pairs, options.pairs) { return false; }
    usize index = 2; usize seen = 0;
    while index < process.argument_count() {
        text value = process.argument(index); usize flag = 0;
        if cli_has_prefix(value, "--root=") { flag = 1; options.root = cli_remove_prefix(value, "--root="); }
        else if cli_has_prefix(value, "--seed=") { flag = 2; options.seed = cli_remove_prefix(value, "--seed="); }
        else if cli_has_prefix(value, "--baseline-ref=") { flag = 4; options.baseline = cli_remove_prefix(value, "--baseline-ref="); }
        else if cli_has_prefix(value, "--output=") { flag = 8; options.output = cli_remove_prefix(value, "--output="); }
        else if cli_has_prefix(value, "--pairs=") { flag = 16; if !sh39_benchmark_revision_parse_count(cli_remove_prefix(value, "--pairs="), options.pairs) { return false; } }
        else if cli_has_prefix(value, "--workload=") { flag = 32; options.workload = cli_remove_prefix(value, "--workload="); }
        else if value == "--allow-binary-difference" { flag = 64; options.allow_difference = true; }
        else if value == "--require-gain" { flag = 128; options.require_gain = true; }
        else { return false; }
        if (seen & flag) != 0 { return false; } seen = seen | flag; index = index + 1;
    }
    if (seen & 11) != 11 { return false; }
    return sh39_benchmark_revision_validate_options(options);
}

unsafe bool sh39_benchmark_revision_validate_options(ref Sh39BenchmarkRevisionOptions options) {
    if options.root == "" || options.seed == "" || options.output == "" || options.baseline == "" || text.byte_length(options.baseline) > 1024 ||
        (options.workload != "large_functions" && options.workload != "control_flow") { return false; }
    options.root = sh39_workflow_absolute(options.root); options.output = sh39_workflow_absolute(options.output);
    options.seed = sh39_workflow_absolute(options.seed);
    return options.root != "" && options.output != "" && options.seed != "";
}

unsafe bool sh39_benchmark_revision_request(text source, ref Sh39BenchmarkRevisionOptions options) {
    if text.byte_length(source) > 65536 || !sh39_release_object(source, "\nschema\nroot\nseed\nbaseline_ref\npairs\nworkload\noutput\nallow_binary_difference\nrequire_gain\n", 9) ||
        sh39_library_field(source, "schema") != "openc.sh39.paired_revision_request.v1" ||
        sh39_library_raw(source, "allow_binary_difference") != "true" || sh39_library_raw(source, "require_gain") != "true" { return false; }
    options.root = sh39_library_field(source, "root"); options.seed = sh39_library_field(source, "seed"); options.output = sh39_library_field(source, "output");
    options.baseline = sh39_library_field(source, "baseline_ref"); options.workload = sh39_library_field(source, "workload");
    options.allow_difference = true; options.require_gain = true;
    if !sh39_benchmark_revision_parse_count(sh39_library_field(source, "pairs"), options.pairs) { return false; }
    if cli_contains_byte(options.root, 0) || cli_contains_byte(options.seed, 0) || cli_contains_byte(options.output, 0) || cli_contains_byte(options.baseline, 0) { return false; }
    return sh39_benchmark_revision_validate_options(options);
}

unsafe bool sh39_benchmark_revision_request_contracts() {
    text source = "{\"schema\":\"openc.sh39.paired_revision_request.v1\",\"root\":\".\",\"seed\":\"seed.exe\",\"baseline_ref\":\"HEAD~1\",\"pairs\":\"11\",\"workload\":\"large_functions\",\"output\":\"build-output/pairs.json\",\"allow_binary_difference\":true,\"require_gain\":true}";
    Sh39BenchmarkRevisionOptions positive = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = false, started = 0};
    if !sh39_benchmark_revision_request(source, positive) || positive.pairs != 11 || !positive.allow_difference || !positive.require_gain || positive.baseline != "HEAD~1" { return false; }
    text[12] patterns = {"\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"pairs\":\"11\"", "\"require_gain\":true", "\"require_gain\":true", "\"require_gain\":true", "\"allow_binary_difference\":true", "\"large_functions\"", "\"HEAD~1\"", "\"require_gain\":true", "\"root\":\".\""};
    text[12] replacements = {"\"pairs\":11", "\"pairs\":\"2\"", "\"pairs\":\"32\"", "\"pairs\":\"999999999999999999999\"", "\"require_gain\":false", "\"require_gain\":\"true\"", "\"require_gain\":null", "\"allow_binary_difference\":false", "\"other\"", "\"\"", "\"require_gain\":true,\"unknown\":0", "\"root\":\".\",\"root\":\".\""};
    usize index = 0;
    while index < 12 {
        DBuffer changed = d_buffer_create(4096); sh39_library_replace(changed, source, patterns[index], replacements[index]);
        Sh39BenchmarkRevisionOptions negative = Sh39BenchmarkRevisionOptions{root = "", seed = "", baseline = "", output = "", workload = "", pairs = 11, allow_difference = false, require_gain = false, started = 0};
        bool rejected = changed.ok && !sh39_benchmark_revision_request(d_buffer_text(changed), negative); d_buffer_destroy(changed);
        if !rejected { return false; } index = index + 1;
    }
    return true;
}

unsafe usize sh39_benchmark_revision_remaining(ref Sh39BenchmarkRevisionOptions options, usize maximum) {
    usize elapsed = process.monotonic_milliseconds() - options.started;
    if elapsed >= 1200000 { return 0; } usize remaining = 1200000 - elapsed;
    if maximum != 0 && remaining > maximum { remaining = maximum; } return remaining;
}

unsafe bool sh39_benchmark_revision_pins(text root, ref DBuffer evidence) {
    bool passed = true; usize index = 0; d_put_byte(evidence, 91);
    while index < 5 {
        text relative = sh39_benchmark_revision_authority(index); text filename = sh39_resources_join(root, relative);
        DBuffer digest = d_buffer_create(65);
        bool matched = sh39_content_gate_path_safe(root, relative) && cli_workflow_sha256(filename, digest) &&
            d_buffer_text(digest) == sh39_benchmark_revision_authority_hash(index);
        if index != 0 { d_put_byte(evidence, 44); }
        d_put(evidence, "{\"path\":"); sh39_json_text(evidence, relative); d_put(evidence, ",\"sha256\":");
        sh39_json_text(evidence, d_buffer_text(digest)); d_put(evidence, ",\"expected_sha256\":");
        sh39_json_text(evidence, sh39_benchmark_revision_authority_hash(index)); d_put(evidence, ",\"matched\":");
        native_put_bool(evidence, matched); d_put_byte(evidence, 125); passed = matched && passed;
        d_buffer_destroy(digest); sh28_platform_release_text(filename); index = index + 1;
    }
    d_put_byte(evidence, 93); return passed && evidence.ok;
}

unsafe bool sh39_benchmark_revision_corpus(text root, text workload, ref DBuffer selected) {
    text filename = sh39_resources_join(root, "OpenC-1.0/benchmarks/sh27/CORPUS.json");
    DBuffer source = d_buffer_create(65536); bool passed = sh39_content_gate_read(filename, 65536, source);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source));
    passed = passed && document.ok && sh39_jget(document, 0, "schema") == "openc.sh27.production_corpus.v1";
    usize limits = sh39_jfield(document, 0, "limits"); usize rows = sh39_jfield(document, 0, "workloads");
    usize index = 0; Sh39ContentSet names = sh39_content_gate_set(); bool found = false;
    while passed && index < sh39_jcount(document, rows) {
        usize row = sh39_jat(document, rows, index); text identifier = sh39_jget(document, row, "id");
        usize files = sh39_jnumber(document, row, "source_files"); usize functions = sh39_jnumber(document, row, "functions_per_file");
        usize operations = sh39_jnumber(document, row, "operations_per_function"); text shape = "";
        usize shape_node = sh39_jfield(document, row, "shape"); if shape_node < document.nodes.length { shape = sh39_jstr(document, shape_node); }
        passed = identifier != "" && !sh39_content_gate_has(names, identifier) && sh39_content_gate_add(names, identifier) &&
            files >= 1 && files <= sh39_jnumber(document, limits, "maximum_source_files_per_workload") &&
            functions >= 1 && functions <= 10000 && files * functions <= sh39_jnumber(document, limits, "maximum_total_functions_per_workload") &&
            operations >= 1 && operations <= sh39_jnumber(document, limits, "maximum_operations_per_function") &&
            (shape == "" || shape == "arithmetic" || shape == "control_flow");
        if identifier == workload { d_put(selected, sh39_jraw(document, row)); found = true; }
        index = index + 1;
    }
    usize runtime = sh39_jfield(document, 0, "runtime_workload");
    passed = passed && !sh39_content_gate_has(names, sh39_jget(document, runtime, "id")) &&
        sh39_jget(document, runtime, "fixture") == "runtime" && sh39_jnumber(document, runtime, "iterations") == 64 &&
        sh39_jnumber(document, runtime, "allocation_bytes") == 4096 && sh39_jget(document, runtime, "output_file") == "sh27-runtime-payload.bin" &&
        sh39_jget(document, runtime, "expected_stdout_line") == "SH27_RUNTIME_OK" && found && document.ok && selected.ok;
    sh39_jdestroy(document); d_buffer_destroy(source); sh28_platform_release_text(filename);
    sh39_content_gate_set_destroy(reinterpret(ptr byte, &names)); return passed;
}

unsafe bool sh39_benchmark_revision_inputs(text root, ref DBuffer catalog) {
    Sh39ContentSet members = sh39_content_gate_set();
    bool passed = sh39_benchmark_portfolio_walk(root, "compiler/selfhost/source", 0, members) &&
        sh39_benchmark_portfolio_walk(root, "runtime", 0, members) &&
        sh39_benchmark_portfolio_walk(root, "standard_library", 0, members) &&
        sh39_content_gate_add(members, "compiler/selfhost/openc.project.json");
    text project = sh39_resources_join(root, "compiler/selfhost/openc.project.json"); DBuffer source = d_buffer_create(2097152);
    passed = passed && sh39_content_gate_read(project, 2097152, source);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source)); text manifest = "";
    usize manifest_node = sh39_jfield(document, 0, "windows_manifest"); if manifest_node < document.nodes.length { manifest = sh39_jstr(document, manifest_node); }
    if manifest != "" {
        text member = sh39_resources_join("compiler/selfhost", manifest);
        passed = passed && sh39_relative_safe(member) && sh39_content_gate_add(members, member); sh28_platform_release_text(member);
    }
    passed = passed && document.ok && sh39_benchmark_portfolio_catalog(root, members, catalog);
    sh39_jdestroy(document); d_buffer_destroy(source); sh28_platform_release_text(project);
    sh39_content_gate_set_destroy(reinterpret(ptr byte, &members)); return passed;
}
