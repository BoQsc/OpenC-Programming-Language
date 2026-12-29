import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_ci_gate_request_contracts() {
    usize index = 0;
    while index < 20 {
        text gate = "native-conformance"; if index == 1 || index == 8 { gate = "sh38-data"; }
        if index == 2 || index == 9 { gate = "native-retention"; }
        if index == 3 { gate = "missing-gate"; } if index == 11 { gate = "sh39-bootstrap-controller"; }
        text operation = "gate"; if index == 12 { operation = "referencecheck"; }
        DBuffer source = d_buffer_create(4096);
        d_put(source, "{\"schema\":\"openc.sh39.ci_request.v1\",\"operation\":"); cli_json_text(source, operation);
        d_put(source, ",\"root\":\".\",\"output\":\"build-output/ci-gate-request-contracts\"");
        if index != 4 { d_put(source, ",\"gate\":"); cli_json_text(source, gate); }
        if index != 5 { d_put(source, ",\"source_freeze\":\"build-output/ci-frozen.json\""); }
        if index != 6 { d_put(source, ",\"compiler\":\"inputs/compiler.exe\""); }
        if index != 7 {
            d_put(source, ",\"compiler_sha256\":");
            text digest = "0000000000000000000000000000000000000000000000000000000000000000"; if index == 18 { digest = ""; } cli_json_text(source, digest);
        }
        if index == 1 { d_put(source, ",\"source_project\":\"inputs/snapshot/openc.project.json\""); }
        if index == 2 || index == 10 { d_put(source, ",\"baseline\":\"inputs/baseline.exe\""); }
        if index == 13 { d_put(source, ",\"source_project\":\"\""); }
        if index == 14 { d_put(source, ",\"gate\":\"native-conformance\""); }
        if index == 15 { d_put(source, ",\"private_limit_bytes\":536870912"); }
        if index == 16 { d_put(source, ",\"source_project\":null"); }
        if index == 17 { d_put(source, ",\"source_project\":\"bad*project.json\""); }
        if index == 19 { d_put(source, ",\"seed\":\"inputs/seed.exe\",\"seed_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\""); }
        d_put_byte(source, 125);
        Sh39CiRequest request = sh39_ci_request(); ptr byte owner = reinterpret(ptr byte, &request); scope sh39_ci_request_destroy_owner(owner);
        bool accepted = source.ok && sh39_ci_parse(d_buffer_text(source), request);
        bool valid = accepted == (index < 3);
        if accepted { valid = valid && request.operation == "gate" && request.options.gate == gate && request.options.freeze != "" && request.compiler_hash != ""; }
        d_buffer_destroy(source);
        if !valid { io.print("CI gate request contract failed: "); io.println(index); return false; } index = index + 1;
    }
    return sh39_ci_profile_contracts();
}

unsafe i32 sh39_ci_contract_check() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_ci_contract_tests() || !sh39_ci_gate_request_contracts() { return 1; }
    io.println("ci-parser-43-negative-9-positive-gate-20-profile-6-ok"); return 0;
}
