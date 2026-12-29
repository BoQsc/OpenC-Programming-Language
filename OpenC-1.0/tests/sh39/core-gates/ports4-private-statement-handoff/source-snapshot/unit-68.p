import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void sh39_qualification_header(ref DBuffer report, bool inventory) {
    d_put(report, "{\"schema\":\"openc.sh39.qualification.v1\",\"implementation_language\":\"OpenC\",\"scope\":\"Windows x64 compiler/libraries/CLI; no GUI qualification, publication or network-isolation certification\",\"inventory_only\":");
    native_put_bool(report, inventory);
    d_put(report, ",\"partial\":false,\"retained_gate_count\":73,\"required_gate_count\":");
    d_put_usize(report, sh39_required_gate_count());
    d_put(report, ",\"required_new_group_count\":14");
    d_put(report, ",\"excluded_historical_gates\":[\"workbench-full\",\"workbench-headless\",\"console-layout\",\"native-performance (replaced by strict native-retention, not waived)\"],\"independent_oracle_allowlist\":[{\"path\":\"compiler/selfhost/verify_sh38_network.py\",\"sha256\":\"3c586e728a0f50daad92ab8bda316146edfc94a96f748c1036f546f39c1f6bb0\",\"component\":\"independent HTTP/TLS/socket traffic comparison only\",\"whole_legacy_verifier_allowlisted\":false,\"production_controller_invocation_permitted\":false,\"execution\":\"separate frozen cross-check, not run by this controller\"}],\"required_gates\":[");
    usize index = 0;
    while index < sh39_required_gate_count() {
        if index != 0 { d_put(report, ","); }
        cli_json_text(report, sh39_qualification_gate_name(index));
        index = index + 1;
    }
    d_put(report, "]");
}

unsafe bool sh39_qualification_inventory(text output) {
    DBuffer report = d_buffer_create(131072);
    sh39_qualification_header(report, true);
    d_put(report, ",\"ports\":[");
    usize index = 0;
    usize unsupported = 0;
    while index < sh39_required_gate_count() {
        if index != 0 { d_put(report, ","); }
        d_put(report, "{\"name\":"); cli_json_text(report, sh39_qualification_gate_name(index));
        d_put(report, ",\"first_party_port_available\":"); native_put_bool(report, sh39_qualification_native_port(index));
        d_put(report, ",\"component_runner_available\":"); native_put_bool(report, sh39_qualification_component_port(index));
        d_put(report, ",\"obligations\":"); cli_json_text(report, sh39_qualification_obligations(index));
        d_put(report, ",\"blocker\":"); cli_json_text(report, sh39_qualification_blocker(index));
        d_put(report, "}");
        if !sh39_qualification_native_port(index) { unsupported = unsupported + 1; }
        index = index + 1;
    }
    d_put(report, "],\"unsupported_first_party_ports\":"); d_put_usize(report, unsupported);
    d_put(report, ",\"qualification_claimed\":false,\"status\":\"INVENTORY_ONLY\"}\n");
    bool passed = report.ok && sh39_qualification_inventory_valid() && sh39_write_new(sh39_workflow_join(output, "inventory.json"), d_buffer_text(report));
    d_buffer_destroy(report);
    return passed;
}

unsafe bool sh39_qualification_native_gate(ref Sh39Options options, usize index, ref DBuffer row) {
    text name = sh39_qualification_gate_name(index);
    text directory = sh39_workflow_join(options.output, name);
    usize family = sh39_qualification_family(name);
    if family != 0 {
        DBuffer family_report = d_buffer_create(16777216);
        bool family_passed = false;
        if family == 1 { family_passed = sh39_content_gate(name, options.compiler, options.root, directory, family_report); }
        if family == 2 { family_passed = sh39_filesystem_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 3 { family_passed = sh39_library_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 4 { family_passed = sh39_semantic_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 5 { family_passed = sh39_native_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 6 { family_passed = options.baseline != "" && sh39_retention_gate(options.compiler, options.baseline, options.root, directory, family_report); }
        if family == 7 { family_passed = sh39_retained_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 8 { family_passed = sh39_data_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 9 { family_passed = sh39_lifetime_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 10 { family_passed = sh39_platform_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 11 { family_passed = sh39_task_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 12 { family_passed = sh39_network_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 17 { family_passed = sh39_assets_codec_gate(options.compiler, options.root, directory, name, family_report); }
        text family_json = d_buffer_text(family_report);
        family_passed = family_passed && sh39_json_valid(family_json) && sh39_json_field(family_json, "status") == "\"PASS\"" &&
            sh39_qualification_text_field(family_json, "gate", name);
        if family == 1 {
            family_passed = family_passed && sh39_json_integer(family_json, "assertions") > 0 && sh39_json_integer(family_json, "failures") == 0;
        }
        if family == 2 {
            usize required = sh39_files_count(name == "sh37-libraries") * 2;
            family_passed = family_passed && sh39_json_integer(family_json, "cases_total") == required &&
                sh39_json_integer(family_json, "cases_passed") == required && sh39_json_integer(family_json, "cases_completed") == required &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
        }
        if family == 3 {
            usize required = sh39_library_expected_rows(name);
            family_passed = family_passed && sh39_json_integer(family_json, "required_observations") == required &&
                sh39_json_integer(family_json, "observations") == required && sh39_json_integer(family_json, "passed") == required &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
        }
        if family == 4 {
            usize required = sh39_semantic_count(name);
            family_passed = family_passed && sh39_json_integer(family_json, "cases_total") == required &&
                sh39_json_integer(family_json, "cases_passed") == required && sh39_json_integer(family_json, "observations") == required * 2 &&
                sh39_json_integer(family_json, "observations_completed") == required * 2 && sh39_json_field(family_json, "partial") == "false" &&
                sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
        }
        if family == 5 {
            usize required = sh39_native_gate_count(name);
            family_passed = family_passed && required != 0 && sh39_json_integer(family_json, "required_cases") == required &&
                sh39_json_integer(family_json, "cases_completed") == required && sh39_json_integer(family_json, "cases_passed") == required &&
                sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
        }
        if family == 6 { family_passed = family_passed && sh39_retention_report_valid(family_json); }
        if family == 7 {
            usize required = sh39_retained_gate_count(name);
            family_passed = family_passed && required != 0 && sh39_json_field(family_json, "schema") == "\"openc.sh39.retained_gate.v1\"" &&
                sh39_json_integer(family_json, "required_cases") == required && sh39_json_integer(family_json, "cases_total") == required &&
                sh39_json_integer(family_json, "cases_completed") == required && sh39_json_integer(family_json, "cases_passed") == required &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "source_and_compiler_unchanged") == "true" &&
                sh39_json_field(family_json, "source_inventory_artifacts_written") == "true";
        }
        if family == 8 {
            usize required = sh39_data_gate_count(name);
            family_passed = family_passed && required != 0 && sh39_json_field(family_json, "schema") == "\"openc.sh39.data_gate.v1\"" &&
                sh39_json_integer(family_json, "required_cases") == required && sh39_json_integer(family_json, "cases_completed") == required &&
                sh39_json_integer(family_json, "cases_passed") == required && sh39_json_field(family_json, "partial") == "false" &&
                sh39_json_field(family_json, "source_and_compiler_unchanged") == "true" &&
                sh39_data_observations(sh39_json_field(family_json, "observations"), options.compiler, required == 45);
        }
        if family == 9 {
            usize required = sh39_lifetime_count(name); usize observations = required * sh39_lifetime_modes(name);
            family_passed = family_passed && required != 0 && sh39_json_field(family_json, "schema") == "\"openc.sh39.lifetime_gate.v1\"" &&
                sh39_json_integer(family_json, "cases_total") == required && sh39_json_integer(family_json, "cases_passed") == required &&
                sh39_json_integer(family_json, "observations") == observations && sh39_json_integer(family_json, "observations_completed") == observations &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
            if name == "worker-resources" {
                family_passed = family_passed && sh39_json_integer(family_json, "expected_requests") == 1425 &&
                    sh39_json_integer(family_json, "expected_completed_cells") == 1422 && sh39_json_integer(family_json, "completed_cells") == 1422 &&
                    sh39_json_field(family_json, "worker_transport_available") == "true" &&
                    sh39_json_integer(family_json, "combined_relay_worker_private_limit_bytes") == 134217728 &&
                    sh39_json_field(family_json, "relay_image_sha256") == sh39_json_field(family_json, "compiler_sha256");
            }
        }
        if family == 10 {
            usize required = 0;
            if name == "abi-x64" { required = 28; } if name == "pe-runtime" { required = 37; } if name == "winmd" { required = 29; }
            if name == "windows-modules" { required = 32; } if name == "native-scalars" { required = 68; }
            text checks = sh39_json_field(family_json, "checks");
            family_passed = family_passed && required != 0 && sh39_json_field(family_json, "schema") == "\"openc.sh39.platform_gate.v1\"" &&
                sh39_json_integer(family_json, "checks_total") == required && sh39_json_integer(family_json, "checks_passed") == required &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "authority_executed") == "false" &&
                sh39_json_field(checks, "fresh_directory_and_supplied_compiler") == "true" &&
                sh39_json_field(checks, "compiler_and_all_bound_inputs_unchanged") == "true";
        }
        if family == 11 || family == 12 {
            usize required = 38; text schema = "\"openc.sh39.tasks.v1\"";
            if family == 12 { required = 73; schema = "\"openc.sh39.network.v1\""; }
            family_passed = family_passed && sh39_json_field(family_json, "schema") == schema &&
                sh39_json_integer(family_json, "required_observations") == required && sh39_json_integer(family_json, "observations") == required &&
                sh39_json_integer(family_json, "passed") == required && sh39_json_field(family_json, "partial") == "false" &&
                sh39_json_field(family_json, "python_invoked") == "false" && sh39_json_field(family_json, "reused_legacy_report") == "false" &&
                sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
            if family == 12 {
                text load = sh39_json_field(family_json, "load"); text scenarios = sh39_json_field(load, "scenarios");
                usize connections = sh39_json_integer(load, "simultaneous_connections"); usize completed = sh39_json_integer(load, "completed_requests");
                usize duration = sh39_json_integer(load, "duration_ms");
                family_passed = family_passed && sh39_json_field(sh39_json_field(family_json, "profile"), "frozen_before_compiler_execution") == "true" &&
                    sh39_json_field(family_json, "temporary_tls_key_deleted") == "true" && sh39_json_field(load, "status") == "\"PASS\"" &&
                    connections >= 2000 && connections != ~cast(usize, 0) && completed >= 20000 && completed != ~cast(usize, 0) &&
                    duration >= 30000 && duration != ~cast(usize, 0) && sh39_json_integer(load, "peak_server_private_bytes") <= 268435456 &&
                    sh39_json_field(sh39_json_field(family_json, "independent_crosscheck"), "invoked") == "false";
                text[7] names = {"active-traffic", "slow-readers", "disconnects", "malformed-input", "cancellation", "bounded-memory", "clean-shutdown"};
                usize scenario = 0;
                while scenario < 7 { family_passed = family_passed && sh39_json_field(scenarios, names[scenario]) == "\"PASS\""; scenario = scenario + 1; }
            }
        }
        if family == 17 {
            family_passed = family_passed && sh39_json_field(family_json, "schema") == "\"openc.sh39.assets_codec_gate.v1\"" &&
                sh39_json_integer(family_json, "asset_cases_completed") == 40 && sh39_json_integer(family_json, "codec_cases_completed") == 12 &&
                sh39_json_integer(family_json, "compressor_vectors_completed") == 7 && sh39_json_integer(family_json, "commands") == 9 &&
                sh39_json_integer(family_json, "failures") == 0 && sh39_json_field(family_json, "partial") == "false" &&
                sh39_json_field(family_json, "source_and_compiler_unchanged") == "true" && sh39_json_field(family_json, "same_image_internal_observers") == "true";
        }
        text family_path = sh39_workflow_join(directory, "report.json");
        DBuffer family_hash = d_buffer_create(65); bool family_hashed = cli_workflow_sha256(family_path, family_hash);
        d_put(row, ",\"fresh_report\":"); cli_json_text(row, family_path);
        d_put(row, ",\"report_sha256\":"); cli_json_text(row, d_buffer_text(family_hash));
        d_buffer_destroy(family_hash); d_buffer_destroy(family_report);
        return family_passed && family_hashed && row.ok;
    }
    if name == "out-forward" {
        DBuffer forwarding_report = d_buffer_create(2097152);
        bool forwarding_passed = sh39_out_forward_gate(options.compiler, options.root, directory, forwarding_report);
        text forwarding_json = d_buffer_text(forwarding_report);
        forwarding_passed = forwarding_passed && sh39_json_valid(forwarding_json) &&
            sh39_json_integer(forwarding_json, "cases_total") == 13 && sh39_json_integer(forwarding_json, "cases_passed") == 13 &&
            sh39_json_field(forwarding_json, "partial") == "false" && sh39_json_field(forwarding_json, "compiler_unchanged") == "true";
        text forwarding_path = sh39_workflow_join(directory, "report.json");
        DBuffer forwarding_hash = d_buffer_create(65);
        bool forwarding_hashed = cli_workflow_sha256(forwarding_path, forwarding_hash);
        d_put(row, ",\"fresh_report\":"); cli_json_text(row, forwarding_path);
        d_put(row, ",\"report_sha256\":"); cli_json_text(row, d_buffer_text(forwarding_hash));
        d_buffer_destroy(forwarding_hash); d_buffer_destroy(forwarding_report);
        return forwarding_passed && forwarding_hashed && row.ok;
    }
    if name == "sh39-compiler-runtime" {
        DBuffer runtime_report = d_buffer_create(2097152);
        bool runtime_passed = sh39_compiler_runtime_gate(options.compiler, options.root, directory, runtime_report);
        text runtime_json = d_buffer_text(runtime_report);
        runtime_passed = runtime_passed && sh39_json_valid(runtime_json) &&
            sh39_json_field(runtime_json, "schema") == "\"openc.sh39.compiler_runtime.v1\"" &&
            sh39_json_integer(runtime_json, "required_cases") == 6 && sh39_json_integer(runtime_json, "passed_cases") == 6 &&
            sh39_json_field(runtime_json, "live_graph_passed") == "true" &&
            sh39_json_integer(runtime_json, "memory_contract_cases") == 4 && sh39_json_field(runtime_json, "memory_contract_passed") == "true" &&
            sh39_json_field(runtime_json, "parallel_diagnostics_passed") == "true" &&
            sh39_json_integer(sh39_json_field(runtime_json, "parallel_diagnostics"), "required_observations") == 3 &&
            sh39_json_field(sh39_json_field(runtime_json, "parallel_diagnostics"), "passed") == "true" &&
            sh39_json_field(runtime_json, "compiler_unchanged") == "true";
        text runtime_path = sh39_workflow_join(directory, "report.json");
        DBuffer runtime_hash = d_buffer_create(65);
        bool runtime_hashed = cli_workflow_sha256(runtime_path, runtime_hash);
        d_put(row, ",\"fresh_report\":"); cli_json_text(row, runtime_path);
        d_put(row, ",\"report_sha256\":"); cli_json_text(row, d_buffer_text(runtime_hash));
        d_buffer_destroy(runtime_hash); d_buffer_destroy(runtime_report);
        return runtime_passed && runtime_hashed && row.ok;
    }
    if name == "sh38-scripting" {
        DBuffer gate_report = d_buffer_create(8388608);
        bool gate_passed = sh39_scripting_gate(options.compiler, options.root, directory, gate_report);
        text gate_path = sh39_workflow_join(directory, "report.json");
        DBuffer gate_hash = d_buffer_create(65);
        bool hashed = cli_workflow_sha256(gate_path, gate_hash);
        d_put(row, ",\"fresh_report\":"); cli_json_text(row, gate_path);
        d_put(row, ",\"report_sha256\":"); cli_json_text(row, d_buffer_text(gate_hash));
        d_buffer_destroy(gate_hash); d_buffer_destroy(gate_report);
        return gate_passed && hashed && row.ok;
    }
    status created = sh28_template_create_directory(directory);
    if !created.ok { return false; }
    text result_path = sh39_workflow_join(directory, "report.json");
    DBuffer command = d_buffer_create(32768);
    if name == "native-conformance" {
        cli_workflow_command_start(command, options.compiler, "validate");
        cli_workflow_command_named_argument(command, "--manifest=", sh39_workflow_join(options.root, "conformance/fixtures/MANIFEST.json"));
    } else {
        cli_workflow_command_start(command, options.compiler, name);
        cli_workflow_command_named_argument(command, "--root=", options.root);
        cli_workflow_command_named_argument(command, "--artifacts=", sh39_workflow_join(directory, "artifacts"));
    }
    cli_workflow_command_named_argument(command, "--output=", result_path);
    usize timeout = 1800000;
    if name == "native-conformance" { timeout = 1200000; }
    Sh39Measurement measured = sh39_run_measured(d_buffer_text(command), timeout);
    text result;
    status loaded = file.read_text(result_path, out result);
    bool passed = measured.guarded && measured.exit_code == 0 && command.ok && loaded.ok;
    if passed && loaded.ok {
        if name == "native-conformance" { passed = sh39_conformance_report_valid(result) && sh39_conformance_bindings(options.root, result); }
        else { passed = sh39_audit_report_valid(result, name == "com-winrt-audit"); }
    }
    d_put(row, ",\"command\":"); cli_json_text(row, d_buffer_text(command));
    d_put(row, ",\"measurement\":"); sh39_measurement_json(row, measured);
    d_put(row, ",\"fresh_report\":"); cli_json_text(row, result_path);
    DBuffer result_hash = d_buffer_create(65);
    if loaded.ok && !cli_workflow_sha256(result_path, result_hash) { passed = false; }
    d_put(row, ",\"report_sha256\":"); cli_json_text(row, d_buffer_text(result_hash));
    if loaded.ok { sh28_platform_release_text(result); }
    if measured.status_code == 0 { sh28_platform_release_text(measured.output); }
    d_buffer_destroy(result_hash);
    d_buffer_destroy(command);
    return passed && row.ok;
}

unsafe bool sh39_qualification_run(ref Sh39Options options) {
    DBuffer digest = d_buffer_create(65);
    usize bytes = 0;
    bool identity = sh39_executable_identity(options.compiler, digest, bytes);
    DBuffer controller_hash = d_buffer_create(65);
    bool same_binary = cli_workflow_sha256(cli_self_executable(), controller_hash) && d_buffer_text(controller_hash) == d_buffer_text(digest);
    DBuffer freeze_hash = d_buffer_create(65);
    DBuffer bootstrap_hash = d_buffer_create(65);
    bool prerequisites = identity && same_binary && sh39_qualification_inventory_valid() &&
        cli_workflow_sha256(options.freeze, freeze_hash) && cli_workflow_sha256(options.bootstrap, bootstrap_hash) &&
        sh39_bootstrap_proof(options, d_buffer_text(digest));
    DBuffer report = d_buffer_create(8388608);
    sh39_qualification_header(report, false);
    d_put(report, ",\"compiler\":"); cli_json_text(report, options.compiler);
    d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(digest));
    d_put(report, ",\"controller_sha256\":"); cli_json_text(report, d_buffer_text(controller_hash));
    d_put(report, ",\"same_binary_orchestration\":"); native_put_bool(report, same_binary);
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, bytes);
    sh39_bootstrap_size_json(report, bytes);
    d_put(report, ",\"source_freeze_sha256\":"); cli_json_text(report, d_buffer_text(freeze_hash));
    d_put(report, ",\"bootstrap_report_sha256\":"); cli_json_text(report, d_buffer_text(bootstrap_hash));
    d_put(report, ",\"prerequisites_passed\":"); native_put_bool(report, prerequisites);
    d_put(report, ",\"gates\":[");
    usize index = 0;
    usize passed_count = 0;
    usize unsupported = 0;
    usize unverified = 0;
    while index < sh39_required_gate_count() {
        text name = sh39_qualification_gate_name(index);
        if index != 0 { d_put(report, ","); }
        d_put(report, "{\"name\":"); cli_json_text(report, name);
        d_put(report, ",\"compiler_sha256\":"); cli_json_text(report, d_buffer_text(digest));
        d_put(report, ",\"source_fingerprint\":"); cli_json_text(report, d_buffer_text(freeze_hash));
        d_put(report, ",\"implementation_class\":\"first-party-OpenC-required\",\"reused_legacy_row\":false");
        d_put(report, ",\"obligations\":"); cli_json_text(report, sh39_qualification_obligations(index));
        bool passed = false;
        if !sh39_qualification_native_port(index) {
            bool component_available = sh39_qualification_component_port(index);
            if component_available { unverified = unverified + 1; } else { unsupported = unsupported + 1; }
            d_put(report, ",\"blocker\":"); cli_json_text(report, sh39_qualification_blocker(index));
            if component_available { d_put(report, ",\"status\":\"UNVERIFIED_PORT\""); }
            else { d_put(report, ",\"status\":\"UNSUPPORTED_PORT\""); }
        } else {
            bool unchanged = prerequisites && sh39_hash_matches(options.compiler, d_buffer_text(digest)) &&
                sh39_hash_matches(options.bootstrap, d_buffer_text(bootstrap_hash)) &&
                sh39_frozen_matches(options.root, options.freeze);
            if unchanged {
                if index < sh39_retained_gate_count() { passed = sh39_qualification_native_gate(options, index, report); }
                else if name == "sh39-bootstrap-controller" { passed = sh39_bootstrap_proof(options, d_buffer_text(digest)); }
                else if name == "sh39-qualification-controller" { passed = sh39_qualification_inventory_valid() && sh39_controller_contract_tests(); }
                else if name == "sh39-workflow-controller" { passed = sh39_controller_contract_tests() && sh39_workflow_qualification_profile_contract_tests(); }
                else { passed = sh39_qualification_native_gate(options, index, report); }
                passed = passed && sh39_hash_matches(options.compiler, d_buffer_text(digest)) &&
                    sh39_hash_matches(options.bootstrap, d_buffer_text(bootstrap_hash)) &&
                    sh39_frozen_matches(options.root, options.freeze);
            }
            d_put(report, ",\"status\":"); sh39_put_status(report, passed);
        }
        d_put(report, "}");
        if passed { passed_count = passed_count + 1; }
        io.print("SH-39 qualify "); io.print(name); io.print(": ");
        if passed { io.println("PASS"); } else { io.println("BLOCKED/FAIL"); }
        index = index + 1;
    }
    bool success = prerequisites && unsupported == 0 && unverified == 0 && passed_count == sh39_required_gate_count() &&
        sh39_hash_matches(options.compiler, d_buffer_text(digest)) && sh39_frozen_matches(options.root, options.freeze);
    d_put(report, "],\"passed_gates\":"); d_put_usize(report, passed_count);
    d_put(report, ",\"unsupported_first_party_ports\":"); d_put_usize(report, unsupported);
    d_put(report, ",\"unverified_first_party_ports\":"); d_put_usize(report, unverified);
    d_put(report, ",\"python_invoked\":false,\"git_invoked\":false,\"gui_qualified\":false,\"status\":");
    sh39_put_status(report, success); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(options.output, "qualification.json"), d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(digest); d_buffer_destroy(controller_hash); d_buffer_destroy(freeze_hash); d_buffer_destroy(bootstrap_hash);
    return success && written;
}

unsafe i32 sh39_qualify_command() {
    Sh39Options options = sh39_options();
    if !sh39_parse_options(options) || options.freeze_only || options.seed != "" || options.seed_hash != "" ||
        (!options.inventory_only && options.gate == "" && (options.freeze == "" || options.bootstrap == "" || options.baseline == "")) ||
        (options.gate == "native-retention" && options.baseline == "") ||
        (options.gate != "" && (options.inventory_only || options.bootstrap != "")) {
        io.error("usage: openc tool qualify --root=ROOT --output=FRESH-DIRECTORY (--inventory | --gate=NAME [--compiler=EXE] [--baseline=EXE] | --compiler=EXE --source-freeze=FILE --bootstrap-report=FILE --baseline=EXE)\n");
        return 64;
    }
    cli_release_ensure_directory(path.directory(options.output));
    status created = sh28_template_create_directory(options.output);
    if !created.ok { io.error("error: fresh qualification output directory required\n"); return 1; }
    if options.inventory_only {
        if sh39_qualification_inventory(options.output) { io.println("SH-39 port inventory written; not qualification"); return 0; }
        return 1;
    }
    if options.gate != "" { return sh39_qualification_component(options); }
    if sh39_qualification_run(options) { io.println("SH-39 qualification: PASS"); return 0; }
    io.error("SH-39 qualification: FAIL (unsupported ports or failed evidence)\n");
    return 1;
}

unsafe i32 sh39_qualification_component(ref Sh39Options options) {
    usize selected = sh39_required_gate_count();
    usize index = 0;
    while index < sh39_required_gate_count() {
        if options.gate == sh39_qualification_gate_name(index) { selected = index; }
        index = index + 1;
    }
    DBuffer digest = d_buffer_create(65);
    bool identified = cli_workflow_sha256(options.compiler, digest);
    DBuffer report = d_buffer_create(8388608);
    d_put(report, "{\"schema\":\"openc.sh39.component_gate.v1\",\"scope\":\"single complete retained gate only; not full-matrix qualification\",\"partial\":true,\"qualification_claimed\":false,\"compiler_sha256\":");
    cli_json_text(report, d_buffer_text(digest));
    d_put(report, ",\"gate\":"); cli_json_text(report, options.gate);
    bool passed = identified && selected < sh39_required_gate_count() && sh39_qualification_component_port(selected) &&
        (selected < sh39_retained_gate_count() || selected >= 76);
    if options.freeze != "" { passed = passed && sh39_frozen_matches(options.root, options.freeze); }
    if passed { passed = sh39_qualification_native_gate(options, selected, report); }
    else { d_put(report, ",\"blocker\":"); cli_json_text(report, "Unknown/unported gate or failed component admission; no legacy row reuse"); }
    passed = passed && sh39_hash_matches(options.compiler, d_buffer_text(digest));
    if options.freeze != "" { passed = passed && sh39_frozen_matches(options.root, options.freeze); }
    d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(options.output, "component.json"), d_buffer_text(report));
    d_buffer_destroy(digest); d_buffer_destroy(report);
    if passed && written { io.println("SH-39 retained component gate: PASS (not qualification)"); return 0; }
    io.error("SH-39 retained component gate: FAIL\n"); return 1;
}
