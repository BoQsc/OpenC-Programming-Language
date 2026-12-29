import system.memory;
import system.process;
import system.text;

text sh39_network_inventory_digest() { return "8160ae98b4c031247e04f611c8eca4a793be73fc17135ddde93bf4969314ffb3"; }

unsafe bool sh39_network_bindings(text root, ref DBuffer bindings) {
    text[16] files = {"compiler/selfhost/verify_sh38_network.py", "programs/SH38_HTTP_SERVICE/main.p", "programs/SH38_HTTP_SERVICE/openc.project.json", "programs/SH38_HTTP_SERVICE/README.md", "standard_library/openc.project.json",
        "proposals/0002-friendly-scripting/fixtures/network-load-profile.json", "standard_library/system.http/tests/certificate.pem", "standard_library/system.http/tests/key.pem", "tests/sh39/network-gates/inventory.json",
        "compiler/selfhost/source/sh39_network_gates.p", "compiler/selfhost/source/sh39_network_platform.p", "compiler/selfhost/source/sh39_network_tls.p", "compiler/selfhost/source/sh39_network_profile.p", "compiler/selfhost/source/sh39_network_load.p", "compiler/selfhost/source/sh39_network_functional.p", "compiler/selfhost/source/sh39_network_server.p"};
    bool okay = true; usize index = 0; while index < 16 { okay = sh39_library_hash_input(sh39_library_join(root, files[index]), 131072, bindings) && okay; index = index + 1; }
    DBuffer registration = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072); text modules = sh39_library_raw(d_buffer_text(registration), "modules");
    text[8] names = {"io", "memory", "process", "text", "file", "path", "http", "net"}; index = 0;
    while index < 8 { text list = sh39_library_raw(modules, text.concat("system.", names[index])); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        while !state.failed { text raw = sh39_library_next(list, state); if raw == "" { break; } okay = sh39_library_hash_input(sh39_library_join(root, text.concat("standard_library/", sh39_library_decode(raw))), 131072, bindings) && okay; count = count + 1; }
        if state.failed || count == 0 { okay = false; } index = index + 1;
    } d_buffer_destroy(registration); return okay && bindings.ok;
}

unsafe bool sh39_network_load_gate(text compiler, text root, text output, text spec, text profile_path, bool admitted, ref Sh39NetworkApi api, ref DBuffer report) {
    text directory = sh39_library_join(output, "server-load"); d_put(report, "{\"server_build\":{"); bool prepared = admitted && sh39_network_prepare(compiler, root, directory, sh39_library_join(root, sh39_library_field(spec, "server")), sh39_library_field(spec, "server_sha256"), false, report); d_put(report, "},\"actor_command\":");
    Sh39NetworkChild server = sh39_network_child_create(); ptr byte server_owner = reinterpret(ptr byte, &server); scope sh39_network_child_close(server_owner); usize port = 0;
    bool started = prepared && sh39_network_server_start(compiler, directory, false, 2048, 300000, server, port); usize starting_handles = server.ending_handles;
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool network-actor load"); DBuffer number = d_buffer_create(64); d_put_usize(number, port); sh39_library_arg(command, d_buffer_text(number)); d_buffer_destroy(number); sh39_library_arg(command, profile_path); sh39_library_arg(command, output);
    sh39_library_json(report, d_buffer_text(command)); Sh39NetworkChild actor = sh39_network_child_create(); ptr byte actor_owner = reinterpret(ptr byte, &actor); scope sh39_network_child_close(actor_owner);
    bool launched = started && command.ok && sh39_network_child_start(d_buffer_text(command), root, 400000, actor); d_buffer_destroy(command); bool observed = launched;
    while observed && !sh39_network_child_finished(actor) { observed = sh39_network_child_step(actor) && sh39_network_child_step(server); if server.observed { observed = false; } sh39_capture_sleep(1); }
    text metrics = d_buffer_text(actor.output); bool actor_okay = observed && sh39_network_child_finished(actor) && !actor.failed && actor.exit_code == 0 && actor.errors.length == 0 && actor.peak_private <= 134217728 && actor.peak_working_set <= 134217728 && sh39_json_valid(metrics) && sh39_library_field(metrics, "status") == "PASS";
    usize settling = process.monotonic_milliseconds(); bool settled = started; while settled && process.monotonic_milliseconds() - settling < 1000 { settled = sh39_network_child_step(server); sh39_capture_sleep(5); }
    usize ending_handles = server.ending_handles; bool bounded = settled && server.peak_private <= 268435456 && server.peak_working_set <= 268435456 && server.peak_job_private <= 268435456 && starting_handles != 0 && ending_handles <= starting_handles + 32;
    bool stopped = started && sh39_network_server_stop(api, server, port); bool okay = prepared && actor_okay && bounded && stopped;
    d_put(report, ",\"native_actor_measurement\":"); sh39_network_child_json(report, actor); d_put(report, ",\"server_measurement\":"); sh39_network_child_json(report, server); d_put(report, ",\"native_driver\":"); if sh39_json_valid(metrics) { d_put(report, metrics); } else { d_put(report, "null"); }
    text[9] fields = {"simultaneous_connections", "completed_requests", "minimum_requests_per_connection", "duration_ms", "median_ms", "p95_ms", "p99_latency_ms", "max_ms", "latency_samples"}; usize index = 0;
    while index < 9 { text value = sh39_library_raw(metrics, fields[index]); d_put_byte(report, 44); sh39_library_json(report, fields[index]); d_put_byte(report, 58); if value == "" { d_put(report, "null"); } else { d_put(report, value); } index = index + 1; }
    d_put(report, ",\"peak_server_private_bytes\":"); d_put_usize(report, server.peak_private); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, server.peak_working_set); d_put(report, ",\"starting_handles\":"); d_put_usize(report, starting_handles); d_put(report, ",\"ending_handles\":"); d_put_usize(report, ending_handles);
    d_put(report, ",\"scenarios\":{"); text scenarios = sh39_library_raw(metrics, "scenarios"); text[5] names = {"active-traffic", "slow-readers", "disconnects", "malformed-input", "cancellation"}; index = 0;
    while index < 5 { if index != 0 { d_put_byte(report, 44); } sh39_library_json(report, names[index]); d_put_byte(report, 58); bool passed = actor_okay && sh39_library_field(scenarios, names[index]) == "PASS"; sh39_put_status(report, passed); okay = passed && okay; index = index + 1; }
    d_put(report, ",\"bounded-memory\":"); sh39_put_status(report, bounded); d_put(report, ",\"clean-shutdown\":"); sh39_put_status(report, stopped); d_put(report, "},\"independent_crosscheck_invoked\":false,\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); return okay && report.ok;
}

unsafe bool sh39_network_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    return sh39_network_gate_profile(compiler, root, output, gate_name, "", report);
}

unsafe bool sh39_network_gate_profile(text compiler, text root, text output, text gate_name, text selected_profile, ref DBuffer report) {
    if gate_name != "sh38-network" { return false; } text inventory_path = sh39_library_join(root, "tests/sh39/network-gates/inventory.json");
    DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner); text spec = d_buffer_text(inventory);
    bool admitted = inventory.ok && sh39_json_valid(spec) && sh39_library_hash(inventory_path, sh39_network_inventory_digest()) && sh39_json_integer(spec, "required_functional_observations") == 72 && sh39_json_integer(spec, "required_load_observations") == 1;
    DBuffer compiler_hash = d_buffer_create(65); DBuffer image = sh39_library_read(compiler, 20971520); usize compiler_bytes = image.length; admitted = image.ok && compiler_bytes != 0 && compiler_bytes < 20971520 && cli_workflow_sha256(compiler, compiler_hash) && compiler_hash.length == 64 && admitted; d_buffer_destroy(image);
    admitted = sh39_library_hash(sh39_library_join(root, sh39_library_field(spec, "authority")), sh39_library_field(spec, "authority_sha256")) && sh39_library_hash(sh39_library_join(root, "proposals/0002-friendly-scripting/fixtures/network-load-profile.json"), sh39_library_field(spec, "base_profile_sha256")) && sh39_library_mkdir(output) && admitted;
    DBuffer before = d_buffer_create(131072); admitted = sh39_network_bindings(root, before) && admitted;
    DBuffer profile = d_buffer_create(131072); bool frozen = admitted && sh39_network_profile_bound_from(root, output, selected_profile, profile); text profile_path = sh39_library_join(output, "network-load-profile.json"); DBuffer profile_hash = d_buffer_create(65); frozen = frozen && cli_workflow_sha256(profile_path, profile_hash);
    d_put(report, "{\"schema\":\"openc.sh39.network.v1\",\"gate\":\"sh38-network\",\"implementation_language\":\"OpenC\",\"libraries\":\"embedded\",\"scope\":\"complete\",\"partial\":false,\"python_invoked\":false,\"reused_legacy_report\":false,\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes); d_put(report, ",\"compiler_size_goal_met\":"); native_put_bool(report, compiler_bytes != 0 && compiler_bytes <= 12582912);
    d_put(report, ",\"frozen_source_bindings\":"); sh39_library_bindings_json(report, before); d_put(report, ",\"profile\":{\"path\":"); sh39_library_json(report, profile_path); d_put(report, ",\"sha256\":"); sh39_library_json(report, d_buffer_text(profile_hash)); d_put(report, ",\"frozen_before_compiler_execution\":"); native_put_bool(report, frozen); d_put(report, "},\"preparations\":[");
    Sh39NetworkApi api = sh39_network_api_create(); ptr byte api_owner = reinterpret(ptr byte, &api); scope sh39_network_api_close(api_owner); Sh39NetworkTls tls = sh39_network_tls_create(); ptr byte tls_owner = reinterpret(ptr byte, &tls); scope sh39_network_tls_close(tls_owner);
    bool native_ready = frozen && sh39_network_api_open(api) && sh39_network_tls_open(root, sh39_library_field(spec, "tls_fixture_sha256"), tls);
    bool[2] clients = {false, false}; bool[2] servers = {false, false}; usize mode = 0;
    while mode < 2 { if mode != 0 { d_put_byte(report, 44); } text spelling = "native"; if mode == 1 { spelling = "script"; } d_put(report, "{\"mode\":"); sh39_library_json(report, spelling); d_put(report, ",\"client\":{");
        text client_directory = sh39_library_join(output, text.concat("client-", spelling)); clients[mode] = native_ready && sh39_network_prepare(compiler, root, client_directory, sh39_library_join(root, sh39_library_field(spec, "client")), sh39_library_field(spec, "client_sha256"), mode == 1, report);
        d_put(report, "},\"server\":{"); text server_directory = sh39_library_join(output, text.concat("server-", spelling)); servers[mode] = native_ready && sh39_network_prepare(compiler, root, server_directory, sh39_library_join(root, sh39_library_field(spec, "server")), sh39_library_field(spec, "server_sha256"), mode == 1, report); d_put(report, "}}"); mode = mode + 1;
    }
    d_put(report, "],\"cases\":["); usize count = 0; usize passed = 0; bool functional = native_ready; mode = 0;
    if native_ready { while mode < 2 { text spelling = "native"; if mode == 1 { spelling = "script"; } text directory = sh39_library_join(output, text.concat("client-", spelling)); text rows = sh39_library_raw(spec, "client_rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize client_count = 0;
        while !state.failed { text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); } bool okay = sh39_network_client_case(compiler, directory, row, mode == 1, "https://example.com/", clients[mode], api, tls, report); count = count + 1; client_count = client_count + 1; if okay { passed = passed + 1; } else { functional = false; } }
        if state.failed || client_count != 23 { functional = false; } text server_directory = sh39_library_join(output, text.concat("server-", spelling)); functional = sh39_network_server_cases(compiler, server_directory, mode == 1, spec, servers[mode], api, report, count, passed) && functional; mode = mode + 1;
    } }
    bool tls_cleaned = sh39_network_tls_release(tls); bool complete_functional = functional && count == 72 && passed == 72 && tls_cleaned;
    DBuffer load_report = d_buffer_create(1048576); bool loaded = sh39_network_load_gate(compiler, root, output, spec, profile_path, native_ready, api, load_report);
    if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"name\":\"active-2000-connections\",\"mode\":\"native\",\"status\":"); sh39_put_status(report, loaded); d_put(report, "}],\"load\":"); if load_report.length != 0 { d_put_raw(report, load_report.data, load_report.length); } else { d_put(report, "null"); } d_buffer_destroy(load_report); count = count + 1; if loaded { passed = passed + 1; }
    DBuffer after = d_buffer_create(131072); bool immutable = sh39_network_bindings(root, after) && sh39_library_same(before, after) && sh39_library_hash(inventory_path, sh39_network_inventory_digest()) && sh39_library_hash(compiler, d_buffer_text(compiler_hash)) && sh39_library_hash(profile_path, d_buffer_text(profile_hash)) && sh39_frozen_matches(root, sh39_library_field(d_buffer_text(profile), "source_freeze"));
    bool complete = admitted && frozen && complete_functional && loaded && count == 73 && passed == 73 && immutable && report.ok;
    d_put(report, ",\"required_observations\":73,\"observations\":"); d_put_usize(report, count); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"temporary_tls_key_deleted\":"); native_put_bool(report, tls_cleaned);
    d_put(report, ",\"coverage\":"); if complete { d_put(report, "[\"https-validation\",\"redirect-policy\",\"download-publication\",\"timeouts-cancellation\",\"http1-server\",\"async-ownership\",\"backpressure\",\"shutdown\",\"active-2000-connections\"]"); } else { d_put(report, "[]"); }
    d_put(report, ",\"independent_crosscheck\":{\"driver_source\":\"compiler/selfhost/verify_sh38_network.py\",\"driver_sha256\":\"3c586e728a0f50daad92ab8bda316146edfc94a96f748c1036f546f39c1f6bb0\",\"invoked\":false,\"mandatory_native_controller\":false},\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); d_buffer_destroy(compiler_hash); d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(profile); d_buffer_destroy(profile_hash); return complete && written;
}
