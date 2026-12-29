import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    DBuffer golden = sh39_library_read(sh39_library_join(process.argument(0), "tests/sh39/semantic-gates/policy.golden.json"), 131072);
    ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
    if !golden.ok || !sh39_json_valid(d_buffer_text(golden)) { return 1; }
    text rows = sh39_library_raw(d_buffer_text(golden), "warnings"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        bool expected = sh39_library_raw(row, "accepted") == "true";
        bool actual = sh39_semantic_warnings(sh39_library_field(row, "stderr"), sh39_library_raw(row, "allowed"));
        if actual != expected { io.error("warning-policy FAIL "); io.error(sh39_library_field(row, "name")); io.error("\n"); return 2; } count = count + 1;
    }
    if state.failed || count != 32 { return 3; }
    text negative = "{\"exit_policy\":\"one-of\",\"exit_codes\":[4294967287]}";
    if !sh39_semantic_exit(-9, negative) || sh39_semantic_exit(-10, negative) { return 4; }
    Sh39Capture captured = sh39_capture_create(1024); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    captured.launched = true; captured.complete = true; captured.guarded_before_execution = true; captured.peak_private = 4096; captured.peak_job_private = 4096; captured.peak_working_set = 4096; captured.exit_code = 70;
    text target = "{\"exit_policy\":\"one-of\",\"exit_codes\":[70,71],\"stdout_policy\":\"exact\",\"stdout\":\"\",\"stderr_policy\":\"contains-any\",\"stderr\":\"\",\"stderr_tokens\":[\"OpenC target fault\"],\"diagnostic_stream\":\"stderr\",\"private_limit\":268435456,\"output_limit\":1024}";
    d_put(captured.errors, "OpenC target fault\n"); if !sh39_semantic_assert(captured, target) { return 5; }
    d_put(captured.output, "rhs;"); if sh39_semantic_assert(captured, target) { return 6; } captured.output.length = 0;
    captured.errors.length = 0; d_put(captured.errors, "OpenC checked failure\n"); if sh39_semantic_assert(captured, target) { return 7; }
    captured.errors.length = 0; d_put(captured.errors, "OpenC target fault\n"); captured.exit_code = 1; if sh39_semantic_assert(captured, target) { return 8; }
    captured.exit_code = 70; captured.peak_private = 0; if sh39_semantic_assert(captured, target) { return 9; }
    captured.peak_private = 4096; captured.timed_out = true; if sh39_semantic_assert(captured, target) { return 10; }
    DBuffer tokens = d_buffer_create(128); ptr byte tokens_owner = reinterpret(ptr byte, &tokens); scope d_buffer_destroy_owner(tokens_owner);
    d_put(tokens, "warning[RULE] byte=70 length=9");
    if !sh39_semantic_stream(tokens, "contains-all", "", "[\"warning[RULE]\",\"byte=70 length=9\"]") { return 11; }
    if sh39_semantic_stream(tokens, "contains-all", "", "[\"warning[RULE]\",\"byte=71 length=9\"]") { return 12; }
    if sh39_semantic_stream(tokens, "excludes-all", "", "[\"absent\",\"warning[RULE]\"]") { return 13; }
    if !sh39_semantic_stream(tokens, "excludes-all", "", "[\"absent\",\"missing\"]") { return 14; }
    if sh39_semantic_stream(tokens, "contains-all", "", "[]") || sh39_semantic_stream(tokens, "excludes-all", "", "[\"\"]") { return 15; }
    if !sh39_semantic_exit(-1, "{\"exit_policy\":\"any\"}") { return 16; }
    io.println("semantic assertion contracts PASS 32 warning goldens + fault/exit/resource/span checks"); return 0;
}
