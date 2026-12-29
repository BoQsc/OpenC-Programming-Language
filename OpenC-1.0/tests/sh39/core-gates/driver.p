import system.io;
import system.process;
import system.text;

unsafe i32 main() {
    if (process.argument_count() == 6 || process.argument_count() == 7) && process.argument(0) == "supervise" {
        DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.argument(1)); usize index = 2;
        while index < process.argument_count() { sh39_library_arg(command, process.argument(index)); index = index + 1; }
        Sh39Capture capture = sh39_capture_create(8388608); ptr byte capture_owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(capture_owner);
        bool ran = command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), process.argument(4), "", 900000, 268435456, 536870912, 67108864, capture);
        DBuffer measurement = d_buffer_create(20971520); sh39_capture_report(measurement, capture); bool written = sh39_write_new(text.concat(process.argument(5), ".guard.json"), d_buffer_text(measurement));
        d_buffer_destroy(measurement); d_buffer_destroy(command); if ran && written && capture.exit_observed { return capture.exit_code; } return 1;
    }
    if process.argument_count() != 4 && process.argument_count() != 5 { return 64; }
    DBuffer report = d_buffer_create(20971520); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool passed = false;
    text source_project = sh39_library_join(process.argument(2), "compiler/selfhost/openc.project.json"); if process.argument_count() == 5 { source_project = process.argument(4); }
    if process.argument(0) == "statement-handoff" { passed = sh39_core_statement_snapshot_gate(process.argument(1), process.argument(2), process.argument(3), source_project, report); }
    else if process.argument(0) == "integer-boundaries" { passed = sh39_core_integer_snapshot_gate(process.argument(1), process.argument(2), process.argument(3), source_project, report); }
    else if process.argument(0) == "argument-snapshot" { passed = sh39_core_argument_gate(process.argument(1), process.argument(2), process.argument(3), report); }
    else if process.argument(0) == "native-worker-pool" { passed = sh39_core_pool_gate(process.argument(1), process.argument(2), process.argument(3), source_project, report); }
    else { passed = sh39_core_gate(process.argument(1), process.argument(2), process.argument(3), process.argument(0), report); }
    io.print(d_buffer_text(report)); if passed { return 0; } return 1;
}
