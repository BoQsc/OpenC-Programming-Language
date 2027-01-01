import system.text;

usize sh39_retained_gate_count() { return 73; }
usize sh39_required_gate_count() { return 87; }

text sh39_qualification_gate_name(usize index) {
    return sh39_ci_table_name("native-conformance\nworker\nevaluator\ncore-differential\nhosted-differential\nmodule-graph-windows\nout-forward\nnative-semantics\nnative-outputs\nnative-cleanup\nnative-cleanup-coff\nslice-ranges\nreachability\nswitch\ninitialization\ncompound-assignments\nref-values\nresource-fields\nworker-resources\nembedded-content\ncontent-cache-coff\ncontent-copy-alone\nwindows-backend\nscript-cli\nsource-inventory\npe-coff-audit\ncom-winrt-audit\nabi-x64\npe-runtime\nwinmd\nwindows-modules\nnative-scalars\ncli-regression\nproject-regression\nlsp\nsemantic-lsp\nargument-snapshot\narray-initializers\nindexed-bindings\ninteger-boundaries\nstatement-handoff\nnative-worker-pool\ntest_native_object_cache\ntest_native_object_cache_retry\ntest_cache_file_hash\nverify_sh27_hash_context\ntest_native_frontend_edges\ntest_coff_hash_fallback\ntest_coff_bounded_reader\ntest_frontend_publication\ntest_module_coff_set\ntest_coff_relocation_targets\nreproducible-packages\nsh37-language\nsh37-libraries\nsh37-console\nsh37-programs-native\nsh37-programs-script\ngenerated-reference\nreference-examples\nsh37-generator-tests\nsh38-scripting\nsh38-data\nsh38-utilities\nsh38-filesystem\nsh38-tasks\nsh38-network\nsh38-documents\nsh38-binary\nsh38-programs-native\nsh38-programs-script\nsh38-contract-tests\nnative-retention\nsh39-bootstrap-controller\nsh39-qualification-controller\nsh39-workflow-controller\nsh39-ownership-regressions\nsh39-sdk-collections-json-hash\nsh39-filesystem\nsh39-host-archive\nsh39-assets-codec\nsh39-generator-freshness\nsh39-source-registration\nsh39-dependency-closure\nsh39-foreign-runtime-unavailable\nsh39-ci-controller\nsh39-compiler-runtime\n", index);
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
