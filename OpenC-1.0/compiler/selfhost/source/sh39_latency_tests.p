import system.io;
import system.memory;
import system.text;

unsafe void sh39_latency_heap_sift(ptr byte values, usize count, usize root) {
    while root < count / 2 {
        usize child = root * 2 + 1; usize greater = child;
        if child + 1 < count && memory.load_usize(values + (child + 1) * 8) > memory.load_usize(values + child * 8) { greater = child + 1; }
        usize value = memory.load_usize(values + root * 8); usize replacement = memory.load_usize(values + greater * 8);
        if value >= replacement { return; }
        memory.store_usize(values + root * 8, replacement); memory.store_usize(values + greater * 8, value); root = greater;
    }
}

unsafe void sh39_latency_heap_sort(ptr byte values, usize count) {
    usize first = count / 2;
    while first != 0 { first = first - 1; sh39_latency_heap_sift(values, count, first); }
    usize end = count;
    while end > 1 {
        end = end - 1; usize value = memory.load_usize(values); memory.store_usize(values, memory.load_usize(values + end * 8)); memory.store_usize(values + end * 8, value);
        sh39_latency_heap_sift(values, end, 0);
    }
}

unsafe bool sh39_latency_compare(ref Sh39LatencySpool spool, ptr byte expected, usize count) {
    sh39_latency_heap_sort(expected, count); Sh39LatencySummary summary = Sh39LatencySummary{median = 0.0, p95 = 0.0, p99 = 0.0, maximum = 0.0};
    if !sh39_latency_summary(spool, summary) || spool.count != count || spool.buffer.length > 32768 || spool.largest_read > 32768 || spool.largest_write > 32768 { return false; }
    f64 median = reinterpret(f64, cast(u64, memory.load_usize(expected + count / 2 * 8)));
    if count % 2 == 0 { median = (median + reinterpret(f64, cast(u64, memory.load_usize(expected + (count / 2 - 1) * 8)))) / 2.0; }
    f64 percentile95 = reinterpret(f64, cast(u64, memory.load_usize(expected + sh39_latency_percentile(count, 95) * 8)));
    f64 percentile99 = reinterpret(f64, cast(u64, memory.load_usize(expected + sh39_latency_percentile(count, 99) * 8)));
    f64 maximum = reinterpret(f64, cast(u64, memory.load_usize(expected + (count - 1) * 8)));
    return summary.median == median && summary.p95 == percentile95 && summary.p99 == percentile99 && summary.maximum == maximum;
}

unsafe bool sh39_latency_vector(text filename, usize count, usize mode) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    ptr byte expected = memory.alloc((count + 1) * 8); if expected == null { return false; } scope memory.free(expected);
    if !spool.open { return false; } usize index = 0; usize random = 719;
    while index < count {
        f64 value = cast(f64, index); u64 bits = reinterpret(u64, value);
        if mode == 1 { value = cast(f64, count - index); bits = reinterpret(u64, value); }
        if mode == 2 { value = cast(f64, (index * 7919) % 5003); bits = reinterpret(u64, value); }
        if mode == 3 {
            random = (random * 1103515245 + 12345) & 4294967295; usize high = random & 2147483647;
            random = (random * 1103515245 + 12345) & 4294967295;
            bits = cast(u64, ((high << 32) | random) % 9218868437227405312); value = reinterpret(f64, bits);
        }
        if mode == 4 { value = 0.25; if index + 2 >= count { value = 990000.0; } bits = reinterpret(u64, value); }
        if !sh39_latency_append(spool, value) { return false; }
        memory.store_usize(expected + index * 8, cast(usize, bits)); if spool.buffer.length > 32768 { return false; } index = index + 1;
    }
    return sh39_latency_compare(spool, expected, count);
}

unsafe bool sh39_latency_extremes(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    u64[10] bits = {9218868437227405311, 4503599627370496, 0, 1, 4607182418800017407, 4607182418800017408, 4607182418800017409, 9218868437227405310, 1614679632300144556, 7598952565167317594};
    usize index = 0;
    while index < 10 { if !sh39_latency_append(spool, reinterpret(f64, bits[index])) { return false; } index = index + 1; }
    return sh39_latency_compare(spool, reinterpret(ptr byte, &bits), 10);
}

unsafe bool sh39_latency_negative_zero(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    u64 zero_bits = 9223372036854775808;
    f64 zero_value = reinterpret(f64, zero_bits);
    if !spool.open || !sh39_latency_append(spool, zero_value) ||
        !sh39_latency_append(spool, 0.0) || !sh39_latency_append(spool, zero_value) { return false; }
    usize index = 0; while index < 24 { if *(spool.buffer.data + index) != cast(byte, 0) { return false; } index = index + 1; }
    Sh39LatencySummary summary = Sh39LatencySummary{median = 1.0, p95 = 1.0, p99 = 1.0, maximum = 1.0};
    return sh39_latency_summary(spool, summary) && reinterpret(u64, summary.median) == 0 && reinterpret(u64, summary.p95) == 0 &&
        reinterpret(u64, summary.p99) == 0 && reinterpret(u64, summary.maximum) == 0;
}

unsafe bool sh39_latency_invalid(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    if !sh39_latency_append(spool, 2.0) { return false; }
    u64[6] invalid = {13830554455654793216, 9223372036854775809, 9218868437227405312, 18442240474082181120, 9221120237041090561, 18444492273895866369};
    usize index = 0;
    while index < 6 {
        if sh39_latency_append(spool, reinterpret(f64, invalid[index])) || spool.count != 1 || spool.buffer.length != 8 ||
            memory.load_usize(spool.buffer.data) != 4611686018427387904 || spool.maximum != 2.0 || !spool.open || !spool.okay || spool.persisted != 0 { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool sh39_latency_empty(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    Sh39LatencySummary summary = Sh39LatencySummary{median = 1.0, p95 = 2.0, p99 = 3.0, maximum = 4.0};
    if sh39_latency_summary(spool, summary) || !spool.open || !spool.okay || spool.count != 0 || summary.median != 1.0 { return false; }
    if !sh39_latency_append(spool, 4.0) || !sh39_latency_summary(spool, summary) { return false; }
    return summary.median == 4.0 && summary.p95 == 4.0 && summary.p99 == 4.0 && summary.maximum == 4.0;
}

unsafe bool sh39_latency_repeated(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    ptr byte expected = memory.alloc(8194 * 8); if expected == null { return false; } scope memory.free(expected); usize index = 0;
    while index < 4097 { f64 value = cast(f64, index); if !sh39_latency_append(spool, value) { return false; } memory.store_usize(expected + index * 8, cast(usize, reinterpret(u64, value))); index = index + 1; }
    if !sh39_latency_compare(spool, expected, 4097) || !sh39_latency_compare(spool, expected, 4097) { return false; }
    while index < 8194 { if !sh39_latency_append(spool, 0.25) { return false; } memory.store_usize(expected + index * 8, cast(usize, reinterpret(u64, 0.25))); index = index + 1; }
    return sh39_latency_compare(spool, expected, 8194);
}

unsafe bool sh39_latency_closed(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    if !spool.open || !sh39_latency_append(spool, 1.0) { return false; }
    sh39_latency_close(owner); sh39_latency_close(owner);
    return !spool.open && spool.handle == 0 && spool.buffer.data == null && !sh39_latency_append(spool, 2.0) && spool.count == 1;
}

unsafe bool sh39_latency_temporary(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, true); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    if !spool.open { return false; } usize index = 0;
    while index < 50003 { if !sh39_latency_append(spool, cast(f64, index)) { return false; } index = index + 1; }
    Sh39LatencySummary summary = Sh39LatencySummary{median = 0.0, p95 = 0.0, p99 = 0.0, maximum = 0.0};
    bool valid = sh39_latency_summary(spool, summary) && summary.median == 25001.0 && summary.p95 == 47502.0 && summary.p99 == 49502.0 && summary.maximum == 50002.0 &&
        spool.persisted == 50003 && spool.count == 50003 && spool.buffer.capacity == 32768 && spool.read_calls > 1 && spool.write_calls > 1 && spool.largest_read <= 32768 && spool.largest_write <= 32768;
    sh39_latency_close(owner);
    return valid && sh39_library_attributes(filename) == 4294967295 && !spool.open && spool.handle == 0 && spool.buffer.data == null;
}

unsafe bool sh39_latency_maximum_pair(text filename) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    u64 finite_bits = 9218868437227405311; f64 maximum = reinterpret(f64, finite_bits);
    if !sh39_latency_append(spool, maximum) || !sh39_latency_append(spool, maximum) { return false; }
    Sh39LatencySummary summary = Sh39LatencySummary{median = 0.0, p95 = 0.0, p99 = 0.0, maximum = 0.0};
    return sh39_latency_summary(spool, summary) && reinterpret(u64, summary.median) == 9218868437227405312 &&
        summary.p95 == maximum && summary.p99 == maximum && summary.maximum == maximum;
}

unsafe bool sh39_latency_reopen(ref Sh39LatencySpool spool, text filename, usize access) {
    usize returned = 0; usize[1] close_arguments = {spool.handle};
    status closed = sh39_host_call("CloseHandle", reinterpret(ptr byte, &close_arguments), 1, returned);
    spool.open = false; spool.handle = 0;
    if !closed.ok || returned == 0 { return false; }
    ptr byte wide = sh28_platform_utf16(filename); scope memory.free(wide);
    usize[7] arguments = {sh28_address(wide), access, 1, 0, 3, 256, 0};
    status opened = sh39_host_call("CreateFileW", reinterpret(ptr byte, &arguments), 7, returned);
    spool.open = opened.ok && returned != 0 && returned != ~cast(usize, 0);
    if spool.open { spool.handle = returned; } return spool.open;
}

unsafe bool sh39_latency_io_failure(text filename, bool reading) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    if !spool.open || !sh39_latency_append(spool, 1.0) { return false; }
    usize access = 2147483648;
    if reading { if !sh39_latency_flush(spool) { return false; } access = 1073741824; }
    if !sh39_latency_reopen(spool, filename, access) { return false; }
    Sh39LatencySummary summary = Sh39LatencySummary{median = 19.0, p95 = 23.0, p99 = 29.0, maximum = 31.0};
    bool rejected = !sh39_latency_summary(spool, summary) && !spool.okay && summary.median == 19.0 && spool.count == 1;
    usize saved = spool.handle; sh39_latency_close(owner);
    u32 flags = 0; usize returned = 0; usize[2] arguments = {saved, sh28_address(reinterpret(ptr byte, &flags))};
    status queried = sh39_host_call("GetHandleInformation", reinterpret(ptr byte, &arguments), 2, returned);
    return rejected && !spool.open && spool.handle == 0 && spool.buffer.data == null && queried.ok && returned == 0;
}

unsafe bool sh39_latency_scope_return(text filename, bool early, ref usize saved) {
    Sh39LatencySpool spool = sh39_latency_open(filename, false); ptr byte owner = reinterpret(ptr byte, &spool); scope sh39_latency_close(owner);
    saved = spool.handle; if !spool.open || !sh39_latency_append(spool, 2.0) { return false; }
    if early { return false; }
    Sh39LatencySummary summary = Sh39LatencySummary{median = 0.0, p95 = 0.0, p99 = 0.0, maximum = 0.0};
    return sh39_latency_summary(spool, summary);
}

unsafe bool sh39_latency_scope_test(text filename, bool early) {
    usize before = compiler_live_allocation_bytes(); usize saved = 0;
    bool completed = sh39_latency_scope_return(filename, early, saved);
    u32 flags = 0; usize returned = 0; usize[2] arguments = {saved, sh28_address(reinterpret(ptr byte, &flags))};
    status queried = sh39_host_call("GetHandleInformation", reinterpret(ptr byte, &arguments), 2, returned);
    return completed != early && saved != 0 && queried.ok && returned == 0 && compiler_live_allocation_bytes() == before;
}

unsafe void sh39_latency_contracts(ref Sh39ReferenceGate gate) {
    text output = gate.output;
    sh39_gate_case(gate, "single", sh39_latency_vector(sh39_reference_path(output, "single.bin"), 1, 0));
    sh39_gate_case(gate, "pair", sh39_latency_vector(sh39_reference_path(output, "pair.bin"), 2, 0));
    sh39_gate_case(gate, "odd", sh39_latency_vector(sh39_reference_path(output, "odd.bin"), 5, 0));
    sh39_gate_case(gate, "seeded-50003", sh39_latency_vector(sh39_reference_path(output, "seeded.bin"), 50003, 2));
    sh39_gate_case(gate, "binary64-4097", sh39_latency_vector(sh39_reference_path(output, "bits.bin"), 4097, 3));
    sh39_gate_case(gate, "monotonic-50003", sh39_latency_vector(sh39_reference_path(output, "up.bin"), 50003, 0));
    sh39_gate_case(gate, "reverse-50003", sh39_latency_vector(sh39_reference_path(output, "down.bin"), 50003, 1));
    sh39_gate_case(gate, "duplicates-late-tail", sh39_latency_vector(sh39_reference_path(output, "duplicates.bin"), 16385, 4));
    sh39_gate_case(gate, "extremes-adjacent", sh39_latency_extremes(sh39_reference_path(output, "extremes.bin")));
    sh39_gate_case(gate, "negative-zero", sh39_latency_negative_zero(sh39_reference_path(output, "zero.bin")));
    sh39_gate_case(gate, "invalid-atomic", sh39_latency_invalid(sh39_reference_path(output, "invalid.bin")));
    sh39_gate_case(gate, "empty-live", sh39_latency_empty(sh39_reference_path(output, "empty.bin")));
    sh39_gate_case(gate, "repeated-and-appended", sh39_latency_repeated(sh39_reference_path(output, "repeated.bin")));
    sh39_gate_case(gate, "close-idempotent", sh39_latency_closed(sh39_reference_path(output, "closed.bin")));
    sh39_gate_case(gate, "read-failure", sh39_latency_io_failure(sh39_reference_path(output, "read-failure.bin"), true));
    sh39_gate_case(gate, "write-failure", sh39_latency_io_failure(sh39_reference_path(output, "write-failure.bin"), false));
    text normal_path = sh39_reference_path(output, "scope-normal.bin");
    text early_path = sh39_reference_path(output, "scope-early.bin");
    sh39_gate_case(gate, "scope-normal", sh39_latency_scope_test(normal_path, false));
    sh39_gate_case(gate, "scope-early-return", sh39_latency_scope_test(early_path, true));
    sh39_gate_case(gate, "real-temporary-bounded-stream", sh39_latency_temporary(sh39_reference_path(output, "temporary.bin")));
    sh39_gate_case(gate, "maximum-finite-pair", sh39_latency_maximum_pair(sh39_reference_path(output, "maximum-pair.bin")));
}
