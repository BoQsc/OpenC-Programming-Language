import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() == 0 {
        if sh39_semantic_count("switch") != 12 || sh39_semantic_count("slice-ranges") != 14 || sh39_semantic_count("compound-assignments") != 49 || sh39_semantic_count("ref-values") != 51 { return 1; }
        if sh39_semantic_count("initialization") != 12 || sh39_semantic_count("reachability") != 30 { return 2; }
        io.println("semantic inventory PASS 168 cases / 336 observations"); return 0;
    }
    if process.argument_count() == 2 && process.argument(0) == "--goldens" {
        text root = process.argument(1); text[6] gates = {"switch", "slice-ranges", "compound-assignments", "ref-values", "initialization", "reachability"}; usize index = 0;
        while index < 6 {
            text path = sh39_library_join(sh39_library_join(root, "tests/sh39/semantic-gates"), sh39_library_join(gates[index], "author.golden.json"));
            DBuffer golden = sh39_library_read(path, 2097152); DBuffer bindings = d_buffer_create(262144);
            bool okay = golden.ok && sh39_semantic_bound(path, sh39_semantic_digest(gates[index]), 2097152) && sh39_semantic_inventory(d_buffer_text(golden), gates[index]) && sh39_semantic_sources(root, d_buffer_text(golden), bindings);
            d_buffer_destroy(bindings); d_buffer_destroy(golden); if !okay { io.error(gates[index]); io.error(" golden binding FAIL\n"); return 2; } index = index + 1;
        }
        io.println("semantic golden bindings PASS 168 cases"); return 0;
    }
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(4194304); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    bool passed = sh39_semantic_gate(process.argument(0), process.argument(1), process.argument(2), process.argument(3), report);
    if passed { io.println("semantic gate PASS"); return 0; } io.println("semantic gate FAIL/BLOCKED"); return 1;
}
