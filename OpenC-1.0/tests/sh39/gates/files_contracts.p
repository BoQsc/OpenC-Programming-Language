import system.io;
import system.memory;
import system.text;

unsafe i32 main() {
    DBuffer input = d_buffer_create(32); ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    DBuffer encoded = d_buffer_create(256); ptr byte encoded_owner = reinterpret(ptr byte, &encoded); scope d_buffer_destroy_owner(encoded_owner);
    d_put_byte(input, 0); d_put_byte(input, 255); d_put(input, "世界🙂"); sh39_files_json(encoded, d_buffer_text(input));
    if d_buffer_text(encoded) != "\"\\u0000\\ufffd世界🙂\"" { return 1; }
    encoded.length = 0; sh39_files_hex(encoded, input); if d_buffer_text(encoded) != "\"00ffe4b896e7958cf09f9982\"" { return 2; }
    input.length = 0; d_put(input, "name-one"); text first = sh39_files_join("root", d_buffer_text(input));
    input.length = 0; d_put(input, "name-two"); text second = sh39_files_join("root", d_buffer_text(input));
    if first != "root/name-one" || second != "root/name-two" { return 3; }
    memory.free(sh28_pointer(memory.load_usize(reinterpret(ptr byte, &first)))); memory.free(sh28_pointer(memory.load_usize(reinterpret(ptr byte, &second))));
    usize before = 0; usize after = 0;
    input.length = 0; d_put(input, "12/14"); if !sh39_files_handles(input, before, after) || before != 12 || after != 14 { return 4; }
    input.length = 0; d_put(input, "12/15"); if sh39_files_handles(input, before, after) { return 5; }
    input.length = 0; d_put(input, "0/0"); if sh39_files_handles(input, before, after) { return 6; }
    input.length = 0; d_put(input, "12/13/14"); if sh39_files_handles(input, before, after) { return 7; }
    Sh39Capture captured = sh39_capture_create(16); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    if sh39_files_captured(captured, 268435456, 16) { return 8; }
    captured.launched = true; captured.complete = true; captured.guarded_before_execution = true;
    if sh39_files_captured(captured, 268435456, 16) { return 9; }
    captured.peak_private = 4096; captured.peak_job_private = 4096; captured.peak_working_set = 4096;
    if !sh39_files_captured(captured, 268435456, 16) { return 10; }
    captured.peak_working_set = 67108865; if sh39_files_captured(captured, 268435456, 16) { return 11; }
    captured.peak_working_set = 4096; captured.timed_out = true; if sh39_files_captured(captured, 268435456, 16) { return 12; }
    captured.timed_out = false; captured.output_exceeded = true; if sh39_files_captured(captured, 268435456, 16) { return 13; }
    if sh39_files_expected_file_count("copy-empty") != 3 || sh39_files_expected_file_count("copy-repeated-cleanup") != 3 { return 14; }
    if sh39_files_count(true) != 19 || sh39_files_count(false) != 21 { return 15; }
    io.println("files gate contracts PASS"); return 0;
}
