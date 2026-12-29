import system.io;
import system.process;

unsafe i32 sh39_evaluator_fixture_main() {
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(33554432);
    text compiler = sh39_workflow_absolute(process.argument(1)); text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    bool passed = compiler != "" && root != "" && output != "" && sh39_evaluator_gate(compiler, root, output, report);
    text document = d_buffer_text(report);
    passed = passed && report.ok && sh39_json_valid(document) && sh39_json_field(document, "status") == "\"PASS\"" &&
        sh39_json_integer(document, "required_cases") == 144 && sh39_json_integer(document, "cases_total") == 144 &&
        sh39_json_integer(document, "cases_completed") == 144 && sh39_json_integer(document, "cases_passed") == 144 &&
        sh39_json_field(document, "partial") == "false" && sh39_json_field(document, "source_and_compiler_unchanged") == "true";
    d_buffer_destroy(report);
    sh28_platform_release_text(compiler); sh28_platform_release_text(root); sh28_platform_release_text(output);
    if passed { io.println("sh39-evaluator-native-144-ok"); return 0; }
    io.error("sh39 evaluator complete gate failed\n"); return 1;
}
