import system.text;

usize sh39_retained_gate_count() { return 73; }
usize sh39_required_gate_count() { return 87; }

text sh39_qualification_gate_name(usize index) {
    if index == 0 { return "native-conformance"; }
    if index == 1 { return "worker"; }
    if index == 2 { return "evaluator"; }
    if index == 3 { return "core-differential"; }
    if index == 4 { return "hosted-differential"; }
    if index == 5 { return "module-graph-windows"; }
    if index == 6 { return "out-forward"; }
    if index == 7 { return "native-semantics"; }
    if index == 8 { return "native-outputs"; }
    if index == 9 { return "native-cleanup"; }
    if index == 10 { return "native-cleanup-coff"; }
    if index == 11 { return "slice-ranges"; }
    if index == 12 { return "reachability"; }
    if index == 13 { return "switch"; }
    if index == 14 { return "initialization"; }
    if index == 15 { return "compound-assignments"; }
    if index == 16 { return "ref-values"; }
    if index == 17 { return "resource-fields"; }
    if index == 18 { return "worker-resources"; }
    if index == 19 { return "embedded-content"; }
    if index == 20 { return "content-cache-coff"; }
    if index == 21 { return "content-copy-alone"; }
    if index == 22 { return "windows-backend"; }
    if index == 23 { return "script-cli"; }
    if index == 24 { return "source-inventory"; }
    if index == 25 { return "pe-coff-audit"; }
    if index == 26 { return "com-winrt-audit"; }
    if index == 27 { return "abi-x64"; }
    if index == 28 { return "pe-runtime"; }
    if index == 29 { return "winmd"; }
    if index == 30 { return "windows-modules"; }
    if index == 31 { return "native-scalars"; }
    if index == 32 { return "cli-regression"; }
    if index == 33 { return "project-regression"; }
    if index == 34 { return "lsp"; }
    if index == 35 { return "semantic-lsp"; }
    if index == 36 { return "argument-snapshot"; }
    if index == 37 { return "array-initializers"; }
    if index == 38 { return "indexed-bindings"; }
    if index == 39 { return "integer-boundaries"; }
    if index == 40 { return "statement-handoff"; }
    if index == 41 { return "native-worker-pool"; }
    if index == 42 { return "test_native_object_cache"; }
    if index == 43 { return "test_native_object_cache_retry"; }
    if index == 44 { return "test_cache_file_hash"; }
    if index == 45 { return "verify_sh27_hash_context"; }
    if index == 46 { return "test_native_frontend_edges"; }
    if index == 47 { return "test_coff_hash_fallback"; }
    if index == 48 { return "test_coff_bounded_reader"; }
    if index == 49 { return "test_frontend_publication"; }
    if index == 50 { return "test_module_coff_set"; }
    if index == 51 { return "test_coff_relocation_targets"; }
    if index == 52 { return "reproducible-packages"; }
    if index == 53 { return "sh37-language"; }
    if index == 54 { return "sh37-libraries"; }
    if index == 55 { return "sh37-console"; }
    if index == 56 { return "sh37-programs-native"; }
    if index == 57 { return "sh37-programs-script"; }
    if index == 58 { return "generated-reference"; }
    if index == 59 { return "reference-examples"; }
    if index == 60 { return "sh37-generator-tests"; }
    if index == 61 { return "sh38-scripting"; }
    if index == 62 { return "sh38-data"; }
    if index == 63 { return "sh38-utilities"; }
    if index == 64 { return "sh38-filesystem"; }
    if index == 65 { return "sh38-tasks"; }
    if index == 66 { return "sh38-network"; }
    if index == 67 { return "sh38-documents"; }
    if index == 68 { return "sh38-binary"; }
    if index == 69 { return "sh38-programs-native"; }
    if index == 70 { return "sh38-programs-script"; }
    if index == 71 { return "sh38-contract-tests"; }
    if index == 72 { return "native-retention"; }
    if index == 73 { return "sh39-bootstrap-controller"; }
    if index == 74 { return "sh39-qualification-controller"; }
    if index == 75 { return "sh39-workflow-controller"; }
    if index == 76 { return "sh39-ownership-regressions"; }
    if index == 77 { return "sh39-sdk-collections-json-hash"; }
    if index == 78 { return "sh39-filesystem"; }
    if index == 79 { return "sh39-host-archive"; }
    if index == 80 { return "sh39-assets-codec"; }
    if index == 81 { return "sh39-generator-freshness"; }
    if index == 82 { return "sh39-source-registration"; }
    if index == 83 { return "sh39-dependency-closure"; }
    if index == 84 { return "sh39-foreign-runtime-unavailable"; }
    if index == 85 { return "sh39-ci-controller"; }
    if index == 86 { return "sh39-compiler-runtime"; }
    return "";
}

bool sh39_qualification_native_port(usize index) {
    text name = sh39_qualification_gate_name(index);
    return sh39_qualification_family(name) != 0 || name == "native-conformance" || name == "pe-coff-audit" || name == "out-forward" ||
        name == "native-semantics" || name == "native-outputs" ||
        name == "native-retention" || name == "sh39-assets-codec" || name == "abi-x64" ||
        name == "cli-regression" || name == "project-regression" || name == "lsp" ||
        name == "sh39-ownership-regressions" || name == "sh39-sdk-collections-json-hash" ||
        name == "com-winrt-audit" || name == "sh38-scripting" || name == "sh39-compiler-runtime" ||
        name == "sh39-bootstrap-controller" || name == "sh39-qualification-controller" ||
        name == "sh39-workflow-controller";
}

usize sh39_qualification_family(text name) {
    if name == "core-differential" { return 24; }
    if name == "embedded-content" || name == "source-inventory" || name == "reproducible-packages" ||
        name == "content-cache-coff" || name == "content-copy-alone" { return 1; }
    if name == "sh37-libraries" || name == "sh38-filesystem" { return 2; }
    if name == "sh38-data" || name == "sh38-utilities" || name == "sh38-documents" || name == "sh38-binary" { return 3; }
    if name == "switch" || name == "slice-ranges" || name == "compound-assignments" || name == "ref-values" ||
        name == "initialization" || name == "reachability" { return 4; }
    if name == "native-semantics" || name == "native-outputs" { return 5; }
    if name == "native-retention" { return 6; }
    if name == "worker" || name == "cli-regression" || name == "project-regression" || name == "lsp" || name == "evaluator" || name == "semantic-lsp" || name == "script-cli" { return 7; }
    if name == "sh39-ownership-regressions" || name == "sh39-sdk-collections-json-hash" { return 8; }
    if name == "native-cleanup" || name == "native-cleanup-coff" || name == "resource-fields" || name == "worker-resources" { return 9; }
    if name == "abi-x64" || name == "pe-runtime" || name == "winmd" || name == "windows-modules" || name == "native-scalars" { return 10; }
    if name == "sh38-tasks" { return 11; }
    if name == "sh38-network" { return 12; }
    if name == "test_native_object_cache" || name == "test_native_object_cache_retry" || name == "test_cache_file_hash" ||
        name == "verify_sh27_hash_context" || name == "test_native_frontend_edges" || name == "test_coff_hash_fallback" ||
        name == "test_coff_bounded_reader" || name == "test_frontend_publication" || name == "test_module_coff_set" || name == "test_coff_relocation_targets" { return 13; }
    if name == "argument-snapshot" || name == "array-initializers" || name == "indexed-bindings" || name == "integer-boundaries" ||
        name == "statement-handoff" || name == "native-worker-pool" { return 14; }
    if name == "sh39-filesystem" || name == "sh39-foreign-runtime-unavailable" { return 15; }
    if name == "sh39-host-archive" || name == "sh39-dependency-closure" { return 16; }
    if name == "sh39-assets-codec" { return 17; }
    if name == "sh37-programs-native" || name == "sh37-programs-script" || name == "sh37-generator-tests" ||
        name == "reference-examples" || name == "sh39-generator-freshness" || name == "sh39-source-registration" || name == "generated-reference" ||
        name == "sh38-programs-native" || name == "sh38-programs-script" || name == "sh38-contract-tests" || name == "hosted-differential" { return 18; }
    if name == "sh37-language" { return 19; }
    if name == "sh37-console" { return 20; }
    if name == "windows-backend" { return 21; }
    if name == "sh39-ci-controller" { return 22; }
    if name == "module-graph-windows" { return 23; }
    return 0;
}

bool sh39_qualification_component_port(usize index) {
    return sh39_qualification_native_port(index) || sh39_qualification_family(sh39_qualification_gate_name(index)) != 0 ||
        sh39_qualification_gate_name(index) == "sh39-compiler-runtime";
}

text sh39_qualification_blocker(usize index) {
    text name = sh39_qualification_gate_name(index);
    if sh39_qualification_native_port(index) { return ""; }
    if sh39_qualification_component_port(index) {
        return "Complete native component runner is integrated; full component-port qualification must be confirmed before final-matrix availability is enabled. No historical report substitution.";
    }
    if index >= 76 {
        return "Required new SH-39 same-binary group is not integrated. Component-only observations, passing older gates, and source presence cannot substitute for this group.";
    }
    if name == "sh38-network" {
        return "First-party network harness and frozen machine-profile validator not ported. The independent Python load driver is only a separately hash-frozen cross-check, not an orchestration substitute.";
    }
    if name == "native-retention" {
        return "First-party strict native performance/baseline comparison not ported; no historical measurements may be reused.";
    }
    if name == "generated-reference" || name == "sh37-generator-tests" || name == "sh38-contract-tests" {
        return "First-party generator/contract validation port required; legacy Python implementation is not an independent oracle.";
    }
    return "First-party retained verifier port required, including its complete fixture inventory and original assertions. No partial fixture substitution or legacy report reuse.";
}

unsafe bool sh39_qualification_inventory_valid() {
    if sh39_retained_gate_count() != 73 || sh39_required_gate_count() <= 73 { return false; }
    usize index = 0;
    while index < sh39_required_gate_count() {
        text name = sh39_qualification_gate_name(index);
        if name == "" { return false; }
        usize previous = 0;
        while previous < index {
            if name == sh39_qualification_gate_name(previous) { return false; }
            previous = previous + 1;
        }
        index = index + 1;
    }
    return sh39_qualification_gate_name(index) == "" &&
        sh39_qualification_gate_name(72) == "native-retention";
}

text sh39_qualification_obligations(usize index) {
    text name = sh39_qualification_gate_name(index);
    if name == "sh39-ownership-regressions" { return "All 45 ownership/status/out regressions, including moved-live state, borrowed-use-after-move, and wrong status-carrier rejection."; }
    if name == "sh39-sdk-collections-json-hash" { return "Complete typed collection, JSON/NDJSON, streaming/incremental hash success and negative fixtures on the supplied executable."; }
    if name == "sh39-filesystem" { return "All eight new filesystem/path/text/stream fixtures with required failure, cleanup, Unicode and no-extra-import checks."; }
    if name == "sh39-host-archive" { return "New host measurement and archive public APIs, malformed input/resource-limit negatives, and all 20 same-binary guarded capture checks: invalid process/Job budget rejections, explicit frozen 512MiB corpus-profile acceptance, unchanged default 256/64 rejection, real nested root-only sampled/aggregate-hard enforcement tests, and real full-matrix supervisor launch with timeout-admission boundaries. No CLI budget-relaxation switch."; }
    if name == "sh39-assets-codec" { return "All 40 asset observations, 12 codec checks, seven compressor vectors and 12 real guarded commands, including three schema/license descriptor rejections before publication; unchanged source and image bindings."; }
    if name == "sh39-generator-freshness" { return "Full reference, metadata, SDK/resource and asset freshness; every maintained generation phase, not a catalog-only component result."; }
    if name == "sh39-source-registration" { return "Canonical compiler source membership, generated blob membership, SDK module admission and generated reference coverage; no silent discovery or omitted unit."; }
    if name == "sh39-dependency-closure" { return "First-party workflow dependency closure: no foreign scripting-runtime, helper payload or mandatory Git/C toolchain; optional operations and independent components separately named."; }
    if name == "sh39-foreign-runtime-unavailable" { return "Fresh copied executable plus source inputs, no companion/developer build-output dependency, unavailable foreign runtimes, real build/run/script/eval and native self-bootstrap evidence."; }
    if name == "sh39-ci-controller" { return "Strict declarative CI request parsing, unknown/duplicate/type/path rejection and real first-party freeze/workflow/reference/assets/resources/registration operations; no shell workflow implementation."; }
    if name == "sh39-compiler-runtime" { return "All six parent compiler-runtime cases: cross-source FFI, numeric/bool boundary output in PE and module-COFF, signed immediates/wide copies, NUL/Unicode constant-pool integrity, and unreachable-literal DCE with reachable recursion. Also require twelve live-graph observations and eight compiler-memory contracts: retain all previous seven, including idempotent buffer destruction, JSON-string-count project inventory bounds (escaped quotes/backslashes, Unicode, a 70k description, exact bound seven, undersized/null arena rejection without canary writes), and ten-MiB owned-buffer overlap shrinks from ten to six to two MiB with every retained byte/pointer/capacity/header/live-counter/free-balance check and threshold/null checks. Eighth contract exercises the consuming worker merge: byte-exact six-MiB NUL-pattern payload, short-output rejection without input consumption, allocator metadata and balanced cleanup. Require three real ordered negative-diagnostic replay observations at source-chunks 1/2/4, with actual flow workers and no executable publication. Memory-seven and earlier replies are not memory-eight evidence; only the integrated memory-eight success protocol qualifies. Compiler guards remain 256/64 MiB."; }
    if name == "native-semantics" { return "All 45 retained native semantic cases from the hash-bound literal inventory and original legacy authority; exact exits, streams and rejection/non-publication assertions."; }
    if name == "native-outputs" { return "All 14 retained native output cases from the hash-bound literal inventory and original legacy authority; exact stdout/stderr bytes, signed exits and public-provider behavior."; }
    if name == "sh38-scripting" { return "Exactly 173 canonical observations, including all 35 independent IEEE vectors in both Core provider modes."; }
    if name == "out-forward" { return "All 13 retained native Core cases: exact positive exit values and complete rejection/non-publication assertions."; }
    return "Complete original retained semantic fixture inventory and assertions; same compiler, fresh execution, no partial or historical row substitution.";
}
