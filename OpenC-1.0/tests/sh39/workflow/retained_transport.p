import system.io;
import system.process;

unsafe i32 sh39_retained_transport_fixture_main() {
    DBuffer frame = d_buffer_create(128); d_put(frame, "SH28"); pe32_put_u32(frame, 1); pe32_put_u32(frame, 2);
    pe32_put_u32(frame, 5); d_put(frame, "SH28\n");
    bool valid = sh39_worker_frames(2, frame);
    frame.length = frame.length - 1; bool truncated = !sh39_worker_frames(2, frame); frame.length = frame.length + 1;
    *(frame.data + 8) = cast(byte, 7); bool unknown_kind = !sh39_worker_frames(2, frame);
    *(frame.data + 8) = cast(byte, 2); *(frame.data + 4) = cast(byte, 2); bool version = !sh39_worker_frames(2, frame);
    *(frame.data + 4) = cast(byte, 1); *(frame.data + 0) = cast(byte, 0); bool magic = !sh39_worker_frames(2, frame);
    d_buffer_destroy(frame);
    if !valid || !truncated || !unknown_kind || !version || !magic { return 1; }
    if sh39_worker_case_name(10) != "truncated-payload" || sh39_worker_case_name(11) != "" { return 2; }
    if process.argument_count() == 1 && process.argument(0) == "retention-contract" {
        if !sh39_retention_fixture_contract() { return 5; }
        io.println("sh39-retention-report-41-contract-only-ok"); return 0;
    }
    if process.argument_count() == 0 { io.println("sh39-retained-transport-contract-ok"); return 0; }
    if process.argument_count() != 3 && process.argument_count() != 4 { return 64; }
    text gate = "worker"; if process.argument_count() == 4 { gate = process.argument(3); }
    if sh39_retained_gate_count(gate) == 0 { return 64; }
    if sh39_project_result("{}", 1) || sh39_project_result("{\"status\":\"PASS\",\"summary\":{\"passed\":3},\"results\":[]}", 17) { return 4; }
    DBuffer report = d_buffer_create(16777216);
    bool passed = sh39_retained_gate(process.argument(0), process.argument(1), process.argument(2), gate, report);
    d_buffer_destroy(report);
    if passed { io.print("sh39-retained-complete-ok: "); io.println(gate); return 0; }
    return 3;
}
