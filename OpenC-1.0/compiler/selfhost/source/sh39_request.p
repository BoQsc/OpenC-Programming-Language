import system.io;
import system.process;

usize sh39_request_kind(text schema) {
    if schema == "openc.sh39.native_chunks_request.v1" { return 1; }
    if schema == "openc.sh39.worker_tradeoff_request.v1" || schema == "openc.sh39.worker_tradeoff_request.v2" { return 2; }
    if schema == "openc.sh39.native_parallel_request.v1" || schema == "openc.sh39.native_parallel_request.v2" { return 3; }
    if schema == "openc.sh39.flow_parallel_request.v1" || schema == "openc.sh39.flow_parallel_request.v2" { return 4; }
    if schema == "openc.sh39.flow_fallback_request.v2" { return 6; }
    return 0;
}

unsafe i32 sh39_request_command() {
    if process.argument_count() != 3 { io.error("usage: openc tool request REQUEST.json\n"); return 64; }
    DBuffer request = sh39_library_read(process.argument(2), 1048576);
    usize kind = 0;
    if request.ok && sh39_json_valid(d_buffer_text(request)) { kind = sh39_request_kind(sh39_library_field(d_buffer_text(request), "schema")); }
    d_buffer_destroy(request);
    if kind == 1 { return sh39_chunks_command(); }
    if kind == 2 { return sh39_worker_tradeoff_command(); }
    if kind == 3 { return sh39_parallel_command(); }
    if kind == 4 { return sh39_flow_command(); }
    if kind == 6 { return sh39_flow_fallback_command(); }
    io.error("error[OPENC-TOOL-REQUEST]: unsupported or malformed request schema; use openc tool for available native operations\n"); return 64;
}
