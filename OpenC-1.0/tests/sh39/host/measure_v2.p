import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 sh39_measure_test_child(text mode) {
    if mode == "sleep" { sh39_capture_sleep(10000); return 0; }
    if mode == "streams" { io.print("measure output\n"); io.error("measure error\n"); return 7; }
    ptr byte data = memory.alloc(16384); if data == null { return 80; } scope memory.free(data); usize index = 0;
    while index < 16384 { *(data + index) = cast(byte, 65); index = index + 1; }
    if mode == "binary" { *(data) = cast(byte, 0); *(data + 1) = cast(byte, cast(u8, 255)); *(data + 2) = cast(byte, 65); *(data + 3) = cast(byte, 10); u32 written = 0;
        if sh39_capture_write(sh39_capture_standard(-11), data, 4, &written, null) == 0 || written != 4 { return 81; }
        *(data + 1) = cast(byte, cast(u8, 254)); *(data + 2) = cast(byte, 66); *(data + 3) = cast(byte, 13);
        if sh39_capture_write(sh39_capture_standard(-12), data, 4, &written, null) == 0 || written != 4 { return 82; } return 0;
    }
    usize rounds = 4; if mode == "flood" { rounds = 257; } index = 0;
    while index < rounds { u32 written = 0; if sh39_capture_write(sh39_capture_standard(-11), data, 16384, &written, null) == 0 || written != 16384 { return 83; } index = index + 1; }
    if mode == "preview" { u32 written = 0; if sh39_capture_write(sh39_capture_standard(-11), data, 1, &written, null) == 0 || written != 1 { return 84; } } return 0;
}

unsafe bool sh39_measure_test_case(text compiler, text mode, ref DBuffer report) {
    DBuffer label = d_buffer_create(128); d_put(label, "measure-v2-"); usize identifier = 0; sh39_host_call("GetCurrentProcessId", null, 0, identifier); d_put_usize(label, identifier); d_put_byte(label, 45); d_put(label, mode); d_put(label, ".json");
    text filename = sh39_library_join(sh39_library_join(process.current_directory(), "build-output/sh39-host"), d_buffer_text(label)); d_buffer_destroy(label); bool fresh = sh39_library_attributes(filename) == 4294967295;
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " tool measure"); sh39_library_arg(command, text.concat("--output=", filename)); if mode == "sleep" { d_put(command, " --timeout-ms=50"); } d_put(command, " --");
    if mode == "missing" { sh39_library_arg(command, "Z:\\OpenC-SH39-Measure-Missing.exe"); }
    else { sh39_library_arg(command, process.executable_path()); sh39_library_arg(command, "--child"); sh39_library_arg(command, mode); }
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = fresh && command.ok && sh39_process_capture(d_buffer_text(command), process.current_directory(), "", 30000, captured); d_buffer_destroy(command);
    DBuffer contents = sh39_library_read(filename, 20971520); ptr byte contents_owner = reinterpret(ptr byte, &contents); scope d_buffer_destroy_owner(contents_owner); text body = d_buffer_text(contents); text measurement = sh39_library_raw(body, "measurement");
    bool good = ran && contents.ok && captured.complete && captured.guarded_before_execution && !captured.timed_out && !captured.memory_exceeded && !captured.output_exceeded && captured.output.length == 0 && captured.errors.length == 0 && sh39_json_valid(body) && sh39_library_field(body, "schema") == "openc.measure.v2";
    if mode == "missing" { good = captured.exit_code == 1 && sh39_library_raw(measurement, "launched") == "false" && sh39_library_raw(measurement, "supervision_complete") == "false" && sh39_library_raw(measurement, "exit_code") == "null" && good; }
    else {
        good = sh39_library_raw(measurement, "launched") == "true" && sh39_library_raw(measurement, "guarded_before_execution") == "true" && sh39_json_integer(measurement, "ticks_per_second") > 0 && sh39_json_integer(measurement, "elapsed_ticks") > 0 && good;
        if mode == "sleep" { good = captured.exit_code == 1 && sh39_library_raw(measurement, "timed_out") == "true" && sh39_library_raw(measurement, "supervision_complete") == "false" && good; }
        else if mode == "flood" { good = captured.exit_code == 1 && sh39_library_raw(measurement, "output_limit_exceeded") == "true" && sh39_library_raw(measurement, "supervision_complete") == "false" && text.byte_length(sh39_library_field(measurement, "stdout_hex")) == 8388608 && good; }
        else {
            good = captured.exit_code == 0 && sh39_library_raw(measurement, "supervision_complete") == "true" && sh39_library_raw(measurement, "timed_out") == "false" && sh39_library_raw(measurement, "memory_limit_exceeded") == "false" && sh39_library_raw(measurement, "output_limit_exceeded") == "false" && good;
            if mode == "streams" { good = sh39_json_integer(measurement, "exit_code") == 7 && sh39_library_field(measurement, "stdout_utf8") == "measure output\n" && sh39_library_field(measurement, "stderr_utf8") == "measure error\n" && good; }
            else if mode == "binary" { good = sh39_json_integer(measurement, "exit_code") == 0 && sh39_library_field(measurement, "stdout_hex") == "00ff410a" && sh39_library_field(measurement, "stderr_hex") == "00fe420d" && sh39_library_raw(measurement, "stdout_utf8") == "null" && sh39_library_raw(measurement, "stderr_utf8") == "null" && good; }
            else if mode == "preview" { good = sh39_json_integer(measurement, "exit_code") == 0 && text.byte_length(sh39_library_field(measurement, "stdout_hex")) == 131074 && sh39_library_raw(measurement, "stdout_utf8") == "null" && good; }
        }
    }
    d_put(report, "{\"name\":"); sh39_library_json(report, mode); d_put(report, ",\"measurement_command_exit\":"); d_put_usize(report, cast(usize, captured.exit_code)); d_put(report, ",\"report_path\":"); sh39_library_json(report, filename); d_put(report, ",\"report_bytes\":"); d_put_usize(report, contents.length); d_put(report, ",\"status\":"); sh39_put_status(report, good); d_put_byte(report, 125); return good && report.ok;
}

unsafe i32 main() {
    if process.argument_count() == 2 && process.argument(0) == "--child" { return sh39_measure_test_child(process.argument(1)); }
    if process.argument_count() != 1 { return 64; }
    text[6] modes = {"streams", "binary", "preview", "missing", "sleep", "flood"}; usize index = 0; usize passed = 0; DBuffer report = d_buffer_create(32768);
    d_put(report, "{\"schema\":\"openc.sh39.measure_v2_contract.v1\",\"cases\":[");
    while index < 6 { if index != 0 { d_put_byte(report, 44); } if sh39_measure_test_case(process.argument(0), modes[index], report) { passed = passed + 1; } index = index + 1; }
    d_put(report, "],\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"required\":6,\"status\":"); sh39_put_status(report, passed == 6); d_put(report, "}\n"); io.print(d_buffer_text(report)); d_buffer_destroy(report); if passed == 6 { return 0; } return 1;
}
