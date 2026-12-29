import system.io;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    DBuffer report = d_buffer_create(20971520); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool retained = sh39_windows_backend_gate(process.argument(0), process.argument(1), process.argument(2), report);
    DBuffer result = sh39_library_read(sh39_library_join(process.argument(2), "result.json"), 65536);
    ptr byte result_owner = reinterpret(ptr byte, &result); scope d_buffer_destroy_owner(result_owner);
    if !result.ok || sh39_json_field(d_buffer_text(result), "functional_status") != "\"PASS\"" { return 1; }
    bool legacy = sh39_json_field(d_buffer_text(result), "legacy_strict_compiler_size_under_12_mib") == "true";
    if retained != legacy { return 2; }
    if legacy { io.println("windows-backend functional PASS; retained size PASS"); }
    else { io.println("windows-backend functional PASS; retained size FAIL (not waived)"); }
    return 0;
}
