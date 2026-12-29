import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; } text root = process.argument(0);
    DBuffer inventory = sh39_library_read(sh39_library_join(root, "tests/sh39/network-gates/inventory.json"), 131072); text spec = d_buffer_text(inventory);
    if !inventory.ok || !sh39_library_hash(sh39_library_join(root, "tests/sh39/network-gates/inventory.json"), sh39_network_inventory_digest()) { return 1; }
    Sh39NetworkApi api = sh39_network_api_create(); ptr byte api_owner = reinterpret(ptr byte, &api); scope sh39_network_api_close(api_owner); if !sh39_network_api_open(api) { return 2; }
    Sh39NetworkTls tls = sh39_network_tls_create(); ptr byte tls_owner = reinterpret(ptr byte, &tls); scope sh39_network_tls_close(tls_owner); if !sh39_network_tls_open(root, sh39_library_field(spec, "tls_fixture_sha256"), tls) { return 3; }
    DBuffer report = d_buffer_create(4194304); d_put(report, "{\"scope\":\"native disk-SDK functional controller component, not both-mode qualification\",\"cases\":[");
    text rows = sh39_library_raw(spec, "client_rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed { text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); } if sh39_network_client_case("", process.argument(1), row, false, "https://example.com/", true, api, tls, report) { passed = passed + 1; } count = count + 1; }
    bool server = sh39_network_server_cases("", process.argument(2), false, spec, true, api, report, count, passed); bool cleaned = sh39_network_tls_release(tls); bool good = !state.failed && server && cleaned && count == 36 && passed == 36;
    d_put(report, "],\"observations\":"); d_put_usize(report, count); d_put(report, ",\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"temporary_tls_key_deleted\":"); native_put_bool(report, cleaned); d_put(report, ",\"status\":"); sh39_put_status(report, good); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(process.argument(1), "functional-component.json"), report); io.print(d_buffer_text(report)); d_buffer_destroy(report); d_buffer_destroy(inventory); if good && written { return 0; } return 1;
}
