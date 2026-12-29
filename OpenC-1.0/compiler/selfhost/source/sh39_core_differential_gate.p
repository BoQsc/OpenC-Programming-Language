import system.io;
import system.memory;
import system.text;

unsafe bool sh39_core_differential_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "core-differential", false);
    sh39_gate_assert(gate, "bounded-stable-slab-arena-and-balanced-release", cd_arena_contract());
    sh39_cd_case_inventory_checks(gate);
    text[5] required_inputs = {"conformance/fixtures/NATIVE_PLAN.tsv", "conformance/fixtures/MANIFEST.json",
        "standard/core/conformance/OpenC_Core_Rule_Coverage.json", "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json", "compiler/selfhost/verify_sh28_core_differential.py"};
    usize bound_index = 0;
    while bound_index < 5 { sh39_gate_bind(gate, required_inputs[bound_index]); bound_index = bound_index + 1; }
    Sh39CD context = cd_context(compiler, root, output);
    context.catalog = cd_parse(context, cd_read(context, cd_path(context, root, "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json")));
    ptr Sh39CDNode fixtures = cd_load_cases(context); ptr Sh39CDNode support = cd_support_inventory(gate, context);
    text contract_file = cd_path(context, output, "native-conformance.json");
    DBuffer command = d_buffer_create(32768); cd_compiler_command(command, compiler, "validate", cd_path(context, root, "conformance/fixtures/MANIFEST.json")); sh39_gate_arg(command, contract_file);
    Sh39Capture captured = sh39_capture_create(4194304);
    bool ran = cd_observe(gate, "fresh-native-contract", command, output, "", 180000, false, captured);
    bool contract_succeeded = ran && captured.exit_code == 0;
    d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &captured));
    text contract_json = cd_read(context, contract_file); ptr Sh39CDNode contract = cd_parse(context, contract_json);
    sh39_gate_assert(gate, "native-contract-278-actual-results", contract_succeeded && context.ok && sh39_conformance_report_valid(contract_json) && sh39_conformance_bindings(root, contract_json));
    DBuffer helper = d_buffer_create(32768);
    bool helper_built = sh39_gate_prepare(gate, "environment-helper", "tests/sh28_core_differential/sh37_environment_child.p", "", false, false, false, false, helper);
    sh39_gate_assert(gate, "actual-environment-helper-built", helper_built); d_buffer_destroy(helper);
    ptr Sh39CDNode cases = cd_get(fixtures, "cases"); ptr Sh39CDNode sessions = cd_get(fixtures, "sessions"); ptr Sh39CDNode rows = cd_arr(context); usize index = 0;
    while context.ok && index < cd_len(cases) + cd_len(sessions) {
        bool session = index >= cd_len(cases); ptr Sh39CDNode fixture = null; text id = "";
        if session { fixture = cd_at(sessions, index - cd_len(cases)); id = cd_join(context, "session/", cd_s(fixture, "id")); }
        else { fixture = cd_at(cases, index); id = cd_s(fixture, "id"); }
        index = index + 1;
        Sh39CD row_context = cd_context(compiler, root, output); row_context.catalog = context.catalog;
        ptr Sh39CDNode row = null;
        if session { row = cd_run_session(gate, row_context, fixture); }
        else { row = cd_run_environment_case(gate, row_context, fixture, contract, cd_path(context, output, "environment-helper/program.exe")); }
        text state = cd_s(row, "status"); bool passed = row_context.ok && (state == "pass" || state == "frontend-pass" || state == "budget-observed" || state == "not-a-program");
        DBuffer evidence = d_buffer_create(4194304); cd_emit(row, evidence); DBuffer name = d_buffer_create(128); d_put(name, "case-"); d_put_usize(name, index);
        bool recorded = sh39_gate_row_begin(gate, cd_join(context, id, ":evidence"), row_context.ok && evidence.ok);
        d_put(gate.rows, ",\"evidence\":"); bool stored = sh39_gate_stream_record(gate, d_buffer_text(name), evidence); d_put_byte(gate.rows, 125); d_buffer_destroy(evidence); d_buffer_destroy(name);
        sh39_gate_case(gate, id, fixture != null && passed && recorded && stored);
        cd_add(context, rows, cd_coverage_row(context, row)); context.ok = context.ok && row_context.ok;
        io.print("SH39 Core "); io.print(index); io.print("/359 "); io.print(id); io.print(": "); io.println(state);
        cd_destroy(reinterpret(ptr byte, &row_context));
    }
    ptr Sh39CDNode analysis = cd_coverage_analysis(gate, context, support, rows);
    cd_puts(context, analysis, "compiler_sha256", d_buffer_text(gate.compiler_sha)); cd_putn(context, analysis, "compiler_bytes", gate.compiler_bytes);
    cd_puts(context, analysis, "execution_mode", "shipping file CLI, faithful module-source adapter, native-optimized IR, same compiler for native and evaluator");
    cd_puts(context, analysis, "limitations", "Static IR/API-name candidates are not dynamic branch or overload coverage. Filesystem snapshots exclude registry, handles, network and external mutations. Cross-cell tests have independent expected values, not a native persistent-session oracle. Release size, RAM and fixed-point qualification remain separate.");
    DBuffer inventory_json = d_buffer_create(4194304); cd_emit(analysis, inventory_json);
    bool inventory_recorded = sh39_gate_row_begin(gate, "support-inventory", context.ok && inventory_json.ok);
    d_put(gate.rows, ",\"artifact\":"); bool inventory_stored = sh39_gate_stream_record(gate, "support-inventory", inventory_json); d_put_byte(gate.rows, 125);
    bool inventory_written = sh39_gate_write(cd_path(context, output, "support-inventory.json"), d_buffer_text(inventory_json)); d_buffer_destroy(inventory_json);
    sh39_gate_assert(gate, "complete-support-inventory-recorded", inventory_recorded && inventory_stored && inventory_written && context.ok);
    bool complete = sh39_gate_finish(gate, 359, report);
    cd_destroy(reinterpret(ptr byte, &context)); sh39_gate_destroy(gate); return complete;
}
