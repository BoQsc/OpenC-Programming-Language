import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39FastPair { Sh28Host host; Sh28Child first; Sh28Child second; }

usize sh39_fast_lane(text name) {
    text[13] names = {"evaluator", "module-graph-windows", "cli-regression", "project-regression", "lsp", "semantic-lsp",
        "sh37-language", "sh37-libraries", "sh37-console", "sh37-programs-native", "sh37-programs-script", "sh37-generator-tests", "sh38-contract-tests"};
    usize index = 0;
    while index < 13 { if names[index] == name { return index % 2; } index = index + 1; }
    return 2;
}

unsafe void sh39_fast_pair_destroy(ptr byte owner) {
    ref Sh39FastPair state = *reinterpret(ptr Sh39FastPair, owner);
    sh28_child_free(state.host, state.second); sh28_child_free(state.host, state.first); sh28_host_free(state.host);
}

unsafe bool sh39_fast_pair(text first_command, text second_command, usize timeout) {
    Sh39FastPair state = Sh39FastPair{host = sh28_host(), first = sh28_child(), second = sh28_child()};
    ptr byte owner = reinterpret(ptr byte, &state); scope sh39_fast_pair_destroy(owner);
    if !sh28_child_start(state.host, state.first, first_command, false, 80, 25) { return false; }
    if !sh28_child_start(state.host, state.second, second_command, false, 80, 25) { return false; }
    sh28_child_eof(state.host, state.first); sh28_child_eof(state.host, state.second);
    usize started = process.monotonic_milliseconds(); bool okay = true;
    while state.first.running || state.second.running {
        sh28_child_tick(state.host, state.first); sh28_child_tick(state.host, state.second);
        if state.first.failed || state.second.failed || state.first.read.length != 0 || state.second.read.length != 0 ||
            (!state.first.running && state.first.exit_code != 0) || (!state.second.running && state.second.exit_code != 0) ||
            process.monotonic_milliseconds() - started > timeout { okay = false; break; }
        sh39_capture_sleep(2);
    }
    return okay && !state.first.running && !state.second.running && state.first.exit_code == 0 && state.second.exit_code == 0;
}

unsafe bool sh39_fast_barrier(text own_path, text peer_path, usize timeout) {
    if !sh39_write_new(own_path, "started\n") { return false; }
    usize started = process.monotonic_milliseconds();
    while sh39_library_attributes(peer_path) == 4294967295 {
        if process.monotonic_milliseconds() - started > timeout { return false; } sh39_capture_sleep(2);
    }
    return true;
}

unsafe void sh39_fast_command(ref DBuffer command, ref Sh39Options options, text output, text lane) {
    cli_workflow_command_start(command, options.compiler, "tool qualify");
    cli_workflow_command_named_argument(command, "--root=", options.root);
    cli_workflow_command_named_argument(command, "--output=", output);
    cli_workflow_command_named_argument(command, "--compiler=", options.compiler);
    cli_workflow_command_named_argument(command, "--gate=", lane);
    cli_workflow_command_named_argument(command, "--source-freeze=", options.freeze);
    cli_workflow_command_named_argument(command, "--bootstrap-report=", options.bootstrap);
    cli_workflow_command_named_argument(command, "--baseline=", options.baseline);
    cli_workflow_command_named_argument(command, "--source-project=", options.source_project);
}

unsafe i32 sh39_fast_worker(ref Sh39Options options) {
    usize lane = 0; if options.gate == "__sh39-fast-lane-1" { lane = 1; }
    text lane_directory = options.output; text parent = path.directory(lane_directory);
    text peer = sh39_workflow_join(parent, "fast-lane-1/started");
    if lane == 1 { peer = sh39_workflow_join(parent, "fast-lane-0/started"); }
    scope sh28_platform_release_text(peer);
    DBuffer image = d_buffer_create(65); DBuffer frozen = d_buffer_create(65); DBuffer bootstrap = d_buffer_create(65);
    ptr byte image_owner = reinterpret(ptr byte, &image); scope d_buffer_destroy_owner(image_owner);
    ptr byte frozen_owner = reinterpret(ptr byte, &frozen); scope d_buffer_destroy_owner(frozen_owner);
    ptr byte bootstrap_owner = reinterpret(ptr byte, &bootstrap); scope d_buffer_destroy_owner(bootstrap_owner);
    if options.freeze == "" || options.bootstrap == "" || options.baseline == "" || options.inventory_only || options.freeze_only ||
        !cli_workflow_sha256(options.compiler, image) || !sh39_hash_matches(cli_self_executable(), d_buffer_text(image)) ||
        !cli_workflow_sha256(options.freeze, frozen) || !cli_workflow_sha256(options.bootstrap, bootstrap) ||
        !sh39_qualification_select_project(options, d_buffer_text(image)) || !sh39_frozen_matches(options.root, options.freeze) { return 1; }
    text started = sh39_workflow_join(lane_directory, "started"); scope sh28_platform_release_text(started);
    if !sh39_fast_barrier(started, peer, 30000) { return 1; }
    options.output = parent;
    DBuffer rows = d_buffer_create(262144); ptr byte rows_owner = reinterpret(ptr byte, &rows); scope d_buffer_destroy_owner(rows_owner);
    d_put(rows, "{\"schema\":\"openc.sh39.fast_lane.v1\",\"lane\":"); d_put_usize(rows, lane);
    d_put(rows, ",\"compiler_sha256\":"); cli_json_text(rows, d_buffer_text(image));
    d_put(rows, ",\"source_freeze_sha256\":"); cli_json_text(rows, d_buffer_text(frozen));
    d_put(rows, ",\"barrier_joined\":true,\"rows\":[");
    usize index = 0; usize completed = 0;
    while index < sh39_required_gate_count() {
        text name = sh39_qualification_gate_name(index);
        if sh39_fast_lane(name) == lane {
            if completed != 0 { d_put_byte(rows, 44); }
            d_put(rows, "{\"name\":"); cli_json_text(rows, name);
            bool unchanged = sh39_hash_matches(options.compiler, d_buffer_text(image)) &&
                sh39_hash_matches(options.bootstrap, d_buffer_text(bootstrap)) && sh39_frozen_matches(options.root, options.freeze);
            bool passed = unchanged && sh39_qualification_owned_gate(options, index, d_buffer_text(image), rows);
            passed = passed && sh39_hash_matches(options.compiler, d_buffer_text(image)) &&
                sh39_hash_matches(options.bootstrap, d_buffer_text(bootstrap)) && sh39_frozen_matches(options.root, options.freeze);
            d_put(rows, ",\"status\":"); sh39_put_status(rows, passed); d_put_byte(rows, 125); completed = completed + 1;
        }
        index = index + 1;
    }
    d_put(rows, "],\"completed\":"); d_put_usize(rows, completed); d_put(rows, "}\n");
    text report = sh39_workflow_join(lane_directory, "report.json"); scope sh28_platform_release_text(report);
    if !rows.ok || completed != 7 - lane || !sh39_write_new(report, d_buffer_text(rows)) { return 1; }
    return 0;
}

unsafe bool sh39_fast_lane_report(text source, usize lane, text image, text frozen) {
    if !sh39_json_valid(source) || sh39_json_field(source, "schema") != "\"openc.sh39.fast_lane.v1\"" ||
        sh39_json_integer(source, "lane") != lane || sh39_json_integer(source, "completed") != 7 - lane ||
        sh39_json_field(source, "barrier_joined") != "true" || !sh39_qualification_text_field(source, "compiler_sha256", image) ||
        !sh39_qualification_text_field(source, "source_freeze_sha256", frozen) { return false; }
    JsonState sequence = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(source, "rows"); usize index = 0;
    while index < sh39_required_gate_count() {
        text name = sh39_qualification_gate_name(index);
        if sh39_fast_lane(name) == lane {
            text row = sh39_scripting_next(rows, sequence); text status_value = sh39_json_field(row, "status");
            if !sh39_qualification_text_field(row, "name", name) || (status_value != "\"PASS\"" && status_value != "\"FAIL\"") { return false; }
        }
        index = index + 1;
    }
    return !sequence.failed && sh39_scripting_next(rows, sequence) == "";
}

unsafe bool sh39_fast_phase(ref Sh39Options options, text image, text frozen, ref DBuffer first, ref DBuffer second) {
    text first_directory = sh39_workflow_join(options.output, "fast-lane-0"); scope sh28_platform_release_text(first_directory);
    text second_directory = sh39_workflow_join(options.output, "fast-lane-1"); scope sh28_platform_release_text(second_directory);
    if sh39_library_attributes(first_directory) != 4294967295 || sh39_library_attributes(second_directory) != 4294967295 { return false; }
    DBuffer first_command = d_buffer_create(32768); DBuffer second_command = d_buffer_create(32768);
    sh39_fast_command(first_command, options, first_directory, "__sh39-fast-lane-0");
    sh39_fast_command(second_command, options, second_directory, "__sh39-fast-lane-1");
    bool joined = first_command.ok && second_command.ok && sh39_fast_pair(d_buffer_text(first_command), d_buffer_text(second_command), 3600000);
    d_buffer_destroy(first_command); d_buffer_destroy(second_command);
    text first_path = sh39_workflow_join(first_directory, "report.json"); scope sh28_platform_release_text(first_path);
    text second_path = sh39_workflow_join(second_directory, "report.json"); scope sh28_platform_release_text(second_path);
    DBuffer first_read = sh39_gate_read(first_path, 262144); DBuffer second_read = sh39_gate_read(second_path, 262144);
    bool valid = joined && first_read.ok && second_read.ok &&
        sh39_fast_lane_report(d_buffer_text(first_read), 0, image, frozen) && sh39_fast_lane_report(d_buffer_text(second_read), 1, image, frozen);
    if valid { d_put(first, d_buffer_text(first_read)); d_put(second, d_buffer_text(second_read)); }
    d_buffer_destroy(first_read); d_buffer_destroy(second_read); return valid && first.ok && second.ok;
}

unsafe bool sh39_fast_result(text lane_report, text name, ref DBuffer row) {
    JsonState sequence = JsonState{cursor = 0, failed = false}; text rows = sh39_json_field(lane_report, "rows");
    while !sequence.failed {
        text worker = sh39_scripting_next(rows, sequence); if worker == "" { return false; }
        if sh39_qualification_text_field(worker, "name", name) {
            d_put(row, ",\"parallel_worker_row\":"); d_put(row, worker);
            return row.ok && sh39_json_field(worker, "status") == "\"PASS\"";
        }
    }
    return false;
}
