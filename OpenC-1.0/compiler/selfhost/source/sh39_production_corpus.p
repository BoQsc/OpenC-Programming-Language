import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_production_shape(text request) {
    if !sh39_release_object(request, "\nschema\nroot\noutput\ncompiler\ncomparators\nruns\nsource_chunks\n", 7) || sh39_library_field(request, "schema") != "openc.sh39.production_corpus_request.v1" || sh39_library_field(request, "root") == "" || sh39_library_field(request, "output") == "" || sh39_library_field(request, "compiler") == "" { return false; }
    usize runs = sh39_release_positive(request, "runs"); text chunks = sh39_library_raw(request, "source_chunks"); text tools = sh39_library_raw(request, "comparators");
    if runs < 3 || runs > 31 || (chunks != "1" && chunks != "2" && chunks != "4" && chunks != "\"auto\"" && chunks != "\"default\"") || !sh39_release_object(tools, "\nmsvc\nclang\nldc\ndmd\n", 4) { return false; }
    usize index = 1;
    while index < 5 { text name = sh39_production_tool(index); if sh39_library_raw(tools, name) != "null" && sh39_library_field(tools, name) == "" { return false; } index = index + 1; }
    return true;
}

unsafe bool sh39_production_run(text request, ref DBuffer report) {
    if !sh39_production_shape(request) { return false; }
    text root_input = sh39_decoded_field(request, "root"); text output_input = sh39_decoded_field(request, "output"); text compiler_input = sh39_decoded_field(request, "compiler");
    text root = sh39_workflow_absolute(root_input); text output = sh39_workflow_absolute(output_input); text compiler = sh39_workflow_absolute(compiler_input);
    sh28_platform_release_text(root_input); sh28_platform_release_text(output_input); sh28_platform_release_text(compiler_input);
    if root == "" || output == "" || compiler == "" { if root != "" { sh28_platform_release_text(root); } if output != "" { sh28_platform_release_text(output); } if compiler != "" { sh28_platform_release_text(compiler); } return false; }
    scope sh28_platform_release_text(root); scope sh28_platform_release_text(output); scope sh28_platform_release_text(compiler);
    if sh39_library_attributes(output) != 4294967295 { return false; }
    text tools = sh39_library_raw(request, "comparators"); text[5] paths = {compiler, "", "", "", ""}; usize[5] available = {0, 0, 0, 0, 0}; usize tool_count = 0; usize index = 0;
    DBuffer identities = d_buffer_create(65536); d_put_byte(identities, 123); bool ready = true;
    while index < 5 {
        text name = sh39_production_tool(index);
        if index != 0 && sh39_library_raw(tools, name) != "null" { text decoded = sh39_decoded_field(tools, name); paths[index] = sh39_workflow_absolute(decoded); sh28_platform_release_text(decoded); ready = ready && paths[index] != ""; }
        if index != 0 { d_put_byte(identities, 44); } cli_json_text(identities, name); d_put(identities, ":{\"path\":"); cli_json_text(identities, paths[index]); DBuffer digest = d_buffer_create(65);
        bool present = paths[index] != "";
        if present { ready = cli_workflow_sha256(paths[index], digest) && ready; available[tool_count] = index; tool_count = tool_count + 1; }
        d_put(identities, ",\"available\":"); native_put_bool(identities, present); d_put(identities, ",\"sha256\":"); cli_json_text(identities, d_buffer_text(digest)); d_put_byte(identities, 125); d_buffer_destroy(digest); index = index + 1;
    }
    d_put_byte(identities, 125);
    text golden_path = sh39_reference_path(root, "tests/sh39/retention/source-golden.json"); DBuffer golden = sh39_library_read(golden_path, 1048576); scope sh28_platform_release_text(golden_path);
    DBuffer bindings = d_buffer_create(65536); DBuffer executor = d_buffer_create(65);
    ready = ready && identities.ok && tool_count != 0 && golden.ok && sh39_retention_sources(root, golden_path) && sh39_library_hash(sh39_reference_path(root, "compiler/selfhost/benchmark_sh27_production.py"), "253303caea3ee1099b74647a905596cba4a5458d433c5330660bbaaa1da85dcd") && cli_workflow_sha256(process.executable_path(), executor);
    bool created = ready && cli_release_ensure_directory(path.directory(output)) && sh39_library_mkdir(output);
    text sources = sh39_reference_path(output, "sources"); text observations = sh39_reference_path(output, "observations"); scope sh28_platform_release_text(sources); scope sh28_platform_release_text(observations);
    ready = created && sh39_library_mkdir(sources) && sh39_library_mkdir(observations);
    usize runs = sh39_release_positive(request, "runs"); text chunks = sh39_library_raw(request, "source_chunks"); if chunks == "\"auto\"" { chunks = "auto"; } if chunks == "\"default\"" { chunks = "default"; }
    d_put(report, "{\"schema\":\"openc.sh39.production_corpus.v1\",\"scope\":\"four primary synthetic workloads only; not full legacy production-driver replacement\",\"implementation_language\":\"OpenC\",\"foreign_workflow_runtime_invoked\":false,\"qualification_claimed\":false,\"legacy_driver_replacement_complete\":false,\"executing_tool_sha256\":"); cli_json_text(report, d_buffer_text(executor)); sh39_assessment_json(report);
    d_put(report, ",\"tools\":"); d_put(report, d_buffer_text(identities)); d_put(report, ",\"source_chunks\":"); d_put(report, sh39_library_raw(request, "source_chunks")); d_put(report, ",\"runs_per_cell\":"); d_put_usize(report, runs); d_put(report, ",\"compiler_private_limit_bytes\":536870912,\"compiler_working_set_limit_bytes\":536870912,\"run_order\":\"available tools rotated by workload and run\",\"cells\":[");
    usize workload = 0; usize completed_cells = 0; usize attempted_cells = 0; usize warnings = 0; bool all = ready;
    while ready && workload < 4 {
        text name = sh39_retention_name(workload); text input_root = sh39_reference_path(sources, name); text results_root = sh39_reference_path(observations, name);
        text openc = sh39_reference_path(input_root, "openc"); text c_sources = sh39_reference_path(input_root, "c"); text d_sources = sh39_reference_path(input_root, "d");
        bool prepared = sh39_library_mkdir(input_root) && sh39_library_mkdir(results_root) && sh39_retention_generate(openc, workload) && sh39_retention_input_valid(openc, d_buffer_text(golden), workload) && sh39_production_generate(openc, c_sources, workload, 1, bindings) && sh39_production_generate(openc, d_sources, workload, 2, bindings);
        usize[5] counts = {0, 0, 0, 0, 0}; usize[5] attempts = {0, 0, 0, 0, 0}; bool[5] valid = {true, true, true, true, true}; usize run = 0;
        ptr f64 metrics = reinterpret(ptr f64, memory.alloc(1240)); if metrics == null { prepared = false; }
        index = 0; while metrics != null && index < 155 { *(metrics + index) = 0.0; index = index + 1; }
        index = 0; while prepared && index < tool_count { text destination = sh39_reference_path(results_root, sh39_production_tool(available[index])); prepared = sh39_library_mkdir(destination); sh28_platform_release_text(destination); index = index + 1; }
        while prepared && run < runs {
            usize position = 0;
            while position < tool_count {
                usize selected = available[(position + run + workload) % tool_count]; text tool = sh39_production_tool(selected);
                if valid[selected] {
                    text inputs = openc; if selected == 1 || selected == 2 { inputs = c_sources; } else if selected > 2 { inputs = d_sources; }
                    text cell = sh39_reference_path(results_root, tool); f64 seconds = 0.0;
                    bool sampled = sh39_production_sample(tool, paths[selected], inputs, cell, workload, run, chunks, seconds); attempts[selected] = attempts[selected] + 1;
                    if sampled { *(metrics + selected * 31 + counts[selected]) = seconds; counts[selected] = counts[selected] + 1; } else { valid[selected] = false; }
                    sh28_platform_release_text(cell);
                }
                position = position + 1;
            }
            run = run + 1;
        }
        f64[5] medians = {0.0, 0.0, 0.0, 0.0, 0.0}; index = 0;
        while metrics != null && index < tool_count { usize selected = available[index]; if counts[selected] != 0 { medians[selected] = sh39_benchmark_portfolio_median(metrics + selected * 31, counts[selected]); } index = index + 1; }
        index = 0;
        while index < 5 {
            if workload != 0 || index != 0 { d_put_byte(report, 44); } d_put(report, "{\"workload\":"); cli_json_text(report, name); d_put(report, ",\"tool\":"); cli_json_text(report, sh39_production_tool(index)); d_put(report, ",\"available\":"); native_put_bool(report, paths[index] != ""); d_put(report, ",\"attempted_runs\":"); d_put_usize(report, attempts[index]); d_put(report, ",\"completed_runs\":"); d_put_usize(report, counts[index]); d_put(report, ",\"median_seconds\":"); sh39_benchmark_portfolio_number(report, medians[index]);
            bool passed = prepared && valid[index] && counts[index] == runs;
            if paths[index] != "" { attempted_cells = attempted_cells + 1; all = passed && all; if passed { completed_cells = completed_cells + 1; } }
            d_put(report, ",\"openc_to_comparator_ratio\":");
            if index != 0 && medians[index] > 0.0 && medians[0] > 0.0 { f64 ratio = medians[0] / medians[index]; sh39_benchmark_portfolio_number(report, ratio); if ratio > 1.25 { warnings = warnings + 1; } } else { d_put(report, "null"); }
            d_put(report, ",\"status\":"); if paths[index] == "" { cli_json_text(report, "UNAVAILABLE_EXTERNAL_COMPARATOR"); } else { sh39_put_status(report, passed); } d_put_byte(report, 125); index = index + 1;
        }
        all = all && prepared && sh39_retention_input_valid(openc, d_buffer_text(golden), workload);
        memory.free(reinterpret(ptr byte, metrics)); sh28_platform_release_text(input_root); sh28_platform_release_text(results_root); sh28_platform_release_text(openc); sh28_platform_release_text(c_sources); sh28_platform_release_text(d_sources); workload = workload + 1;
    }
    bool unchanged = ready && sh39_platform_unchanged(bindings) && sh39_hash_matches(process.executable_path(), d_buffer_text(executor)); index = 0;
    while index < tool_count { usize selected = available[index]; unchanged = unchanged && sh39_hash_matches(paths[selected], sh39_library_field(sh39_library_raw(d_buffer_text(identities), sh39_production_tool(selected)), "sha256")); index = index + 1; }
    bool functional = all && unchanged && workload == 4 && completed_cells == tool_count * 4;
    d_put(report, "],\"expected_primary_cells\":20,\"attempted_primary_cells\":"); d_put_usize(report, attempted_cells); d_put(report, ",\"passed_primary_cells\":"); d_put_usize(report, completed_cells); d_put(report, ",\"missing_comparator_cells\":"); d_put_usize(report, (5 - tool_count) * 4); d_put(report, ",\"comparative_warning_count\":"); d_put_usize(report, warnings); d_put(report, ",\"original_ratio_target\":1.25,\"source_and_tools_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"all_available_tools_functional\":"); native_put_bool(report, functional); d_put(report, ",\"full_legacy_runtime_edit_parallel_and_scaling_lanes_included\":false,\"status\":");
    if !functional { cli_json_text(report, "FAIL"); } else if tool_count != 5 { cli_json_text(report, "PARTIAL_COMPARATOR_SET"); } else { cli_json_text(report, "PRIMARY_CORPUS_COMPLETE"); } d_put(report, "}\n");
    bool written = created && report.ok && sh39_write_new(sh39_reference_path(output, "report.json"), d_buffer_text(report));
    index = 1; while index < 5 { if paths[index] != "" { sh28_platform_release_text(paths[index]); } index = index + 1; }
    d_buffer_destroy(identities); d_buffer_destroy(golden); d_buffer_destroy(bindings); d_buffer_destroy(executor); return functional && written;
}

unsafe i32 sh39_production_corpus_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool production-corpus REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576); DBuffer report = d_buffer_create(16777216);
    if !request.ok || !sh39_production_shape(d_buffer_text(request)) { d_buffer_destroy(request); d_buffer_destroy(report); return 64; }
    bool passed = sh39_production_run(d_buffer_text(request), report); io.print(d_buffer_text(report)); d_buffer_destroy(request); d_buffer_destroy(report); if passed { return 0; } return 1;
}
