import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_network_fragment_contract(usize fragment) {
    text response = "HTTP/1.1 200 OK\r\nContent-Length: 12\r\n\r\nOpenC SH-38\n";
    DBuffer pending = d_buffer_create(65560); ptr byte owner = reinterpret(ptr byte, &pending); scope d_buffer_destroy_owner(owner);
    usize offset = 0; usize completed = 0;
    while offset < text.byte_length(response) {
        usize length = text.byte_length(response) - offset; if length > fragment { length = fragment; }
        d_put_slice(pending, response, offset, length); offset = offset + length;
        usize consumed = sh39_network_response_consume(pending.data, pending.length, false, false);
        if consumed == ~cast(usize, 0) { return false; }
        if consumed != 0 { completed = completed + 1; if offset != text.byte_length(response) || pending.length != 0 { return false; } }
    }
    return pending.ok && completed == 1;
}

unsafe bool sh39_network_coalesced_contract() {
    text response = "HTTP/1.1 200 OK\r\nContent-Length: 12\r\n\r\nOpenC SH-38\n";
    DBuffer pending = d_buffer_create(65560); ptr byte owner = reinterpret(ptr byte, &pending); scope d_buffer_destroy_owner(owner);
    d_put(pending, response); d_put(pending, response);
    if sh39_network_response_consume(pending.data, pending.length, false, false) != text.byte_length(response) || d_buffer_text(pending) != response { return false; }
    return sh39_network_response_consume(pending.data, pending.length, false, false) == text.byte_length(response) && pending.length == 0;
}

unsafe bool sh39_network_invalid_contract() {
    text[4] responses = {"HTTP/1.1 500 Error\r\nContent-Length: 12\r\n\r\nOpenC SH-38\n", "HTTP/1.1 200 OK\r\nContent-Length: 99\r\n\r\nOpenC SH-38\n", "HTTP/1.1 200 OK\r\nContent-Length: 12\r\n\r\nwrong SH-38\n", "HTTP/1.1 200 OK\r\nContent-Length: 12\r\n\r\nOpenC SH-38"};
    DBuffer pending = d_buffer_create(65560); ptr byte owner = reinterpret(ptr byte, &pending); scope d_buffer_destroy_owner(owner);
    usize index = 0;
    while index < 4 {
        pending.length = 0; d_put(pending, responses[index]); usize original = pending.length;
        if sh39_network_response_consume(pending.data, pending.length, false, true) != ~cast(usize, 0) || pending.length != original { return false; }
        index = index + 1;
    }
    return pending.ok;
}

unsafe bool sh39_network_header_limit_contract() {
    DBuffer pending = d_buffer_create(65560); ptr byte owner = reinterpret(ptr byte, &pending); scope d_buffer_destroy_owner(owner);
    while pending.length < 65537 { d_put_byte(pending, 88); }
    if sh39_network_response_size(pending.data, pending.length, false) != ~cast(usize, 0) { return false; }
    d_put(pending, "\r\n\r\n");
    return pending.ok && sh39_network_response_size(pending.data, pending.length, false) == ~cast(usize, 0);
}

unsafe void sh39_network_stream_contracts(ref Sh39ReferenceGate gate) {
    bool fragments = sh39_network_fragment_contract(1) && sh39_network_fragment_contract(2) && sh39_network_fragment_contract(7) && sh39_network_fragment_contract(4096);
    sh39_gate_case(gate, "fragmented-header-and-body", fragments);
    sh39_gate_case(gate, "coalesced-response-remains-available", sh39_network_coalesced_contract());
    sh39_gate_case(gate, "bad-status-length-body-eof-rejected", sh39_network_invalid_contract());
    sh39_gate_case(gate, "header-limit-enforced", sh39_network_header_limit_contract());
}

unsafe bool sh39_latency_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "latency-and-stream-contracts", false);
    sh39_gate_assert(gate, "spool-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_latency_spool.p"));
    sh39_gate_assert(gate, "spool-tests-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_latency_tests.p"));
    sh39_gate_assert(gate, "stream-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_network_load.p"));
    sh39_gate_assert(gate, "stream-tests-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_network_stream_tests.p"));
    sh39_gate_assert(gate, "file-stream-source-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_file_stream.p"));
    sh39_gate_assert(gate, "file-stream-tests-bound", sh39_gate_bind(gate, "compiler/selfhost/source/sh39_file_stream_tests.p"));
    sh39_latency_contracts(gate); sh39_network_stream_contracts(gate);
    sh39_stream_contracts(gate);
    bool passed = sh39_gate_finish(gate, 31, report); sh39_gate_destroy(gate); return passed;
}

unsafe i32 sh39_latency_command() {
    text root = process.current_directory(); text output = ""; bool selected_root = false; usize index = 2;
    while index < process.argument_count() {
        text option = process.argument(index);
        if cli_has_prefix(option, "--root=") && !selected_root { root = cli_remove_prefix(option, "--root="); selected_root = true; }
        else if cli_has_prefix(option, "--output=") && output == "" { output = cli_remove_prefix(option, "--output="); }
        else { return 64; }
        index = index + 1;
    }
    if root == "" || output == "" { io.error("usage: openc tool latency-check --root=ROOT --output=FRESH-DIRECTORY\n"); return 64; }
    DBuffer report = d_buffer_create(1048576); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    bool retained = process.argument(1) == "retained-memory-check";
    bool passed = false;
    if retained { passed = sh39_retained_memory_gate(process.executable_path(), root, output, report); }
    else { passed = sh39_latency_gate(process.executable_path(), root, output, report); }
    if retained && passed { io.println("retained-harness-memory-contracts-31-ok"); return 0; }
    if passed { io.println("latency-and-stream-contracts-31-ok"); return 0; } return 1;
}

unsafe bool sh39_retained_memory_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "retained-harness-memory-contracts", false);
    text[7] sources = {"sh39_reference_sh38_memory.p", "sh39_file_stream.p", "sh39_file_stream_tests.p", "sh39_latency_spool.p", "sh39_latency_tests.p", "sh39_network_load.p", "sh39_network_stream_tests.p"};
    usize index = 0;
    while index < 7 { sh39_gate_assert(gate, text.concat("retained-memory-source:", sources[index]), sh39_gate_bind(gate, text.concat("compiler/selfhost/source/", sources[index]))); index = index + 1; }
    sh39_gate_assert(gate, "retained-memory-utility-source", sh39_gate_bind(gate, "standard_library/system.utility/source/utility.p"));
    sh39_contract38_memory(gate); bool passed = sh39_gate_finish(gate, 31, report); sh39_gate_destroy(gate); return passed;
}
