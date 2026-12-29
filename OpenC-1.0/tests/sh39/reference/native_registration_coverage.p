import system.io;
import system.process;
import system.text;

unsafe DBuffer sh39_coverage_fixture_api(bool stale, bool falsely_verified, text parent) {
    DBuffer output = d_buffer_create(8192); d_put(output, "{\"entries\":["); usize index = 0;
    while index < 2 {
        if index != 0 { d_put(output, ","); }
        d_put(output, "{\"module\":\"windows.raw.foundation\",\"source\":\"raw.p\",\"line\":3,\"source_sha256\":\"");
        usize digit = 0; while digit < 64 { if stale { d_put(output, "b"); } else { d_put(output, "a"); } digit = digit + 1; }
        d_put(output, "\",\"contract_sha256\":\""); digit = 0; while digit < 64 { d_put(output, "c"); digit = digit + 1; }
        d_put(output, "\",\"support\":\"source_declaration_and_authored_contract\",\"contract_sections\":[\"Reviewed fixture\"],\"execution_verified\":");
        native_put_bool(output, falsely_verified);
        if index == 0 { d_put(output, ",\"api_id\":\"windows.raw.foundation.Header\",\"source_declaration_id\":\"decl-header\",\"kind\":\"struct\",\"signature\":\"export struct Header { u32 size; }\"}"); }
        else {
            d_put(output, ",\"api_id\":"); sh39_json_text(output, text.concat(parent, ".size"));
            d_put(output, ",\"source_declaration_id\":\"field-header-size\",\"kind\":\"field\",\"signature\":\"u32 size;\"}");
        }
        index = index + 1;
    }
    d_put(output, "]}"); return output;
}

unsafe bool sh39_coverage_fixtures() {
    DBuffer metadata_raw = d_buffer_create(4096);
    d_put(metadata_raw, "{\"sources\":[{\"module\":\"windows.raw.foundation\",\"source\":\"raw.p\",\"source_sha256\":\"");
    usize index = 0; while index < 64 { d_put(metadata_raw, "a"); index = index + 1; }
    d_put(metadata_raw, "\",\"declarations\":[{\"kind\":\"struct\",\"name\":\"Header\",\"signature\":\"export struct Header { u32 size; }\",\"source_line\":3,\"members\":[{\"name\":\"size\",\"signature\":\"u32 size;\"}]}]}]}");
    Sh39ReferenceJson metadata = sh39_jcreate(d_buffer_text(metadata_raw));
    bool ok = true; usize scenario = 0;
    while scenario < 4 {
        text parent = "windows.raw.foundation.Header"; if scenario == 3 { parent = "windows.raw.foundation.Other"; }
        DBuffer raw = sh39_coverage_fixture_api(scenario == 1, scenario == 2, parent); Sh39ReferenceJson api = sh39_jcreate(d_buffer_text(raw));
        bool covered = sh39_registration_api_coverage(metadata, api);
        if scenario == 0 { ok = ok && covered && sh39_registration_api_mutations(metadata, api); }
        else { ok = ok && !covered; }
        sh39_jdestroy(api); d_buffer_destroy(raw); scenario = scenario + 1;
    }
    sh39_jdestroy(metadata); d_buffer_destroy(metadata_raw); return ok;
}

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    if process.argument(0) == "--fixtures" {
        if !sh39_coverage_fixtures() { return 1; }
        io.println("Native API membership positive/stale/claim/scope/omission/duplicate fixtures PASS; not retained-family qualification"); return 0;
    }
    DBuffer metadata_raw = d_buffer_create(16777216); DBuffer catalog = d_buffer_create(16777216);
    text root = process.argument(0); bool ok = sh39_reference_inventory(sh39_reference_path(root, "standard_library/openc.project.json"), metadata_raw, catalog);
    DBuffer api_raw = sh39_gate_read(sh39_reference_path(root, "docs/reference/sh29_api.json"), 4194304);
    Sh39ReferenceJson metadata = sh39_jcreate(d_buffer_text(metadata_raw)); Sh39ReferenceJson api = sh39_jcreate(d_buffer_text(api_raw));
    ok = ok && api_raw.ok && sh39_registration_api_coverage(metadata, api) && sh39_registration_api_mutations(metadata, api);
    sh39_jdestroy(metadata); sh39_jdestroy(api); d_buffer_destroy(metadata_raw); d_buffer_destroy(catalog); d_buffer_destroy(api_raw);
    if !ok { io.error("Native full SDK/raw-foundation API membership fixtures FAIL\n"); return 1; }
    io.println("Native full SDK/raw-foundation API membership fixtures PASS; not retained-family qualification"); return 0;
}
