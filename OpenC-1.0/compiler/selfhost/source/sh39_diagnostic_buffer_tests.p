import system.memory;

unsafe usize sh39_diagnostic_region_state(usize address) {
    usize[6] information = {0, 0, 0, 0, 0, 0};
    usize[3] arguments = {address, sh28_address(reinterpret(ptr byte, &information)), 48};
    usize returned = 0;
    status queried = sh39_host_call("VirtualQuery", reinterpret(ptr byte, &arguments), 3, returned);
    if !queried.ok || returned != 48 { return 0; }
    return sh39_host_number(reinterpret(ptr byte, &information), 32, 4);
}

unsafe bool sh39_diagnostic_buffer_contract() {
    if diagnostic_buffer_create(0) != null || diagnostic_buffer_create(~cast(usize, 0)) != null { return false; }
    ptr byte dense = memory.alloc(3 * record_stride());
    if dense == null { return false; }
    bool compatible = sh28_address(dense) % 16 == 0 && !diagnostic_buffer_sparse(dense) && diagnostic_buffer_require(dense, 3);
    diagnostic_buffer_destroy(dense);
    if !compatible { return false; }
    ptr byte data = diagnostic_buffer_create(3000000);
    if data == null { return false; }
    usize base = sh28_address(data - 40);
    usize initial = diagnostic_buffer_bytes(data, true);
    usize reserved = diagnostic_buffer_bytes(data, false);
    bool passed = diagnostic_buffer_sparse(data) && initial >= 4096 && initial <= 65536 && reserved >= 120000040 && reserved < 120065577 &&
        sh39_diagnostic_region_state(base) == 4096 && sh39_diagnostic_region_state(base + initial) == 8192 && !diagnostic_buffer_require(data, 3000001) && diagnostic_buffer_bytes(data, true) == initial;
    PackedBuffer errors = PackedBuffer{length = 0, capacity = 3000000};
    usize index = 0;
    while index < 4097 {
        if index % 2 == 0 { flow_record_error(data, errors, index + 7, index + 13, index + 19, 23, index + 29); }
        else { semantic_record_error(data, errors, index + 7, index + 13, index + 19, index + 29); }
        index = index + 1;
    }
    usize committed = diagnostic_buffer_bytes(data, true);
    passed = passed && errors.length == 4097 && committed > initial && committed < 262144 && committed < reserved && sh39_diagnostic_region_state(base + committed) == 8192;
    index = 0;
    while index < errors.length {
        usize phase = 0;
        if index % 2 == 0 { phase = 23; }
        passed = passed && read_record_field(data, index, 0) == index + 7 && read_record_field(data, index, 1) == index + 13 &&
            read_record_field(data, index, 2) == index + 19 && read_record_field(data, index, 3) == index + 29 && read_record_field(data, index, 4) == phase;
        index = index + 1;
    }
    ptr byte merged = diagnostic_buffer_create(8194);
    if merged == null { diagnostic_buffer_destroy(data); return false; }
    PackedBuffer collected = PackedBuffer{length = 0, capacity = 8194};
    FlowParallelChunk chunk = flow_parallel_chunk(0, 1, errors.capacity);
    chunk.error_data = data;
    chunk.errors = errors;
    BuildTimings timings = build_timings_empty();
    passed = flow_parallel_append_chunk(merged, collected, timings, chunk) && flow_parallel_append_chunk(merged, collected, timings, chunk) && passed;
    index = 0;
    while index < collected.length {
        usize field = 0;
        while field < 5 {
            passed = passed && read_record_field(merged, index, field) == read_record_field(data, index % errors.length, field);
            field = field + 1;
        }
        index = index + 1;
    }
    passed = collected.length == 8194 && !flow_parallel_append_chunk(merged, collected, timings, chunk) && passed;
    diagnostic_buffer_destroy(merged);
    diagnostic_buffer_destroy(data);
    return passed && sh39_diagnostic_region_state(base) == 65536;
}
