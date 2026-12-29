import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() == 1 && process.argument(0) == "--selftest" {
        bool policy_ok = !sh39_dependency_reviewed_class("compiler/selfhost/verify_sh38_network.py", "independentoracle") &&
            !sh39_dependency_reviewed_class("compiler/selfhost/verify_sh38_network.py", "historical") &&
            sh39_dependency_reviewed_class("compiler/selfhost/verify_sh38_network.py", "CONVERT") &&
            sh39_dependency_reviewed_class("compiler/bootstrap/python/openc/lexer.py", "historical") &&
            !sh39_dependency_reviewed_class("compiler/bootstrap/python/openc/lexer.py", "independentoracle") &&
            sh39_dependency_reviewed_class("compiler/selfhost/lexer_parity.py", "independentoracle") &&
            sh39_dependency_reviewed_class("compiler/selfhost/sh28_offline_rule.ps1", "platformexternal") &&
            !sh39_dependency_reviewed_class("new-first-party.py", "historical") &&
            sh39_dependency_foreign_line("python first-party.py") && sh39_dependency_foreign_line("$compiler = value") &&
            sh39_dependency_foreign_line("uses: actions/setup-python@PIN") && !sh39_dependency_foreign_line("{\"kind\":\"audit\"}") &&
            sh39_dependency_capture_name(18) == "orchestrator-root-private-still-enforced" && sh39_dependency_capture_name(19) == "";
        if policy_ok { io.println("dependency-policy-selftest-ok"); return 0; } return 1;
    }
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(16777216); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool passed = sh39_dependency_gate(process.argument(1), process.argument(2), process.argument(3), process.argument(0), report);
    io.print(d_buffer_text(report)); if passed { return 0; } return 1;
}
