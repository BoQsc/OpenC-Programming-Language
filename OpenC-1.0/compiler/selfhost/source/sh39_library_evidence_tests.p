import system.io;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_library_protocol_fixture(text spec, text group, text runtime_project, bool api_only, ref DBuffer report) {
    text digest = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    d_put(report, "{\"schema\":\"openc.sh39.library_gate.v1\",\"unit_fixture_not_qualification\":true,\"gate\":"); cli_json_text(report, group);
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, digest); d_put(report, ",\"runtime_project\":"); cli_json_text(report, runtime_project);
    d_put(report, ",\"status\":\"PASS\",\"execution\":\"both\",\"libraries\":\"embedded\",\"python_invoked\":false,\"reused_legacy_report\":false,\"source_and_compiler_unchanged\":true,\"partial\":");
    native_put_bool(report, api_only); d_put(report, ",\"coverage\":");
    if api_only { d_put(report, "[]"); } else { d_put(report, sh39_library_coverage(group)); }
    if group == "sh38-data" { d_put(report, ",\"allocator_probe_required\":true,\"cache_probe_required\":true,\"cache_hard_limit_bytes\":16777216"); }
    d_put(report, ",\"cases\":["); JsonState state = JsonState{cursor = 0, failed = false}; text descriptors = sh39_json_field(spec, "rows"); usize count = 0;
    Sh39ReferenceGateNames programs = sh39_gate_names_create(); DBuffer identity = d_buffer_create(1024); DBuffer name = d_buffer_create(1024);
    Sh39Capture sample = sh39_capture_create(65536); ptr byte sample_owner = reinterpret(ptr byte, &sample); scope sh39_capture_destroy_owner(sample_owner);
    sample.launched = true; sample.complete = true; sample.guarded_before_execution = true; sample.exit_observed = true; sample.elapsed_ms = 1;
    sample.elapsed_ticks = 10000; sample.ticks_per_second = 10000000; sample.peak_private = 4194304; sample.peak_job_private = 4194304; sample.peak_working_set = 4194304;
    bool valid = true;
    while valid && !state.failed {
        text descriptor = sh39_scripting_next(descriptors, state); if descriptor == "" { break; }
        text fixture = sh39_library_field(descriptor, "name"); if api_only && !sh39_library_binary_api_row(fixture) { continue; }
        text modes = sh39_json_field(descriptor, "modes"); if modes == "" { modes = "[\"native\",\"script\"]"; } JsonState mode_state = JsonState{cursor = 0, failed = false};
        while valid && !mode_state.failed {
            text raw_mode = sh39_scripting_next(modes, mode_state); if raw_mode == "" { break; } text mode = sh39_library_decode(raw_mode);
            text assertion = sh39_library_field(descriptor, "assertion"); text program = sh39_library_field(descriptor, "program"); text key = text.concat(program, text.concat("-", mode));
            bool reused = sh39_gate_name_find(programs, key) < programs.records.length;
            bool batch = group == "sh38-utilities" && mode == "script" && (sh39_library_field(descriptor, "operation") == "parse" ||
                sh39_library_field(descriptor, "operation") == "format" || sh39_library_field(descriptor, "operation") == "vectors");
            identity.length = 0; name.length = 0; valid = sh39_library_row_labels(group, descriptor, mode, identity, name);
            if count != 0 { d_put_byte(report, 44); }
            d_put(report, "{\"id\":"); cli_json_text(report, d_buffer_text(identity)); d_put(report, ",\"name\":"); cli_json_text(report, d_buffer_text(name));
            d_put(report, ",\"fixture_name\":"); cli_json_text(report, fixture); d_put(report, ",\"mode\":"); cli_json_text(report, mode);
            d_put(report, ",\"assertion\":"); cli_json_text(report, assertion); d_put(report, ",\"status\":\"PASS\",\"reused_legacy_report\":false,\"reused_current_gate_program\":"); native_put_bool(report, reused);
            sample.exit_code = 0;
            if !reused && !batch && assertion != "persistent" {
                valid = valid && sh39_gate_name_add(programs, key);
                if mode != "script" && assertion != "ownership-rejection" {
                    d_put(report, ",\"compiler_measurement\":"); sh39_compiler_observation_json(report, "unit fixture, never executed", digest, "unit-project.json", digest, sample);
                }
            }
            if mode == "internal-native" && !reused { d_put(report, ",\"runtime_entry_renamed_exactly_once\":true"); }
            if assertion == "fault" || assertion == "ownership-rejection" { sample.exit_code = 1; }
            else { usize expected_exit = sh39_json_integer(descriptor, "exit"); if expected_exit != ~cast(usize, 0) { sample.exit_code = cast(i32, expected_exit); } }
            if assertion == "abi" {
                d_put(report, ",\"abi_actor\":\"same-executable\",\"abi_actor_sha256\":"); cli_json_text(report, digest);
                d_put(report, ",\"abi_target\":\"unit-target.exe\",\"abi_actor_command\":\"unit actor never executed\",\"abi_target_sha256\":"); cli_json_text(report, digest);
                d_put(report, ",\"abi_cases_required\":64,\"actual_emitted_copy_probe\":");
            }
            else { d_put(report, ",\"measurement\":"); }
            sh39_library_capture_json(report, sample); d_put_byte(report, 125); count = count + 1; sh28_platform_release_text(key); sh28_platform_release_text(mode);
        }
        valid = valid && !mode_state.failed;
    }
    d_put(report, "],\"required_observations\":"); d_put_usize(report, count); d_put(report, ",\"observations\":"); d_put_usize(report, count); d_put(report, ",\"passed\":"); d_put_usize(report, count); d_put_byte(report, 125);
    d_buffer_destroy(identity); d_buffer_destroy(name); sh39_gate_names_destroy(programs); return valid && !state.failed && report.ok;
}

unsafe bool sh39_library_protocol_contract(text root, text group) {
    text kind = sh39_library_slice(group, 5, text.byte_length(group) - 5); text filename = sh39_library_join(root, text.concat(text.concat("tests/sh39/library-gates/", kind), "/inventory.json"));
    DBuffer spec = sh39_library_read(filename, 2097152); ptr byte spec_owner = reinterpret(ptr byte, &spec); scope d_buffer_destroy_owner(spec_owner);
    text digest = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; text project = "unit-frozen-project.json";
    DBuffer report = d_buffer_create(2097152); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    if !spec.ok || !sh39_library_protocol_fixture(d_buffer_text(spec), group, project, false, report) || !sh39_library_report_shape(d_buffer_text(report), d_buffer_text(spec), group, digest, project) { io.error("Library protocol positive fixture failed: "); io.error(group); io.error("\n"); return false; }
    text[10] names = {"partial", "coverage", "status", "compiler_sha256", "execution", "libraries", "observations", "passed", "source_and_compiler_unchanged", "cases"};
    text[10] values = {"true", "[]", "\"FAIL\"", "null", "\"native\"", "\"disk-diagnostic\"", "0", "0", "false", "[]"};
    usize mutation = 0;
    while mutation < 23 {
        Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
        ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report));
        if mutation < 10 { cd_set(context, changed, names[mutation], cd_parse(context, values[mutation])); }
        else {
            ptr Sh39CDNode rows = cd_get(changed, "cases"); ptr Sh39CDNode first = cd_at(rows, 0);
            if mutation == 10 { (*rows).child = (*(*rows).child).next; }
            if mutation == 11 { cd_puts(context, first, "id", "unexpected"); }
            if mutation == 12 { cd_puts(context, cd_at(rows, 1), "id", cd_s(first, "id")); }
            if mutation == 13 { cd_puts(context, first, "status", "FAIL"); }
            if mutation == 14 { cd_puts(context, first, "mode", "unexpected"); }
            if mutation == 15 { cd_set(context, first, "compiler_measurement", cd_new(context, 0, "")); }
            if mutation == 16 { cd_putb(context, cd_get(first, "compiler_measurement"), "guarded_before_execution", false); }
            if mutation == 17 { cd_putn(context, cd_get(first, "compiler_measurement"), "peak_job_private_bytes", 268435457); }
            if mutation == 18 { cd_putb(context, cd_get(first, "measurement"), "timed_out", true); }
            if mutation == 19 { cd_putb(context, first, "reused_current_gate_program", true); }
            if mutation == 20 { cd_set(context, changed, "cases", cd_new(context, 0, "")); }
            if mutation == 21 { cd_set(context, changed, "partial", cd_new(context, 0, "")); }
            if mutation == 22 { cd_puts(context, first, "fixture_name", "unexpected"); }
        }
        DBuffer raw = d_buffer_create(2097152); cd_emit(changed, raw);
        bool rejected = context.ok && raw.ok && !sh39_library_report_shape(d_buffer_text(raw), d_buffer_text(spec), group, digest, project); d_buffer_destroy(raw);
        if !rejected { io.error("Library protocol mutation failed: "); io.error(group); io.error("\n"); io.println(mutation); return false; }
        mutation = mutation + 1;
    }
    Sh39ReferenceJson inventory = sh39_jcreate(d_buffer_text(report)); usize members = sh39_jfield(inventory, 0, "cases"); usize member = 0;
    while member < sh39_jcount(inventory, members) {
        usize entry = sh39_jat(inventory, members, member);
        if sh39_jfield(inventory, entry, "compiler_measurement") < inventory.nodes.length {
            Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
            ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report)); cd_set(context, cd_at(cd_get(changed, "cases"), member), "compiler_measurement", cd_new(context, 0, ""));
            DBuffer raw = d_buffer_create(2097152); cd_emit(changed, raw);
            bool rejected = context.ok && raw.ok && !sh39_library_report_shape(d_buffer_text(raw), d_buffer_text(spec), group, digest, project); d_buffer_destroy(raw);
            if !rejected { sh39_jdestroy(inventory); return false; }
        }
        member = member + 1;
    }
    bool inventoried = inventory.ok; sh39_jdestroy(inventory); if !inventoried { return false; }
    if group == "sh38-data" {
        usize change = 0;
        while change < 8 {
            Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
            ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report));
            if change == 0 { cd_putb(context, changed, "allocator_probe_required", false); }
            if change == 1 { cd_set(context, changed, "allocator_probe_required", cd_new(context, 0, "")); }
            if change == 2 { cd_putb(context, changed, "cache_probe_required", false); }
            if change == 3 { cd_set(context, changed, "cache_probe_required", cd_new(context, 0, "")); }
            if change == 4 { cd_putn(context, changed, "cache_hard_limit_bytes", 33554432); }
            if change == 5 { cd_puts(context, changed, "runtime_project", "outside-project.json"); }
            if change == 6 { cd_puts(context, changed, "runtime_project", ""); }
            if change == 7 {
                ptr Sh39CDNode row = (*cd_get(changed, "cases")).child;
                while row != null && cd_s(row, "mode") != "internal-native" { row = (*row).next; }
                if row == null { d_buffer_destroy(report); return false; }
                cd_putb(context, row, "runtime_entry_renamed_exactly_once", false);
            }
            DBuffer raw = d_buffer_create(2097152); cd_emit(changed, raw);
            bool rejected = context.ok && raw.ok && !sh39_library_report_shape(d_buffer_text(raw), d_buffer_text(spec), group, digest, project); d_buffer_destroy(raw);
            if !rejected { d_buffer_destroy(report); return false; } change = change + 1;
        }
    }
    if group == "sh38-utilities" {
        usize change = 0;
        while change < 4 {
            Sh39CD context = cd_context("", "", ""); ptr byte owner = reinterpret(ptr byte, &context); scope cd_destroy(owner);
            ptr Sh39CDNode changed = cd_parse(context, d_buffer_text(report)); ptr Sh39CDNode row = (*cd_get(changed, "cases")).child;
            while row != null && cd_s(row, "assertion") != "abi" { row = (*row).next; }
            if row == null { return false; }
            if change == 0 { cd_puts(context, row, "abi_actor", "extracted-helper"); }
            if change == 1 { cd_puts(context, row, "abi_actor_sha256", "invalid"); }
            if change == 2 { cd_puts(context, row, "abi_target", ""); }
            if change == 3 { cd_set(context, row, "abi_probe_build", cd_obj(context)); }
            DBuffer raw = d_buffer_create(2097152); cd_emit(changed, raw);
            bool rejected = context.ok && raw.ok && !sh39_library_report_shape(d_buffer_text(raw), d_buffer_text(spec), group, digest, project);
            d_buffer_destroy(raw); if !rejected { return false; } change = change + 1;
        }
    }
    if group == "sh38-binary" {
        report.length = 0;
        if !sh39_library_protocol_fixture(d_buffer_text(spec), group, project, true, report) ||
            !sh39_library_rows_valid(sh39_json_field(d_buffer_text(report), "cases"), d_buffer_text(spec), group, true) ||
            sh39_library_report_shape(d_buffer_text(report), d_buffer_text(spec), group, digest, project) { return false; }
    }
    return true;
}

unsafe i32 sh39_library_evidence_command() {
    Sh39Options options = sh39_options(); if !sh39_parse_options(options) { return 64; }
    text[4] groups = {"sh38-binary", "sh38-data", "sh38-utilities", "sh38-documents"}; usize index = 0;
    while index < 4 { if !sh39_library_protocol_contract(options.root, groups[index]) { return 1; } index = index + 1; }
    io.println("library-report-protocol-contracts-ok"); return 0;
}
