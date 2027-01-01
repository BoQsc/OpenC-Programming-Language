import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

usize sh39_size_target() { return 12582912; }
usize sh39_size_warning() { return 20971520; }

unsafe status sh39_file_size(text path, out usize bytes) {
    ptr byte wide = sh28_platform_path_utf16(path);
    if wide == null { return status{code = 2}; }
    scope memory.free(wide);
    usize library;
    status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return opened; }
    scope sh28_platform_library_close(library);
    usize procedure;
    status found = sh28_platform_symbol(library, "GetFileAttributesExW", out procedure);
    if !found.ok { return found; }
    ptr byte information = memory.alloc(40);
    ptr byte arguments = memory.alloc(24);
    if information == null || arguments == null {
        memory.free(information); memory.free(arguments);
        return status{code = 3};
    }
    scope memory.free(information); scope memory.free(arguments);
    memory.store_usize(arguments, sh28_address(wide));
    memory.store_usize(arguments + 8, 0);
    memory.store_usize(arguments + 16, sh28_address(information));
    if sh28_platform_call(procedure, arguments, 3) == 0 { return status{code = 3}; }
    if (sh28_read32(information, 0) & 16) != 0 { return status{code = 2}; }
    bytes = sh28_read32(information, 28) * cast(usize, 4294967296) + sh28_read32(information, 32);
    return status{code = 0};
}

unsafe i32 sh39_size_command() {
    text input = process.executable_path();
    text output = "";
    bool selected = false;
    usize argument = 2;
    while argument < process.argument_count() {
        text option = process.argument(argument);
        if cli_has_prefix(option, "--input=") && !selected {
            input = cli_remove_prefix(option, "--input="); selected = true;
        } else if cli_has_prefix(option, "--output=") && text.byte_length(output) == 0 {
            output = cli_remove_prefix(option, "--output=");
        } else if option != "--json" {
            io.error("usage: openc tool size [--input=FILE] [--output=REPORT.json] [--json]\n");
            return 64;
        }
        argument = argument + 1;
    }
    usize bytes;
    status measured = sh39_file_size(input, out bytes);
    if !measured.ok { io.error("Could not measure the selected file.\n"); return 1; }
    DBuffer report = d_buffer_create(text.byte_length(input) * 6 + 32768);
    ptr byte report_owner = reinterpret(ptr byte, &report);
    scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.size.v1\",\"scope\":\"size-only-not-qualification\",\"path\":");
    cli_json_text(report, input);
    d_put(report, ",\"bytes\":"); d_put_usize(report, bytes);
    d_put(report, ",\"target_bytes\":"); d_put_usize(report, sh39_size_target());
    d_put(report, ",\"revision_warning_bytes\":"); d_put_usize(report, sh39_size_warning());
    d_put(report, ",\"within_target\":");
    if bytes <= sh39_size_target() { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"revision_required\":");
    if bytes >= sh39_size_warning() { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"target_deviation_bytes\":");
    if bytes < sh39_size_target() { d_put(report, "-"); d_put_usize(report, sh39_size_target() - bytes); }
    else { d_put_usize(report, bytes - sh39_size_target()); }
    sh39_size_sections(input, bytes, report);
    if input == process.executable_path() { sh39_size_bundle(report); }
    d_put(report, "}\n");
    if !report.ok { return 1; }
    if text.byte_length(output) != 0 {
        status written = file.write_text(output, d_buffer_text(report));
        if !written.ok { io.error("Could not write the size report.\n"); return 1; }
    }
    io.print(d_buffer_text(report));
    if bytes >= sh39_size_warning() { return 3; }
    if bytes > sh39_size_target() { return 2; }
    return 0;
}

unsafe i32 sh39_tool_command() {
    if process.argument_count() >= 2 {
        text command = process.argument(1);
        if command == "offline-rule" { return mi_offline_command(); }
        if command == "offline-fault-check" { return mi_fault_command(); }
        if command == "release-public" { return sh39_release_public_command(); }
        if command == "release-casefold-generate" { return sh39_release_casefold_generate_command(); }
        if command == "audit-match-check" { return sh39_audit_match_check_command(); }
        if command == "audit-reference" { return sh39_audit_reference_command(); }
        if command == "release-controller-check" { return sh39_release_controller_check_command(); }
        if command == "release-assembly-check" { return sh39_release_assembly_check_command(); }
        if command == "release-contract-check" { return sh39_release_contract_check_command(); }
        if command == "release-intent-actor" { return sh39_release_intent_actor_command(); }
        if command == "release-api-check" { return sh39_release_api_check_command(); }
        if command == "release-hosted-check" { return sh39_release_hosted_check_command(); }
        if command == "release-public-contract" {
            if process.argument_count() != 2 { return 64; }
            if !sh39_release_public_contracts() { return 1; }
            io.println("release-public-contracts-ok (not qualification)"); return 0;
        }
        if command == "size" { return sh39_size_command(); }
        if command == "qualification-pair-actor" { return sh39_fast_actor_command(); }
        if command == "qualification-pair-check" {
            if process.argument_count() != 3 { return 64; }
            if !sh39_fast_pair_contracts(process.argument(2)) { return 1; }
            io.println("paired-workers-barrier-join-failure-timeout-ok (not qualification)"); return 0;
        }
        if command == "library-copy-abi" {
            if process.argument_count() != 3 { return 64; }
            if !sh39_library_abi_core(process.argument(2)) { return 1; }
            io.println("copy-abi-64-ok"); return 0;
        }
        if command == "codec-check" { return sh39_codec_command(); }
        if command == "literal-convert" { return sh39_literal_convert_command(); }
        if command == "capture-check" { return sh39_capture_check(); }
        if command == "qualification-controller-check" {
            if process.argument_count() != 2 { return 64; }
            if !sh39_controller_contract_tests() || !sh39_qualification_owned_contracts() || !sh39_workflow_qualification_profile_contract_tests() { return 1; }
            io.println("qualification-controller-contracts-ok (not qualification)"); return 0;
        }
        if command == "runtime-check" { return sh39_compiler_check_command(); }
        if command == "live-check" { return sh39_live_check(); }
        if command == "compiler-observation-check" {
            if !sh39_compiler_observation_contract() { return 1; }
            io.println("compiler-observation-contracts-36-ok"); return 0;
        }
        if command == "branch-layout-check" { return sh39_branch_layout_check(); }
        if command == "latency-check" { return sh39_latency_command(); }
        if command == "retained-memory-check" { return sh39_latency_command(); }
        if command == "network-actor" { return sh39_network_actor(); }
        if command == "network-evidence-check" { return sh39_network_evidence_command(); }
        if command == "library-evidence-check" { return sh39_library_evidence_command(); }
        if command == "program-contract-check" {
            if process.argument_count() != 2 { return 64; }
            if !sh39_programs38_inventory_contract() { return 1; }
            io.println("programs38-seven-program-inventory-contracts-ok"); return 0;
        }
        if command == "frame-slot-check" {
            if process.argument_count() != 2 { return 64; }
            if !sh39_frame_slot_contract() { return 1; }
            io.println("frame-slot-contracts-192-ok"); return 0;
        }
        if command == "platform-call-check" {
            if process.argument_count() == 3 { return sh39_platform_call_run(process.argument(2)); }
            if process.argument_count() != 2 { return 64; }
            if !sh39_platform_call_contract() { return 1; }
            io.println("platform-bridge-arguments-34-rejections-2-ok"); return 0;
        }
        if command == "retention-check" { return sh39_retention_command(); }
        if command == "partition-pairs" { return sh39_partition_benchmark_command(); }
        if command == "native-worker-pool-map" { return sh39_core_pool_map_command(); }
        if command == "partition-ci-check" { if process.argument_count() != 2 { return 64; } if !sh39_partition_ci_contracts() || !sh39_partition_ci_temp_contracts() { return 1; } io.println("partition-ci-contracts-and-owned-temp-ok"); return 0; }
        if command == "partition-pairs-check" { return sh39_partition_contract_command(); }
        if command == "process-exit-check" { return sh39_process_exit_check_command(); }
        if command == "copy-current-check" {
            if process.argument_count() != 2 { return 64; }
            if !sh39_contract38_wide_vectors() { return 1; }
            io.println("current-copy-22-abi-176-rejections-2-ok"); return 0;
        }
        if command == "initializer-location-check" {
            if process.argument_count() != 2 { return 64; }
            if !sh39_language37_location_contracts() { return 1; }
            io.println("initializer-location-contracts-16-ok"); return 0;
        }
        if command == "demos" { return sh39_demos_command(); }
        if command == "console37-actor" { return sh39_console37_actor_command(); }
        if command == "profile-eval" { return sh39_profile_eval_command(); }
        if command == "capture-actor" { return sh39_capture_actor(); }
        if command == "metadata" { return sh39_metadata_command(); }
        if command == "register" { return sh39_register_command(); }
        if command == "reference" { return sh39_reference_command(); }
        if command == "refresh" { return sh39_refresh_command(); }
        if command == "resources" { return sh39_resources_command(); }
        if command == "assets" { return sh39_assets_command(); }
        if command == "bootstrap" { return sh39_bootstrap_command(); }
        if command == "snapshot" { return sh39_snapshot_command(); }
        if command == "qualify" { return sh39_qualify_command(); }
        if command == "workflow" { return sh39_workflow_command(); }
        if command == "ci" { return sh39_ci_command(); }
        if command == "ci-build-check" { return sh39_ci_build_check_command(); }
        if command == "ci-release" { return sh39_ci_release_command(); }
        if command == "ci-release-check" { return sh39_ci_release_check_command(); }
        if command == "ci-contract-check" { return sh39_ci_contract_check(); }
        if command == "ci-freeze-check" { return sh39_ci_freeze_check(); }
        if command == "release" { return sh39_release_command(); }
        if command == "release-workflow" { return sh39_release_workflow_command(); }
        if command == "benchmark-parallel" { return sh39_parallel_command(); }
        if command == "benchmark-flow" { return sh39_flow_command(); }
        if command == "benchmark-flow-check" { return sh39_flow_check_command(); }
        if command == "flow-fallback" { return sh39_flow_fallback_command(); }
        if command == "assessment-check" { return sh39_assessment_check_command(); }
        if command == "request" { return sh39_request_command(); }
        if command == "production-corpus-check" { return sh39_production_check_command(); }
        if command == "benchmark-parallel-check" { return sh39_parallel_check_command(); }
        if command == "resource-codec-check" { return sh39_resources_codec_check_command(); }
        if command == "worker-tradeoff" { return sh39_worker_tradeoff_command(); }
        if command == "worker-tradeoff-check" { return sh39_worker_tradeoff_check_command(); }
        if command == "native-chunks" { return sh39_chunks_command(); }
        if command == "native-chunks-check" { return sh39_chunks_check_command(); }
        if command == "object-order-check" { return sh39_object_order_check_command(); }
        if command == "worker-resource-relay" { return sh39_lifetime_worker_relay_command(); }
        if command == "content-cache-worker" && process.argument_count() == 3 { return sh39_content_gate_cache_worker(process.argument(2)); }
        if command == "compiler-cache-context-worker" && process.argument_count() == 3 { return sh39_compiler_cache_context_worker(process.argument(2)); }
        if command == "compiler-cache-writer" && process.argument_count() == 8 {
            return sh39_compiler_cache_writer(process.argument(2), process.argument(3), process.argument(4), process.argument(5), process.argument(6), process.argument(7));
        }
        if command == "compiler-cache-hash-worker" && process.argument_count() == 5 {
            text mode = process.argument(4); if mode != "available" && mode != "unavailable" { return 64; }
            return sh39_compiler_cache_hash_worker(process.argument(2), process.argument(3), mode == "available");
        }
        if command == "migration-isolation-probe" && process.argument_count() == 5 { return sh39_migration_isolation_probe_command(); }
        if command == "host" || command == "measure" { return sh39_host_command(); }
        if command == "audit" { return sh39_audit_command(); }
        if command != "help" && command != "--help" {
            io.error("Unknown or not yet integrated OpenC tool command. Use openc tool help.\n");
            return 64;
        }
    }
    io.println("OpenC embedded automation tools");
    io.println("  openc tool size [--input=FILE] [--output=REPORT.json]");
    io.println("  openc tool metadata|reference|resources|assets|register [--root=ROOT] [--check]");
    io.println("  openc tool refresh [--root=ROOT] --output=FRESH-DIRECTORY (regenerate and check; rebuild required)");
    io.println("  openc tool bootstrap|qualify|workflow [--root=ROOT] [--output=DIRECTORY]");
    io.println("  openc tool snapshot --root=ROOT --output=FRESH-DIRECTORY");
    io.println("  openc tool host|measure|audit [OPTIONS]");
    io.println("  openc tool audit-reference --root=ROOT --inventory=JSON --sha256=SHA256 [--output=FRESH_FILE]");
    io.println("  openc tool audit-match-check (native census equivalence and bound regressions)");
    io.println("  openc tool release-casefold-generate CaseFolding-17.0.0.txt FRESH_OUTPUT.p");
    io.println("  openc tool release-controller-check ROOT FRESH_OUTPUT (native controller regressions; no publication)");
    io.println("  openc tool offline-rule --operation=create|verify|remove --request=JSON --output=FRESH-DIRECTORY (owned-copy audit; administrator access required)");
    io.println("  openc tool offline-fault-check INPUT.json FRESH-DIRECTORY (fault regressions, not isolation qualification)");
    io.println("  openc tool release-public --output=FRESH-DIRECTORY (stream-verify immutable public v1.0.0; never publish)");
    io.println("  openc tool release-public-contract (offline policy regressions, not qualification)");
    io.println("  openc tool release-assembly-check ROOT FRESH_OUTPUT (synthetic deterministic assembly regressions; no publication)");
    io.println("  openc tool release-contract-check ROOT FRESH_OUTPUT (350 evidence, policy, I/O, archive, CLI and Git/intent regressions; no publication)");
    io.println("  openc tool release-api-check --output=FRESH_DIRECTORY (read-only HTTP/auth/redirect regressions; no publication)");
    io.println("  openc tool latency-check --root=ROOT --output=FRESH-DIRECTORY");
    io.println("  openc tool retained-memory-check --root=ROOT --output=FRESH-DIRECTORY");
    io.println("  openc tool partition-pairs --baseline=EXE --candidate=EXE --project=PROJECT --output=FRESH-DIRECTORY");
    io.println("  openc tool process-exit-check ROOT FRESH_OUTPUT (native, COFF, CLI and captured-session exit contracts)");
    io.println("  openc tool demos ROOT FRESH_OUTPUT [--check-only] (all six maintained demos, exact native CLI output)");
    io.println("  openc tool benchmark-parallel REQUEST.json (native serial/2/4/auto paired builds, original guards and gain rules)");
    io.println("  openc tool benchmark-flow REQUEST.json (paired flow workers, stable outputs and original regression policy)");
    io.println("  openc tool benchmark-flow-check ROOT FRESH_OUTPUT BASELINE (native policy and actual paired-build regressions)");
    io.println("  openc tool flow-fallback REQUEST.json (same-image explicit fallback and ordinary threaded builds)");
    io.println("  openc tool assessment-check (advisory thresholds never waive missing evidence or incorrect results)");
    io.println("  openc tool request REQUEST.json (strict native request dispatch for CI; no shell or extracted tool payload)");
    io.println("  openc tool production-corpus-check (request, source translation and explicit cold-cache contracts)");
    io.println("  openc tool benchmark-parallel-check ROOT FRESH_OUTPUT (request/statistics and actual paired-build regressions)");
    io.println("  openc tool worker-tradeoff REQUEST.json (same-image two/four worker memory proof reduction)");
    io.println("  openc tool native-chunks REQUEST.json (five workloads, serial/chunked/default byte identity and repeated diagnostics)");
    io.println("  openc tool native-chunks-check (native scheduling/request/timing regressions)");
    io.println("  openc tool object-order-check ROOT FRESH_OUTPUT (canonical record permutations, failures and four actual build modes)");
    io.println("  openc tool worker-tradeoff-check|resource-codec-check (native policy and codec regressions)");
    io.println("  openc tool release --root=ROOT --request=JSON --output=FRESH_DIRECTORY (candidate|acquire-candidate|validate-intent|collect-hosted|fetch-hosted|verify-archives|verify-evidence|verify-set|verify-local|publish|validate-legacy-intent|legacy-build|legacy-package)");
    io.println("  openc tool release-workflow REQUEST.json (native guarded CI release requests; mode exported only after validated intent)");
    io.println("  openc tool ci-build-check REQUEST.json (guarded build receipt and 12 MiB image check; not qualification)");
    io.println("  openc tool ci-release REQUEST.json (inspect full qualification or publish the unchanged qualified image)");
    io.println("  openc tool ci-release-check REQUEST.json (offline release/tag/build-receipt contracts)");
    io.println("    publish requires explicit current owner intent, pinned notes and authenticated approval; verification never authorizes publication.");
    io.println("Size goal: 12 MiB. At 20 MiB, architecture revision is required.");
    return 0;
}
