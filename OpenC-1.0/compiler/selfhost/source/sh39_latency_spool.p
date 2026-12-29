import system.memory;
import system.text;

struct Sh39LatencySpool {
    usize handle;
    DBuffer buffer;
    usize count;
    usize persisted;
    f64 maximum;
    usize read_calls;
    usize write_calls;
    usize largest_read;
    usize largest_write;
    bool open;
    bool okay;
}

struct Sh39LatencySummary { f64 median; f64 p95; f64 p99; f64 maximum; }

unsafe Sh39LatencySpool sh39_latency_open(text filename, bool temporary) {
    Sh39LatencySpool spool = Sh39LatencySpool{handle = 0, buffer = d_buffer_create(32768), count = 0, persisted = 0, maximum = 0.0,
        read_calls = 0, write_calls = 0, largest_read = 0, largest_write = 0, open = false, okay = false};
    ptr byte wide = sh28_platform_utf16(filename); usize flags = 256; if temporary { flags = flags | 67108864; }
    usize[7] arguments = {sh28_address(wide), 3221225472, 1, 0, 1, flags, 0}; usize returned = 0;
    bool opened = false;
    if wide != null && spool.buffer.data != null {
        status result = sh39_host_call("CreateFileW", reinterpret(ptr byte, &arguments), 7, returned);
        opened = result.ok && returned != 0 && returned != ~cast(usize, 0);
    }
    memory.free(wide); spool.open = opened; spool.okay = opened; if opened { spool.handle = returned; } return spool;
}

unsafe void sh39_latency_close(ptr byte owner) {
    ref Sh39LatencySpool spool = *reinterpret(ptr Sh39LatencySpool, owner);
    if spool.open {
        usize[1] arguments = {spool.handle}; usize returned = 0;
        status closed = sh39_host_call("CloseHandle", reinterpret(ptr byte, &arguments), 1, returned);
        spool.okay = spool.okay && closed.ok && returned != 0;
    }
    spool.open = false; spool.handle = 0; d_buffer_destroy(spool.buffer);
}

unsafe bool sh39_latency_seek(ref Sh39LatencySpool spool, usize offset) {
    if !spool.open || !spool.okay || offset > 9223372036854775807 { return false; }
    usize[4] arguments = {spool.handle, offset, 0, 0}; usize returned = 0;
    status selected = sh39_host_call("SetFilePointerEx", reinterpret(ptr byte, &arguments), 4, returned);
    if !selected.ok || returned == 0 { spool.okay = false; return false; } return true;
}

unsafe bool sh39_latency_flush(ref Sh39LatencySpool spool) {
    if !spool.open || !spool.okay || !spool.buffer.ok { return false; }
    if spool.buffer.length == 0 { return true; }
    if spool.buffer.length > 32768 || spool.buffer.length % 8 != 0 || !sh39_latency_seek(spool, spool.persisted * 8) { return false; }
    usize offset = 0;
    while offset < spool.buffer.length {
        usize request = spool.buffer.length - offset; u32 written = 0; usize returned = 0;
        usize[5] arguments = {spool.handle, sh28_address(spool.buffer.data + offset), request, sh28_address(reinterpret(ptr byte, &written)), 0};
        status result = sh39_host_call("WriteFile", reinterpret(ptr byte, &arguments), 5, returned);
        spool.write_calls = spool.write_calls + 1; if request > spool.largest_write { spool.largest_write = request; }
        if !result.ok || returned == 0 || written == 0 || cast(usize, written) > request { spool.okay = false; return false; }
        offset = offset + cast(usize, written);
    }
    spool.persisted = spool.persisted + spool.buffer.length / 8; spool.buffer.length = 0; return true;
}

bool sh39_latency_bits_valid(u64 bits) {
    if ((bits >> 52) & 2047) == 2047 { return false; }
    return (bits >> 63) == 0 || bits == 9223372036854775808;
}

unsafe bool sh39_latency_append(ref Sh39LatencySpool spool, f64 value) {
    u64 bits = reinterpret(u64, value);
    if !spool.open || !spool.okay || !spool.buffer.ok || !sh39_latency_bits_valid(bits) || spool.count >= 1152921504606846975 { return false; }
    if bits == 9223372036854775808 { bits = 0; value = 0.0; }
    if spool.buffer.length == 32768 && !sh39_latency_flush(spool) { return false; }
    if spool.buffer.length > 32760 { spool.okay = false; return false; }
    memory.store_usize(spool.buffer.data + spool.buffer.length, cast(usize, bits)); spool.buffer.length = spool.buffer.length + 8;
    if spool.count == 0 || value > spool.maximum { spool.maximum = value; }
    spool.count = spool.count + 1; return true;
}

unsafe bool sh39_latency_select(ref Sh39LatencySpool spool, usize wanted, ref f64 result) {
    if !spool.open || !spool.okay || spool.count == 0 || wanted >= spool.count || !sh39_latency_flush(spool) || spool.persisted != spool.count { return false; }
    DBuffer input = d_buffer_create(32768); ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    if input.data == null || !input.ok { return false; }
    ptr byte buckets = memory.alloc(2048); if buckets == null { return false; } scope memory.free(buckets);
    u64 prefix = 0; u64 mask = 0; usize pass = 0;
    while pass < 8 {
        usize shift = 56 - pass * 8; usize bucket_index = 0;
        while bucket_index < 256 { memory.store_usize(buckets + bucket_index * 8, 0); bucket_index = bucket_index + 1; }
        if !sh39_latency_seek(spool, 0) { return false; }
        usize remaining = spool.count * 8; usize matched = 0;
        while remaining != 0 {
            usize request = remaining; if request > 32768 { request = 32768; } u32 received = 0; usize returned = 0;
            usize[5] arguments = {spool.handle, sh28_address(input.data), request, sh28_address(reinterpret(ptr byte, &received)), 0};
            status read = sh39_host_call("ReadFile", reinterpret(ptr byte, &arguments), 5, returned);
            spool.read_calls = spool.read_calls + 1; if request > spool.largest_read { spool.largest_read = request; }
            if !read.ok || returned == 0 || cast(usize, received) != request { spool.okay = false; return false; }
            usize offset = 0;
            while offset < request {
                u64 bits = cast(u64, memory.load_usize(input.data + offset)); offset = offset + 8;
                if !sh39_latency_bits_valid(bits) || bits == 9223372036854775808 { spool.okay = false; return false; }
                if (bits & mask) == prefix {
                    usize bucket = cast(usize, (bits >> shift) & 255); memory.store_usize(buckets + bucket * 8, memory.load_usize(buckets + bucket * 8) + 1); matched = matched + 1;
                }
            }
            remaining = remaining - request;
        }
        if wanted >= matched { spool.okay = false; return false; }
        bucket_index = 0;
        while bucket_index < 256 {
            usize count = memory.load_usize(buckets + bucket_index * 8); if wanted < count { break; }
            wanted = wanted - count; bucket_index = bucket_index + 1;
        }
        if bucket_index == 256 { spool.okay = false; return false; }
        prefix = prefix | (cast(u64, bucket_index) << shift); mask = mask | (cast(u64, 255) << shift); pass = pass + 1;
    }
    result = reinterpret(f64, prefix); return true;
}

usize sh39_latency_percentile(usize count, usize percent) {
    return count / 100 * percent + count % 100 * percent / 100;
}

unsafe bool sh39_latency_summary(ref Sh39LatencySpool spool, ref Sh39LatencySummary summary) {
    if !spool.open || !spool.okay || spool.count == 0 { return false; }
    f64 upper = 0.0; f64 lower = 0.0; f64 percentile95 = 0.0; f64 percentile99 = 0.0;
    if !sh39_latency_select(spool, spool.count / 2, upper) { return false; }
    f64 median = upper;
    if spool.count % 2 == 0 {
        if !sh39_latency_select(spool, spool.count / 2 - 1, lower) { return false; }
        median = (lower + upper) / 2.0;
    }
    if !sh39_latency_select(spool, sh39_latency_percentile(spool.count, 95), percentile95) || !sh39_latency_select(spool, sh39_latency_percentile(spool.count, 99), percentile99) { return false; }
    summary = Sh39LatencySummary{median = median, p95 = percentile95, p99 = percentile99, maximum = spool.maximum}; return true;
}
