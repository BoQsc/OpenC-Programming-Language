import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize mi_fault_phase_count(ref MiOfflineEngine engine, text phase) {
    DBuffer encoded = d_buffer_create(engine.rows.length + 2); d_put_byte(encoded, 91); d_put(encoded, d_buffer_text(engine.rows)); d_put_byte(encoded, 93);
    Sh39ReferenceJson rows = sh39_jcreate(d_buffer_text(encoded)); d_buffer_destroy(encoded);
    usize index = 0; usize count = 0;
    while rows.ok && index < sh39_jcount(rows, 0) {
        usize row = sh39_jat(rows, 0, index); if sh39_jget(rows, row, "phase") == phase { count = count + 1; } index = index + 1;
    }
    bool parsed = rows.ok; sh39_jdestroy(rows); if !parsed { return ~cast(usize, 0); } return count;
}

unsafe bool mi_fault_case(ref Sh39ReferenceJson document, usize configuration, text output, ref DBuffer report, bool child, ref bool isolation) {
    text name = sh39_jget(document, configuration, "name");
    text directory = sh39_workflow_join(output, name); scope sh28_platform_release_text(directory);
    text program = sh39_workflow_join(directory, "openc.exe"); scope sh28_platform_release_text(program);
    text response = sh39_workflow_join(directory, "report.json"); scope sh28_platform_release_text(response);
    text seed = sh39_workflow_join(output, text.concat(name, ".seed")); scope sh28_platform_release_text(seed);
    bool prepared = sh39_library_mkdir(directory) && sh39_write_new(seed, "non-executable seed; must never be launched\n") &&
        sh39_content_gate_copy(seed, program) && sh39_content_gate_only(directory, "openc.exe\n");
    DBuffer digest = d_buffer_create(65); DBuffer seed_digest = d_buffer_create(65);
    if prepared { prepared = cli_workflow_sha256(program, digest) && cli_workflow_sha256(seed, seed_digest) && d_buffer_text(digest) == d_buffer_text(seed_digest); }
    MiOfflineFixture fixture = MiOfflineFixture{document = reinterpret(ptr byte, &document), configuration = configuration,
        active_queries = 0, mask_reads = 0, exists = false, created = false, removed = false};
    fixture.exists = mi_fault_flag(fixture, "initial_exists");
    text identity = d_buffer_text(digest);
    if mi_fault_flag(fixture, "bad_hash") { identity = "0000000000000000000000000000000000000000000000000000000000000000"; }
    MiOfflineRequest request = MiOfflineRequest{name = "OpenC-SH28-Offline-0123456789abcdef0123456789abcdef", program = program, directory = directory, digest = identity};
    MiOfflineEngine engine = mi_engine_new(request); engine.fixture = reinterpret(ptr byte, &fixture); engine.response_path = response; engine.operation = "fault-cycle";
    ptr byte owner = reinterpret(ptr byte, &engine);
    bool created = prepared && mi_engine_run(engine, "create"); usize active_queries = fixture.active_queries;
    usize create_samples = mi_fault_phase_count(engine, "active-rule"); bool verified = false;
    bool changed = false;
    if created {
        if mi_fault_flag(fixture, "change_binary") { changed = sh39_gate_write(program, "changed owned non-executable seed\n"); }
        fixture.active_queries = 0;
        verified = mi_engine_run(engine, "verify");
    }
    bool journal_cleanup = true; bool capacity_cleanup = true;
    if created && sh39_jnumber(document, configuration, "group") == 0 {
        engine.response_path = directory;
        bool journal_reported = mi_engine_remove(engine);
        journal_cleanup = !journal_reported && !fixture.exists && fixture.removed;
        engine.response_path = response; fixture.exists = true;
        engine.rows.ok = false; engine.raw.ok = false;
        bool capacity_reported = mi_engine_remove(engine);
        capacity_cleanup = !capacity_reported && !fixture.exists && fixture.removed;
        engine.rows.ok = true; engine.raw.ok = true; engine.raw.length = 0;
    }
    bool removed = mi_engine_run(engine, "remove"); isolation = created && verified && removed;
    bool matches = prepared && document.ok && created == mi_fault_flag(fixture, "expected_create") &&
        verified == mi_fault_flag(fixture, "expected_verify") && removed == mi_fault_flag(fixture, "expected_remove") &&
        engine.rollback_attempted == mi_fault_flag(fixture, "expected_rollback") &&
        engine.rollback_verified == mi_fault_flag(fixture, "expected_rollback_verified") && fixture.created == mi_fault_flag(fixture, "expected_created") &&
        active_queries >= mi_fault_number(fixture, "minimum_active_queries") && active_queries <= mi_fault_number(fixture, "maximum_active_queries") &&
        create_samples == active_queries && (!mi_fault_flag(fixture, "change_binary") || changed) && engine.rows.ok && engine.raw.ok;
    bool raw_denial = !created && active_queries == 1;
    if raw_denial { matches = matches && native_contains(d_buffer_text(engine.rows), "EnforcementStatus") && native_contains(d_buffer_text(engine.rows), "mi_type"); }
    if mi_fault_number(fixture, "propagation_queries") != 0 { matches = matches && create_samples == 3 && native_contains(d_buffer_text(engine.rows), "\"count\":0"); }
    if sh39_jget(document, configuration, "name") == "mask-change" { matches = matches && native_contains(d_buffer_text(engine.rows), "active-profile-changed-revalidation"); }
    if mi_fault_number(fixture, "maximum_active_queries") == 26 { matches = matches && create_samples > 1 && create_samples <= 26 && native_contains(d_buffer_text(engine.error), "5000 ms / 26 attempts"); }
    text authorization_path = text.concat(response, ".creation-authorized.json");
    bool authorization_present = sh39_library_attributes(authorization_path) != 4294967295;
    matches = matches && authorization_present == fixture.created;
    matches = matches && sh39_hash_matches(seed, d_buffer_text(seed_digest)) && !mi_provider_path_equal(seed, program);
    bool raw_contract = mi_fault_raw_contract(engine, document, configuration); bool path_contract = mi_fault_path_contracts();
    matches = matches && raw_contract && path_contract && journal_cleanup && capacity_cleanup;
    if sh39_jnumber(document, configuration, "group") == 6 { matches = matches && mi_native_provider_admission(engine.state); }
    bool cli_contract = true;
    if sh39_jnumber(document, configuration, "group") == 8 && !child { cli_contract = mi_fault_cli_contract(directory); }
    matches = matches && cli_contract;
    bool saved = mi_engine_save(engine, true, matches);
    d_put(report, "{\"name\":"); cli_json_text(report, name); d_put(report, ",\"group\":"); d_put_usize(report, sh39_jnumber(document, configuration, "group"));
    d_put(report, ",\"created\":"); native_put_bool(report, created); d_put(report, ",\"verified\":"); native_put_bool(report, verified);
    d_put(report, ",\"removed\":"); native_put_bool(report, removed); d_put(report, ",\"create_active_queries\":"); d_put_usize(report, active_queries);
    d_put(report, ",\"create_samples\":"); d_put_usize(report, create_samples); d_put(report, ",\"rollback_attempted\":"); native_put_bool(report, engine.rollback_attempted);
    d_put(report, ",\"rollback_verified\":"); native_put_bool(report, engine.rollback_verified); d_put(report, ",\"error\":"); cli_json_text(report, d_buffer_text(engine.error));
    d_put(report, ",\"journal_failure_cleanup\":"); native_put_bool(report, journal_cleanup);
    d_put(report, ",\"capacity_failure_cleanup\":"); native_put_bool(report, capacity_cleanup);
    d_put(report, ",\"raw_properties_roundtrip\":"); native_put_bool(report, raw_contract);
    d_put(report, ",\"path_contract\":"); native_put_bool(report, path_contract);
    d_put(report, ",\"cli_contract\":"); native_put_bool(report, cli_contract);
    d_put(report, ",\"status\":"); sh39_put_status(report, matches && saved); d_put_byte(report, 125);
    mi_engine_destroy(owner); d_buffer_destroy(digest); d_buffer_destroy(seed_digest); return matches && saved && report.ok;
}

unsafe i32 mi_fault_command() {
    bool probe = process.argument_count() == 5 && process.argument(4) == "--probe-case=early-cli-unenforced";
    if process.argument_count() != 4 && !probe { return 64; }
    text input = process.argument(2); text output = process.argument(3);
    if sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return 1; }
    DBuffer source = sh39_gate_read(input, 262144); DBuffer digest = d_buffer_create(65);
    if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source)); d_buffer_destroy(source);
    bool valid = document.ok && d_buffer_text(digest) == "537ba6cbe931bd6df0b05dbb1bb5c5f8b2eedce2a3fc70cde08c0dbedb867d0e" &&
        sh39_jget(document, 0, "schema") == "openc.sh39.offline_fault_inputs.v1";
    usize cases = sh39_jfield(document, 0, "cases"); valid = valid && sh39_jcount(document, cases) == 48;
    DBuffer report = d_buffer_create(262144);
    d_put(report, "{\"schema\":\"openc.sh39.native_offline_fault_run.v1\",\"scope\":\"fault backend, not real firewall isolation qualification\",\"qualification_claimed\":false,\"cases\":[");
    usize index = 0; usize passed = 0; usize selected = 0; bool isolation = false;
    while valid && document.ok && index < 48 {
        usize configuration = sh39_jat(document, cases, index);
        if !probe || sh39_jget(document, configuration, "name") == "early-cli-unenforced" {
            if selected != 0 { d_put_byte(report, 44); }
            if mi_fault_case(document, configuration, output, report, probe, isolation) { passed = passed + 1; }
            selected = selected + 1;
        }
        index = index + 1;
    }
    usize required = 48; if probe { required = 1; }
    bool success = valid && document.ok && passed == required && selected == required && index == 48 && report.ok;
    d_put(report, "],\"cases_total\":"); d_put_usize(report, selected); d_put(report, ",\"cases_passed\":"); d_put_usize(report, passed);
    d_put(report, ",\"testcase_matches_expected\":"); native_put_bool(report, success);
    d_put(report, ",\"seed_executed\":false");
    if probe { d_put(report, ",\"actual_all_operations_passed\":"); native_put_bool(report, isolation); }
    d_put(report, ",\"status\":"); sh39_put_status(report, success && (!probe || isolation)); d_put(report, "}\n");
    text filename = sh39_workflow_join(output, "report.json");
    bool written = report.ok && sh39_write_new(filename, d_buffer_text(report)); io.print(d_buffer_text(report));
    sh28_platform_release_text(filename); d_buffer_destroy(report); sh39_jdestroy(document); d_buffer_destroy(digest);
    if success && written && (!probe || isolation) { return 0; } return 1;
}

unsafe bool mi_native_provider_admission(ptr byte state) {
    if state == null || memory.load_usize(state + 16) == 0 || memory.load_usize(state + 40) == 0 { return false; }
    ptr byte application = sh28_platform_pointer(memory.load_usize(state + 16));
    ptr byte session = sh28_platform_pointer(memory.load_usize(state + 40));
    usize[3] application_slots = {1, 3, 5}; usize[5] session_slots = {4, 5, 8, 9, 12};
    usize index = 0;
    while index < 3 { if memory.load_usize(application + application_slots[index] * 8) == 0 { return false; } index = index + 1; }
    index = 0;
    while index < 5 { if memory.load_usize(session + session_slots[index] * 8) == 0 { return false; } index = index + 1; }
    text[3] libraries = {"kernel32.dll", "advapi32.dll", "ole32.dll"};
    text[3] symbols = {"GetFileAttributesExW", "QueryServiceStatusEx", "CoCreateInstance"};
    index = 0;
    while index < 3 {
        usize library; status opened = sh28_platform_library_open(libraries[index], out library); if !opened.ok { return false; }
        usize symbol; status found = sh28_platform_symbol(library, symbols[index], out symbol);
        usize missing; status rejected = sh28_platform_symbol(library, "OpenC_SH39_missing_native_dependency", out missing);
        sh28_platform_library_close(library); if !found.ok || symbol == 0 || rejected.ok { return false; }
        index = index + 1;
    }
    return mi_native_application_schema(state);
}

unsafe bool mi_native_application_schema(ptr byte state) {
    ptr byte name_space = sh28_platform_utf16("root/standardcimv2");
    ptr byte class_name = sh28_platform_utf16(mi_provider_application_class());
    ptr byte property_name = sh28_platform_utf16(mi_provider_application_property());
    if name_space == null || class_name == null || property_name == null {
        memory.free(name_space); memory.free(class_name); memory.free(property_name); return false;
    }
    scope memory.free(name_space); scope memory.free(class_name); scope memory.free(property_name);
    usize[3] operation = {0, 0, 0}; usize[5] received = {0, 0, 0, 0, 0};
    ptr byte operation_pointer = reinterpret(ptr byte, &operation);
    scope mi_probe_operation_close(operation_pointer);
    usize[7] arguments = {sh28_address(state + 24), 0, 0, sh28_address(name_space), sh28_address(class_name), 0, sh28_address(operation_pointer)};
    mi_probe_method(state + 24, 16, 12, reinterpret(ptr byte, &arguments), 7);
    if operation[2] == 0 { return false; }
    usize[6] pull = {sh28_address(operation_pointer), sh28_address(reinterpret(ptr byte, &received)),
        sh28_address(reinterpret(ptr byte, &received) + 8), sh28_address(reinterpret(ptr byte, &received) + 16),
        sh28_address(reinterpret(ptr byte, &received) + 24), sh28_address(reinterpret(ptr byte, &received) + 32)};
    usize outcome = mi_probe_method(operation_pointer, 16, 5, reinterpret(ptr byte, &pull), 6);
    bool valid = outcome == 0 && received[0] != 0 && received[1] == 0 && received[2] == 0;
    if valid {
        u32 property_type = 0;
        usize[9] property = {received[0], sh28_address(property_name), 0, 0, sh28_address(reinterpret(ptr byte, &property_type)), 0, 0, 0, 0};
        valid = mi_probe_method(sh28_platform_pointer(received[0]), 0, 4, reinterpret(ptr byte, &property), 9) == 0 && property_type == 13;
    }
    bool finished = mi_provider_finish(operation_pointer, received[1] != 0);
    return valid && finished;
}

unsafe bool mi_fault_cli_contract(text directory) {
    text output = sh39_resources_join(directory, "cli-probe");
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, process.executable_path());
    d_put(command, " tool offline-fault-check"); sh39_content_gate_argument(command, process.argument(2));
    sh39_content_gate_argument(command, output); d_put(command, " --probe-case=early-cli-unenforced");
    Sh39Capture capture = sh39_capture_create(1048576);
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 60000, capture);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(capture.output));
    bool valid = ran && sh39_gate_capture_ok(capture) && capture.exit_code == 1 && document.ok &&
        sh39_jget(document, 0, "schema") == "openc.sh39.native_offline_fault_run.v1" && sh39_jget(document, 0, "status") == "FAIL" &&
        sh39_jraw(document, sh39_jfield(document, 0, "testcase_matches_expected")) == "true" &&
        sh39_jraw(document, sh39_jfield(document, 0, "qualification_claimed")) == "false" &&
        sh39_jraw(document, sh39_jfield(document, 0, "seed_executed")) == "false" &&
        sh39_jraw(document, sh39_jfield(document, 0, "actual_all_operations_passed")) == "false";
    sh39_jdestroy(document); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command);
    bool cleanup_stdin = mi_fault_stdin_contract(directory); return valid && cleanup_stdin;
}

unsafe bool mi_fault_raw_contract(ref MiOfflineEngine engine, ref Sh39ReferenceJson inputs, usize configuration) {
    DBuffer encoded = d_buffer_create(engine.rows.length + 2); d_put_byte(encoded, 91); d_put(encoded, d_buffer_text(engine.rows)); d_put_byte(encoded, 93);
    Sh39ReferenceJson rows = sh39_jcreate(d_buffer_text(encoded)); d_buffer_destroy(encoded);
    usize properties = sh39_jfield(inputs, configuration, "properties"); usize index = 0; bool valid = rows.ok && inputs.ok;
    while valid && index < sh39_jcount(rows, 0) {
        usize observation = sh39_jat(rows, 0, index);
        if sh39_jget(rows, observation, "phase") == "active-rule" && sh39_jnumber(rows, observation, "count") == 1 {
            usize raw = sh39_jfield(rows, observation, "raw"); usize scan = 0; usize rule = rows.nodes.length;
            while scan < sh39_jcount(rows, raw) {
                usize candidate = sh39_jat(rows, raw, scan); usize found = sh39_jfield(rows, candidate, "rule");
                if found < rows.nodes.length { rule = found; } scan = scan + 1;
            }
            valid = rule < rows.nodes.length; usize property_index = 0;
            while valid && property_index < sh39_jcount(inputs, properties) {
                usize expected = sh39_jat(inputs, properties, property_index);
                usize actual = sh39_jfield(rows, rule, sh39_jget(inputs, expected, "name"));
                usize type = sh39_jnumber(inputs, expected, "mi_type");
                valid = actual < rows.nodes.length && sh39_jnumber(rows, actual, "mi_type") == type &&
                    sh39_jraw(rows, sh39_jfield(rows, actual, "present")) == "true";
                usize values = sh39_jfield(rows, actual, "values");
                if type < 16 {
                    valid = valid && sh39_jcount(rows, values) == 1 &&
                        sh39_jraw(rows, sh39_jat(rows, values, 0)) == sh39_jget(inputs, expected, "value");
                } else {
                    usize expected_values = sh39_jfield(inputs, expected, "values"); usize value_index = 0;
                    valid = valid && sh39_jcount(rows, values) == sh39_jcount(inputs, expected_values);
                    while valid && value_index < sh39_jcount(inputs, expected_values) {
                        valid = sh39_jraw(rows, sh39_jat(rows, values, value_index)) == sh39_jstr(inputs, sh39_jat(inputs, expected_values, value_index));
                        value_index = value_index + 1;
                    }
                }
                property_index = property_index + 1;
            }
        }
        index = index + 1;
    }
    valid = valid && inputs.ok && rows.ok; sh39_jdestroy(rows); return valid;
}

unsafe bool mi_fault_path_contracts() {
    DBuffer invalid = d_buffer_create(128); d_put(invalid, "C:\\owned\\openc.exe"); d_put_byte(invalid, 0); d_put(invalid, ".other");
    bool valid = !mi_provider_path_equal(d_buffer_text(invalid), "C:\\owned\\openc.exe") && !mi_provider_path_equal("", "") &&
        mi_provider_path_equal("C:/owned/openc.exe", "c:\\OWNED\\OPENC.EXE") &&
        !mi_provider_ordinary_path("\\\\?\\C:\\owned\\openc.exe") && !mi_provider_ordinary_path("//./C:/owned/openc.exe") &&
        mi_provider_ordinary_path("\\\\server\\share\\openc.exe");
    d_buffer_destroy(invalid); return valid;
}

unsafe bool mi_fault_stdin_contract(text directory) {
    text program = sh39_resources_join(directory, "openc.exe"); text existing = sh39_resources_join(directory, "report.json");
    DBuffer digest = d_buffer_create(65); DBuffer before = d_buffer_create(65); DBuffer request = d_buffer_create(32768);
    bool prepared = cli_workflow_sha256(program, digest) && cli_workflow_sha256(existing, before);
    d_put(request, "{\"rule_name\":\"OpenC-SH28-Offline-0123456789abcdef0123456789abcdef\",\"program\":"); cli_json_text(request, program);
    d_put(request, ",\"owned_directory\":"); cli_json_text(request, directory);
    d_put(request, ",\"sha256\":"); cli_json_text(request, d_buffer_text(digest)); d_put(request, "}\n");
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, process.executable_path());
    d_put(command, " tool offline-rule --operation=remove --request=-"); sh39_content_gate_named(command, "--output=", directory);
    Sh39Capture cleanup = sh39_capture_create(1048576);
    bool observed = prepared && request.ok && command.ok && sh39_process_capture(d_buffer_text(command), directory, d_buffer_text(request), 60000, cleanup);
    bool valid = observed && sh39_gate_capture_ok(cleanup) && cleanup.exit_code == 1 &&
        native_contains(d_buffer_text(cleanup.errors), "cleanup attempted without a fresh journal") &&
        sh39_hash_matches(existing, d_buffer_text(before));
    sh39_capture_destroy_owner(reinterpret(ptr byte, &cleanup)); d_buffer_destroy(command); d_buffer_destroy(request);
    d_buffer_destroy(digest); d_buffer_destroy(before); return valid;
}
