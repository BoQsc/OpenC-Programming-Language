import system.host;
import system.io;
import system.memory;
import system.process;
import system.text;

i32 main() {
    host.Instant start; status timed = host.monotonic(out start); if !timed.ok || start.frequency == 0 { return 1; }
    host.Instant end; status ended = host.monotonic(out end); if !ended.ok || end.ticks < start.ticks { return 2; }
    u64 elapsed; status duration = host.elapsed_nanoseconds(start, end, out elapsed); if !duration.ok { return 3; }
    host.Instant invalid = host.Instant{ticks = 1, frequency = 0}; status rejected = host.elapsed_nanoseconds(invalid, end, out elapsed); if rejected.ok { return 4; }
    host.Hardware hardware; status facts = host.hardware(out hardware); if !facts.ok || hardware.logical_processors == 0 || hardware.page_bytes == 0 { return 5; }
    host.Resources resources; status sampled = host.current_resources(out resources); if !sampled.ok || resources.working_set_bytes == 0 || resources.peak_working_set_bytes < resources.working_set_bytes { return 6; }
    text executable = process.executable_path();
    bool helper = process.argument_count() == 2 && process.argument(0) == "--helper";
    if helper { executable = process.argument(1); }
    else if process.argument_count() != 0 { io.print("child-output"); io.error("child-errors"); return 7; }
    text[1] arguments = {"child"}; host.Measurement measurement; memory.Bytes output; memory.Bytes errors;
    status measured = host.measure(executable, arguments, "", 10000, 4096, out measurement, out output, out errors);
    if !measured.ok { return 8; } scope memory.bytes_destroy(output); scope memory.bytes_destroy(errors);
    text stdout_text; text stderr_text; status stdout_decoded = text.decode_utf8(output, out stdout_text); status stderr_decoded = text.decode_utf8(errors, out stderr_text);
    if !stdout_decoded.ok || !stderr_decoded.ok || measurement.exit_code != 7 || stdout_text != "child-output" || stderr_text != "child-errors" || measurement.elapsed_nanoseconds == 0 { return 9; }
    io.println("host-public-ok"); return 0;
}
