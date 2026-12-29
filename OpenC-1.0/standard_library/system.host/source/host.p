import system.memory;
import system.process;
import system.task;
import system.text;

export struct Instant { u64 ticks; u64 frequency; }
export struct Hardware { u32 architecture; u32 logical_processors; u32 page_bytes; u32 allocation_granularity; }
export struct Resources { u64 working_set_bytes; u64 peak_working_set_bytes; u64 private_bytes; u64 peak_pagefile_bytes; }
export struct Measurement { i32 exit_code; u64 elapsed_nanoseconds; u64 sampled_peak_private_bytes; u64 peak_working_set_bytes; }

external(c, "QueryPerformanceCounter") unsafe i32 host_counter(ptr u64 value);
external(c, "QueryPerformanceFrequency") unsafe i32 host_frequency(ptr u64 value);
external(c, "GetNativeSystemInfo") unsafe void host_system_info(ptr byte value);
external(c, "K32GetProcessMemoryInfo") unsafe i32 host_memory_info(usize process, ptr byte value, u32 length);

export status monotonic(out Instant result) {
    u64 frequency = 0; u64 ticks = 0;
    unsafe { if host_frequency(&frequency) == 0 || host_counter(&ticks) == 0 || frequency == 0 || frequency > 1000000000 { return status{code = 3}; } }
    result = Instant{ticks = ticks, frequency = frequency}; return status{code = 0};
}

export status elapsed_nanoseconds(Instant start, Instant end, out u64 result) {
    if start.frequency == 0 || start.frequency > 1000000000 || start.frequency != end.frequency || end.ticks < start.ticks { return status{code = 2}; }
    u64 delta = end.ticks - start.ticks; u64 seconds = delta / start.frequency;
    if seconds > 18446744073 { return status{code = 2}; }
    u64 fraction = ((delta % start.frequency) * 1000000000) / start.frequency;
    u64 base = seconds * 1000000000;
    if fraction > ~cast(u64, 0) - base { return status{code = 2}; }
    result = base + fraction; return status{code = 0};
}

export status hardware(out Hardware result) {
    memory.Bytes data; status allocated = memory.allocate(48, out data); if !allocated.ok { return allocated; } scope memory.bytes_destroy(data); memory.clear(data);
    Hardware facts;
    unsafe {
        host_system_info(data.data);
        facts = Hardware{architecture = cast(u32, *reinterpret(ptr u16, data.data)),
            logical_processors = *reinterpret(ptr u32, data.data + 32), page_bytes = *reinterpret(ptr u32, data.data + 4),
            allocation_granularity = *reinterpret(ptr u32, data.data + 40)};
    }
    if facts.logical_processors == 0 || facts.page_bytes == 0 { return status{code = 3}; } result = facts; return status{code = 0};
}

export unsafe status process_resources(usize native_handle, out Resources result) {
    if native_handle == 0 { return status{code = 2}; }
    memory.Bytes data; status allocated = memory.allocate(80, out data); if !allocated.ok { return allocated; } scope memory.bytes_destroy(data); memory.clear(data);
    *reinterpret(ptr u32, data.data) = 80;
    if host_memory_info(native_handle, data.data, 80) == 0 { return status{code = 3}; }
    result = Resources{working_set_bytes = *reinterpret(ptr u64, data.data + 16), peak_working_set_bytes = *reinterpret(ptr u64, data.data + 8),
        private_bytes = *reinterpret(ptr u64, data.data + 72), peak_pagefile_bytes = *reinterpret(ptr u64, data.data + 64)};
    return status{code = 0};
}

export status current_resources(out Resources result) {
    if size_of(usize) != 8 { return status{code = 3}; }
    unsafe { status sampled = process_resources(~cast(usize, 0), out result); return sampled; }
}

export status measure(text program, const text[] arguments, text directory, u32 timeout_ms, usize output_limit,
    out Measurement result, out memory.Bytes output, out memory.Bytes errors) {
    if output_limit == 0 || output_limit > 4194304 { return status{code = 2}; }
    Instant started; status timed = monotonic(out started); if !timed.ok { return timed; }
    task.Task child; text[1] variables = {""}; text[] environment = variables[0..0];
    status launched = task.start(program, arguments, directory, environment, timeout_ms, output_limit, 268435456, out child);
    if !launched.ok { return launched; } scope task.close(child);
    status ended = task.end_input(child); if !ended.ok { return ended; }
    memory.Bytes stdout_buffer; status allocated = memory.allocate(output_limit, out stdout_buffer); if !allocated.ok { return allocated; }
    memory.Bytes stderr_buffer; status errors_allocated = memory.allocate(output_limit, out stderr_buffer);
    if !errors_allocated.ok { memory.bytes_destroy(stdout_buffer); return errors_allocated; }
    memory.Bytes chunk; status chunk_allocated = memory.allocate(65536, out chunk);
    if !chunk_allocated.ok { memory.bytes_destroy(stdout_buffer); memory.bytes_destroy(stderr_buffer); return chunk_allocated; } scope memory.bytes_destroy(chunk);
    usize stdout_used = 0; usize stderr_used = 0; u64 private_peak = 0; u64 working_peak = 0; i32 code = 0; status outcome = status{code = 0};
    while outcome.ok {
        task.ResourceSnapshot sample; status sampled = task.resource_snapshot(child, out sample);
        if !sampled.ok { outcome = sampled; }
        else { if sample.private_bytes > private_peak { private_peak = sample.private_bytes; } if sample.peak_working_set_bytes > working_peak { working_peak = sample.peak_working_set_bytes; } }
        if !outcome.ok { break; }
        task.State state; status polled = task.poll(child, 5, out state); if !polled.ok { outcome = polled; break; }
        usize count; status read_output = task.read_chunk(child, false, chunk, out count); if !read_output.ok { outcome = read_output; break; }
        if count <= output_limit - stdout_used { unsafe { if count != 0 { usize index = 0; while index < count { *(stdout_buffer.data + stdout_used + index) = *(chunk.data + index); index = index + 1; } } } stdout_used = stdout_used + count; }
        else { outcome = status{code = 5}; }
        if outcome.ok {
            usize diagnostic_count; status read_errors = task.read_chunk(child, true, chunk, out diagnostic_count); if !read_errors.ok { outcome = read_errors; break; }
            if diagnostic_count <= output_limit - stderr_used { unsafe { usize index = 0; while index < diagnostic_count { *(stderr_buffer.data + stderr_used + index) = *(chunk.data + index); index = index + 1; } } stderr_used = stderr_used + diagnostic_count; }
            else { outcome = status{code = 5}; }
        }
        if !outcome.ok { break; }
        if state.finished { code = state.exit_code; break; }
    }
    if !outcome.ok { memory.bytes_destroy(stdout_buffer); memory.bytes_destroy(stderr_buffer); return outcome; }
    Instant finished; status final_time = monotonic(out finished);
    if !final_time.ok { memory.bytes_destroy(stdout_buffer); memory.bytes_destroy(stderr_buffer); return final_time; }
    u64 elapsed; status duration = elapsed_nanoseconds(started, finished, out elapsed);
    if !duration.ok { memory.bytes_destroy(stdout_buffer); memory.bytes_destroy(stderr_buffer); return duration; }
    stdout_buffer.length = stdout_used; stderr_buffer.length = stderr_used; output = stdout_buffer; errors = stderr_buffer;
    result = Measurement{exit_code = code, elapsed_nanoseconds = elapsed, sampled_peak_private_bytes = private_peak, peak_working_set_bytes = working_peak}; return status{code = 0};
}
