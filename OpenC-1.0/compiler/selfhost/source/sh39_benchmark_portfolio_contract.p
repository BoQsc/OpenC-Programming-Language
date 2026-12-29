import system.io;
import system.process;

unsafe bool sh39_benchmark_portfolio_report_contract() {
    DBuffer results = d_buffer_create(8192); d_put_byte(results, 123); usize index = 0;
    while index < 4 {
        if index != 0 { d_put_byte(results, 44); }
        DBuffer key = d_buffer_create(64); d_put(key, sh39_benchmark_portfolio_design(index / 2 + 1));
        d_put_byte(key, 45); d_put_usize(key, index % 2 + 1); sh39_json_text(results, d_buffer_text(key)); d_buffer_destroy(key);
        d_put(results, ":{\"status\":"); if index < 2 { sh39_json_text(results, "PASS"); } else { sh39_json_text(results, "FAIL"); }
        d_put(results, ",\"evidence_complete\":true,\"checks\":{\"cold_gain_above_null\":"); native_put_bool(results, index < 2);
        d_put(results, "},\"summary\":{\"cold\":{},\"null\":{}},\"null_floor_seconds\":0.01,\"error\":null}"); index = index + 1;
    }
    d_put_byte(results, 125); DBuffer qualified = d_buffer_create(256);
    bool passed = sh39_benchmark_portfolio_reduce(d_buffer_text(results), qualified) && d_buffer_text(qualified) == "[\"async-identity\"]";
    qualified.length = 0;
    passed = !sh39_benchmark_portfolio_reduce("{}", qualified) && passed; qualified.length = 0;
    passed = !sh39_benchmark_portfolio_reduce("{\"async-identity-1\":{\"status\":\"PASS\"}}", qualified) && passed;
    d_buffer_destroy(qualified); d_buffer_destroy(results); return passed;
}

unsafe i32 sh39_benchmark_portfolio_contract_command() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_benchmark_portfolio_statistics_contract() { return 1; }
    if !sh39_benchmark_portfolio_allowed("") ||
        !sh39_benchmark_portfolio_allowed("OpenC-1.0/compiler/selfhost/source/backend_emit.p\r\n") ||
        sh39_benchmark_portfolio_allowed("OpenC-1.0/compiler/selfhost/source/main.p\n") ||
        sh39_benchmark_portfolio_allowed("source/backend_emit.p\n") ||
        sh39_benchmark_portfolio_allowed("OpenC-1.0/compiler/selfhost/source/backend_emit.p\n\n") { return 2; }
    DBuffer serial = d_buffer_create(256);
    bool passed = sh39_benchmark_portfolio_serial("a\r\nnative_frontend_begin_identity(frontend);\r\nb\r", serial) &&
        d_buffer_text(serial) == "a\n// serial identity control\nb\n";
    serial.length = 0; passed = !sh39_benchmark_portfolio_serial("missing marker", serial) && passed;
    serial.length = 0; passed = !sh39_benchmark_portfolio_serial("native_frontend_begin_identity(frontend);native_frontend_begin_identity(frontend);", serial) && passed;
    d_buffer_destroy(serial); if !passed { return 3; }
    usize index = 0;
    while index < 6 { if !sh39_digest_valid(sh39_benchmark_portfolio_authority_hash(index)) { return 4; } index = index + 1; }
    if !sh39_benchmark_portfolio_report_contract() || !sh39_benchmark_portfolio_ci_contracts() { return 5; }
    io.println("benchmark-portfolio-contract-ok"); return 0;
}
