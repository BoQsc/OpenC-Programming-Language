import system.io;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.argument(0)); d_put(command, " artifact --kind=exe --source-chunks=1");
    sh39_library_arg(command, text.concat("--project=", process.argument(1))); sh39_library_arg(command, text.concat("--output=", process.argument(2)));
    Sh39Capture capture = sh39_capture_create(2097152); bool ran = sh39_process_capture_budget(d_buffer_text(command), "", "", 180000, 536870912, 268435456, capture);
    DBuffer report = d_buffer_create(20971520); sh39_capture_report(report, capture); bool written = sh39_write_new(text.concat(process.argument(2), ".measurement.json"), d_buffer_text(report));
    io.print("captured="); io.print(ran); io.print(" written="); io.print(written); io.print(" exit="); io.println(capture.exit_code); return 0;
}
