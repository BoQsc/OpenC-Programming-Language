import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() == 1 { io.println("network-child-ok"); io.error("network-child-error\n"); return 7; }
    Sh39NetworkApi api = sh39_network_api_create(); ptr byte api_owner = reinterpret(ptr byte, &api); scope sh39_network_api_close(api_owner);
    if !sh39_network_api_open(api) { return 1; } usize port = 0; usize listener = sh39_network_listener(api, port); if listener == ~cast(usize, 0) || port == 0 { return 2; }
    usize connection = sh39_network_connect(api, port); if connection == ~cast(usize, 0) { sh39_network_socket_close(api, listener); return 3; }
    sh39_network_poll_one(api, connection, 16, 5000); if !sh39_network_connected(api, connection) { sh39_network_socket_close(api, listener); sh39_network_socket_close(api, connection); return 4; }
    usize accepted = sh39_network_accept(api, listener); sh39_network_socket_close(api, listener); if accepted == ~cast(usize, 0) { sh39_network_socket_close(api, connection); return 5; }
    text message = "raw-loopback"; usize sent = sh39_network_send(api, connection, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &message))), text.byte_length(message));
    sh39_network_poll_one(api, accepted, 256, 5000); ptr byte data = memory.alloc(32); if data == null { return 6; } scope memory.free(data); usize received = sh39_network_receive(api, accepted, data, 32);
    sh39_network_socket_close(api, accepted); sh39_network_socket_close(api, connection); if sent != 12 || received != 12 || text.from_utf8(data, received) != message { return 7; }
    Sh39NetworkChild child = sh39_network_child_create(); ptr byte child_owner = reinterpret(ptr byte, &child); scope sh39_network_child_close(child_owner);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.executable_path()); sh39_library_arg(command, "child");
    bool started = sh39_network_child_start(d_buffer_text(command), process.current_directory(), 10000, child); d_buffer_destroy(command); if !started { return 8; }
    while !sh39_network_child_finished(child) { if !sh39_network_child_step(child) { return 9; } sh39_capture_sleep(1); }
    if child.exit_code != 7 || d_buffer_text(child.output) != "network-child-ok\n" || d_buffer_text(child.errors) != "network-child-error\n" { return 10; }
    io.println("network-platform-ok"); return 0;
}
