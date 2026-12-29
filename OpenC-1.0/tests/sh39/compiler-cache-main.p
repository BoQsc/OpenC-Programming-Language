import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() > 0 && process.argument(0) == "artifact" { return cli_artifact_command(); }
    if (process.argument_count() == 6 || process.argument_count() == 7) && process.argument(0) == "--supervise" {
        DBuffer command = d_buffer_create(65536); native_put_quoted(command, process.executable_path()); usize argument = 2;
        while argument < process.argument_count() { sh39_content_gate_argument(command, process.argument(argument)); argument = argument + 1; }
        Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
        bool completed = command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), process.argument(4), "", 10800000, 268435456, 805306368, 67108864, captured);
        bool supervised = completed && captured.launched && captured.complete && captured.exit_observed && captured.exit_code == 0 && captured.guarded_before_execution &&
            !captured.timed_out && !captured.memory_exceeded && !captured.output_exceeded && captured.output.ok && captured.errors.ok;
        DBuffer supervision = d_buffer_create(8388608); d_put(supervision, "{\"schema\":\"openc.sh39.cache_gate_supervision.v1\",\"scope\":\"development native controller; child compiler budgets remain independently fixed\",\"measurement\":");
        sh39_capture_report(supervision, captured); d_put(supervision, ",\"passed\":"); native_put_bool(supervision, supervised); d_put(supervision, "}\n");
        bool written = supervision.ok && sh39_content_gate_write(process.argument(1), d_buffer_text(supervision)); d_buffer_destroy(supervision); d_buffer_destroy(command);
        if supervised && written { io.println("complete native cache gate supervision PASS"); return 0; } io.error("native cache gate supervision FAIL\n"); return 1;
    }
    if process.argument_count() == 3 && process.argument(0) == "tool" && process.argument(1) == "compiler-cache-context-worker" {
        return sh39_compiler_cache_context_worker(process.argument(2));
    }
    if process.argument_count() == 8 && process.argument(0) == "tool" && process.argument(1) == "compiler-cache-writer" {
        return sh39_compiler_cache_writer(process.argument(2), process.argument(3), process.argument(4), process.argument(5), process.argument(6), process.argument(7));
    }
    if process.argument_count() == 5 && process.argument(0) == "tool" && process.argument(1) == "compiler-cache-hash-worker" {
        text mode = process.argument(4); if mode != "available" && mode != "unavailable" { return 64; }
        return sh39_compiler_cache_hash_worker(process.argument(2), process.argument(3), mode == "available");
    }
    if process.argument_count() == 0 {
        if !sh39_cc_unit_tests() { io.error("compiler/cache parser and mutation tests failed\n"); return 1; }
        io.println("PASS: native compiler/cache parser and mutation tests"); return 0;
    }
    if process.argument_count() != 4 && process.argument_count() != 5 { return 64; }
    if process.argument(0) == "--hash-component" || process.argument(0) == "--snapshot-component" || process.argument(0) == "--writers-component" || process.argument(0) == "--publication-cwd-component" || process.argument(0) == "--frontend-capacity-component" || process.argument(0) == "--frontend-cache-655-component" {
        return sh39_cc_component_test(process.argument(0), process.argument(1), process.argument(2), process.argument(3));
    }
    text source_project = ""; if process.argument_count() == 5 { source_project = process.argument(4); }
    DBuffer report = d_buffer_create(33554432);
    bool passed = sh39_compiler_cache_gate(process.argument(0), process.argument(1), process.argument(2), process.argument(3), source_project, report);
    io.print(process.argument(0)); if passed { io.println(": PASS (complete retained gate)"); } else { io.println(": FAIL"); }
    d_buffer_destroy(report); if !passed { return 1; } return 0;
}
