import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void sh39_qualification_header(ref DBuffer report, bool inventory) {
    d_put(report, "{\"schema\":\"openc.sh39.qualification.v2\",\"implementation_language\":\"OpenC\",\"scope\":\"Windows x64 compiler/libraries/CLI; no GUI qualification, publication or network-isolation certification\",\"inventory_only\":");
    native_put_bool(report, inventory);
    sh39_assessment_json(report);
    d_put(report, ",\"partial\":false,\"retained_gate_count\":73,\"required_gate_count\":");
    d_put_usize(report, sh39_required_gate_count());
    d_put(report, ",\"required_new_group_count\":14");
    d_put(report, ",\"excluded_historical_gates\":[\"workbench-full\",\"workbench-headless\",\"console-layout\",\"native-performance (fresh native-retention measurements; comparative timing advisory under policy v2)\"],\"independent_oracle_allowlist\":[{\"path\":\"compiler/selfhost/verify_sh38_network.py\",\"sha256\":\"3c586e728a0f50daad92ab8bda316146edfc94a96f748c1036f546f39c1f6bb0\",\"component\":\"independent HTTP/TLS/socket traffic comparison only\",\"whole_legacy_verifier_allowlisted\":false,\"production_controller_invocation_permitted\":false,\"execution\":\"separate frozen cross-check, not run by this controller\"}],\"required_gates\":[");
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
        DBuffer family_report = d_buffer_create(8388608);
        bool family_passed = false;
        if family == 1 { family_passed = sh39_content_gate(name, options.compiler, options.root, directory, family_report); }
        if family == 2 { family_passed = sh39_filesystem_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 3 { family_passed = sh39_library_gate(options.compiler, options.root, directory, name, options.source_project, family_report); }
        if family == 4 { family_passed = sh39_semantic_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 5 { family_passed = sh39_native_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 6 { family_passed = options.baseline != "" && sh39_retention_gate(options.compiler, options.baseline, options.root, directory, family_report); }
        if family == 7 { family_passed = sh39_retained_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 8 { family_passed = sh39_data_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 9 { family_passed = sh39_lifetime_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 10 { family_passed = sh39_platform_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 11 { family_passed = sh39_task_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 12 { family_passed = sh39_network_gate_profile(options.compiler, options.root, directory, name, options.network_profile, family_report); }
        if family == 13 { family_passed = sh39_compiler_cache_gate(name, options.compiler, options.root, directory, options.source_project, family_report); }
        if family == 14 {
            if name == "array-initializers" || name == "indexed-bindings" { family_passed = sh39_core_gate(options.compiler, options.root, directory, name, family_report); }
            if name == "argument-snapshot" { family_passed = sh39_core_argument_gate(options.compiler, options.root, directory, family_report); }
            if name == "statement-handoff" { family_passed = sh39_core_statement_snapshot_gate(options.compiler, options.root, directory, options.source_project, family_report); }
            if name == "integer-boundaries" { family_passed = sh39_core_integer_snapshot_gate(options.compiler, options.root, directory, options.source_project, family_report); }
            if name == "native-worker-pool" { family_passed = sh39_core_pool_gate(options.compiler, options.root, directory, options.source_project, family_report); }
        }
        if family == 15 { family_passed = sh39_migration_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 16 { family_passed = sh39_dependency_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 17 { family_passed = sh39_assets_codec_gate(options.compiler, options.root, directory, name, family_report); }
        if family == 18 {
            if name == "hosted-differential" { family_passed = sh39_hosted_gate(options.compiler, options.root, directory, family_report); }
            else if name == "sh37-generator-tests" { family_passed = sh39_reference_generator37_gate(options.compiler, options.root, directory, family_report); }
            else if name == "sh38-contract-tests" { family_passed = sh39_reference_sh38_contract_gate(options.compiler, options.root, directory, family_report); }
            else if name == "reference-examples" { family_passed = sh39_reference_examples_gate(options.compiler, options.root, directory, family_report); }
            else if name == "sh39-generator-freshness" { family_passed = sh39_reference_freshness_gate(options.compiler, options.root, directory, family_report); }
            else if name == "sh39-source-registration" { family_passed = sh39_reference_registration_gate(options.compiler, options.root, directory, family_report); }
            else if name == "generated-reference" { family_passed = sh39_reference_generated_gate(options.compiler, options.root, directory, family_report); }
            else if name == "sh38-programs-native" || name == "sh38-programs-script" { family_passed = sh39_reference_programs38_gate(options.compiler, options.root, directory, name == "sh38-programs-script", family_report); }
            else { family_passed = sh39_reference_programs37_gate(options.compiler, options.root, directory, name == "sh37-programs-script", family_report); }
        }
        if family == 19 { family_passed = sh39_language37_gate(options.compiler, options.root, directory, family_report); }
        if family == 20 { family_passed = sh39_console37_gate(options.compiler, options.root, directory, family_report); }
        if family == 21 { family_passed = sh39_windows_backend_gate(options.compiler, options.root, directory, family_report); }
        if family == 22 { family_passed = sh39_qualification_ci_gate(options.compiler, options.root, directory, options.baseline, family_report); }
        if family == 23 { family_passed = sh39_module_graph_gate(options.compiler, options.root, directory, family_report); }
        if family == 24 { family_passed = sh39_core_differential_gate(options.compiler, options.root, directory, family_report); }
        text family_json = d_buffer_text(family_report);
        family_passed = family_passed && sh39_json_valid(family_json) && sh39_json_field(family_json, "status") == "\"PASS\"" &&
            sh39_qualification_text_field(family_json, "gate", name);
        if family == 1 {
            family_passed = family_passed && sh39_json_integer(family_json, "assertions") > 0 && sh39_json_integer(family_json, "failures") == 0;
        }
        if family == 2 {
            usize required = sh39_files_count(name == "sh37-libraries") * 2;
            family_passed = family_passed && sh39_files_report_bound(family_json, options.compiler, directory, name == "sh37-libraries");
            family_passed = family_passed && sh39_json_integer(family_json, "cases_total") == required &&
                sh39_json_integer(family_json, "cases_passed") == required && sh39_json_integer(family_json, "cases_completed") == required &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "source_and_compiler_unchanged") == "true";
        }
        if family == 3 {
            usize required = sh39_library_expected_rows(name);
            family_passed = family_passed && sh39_library_report_bound(family_json, options.compiler, options.root, directory, name, options.source_project);
            if name == "sh38-data" { family_passed = family_passed && options.source_project != "" && sh39_qualification_text_field(family_json, "runtime_project", options.source_project); }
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
            usize deadline = 1800000; if name == "worker" { deadline = 900000; } if name == "evaluator" { deadline = 1200000; }
            family_passed = family_passed && required != 0 && sh39_json_field(family_json, "schema") == "\"openc.sh39.retained_gate.v1\"" &&
                sh39_json_integer(family_json, "required_cases") == required && sh39_json_integer(family_json, "cases_total") == required &&
                sh39_json_integer(family_json, "cases_completed") == required && sh39_json_integer(family_json, "cases_passed") == required &&
                sh39_json_field(family_json, "partial") == "false" && sh39_json_field(family_json, "source_and_compiler_unchanged") == "true" &&
                sh39_json_field(family_json, "source_inventory_artifacts_written") == "true" &&
                sh39_json_integer(family_json, "suite_deadline_ms") == deadline && sh39_json_field(family_json, "suite_deadline_met") == "true" &&
                sh39_json_integer(family_json, "suite_elapsed_before_report_publication_ms") <= deadline;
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
                usize execution_elapsed = sh39_json_integer(family_json, "execution_elapsed_ms");
                usize audit_elapsed = sh39_json_integer(family_json, "final_audit_elapsed_ms");
                usize suite_elapsed = sh39_json_integer(family_json, "suite_elapsed_ms");
                family_passed = family_passed && sh39_json_integer(family_json, "expected_requests") == 1425 &&
                    sh39_json_integer(family_json, "expected_completed_cells") == 1422 && sh39_json_integer(family_json, "completed_cells") == 1422 &&
                    sh39_json_field(family_json, "worker_transport_available") == "true" &&
                    sh39_json_integer(family_json, "combined_relay_worker_private_limit_bytes") == 134217728 &&
                    sh39_json_field(family_json, "relay_image_sha256") == sh39_json_field(family_json, "compiler_sha256") &&
                    sh39_json_field(family_json, "suite_deadline_met") == "true" && execution_elapsed <= 120000 && audit_elapsed <= 120000 &&
                    suite_elapsed <= 120000 && execution_elapsed + audit_elapsed == suite_elapsed;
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
                family_passed = family_passed && sh39_network_bound_evidence(family_json, options.compiler, options.root, directory) &&
                    sh39_json_field(sh39_json_field(family_json, "profile"), "frozen_before_compiler_execution") == "true" &&
                    sh39_json_field(family_json, "temporary_tls_key_deleted") == "true" && sh39_json_field(load, "status") == "\"PASS\"" &&
                    connections >= 2000 && connections != ~cast(usize, 0) && completed >= 20000 && completed != ~cast(usize, 0) &&
                    duration >= 30000 && duration != ~cast(usize, 0) && sh39_json_integer(load, "peak_server_private_bytes") <= 268435456 &&
                    sh39_json_field(sh39_json_field(family_json, "independent_crosscheck"), "invoked") == "false";
                text[7] names = {"active-traffic", "slow-readers", "disconnects", "malformed-input", "cancellation", "bounded-memory", "clean-shutdown"};
                usize scenario = 0;
                while scenario < 7 { family_passed = family_passed && sh39_json_field(scenarios, names[scenario]) == "\"PASS\""; scenario = scenario + 1; }
            }
        }
        if family >= 13 && family <= 16 { family_passed = family_passed && sh39_qualification_adapter_report(name, family, family_json, options.source_project); }
        if family == 18 { family_passed = family_passed && sh39_qualification_reference_report(options, name, directory, family_json); }
        if family == 19 || family == 20 { family_passed = family_passed && sh39_qualification_core37_report(name, family_json); }
        if family == 21 { family_passed = family_passed && sh39_qualification_windows_report(options.compiler, directory, family_json); }
        if family == 22 { family_passed = family_passed && sh39_qualification_reference_report(options, name, directory, family_json); }
        if family == 23 { family_passed = family_passed && sh39_qualification_module_graph_report(options, directory, family_json); }
        if family == 24 { family_passed = family_passed && sh39_qualification_core_differential_report(options, directory, family_json); }
        if family == 17 {
            family_passed = family_passed && sh39_json_field(family_json, "schema") == "\"openc.sh39.assets_codec_gate.v1\"" &&
                sh39_json_integer(family_json, "asset_cases_completed") == 40 && sh39_json_integer(family_json, "codec_cases_completed") == 12 &&
                sh39_json_integer(family_json, "ascii85_cases_completed") == 269 &&
                sh39_json_integer(family_json, "quoted_safe85_cases_completed") == 269 &&
                sh39_json_integer(family_json, "compressor_vectors_completed") == 7 && sh39_json_integer(family_json, "commands") == 12 &&
                sh39_json_integer(family_json, "descriptor_rejections_completed") == 3 &&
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
        runtime_passed = runtime_passed && sh39_qualification_runtime_report(runtime_json);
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

unsafe bool sh39_qualification_owned_receipt(text source, text name, text image_hash, text expected_report) {
    return sh39_json_valid(source) && sh39_json_field(source, "schema") == "\"openc.sh39.component_gate.v1\"" &&
        sh39_qualification_text_field(source, "gate", name) && sh39_qualification_text_field(source, "compiler_sha256", image_hash) &&
        sh39_qualification_text_field(source, "fresh_report", expected_report) &&
        sh39_json_field(source, "partial") == "true" && sh39_json_field(source, "qualification_claimed") == "false" &&
        sh39_json_field(source, "status") == "\"PASS\"";
}

unsafe bool sh39_qualification_owned_gate(ref Sh39Options options, usize index, text image_hash, ref DBuffer row) {
    text name = sh39_qualification_gate_name(index); text destination = sh39_workflow_join(options.output, name);
    scope sh28_platform_release_text(destination);
    text component_path = sh39_workflow_join(destination, "component.json"); scope sh28_platform_release_text(component_path);
    text family_directory = sh39_workflow_join(destination, name); scope sh28_platform_release_text(family_directory);
    text family_path = sh39_workflow_join(family_directory, "report.json"); scope sh28_platform_release_text(family_path);
    DBuffer measurement_name = d_buffer_create(128); d_put(measurement_name, name); d_put(measurement_name, ".execution.json");
    text measurement_path = sh39_workflow_join(options.output, d_buffer_text(measurement_name)); d_buffer_destroy(measurement_name);
    scope sh28_platform_release_text(measurement_path);
    DBuffer command = d_buffer_create(32768); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    cli_workflow_command_start(command, options.compiler, "tool qualify");
    cli_workflow_command_named_argument(command, "--root=", options.root);
    cli_workflow_command_named_argument(command, "--output=", destination);
    cli_workflow_command_named_argument(command, "--compiler=", options.compiler);
    cli_workflow_command_named_argument(command, "--gate=", name);
    cli_workflow_command_named_argument(command, "--source-freeze=", options.freeze);
    cli_workflow_command_named_argument(command, "--bootstrap-report=", options.bootstrap);
    cli_workflow_command_named_argument(command, "--baseline=", options.baseline);
    cli_workflow_command_named_argument(command, "--source-project=", options.source_project);
    if name == "sh38-network" && options.network_profile != "" { cli_workflow_command_named_argument(command, "--load-profile=", options.network_profile); }
    Sh39Capture capture = sh39_capture_create(1048576);
    ptr byte capture_owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(capture_owner);
    bool fresh = sh39_library_attributes(destination) == 4294967295 && sh39_library_attributes(measurement_path) == 4294967295;
    bool observed = fresh && command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), options.root, "", 1800000,
        268435456, 805306368, 67108864, capture);
    DBuffer measurement = d_buffer_create((capture.output.length + capture.errors.length) * 8 + 8192);
    ptr byte measurement_owner = reinterpret(ptr byte, &measurement); scope d_buffer_destroy_owner(measurement_owner);
    sh39_capture_report(measurement, capture);
    bool measured = fresh && measurement.ok && sh39_write_new(measurement_path, d_buffer_text(measurement));
    bool supervised = observed && capture.launched && capture.complete && capture.exit_observed && capture.exit_code == 0 &&
        capture.guarded_before_execution && capture.root_only_process_limit && !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded &&
        capture.private_limit == 268435456 && capture.job_private_limit == 805306368 && capture.working_set_limit == 67108864 && capture.sample_interval_ms == 5;
    DBuffer component = sh39_library_read(component_path, 1048576);
    ptr byte component_owner = reinterpret(ptr byte, &component); scope d_buffer_destroy_owner(component_owner);
    text body = d_buffer_text(component); DBuffer family_hash = d_buffer_create(65);
    ptr byte family_hash_owner = reinterpret(ptr byte, &family_hash); scope d_buffer_destroy_owner(family_hash_owner);
    bool family_digest = component.ok && sh39_json_string(sh39_json_field(body, "report_sha256"), family_hash);
    DBuffer component_hash = d_buffer_create(65); DBuffer execution_hash = d_buffer_create(65);
    ptr byte component_hash_owner = reinterpret(ptr byte, &component_hash); scope d_buffer_destroy_owner(component_hash_owner);
    ptr byte execution_hash_owner = reinterpret(ptr byte, &execution_hash); scope d_buffer_destroy_owner(execution_hash_owner);
    bool bound = measured && component.ok && cli_workflow_sha256(component_path, component_hash) && cli_workflow_sha256(measurement_path, execution_hash);
    bool valid = supervised && bound && sh39_qualification_owned_receipt(body, name, image_hash, family_path) &&
        family_digest && sh39_digest_valid(d_buffer_text(family_hash)) && sh39_hash_matches(family_path, d_buffer_text(family_hash)) && sh39_hash_matches(options.compiler, image_hash);
    d_put(row, ",\"execution\":\"fresh-owned-same-image-gate\",\"component_receipt\":"); cli_json_text(row, component_path);
    d_put(row, ",\"component_receipt_sha256\":"); cli_json_text(row, d_buffer_text(component_hash));
    d_put(row, ",\"execution_measurement\":"); cli_json_text(row, measurement_path);
    d_put(row, ",\"execution_measurement_sha256\":"); cli_json_text(row, d_buffer_text(execution_hash));
    d_put(row, ",\"fresh_report\":"); cli_json_text(row, family_path);
    d_put(row, ",\"report_sha256\":"); cli_json_text(row, d_buffer_text(family_hash));
    if name == "native-retention" {
        DBuffer retention = sh39_library_read(family_path, 16777216);
        usize warnings = sh39_json_integer(d_buffer_text(retention), "advisory_warning_count");
        valid = valid && retention.ok && sh39_library_field(d_buffer_text(retention), "schema") == "openc.sh39.native_retention.v2" && warnings <= 5;
        d_put(row, ",\"advisory_warning_count\":"); if warnings <= 5 { d_put_usize(row, warnings); } else { d_put(row, "null"); }
        d_put(row, ",\"historical_threshold_status\":"); if warnings == 0 { cli_json_text(row, "PASS"); } else { cli_json_text(row, "WARNING"); }
        d_buffer_destroy(retention);
    }
    return valid && row.ok;
}

unsafe bool sh39_qualification_owned_contracts() {
    text digest = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    text source = "{\"schema\":\"openc.sh39.component_gate.v1\",\"gate\":\"worker\",\"compiler_sha256\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"fresh_report\":\"fresh/worker/report.json\",\"partial\":true,\"qualification_claimed\":false,\"status\":\"PASS\"}";
    if !sh39_qualification_owned_receipt(source, "worker", digest, "fresh/worker/report.json") { return false; }
    if sh39_qualification_owned_receipt(source, "evaluator", digest, "fresh/worker/report.json") ||
        sh39_qualification_owned_receipt(source, "worker", digest, "stale/worker/report.json") ||
        sh39_qualification_owned_receipt(source, "worker", "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", "fresh/worker/report.json") { return false; }
    text[5] patterns = {"\"status\":\"PASS\"", "\"partial\":true", "\"qualification_claimed\":false", "openc.sh39.component_gate.v1", "\"gate\":\"worker\""};
    text[5] replacements = {"\"status\":\"FAIL\"", "\"partial\":false", "\"qualification_claimed\":true", "legacy.report", "\"gate\":\"worker\",\"gate\":\"worker\""};
    usize index = 0;
    while index < 5 {
        DBuffer changed = d_buffer_create(1024); sh39_library_replace(changed, source, patterns[index], replacements[index]);
        bool rejected = changed.ok && !sh39_qualification_owned_receipt(d_buffer_text(changed), "worker", digest, "fresh/worker/report.json");
        d_buffer_destroy(changed); if !rejected { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_qualification_run(ref Sh39Options options) {
    DBuffer digest = d_buffer_create(65);
    usize bytes = 0;
    bool identity = sh39_executable_identity(options.compiler, digest, bytes);
    DBuffer controller_hash = d_buffer_create(65);
    bool same_binary = cli_workflow_sha256(cli_self_executable(), controller_hash) && d_buffer_text(controller_hash) == d_buffer_text(digest);
    DBuffer freeze_hash = d_buffer_create(65);
    DBuffer bootstrap_hash = d_buffer_create(65);
    DBuffer profile_hash = d_buffer_create(65);
    bool profile_bound = options.network_profile == "" || cli_workflow_sha256(options.network_profile, profile_hash);
    bool prerequisites = identity && same_binary && profile_bound && sh39_qualification_inventory_valid() &&
        cli_workflow_sha256(options.freeze, freeze_hash) && cli_workflow_sha256(options.bootstrap, bootstrap_hash) &&
        sh39_qualification_select_project(options, d_buffer_text(digest));
    DBuffer report = d_buffer_create(1048576);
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
    DBuffer first_lane = d_buffer_create(262144); DBuffer second_lane = d_buffer_create(262144);
    bool fast_joined = prerequisites && sh39_fast_phase(options, d_buffer_text(digest), d_buffer_text(freeze_hash), first_lane, second_lane);
    d_put(report, ",\"fast_lanes_joined_before_serial\":"); native_put_bool(report, fast_joined);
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
                (options.network_profile == "" || sh39_hash_matches(options.network_profile, d_buffer_text(profile_hash))) &&
                sh39_hash_matches(options.bootstrap, d_buffer_text(bootstrap_hash)) &&
                sh39_frozen_matches(options.root, options.freeze);
            if unchanged {
                usize lane = sh39_fast_lane(name);
                if lane < 2 {
                    text lane_source = d_buffer_text(first_lane); if lane == 1 { lane_source = d_buffer_text(second_lane); }
                    passed = fast_joined && sh39_fast_result(lane_source, name, report);
                }
                else if index < sh39_retained_gate_count() { passed = sh39_qualification_owned_gate(options, index, d_buffer_text(digest), report); }
                else if name == "sh39-bootstrap-controller" { passed = sh39_bootstrap_proof(options, d_buffer_text(digest)); }
                else if name == "sh39-qualification-controller" { passed = sh39_qualification_inventory_valid() && sh39_controller_contract_tests() && sh39_qualification_owned_contracts(); }
                else if name == "sh39-workflow-controller" { passed = sh39_controller_contract_tests() && sh39_workflow_qualification_profile_contract_tests(); }
                else { passed = sh39_qualification_owned_gate(options, index, d_buffer_text(digest), report); }
                passed = passed && sh39_hash_matches(options.compiler, d_buffer_text(digest)) &&
                    (options.network_profile == "" || sh39_hash_matches(options.network_profile, d_buffer_text(profile_hash))) &&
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
    bool success = prerequisites && fast_joined && unsupported == 0 && unverified == 0 && passed_count == sh39_required_gate_count() &&
        (options.network_profile == "" || sh39_hash_matches(options.network_profile, d_buffer_text(profile_hash))) &&
        sh39_hash_matches(options.compiler, d_buffer_text(digest)) && sh39_frozen_matches(options.root, options.freeze);
    d_put(report, "],\"passed_gates\":"); d_put_usize(report, passed_count);
    d_put(report, ",\"unsupported_first_party_ports\":"); d_put_usize(report, unsupported);
    d_put(report, ",\"unverified_first_party_ports\":"); d_put_usize(report, unverified);
    d_put(report, ",\"python_invoked\":false,\"git_invoked_for_compilation\":false,\"repository_checks_use_independent_git\":true,\"gui_qualified\":false,\"status\":");
    sh39_put_status(report, success); d_put(report, "}\n");
    bool written = report.ok && sh39_write_new(sh39_workflow_join(options.output, "qualification.json"), d_buffer_text(report));
    d_buffer_destroy(report); d_buffer_destroy(digest); d_buffer_destroy(controller_hash); d_buffer_destroy(freeze_hash); d_buffer_destroy(bootstrap_hash); d_buffer_destroy(profile_hash);
    d_buffer_destroy(first_lane); d_buffer_destroy(second_lane);
    return success && written;
}

unsafe i32 sh39_qualify_command() {
    Sh39Options options = sh39_options();
    if !sh39_parse_options(options) || options.freeze_only || options.seed != "" || options.seed_hash != "" ||
        (options.network_profile != "" && options.gate != "" && options.gate != "sh38-network") ||
        (!options.inventory_only && options.gate == "" && (options.freeze == "" || options.bootstrap == "" || options.baseline == "")) ||
        ((options.gate == "native-retention" || options.gate == "sh39-ci-controller") && options.baseline == "") ||
        (options.gate != "" && (options.inventory_only || (options.bootstrap != "" && options.freeze == ""))) ||
        (sh39_qualification_requires_project(options.gate) && options.source_project == "" && options.bootstrap == "") {
        io.error("usage: openc tool qualify --root=ROOT --output=FRESH-DIRECTORY (--inventory | --gate=NAME [--compiler=EXE] [--baseline=EXE] [--source-project=IMMUTABLE-PROJECT | --source-freeze=FILE --bootstrap-report=FILE] | --compiler=EXE --source-freeze=FILE --bootstrap-report=FILE --baseline=EXE)\n");
        return 64;
    }
    cli_release_ensure_directory(path.directory(options.output));
    status created = sh28_template_create_directory(options.output);
    if !created.ok { io.error("error: fresh qualification output directory required\n"); return 1; }
    if options.inventory_only {
        if sh39_qualification_inventory(options.output) { io.println("SH-39 port inventory written; not qualification"); return 0; }
        return 1;
    }
    if options.gate == "__sh39-fast-lane-0" || options.gate == "__sh39-fast-lane-1" { return sh39_fast_worker(options); }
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
    DBuffer report = d_buffer_create(1048576);
    d_put(report, "{\"schema\":\"openc.sh39.component_gate.v1\",\"scope\":\"single complete retained gate only; not full-matrix qualification\",\"partial\":true,\"qualification_claimed\":false,\"compiler_sha256\":");
    cli_json_text(report, d_buffer_text(digest));
    d_put(report, ",\"gate\":"); cli_json_text(report, options.gate);
    bool passed = identified && selected < sh39_required_gate_count() && sh39_qualification_component_port(selected) &&
        (selected < sh39_retained_gate_count() || selected >= 76);
    if passed { passed = sh39_qualification_component_project(options, d_buffer_text(digest), report); }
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
