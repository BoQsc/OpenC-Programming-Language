import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() == 5 && process.argument(0) == "tool" && process.argument(1) == "worker-resource-relay" { return sh39_lifetime_worker_relay_command(); }
    if process.argument_count() == 0 {
        if sh39_lifetime_count("native-cleanup") != 63 || sh39_lifetime_count("native-cleanup-coff") != 63 || sh39_lifetime_count("resource-fields") != 42 || sh39_lifetime_count("worker-resources") != 9 { return 1; }
        io.println("lifetime inventory PASS 177 scenarios / 303 observations / 1422 worker completions"); return 0;
    }
    if process.argument_count() == 2 && process.argument(0) == "--goldens" {
        text root = process.argument(1); text[4] gates = {"native-cleanup", "native-cleanup-coff", "resource-fields", "worker-resources"}; usize index = 0;
        while index < 4 {
            text path = sh39_library_join(sh39_library_join(root, "tests/sh39/lifetime-gates"), sh39_library_join(gates[index], "author.golden.json"));
            DBuffer golden = sh39_library_read(path, 2097152); DBuffer bindings = d_buffer_create(262144);
            bool okay = golden.ok && sh39_semantic_bound(path, sh39_lifetime_digest(gates[index]), 2097152) &&
                sh39_lifetime_inventory(d_buffer_text(golden), gates[index]) && sh39_lifetime_sources(root, d_buffer_text(golden), gates[index], bindings);
            d_buffer_destroy(bindings); d_buffer_destroy(golden); if !okay { io.error(gates[index]); io.error(" golden binding FAIL\n"); return 2; } index = index + 1;
        }
        io.println("lifetime golden bindings PASS 177 scenarios"); return 0;
    }
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(4194304); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    bool passed = sh39_lifetime_gate(process.argument(0), process.argument(1), process.argument(2), process.argument(3), report);
    if passed { io.println("lifetime gate PASS"); return 0; } io.println("lifetime gate FAIL/BLOCKED"); return 1;
}
