import system.io;
import system.path;
import system.process;

unsafe i32 sh39_fast_actor_command() {
    usize count = process.argument_count();
    if count == 3 && process.argument(2) == "sleep" { sh39_capture_sleep(10000); return 0; }
    if count != 6 || process.argument(2) != "barrier" { return 64; }
    if !sh39_fast_barrier(process.argument(3), process.argument(4), 3000) { return 1; }
    if !sh39_write_new(process.argument(5), "done\n") { return 1; } return 0;
}

unsafe void sh39_fast_test_command(ref DBuffer command, text own_path, text peer, text done_path) {
    cli_workflow_command_start(command, cli_self_executable(), "tool qualification-pair-actor barrier");
    sh39_gate_arg(command, own_path); sh39_gate_arg(command, peer); sh39_gate_arg(command, done_path);
}

unsafe bool sh39_fast_pair_contracts(text output) {
    if sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return false; }
    usize index = 0; usize first_count = 0; usize second_count = 0;
    while index < sh39_required_gate_count() {
        usize lane = sh39_fast_lane(sh39_qualification_gate_name(index));
        if lane == 0 { first_count = first_count + 1; } if lane == 1 { second_count = second_count + 1; } index = index + 1;
    }
    if first_count != 7 || second_count != 6 || sh39_qualification_gate_name(72) != "native-retention" { return false; }
    text[7] serial = {"native-conformance", "core-differential", "hosted-differential", "sh38-utilities", "sh38-network", "worker-resources", "native-retention"};
    index = 0; while index < 7 { if sh39_fast_lane(serial[index]) != 2 { return false; } index = index + 1; }
    text first_start = sh39_workflow_join(output, "first.started"); scope sh28_platform_release_text(first_start);
    text second_start = sh39_workflow_join(output, "second.started"); scope sh28_platform_release_text(second_start);
    text first_done = sh39_workflow_join(output, "first.done"); scope sh28_platform_release_text(first_done);
    text second_done = sh39_workflow_join(output, "second.done"); scope sh28_platform_release_text(second_done);
    DBuffer first = d_buffer_create(32768); DBuffer second = d_buffer_create(32768);
    ptr byte first_owner = reinterpret(ptr byte, &first); scope d_buffer_destroy_owner(first_owner);
    ptr byte second_owner = reinterpret(ptr byte, &second); scope d_buffer_destroy_owner(second_owner);
    sh39_fast_test_command(first, first_start, second_start, first_done);
    sh39_fast_test_command(second, second_start, first_start, second_done);
    if !first.ok || !second.ok || !sh39_fast_pair(d_buffer_text(first), d_buffer_text(second), 5000) ||
        sh39_library_attributes(first_done) == 4294967295 || sh39_library_attributes(second_done) == 4294967295 { return false; }
    text after_join = sh39_workflow_join(output, "serial.after-join"); scope sh28_platform_release_text(after_join);
    if !sh39_write_new(after_join, "both workers finished before serial\n") { return false; }
    text cancelled = sh39_workflow_join(output, "cancel.started"); scope sh28_platform_release_text(cancelled);
    text absent = sh39_workflow_join(output, "absent.peer"); scope sh28_platform_release_text(absent);
    text forbidden = sh39_workflow_join(output, "cancel.done"); scope sh28_platform_release_text(forbidden);
    first.length = 0; second.length = 0; sh39_fast_test_command(first, cancelled, absent, forbidden);
    cli_workflow_command_start(second, cli_self_executable(), "tool qualification-pair-actor invalid");
    if !first.ok || !second.ok || sh39_fast_pair(d_buffer_text(first), d_buffer_text(second), 5000) ||
        sh39_library_attributes(forbidden) != 4294967295 { return false; }
    first.length = 0; cli_workflow_command_start(first, cli_self_executable(), "tool qualification-pair-actor sleep");
    usize started = process.monotonic_milliseconds();
    if !first.ok || sh39_fast_pair(d_buffer_text(first), d_buffer_text(first), 50) || process.monotonic_milliseconds() - started > 2000 { return false; }
    text retained = sh39_workflow_join(output, "native-retention.after-serial"); scope sh28_platform_release_text(retained);
    return sh39_write_new(retained, "serial completed; retention last\n");
}
