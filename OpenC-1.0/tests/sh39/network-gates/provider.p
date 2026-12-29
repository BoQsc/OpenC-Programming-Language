import system.io;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 2 { return 64; }
    Sh39NetworkTls tls = sh39_network_tls_create(); ptr byte tls_owner = reinterpret(ptr byte, &tls); scope sh39_network_tls_close(tls_owner);
    if !sh39_network_tls_open(process.argument(0), "0fdfadc81dd457c1e80e87ef3969b85f036c36ded9d9e3dc0a15b7df8cb535ed", tls) { io.error("TLS credentials failed\n"); return 1; }
    DBuffer profile = d_buffer_create(131072); ptr byte profile_owner = reinterpret(ptr byte, &profile); scope d_buffer_destroy_owner(profile_owner);
    if !sh39_library_mkdir(process.argument(1)) || !sh39_network_profile_bound(process.argument(0), process.argument(1), profile) { io.error("profile freeze failed\n"); return 2; }
    if !sh39_network_profile_valid(d_buffer_text(profile)) { return 3; }
    if !sh39_library_hash(sh39_library_field(d_buffer_text(profile), "source_freeze"), sh39_library_field(d_buffer_text(profile), "source_fingerprint")) || !sh39_frozen_matches(process.argument(0), sh39_library_field(d_buffer_text(profile), "source_freeze")) { return 7; }
    ptr byte values = memory.alloc(32); if values == null { return 4; } scope memory.free(values);
    usize[8] expected = {90, 2, 20, 1, 200, 30, 8, 4}; usize index = 0; while index < 8 { sh28_u32(values, index * 4, expected[index]); index = index + 1; }
    if sh39_network_latency_select(values, 8, 0) != 1 || sh39_network_latency_select(values, 8, 7) != 200 || sh39_network_latency_select(values, 8, 4) != 20 { return 5; }
    if !sh39_network_tls_release(tls) || !sh39_network_tls_release(tls) { io.error("TLS key cleanup failed\n"); return 6; }
    io.println("network-provider-profile-ok"); return 0;
}
