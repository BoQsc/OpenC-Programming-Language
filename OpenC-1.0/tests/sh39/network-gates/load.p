import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 4 { return 64; }
    Sh39NetworkApi api = sh39_network_api_create(); ptr byte api_owner = reinterpret(ptr byte, &api); scope sh39_network_api_close(api_owner); if !sh39_network_api_open(api) { return 1; }
    Sh39NetworkChild server = sh39_network_child_create(); ptr byte server_owner = reinterpret(ptr byte, &server); scope sh39_network_child_close(server_owner); usize port = 0;
    if !sh39_network_server_start("", process.argument(1), false, 2048, 300000, server, port) { io.error("diagnostic service failed to start\n"); return 2; }
    usize starting_handles = server.ending_handles; DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.argument(0)); d_put(command, " tool network-actor load "); d_put_usize(command, port); sh39_library_arg(command, process.argument(2)); sh39_library_arg(command, process.argument(3));
    Sh39NetworkChild actor = sh39_network_child_create(); ptr byte actor_owner = reinterpret(ptr byte, &actor); scope sh39_network_child_close(actor_owner);
    bool good = sh39_network_child_start(d_buffer_text(command), process.current_directory(), 120000, actor); d_buffer_destroy(command);
    while good && !sh39_network_child_finished(actor) { good = sh39_network_child_step(actor) && sh39_network_child_step(server); sh39_capture_sleep(1); }
    usize settling = process.monotonic_milliseconds(); while good && process.monotonic_milliseconds() - settling < 1000 { good = sh39_network_child_step(server); sh39_capture_sleep(5); }
    bool bounded = server.ending_handles <= starting_handles + 32 && server.peak_private <= 268435456 && server.peak_working_set <= 268435456 && server.peak_job_private <= 268435456;
    bool stopped = sh39_network_server_stop(api, server, port);
    good = good && actor.exit_code == 0 && !actor.failed && actor.errors.length == 0 && sh39_library_field(d_buffer_text(actor.output), "status") == "PASS" && bounded && stopped;
    DBuffer report = d_buffer_create(1048576); d_put(report, "{\"scope\":\"disk-SDK native controller component, not same-binary qualification\",\"driver\":"); if sh39_json_valid(d_buffer_text(actor.output)) { d_put(report, d_buffer_text(actor.output)); } else { d_put(report, "null"); }
    d_put(report, ",\"actor\":"); sh39_network_child_json(report, actor); d_put(report, ",\"server\":"); sh39_network_child_json(report, server); d_put(report, ",\"bounded_memory_and_handles\":"); native_put_bool(report, bounded); d_put(report, ",\"clean_shutdown\":"); native_put_bool(report, stopped); d_put(report, ",\"status\":"); sh39_put_status(report, good); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(process.argument(3), "component-report.json"), report); io.print(d_buffer_text(report)); d_buffer_destroy(report); if good && written { return 0; } return 1;
}
