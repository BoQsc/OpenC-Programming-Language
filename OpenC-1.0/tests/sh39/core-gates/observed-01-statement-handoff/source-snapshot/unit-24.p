import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39NetworkLoad {
    Sh39NetworkApi api; ptr byte states; ptr byte buffers; ptr byte descriptors; ptr byte samples;
    usize connections; usize opened; usize connected; usize sample_count; usize counter; usize frequency;
    usize started; usize deadline; usize disconnects; usize malformed; usize cancelled;
    usize malformed_socket; usize cancelled_socket; usize slow_started; bool slow_second;
    usize[4] slow; bool ready;
}

unsafe Sh39NetworkLoad sh39_network_load_create() {
    return Sh39NetworkLoad{api = sh39_network_api_create(), states = null, buffers = null, descriptors = null, samples = null, connections = 0, opened = 0, connected = 0,
        sample_count = 0, counter = 0, frequency = 0, started = 0, deadline = 0, disconnects = 0, malformed = 0, cancelled = 0,
        malformed_socket = ~cast(usize, 0), cancelled_socket = ~cast(usize, 0), slow_started = 0, slow_second = false, slow = {~cast(usize, 0), ~cast(usize, 0), ~cast(usize, 0), ~cast(usize, 0)}, ready = false};
}

unsafe void sh39_network_load_close(ptr byte owner) {
    ref Sh39NetworkLoad load = *reinterpret(ptr Sh39NetworkLoad, owner); usize index = 0;
    while index < load.opened { sh39_network_socket_close(load.api, memory.load_usize(load.states + index * 64)); index = index + 1; }
    index = 0; while index < 4 { sh39_network_socket_close(load.api, load.slow[index]); index = index + 1; }
    sh39_network_socket_close(load.api, load.malformed_socket); sh39_network_socket_close(load.api, load.cancelled_socket);
    memory.free(load.states); memory.free(load.buffers); memory.free(load.descriptors); memory.free(load.samples); sh39_network_api_close(reinterpret(ptr byte, &load.api));
}

unsafe usize sh39_network_load_ticks(ref Sh39NetworkLoad load) {
    usize ticks = 0; usize[1] arguments = {sh28_address(reinterpret(ptr byte, &ticks))};
    if sh28_platform_call(load.counter, reinterpret(ptr byte, &arguments), 1) == 0 { return 0; } return ticks;
}

unsafe bool sh39_network_load_open(usize port, usize count, ref Sh39NetworkLoad load) {
    if count < 2000 || count > 2040 || !sh39_network_api_open(load.api) { return false; } load.connections = count;
    load.states = memory.alloc(count * 64); load.buffers = memory.alloc(count * 4096); load.descriptors = memory.alloc(count * 16); load.samples = memory.alloc(16000000);
    if load.states == null || load.buffers == null || load.descriptors == null || load.samples == null { return false; } sh39_network_clear(load.states, count * 64);
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; } scope sh28_platform_library_close(kernel);
    usize counter; status counter_found = sh28_platform_symbol(kernel, "QueryPerformanceCounter", out counter); if !counter_found.ok { return false; } load.counter = counter;
    usize ticks; usize frequency; status timed = sh39_host_ticks(out ticks, out frequency); if !timed.ok { return false; } load.frequency = frequency;
    usize started = process.monotonic_milliseconds();
    while load.connected < count {
        while load.opened < count && load.opened < load.connected + 128 {
            usize socket = sh39_network_connect(load.api, port); if socket == ~cast(usize, 0) { return false; } memory.store_usize(load.states + load.opened * 64, socket); load.opened = load.opened + 1;
        }
        usize index = 0; while index < load.opened { ptr byte descriptor = load.descriptors + index * 16; sh39_network_clear(descriptor, 16); memory.store_usize(descriptor, memory.load_usize(load.states + index * 64)); *(descriptor + 8) = cast(byte, 16); index = index + 1; }
        usize[3] arguments = {sh28_address(load.descriptors), load.opened, 5}; usize polled = sh39_network_proc(load.api, 10, reinterpret(ptr byte, &arguments), 3); if (polled & 4294967295) == 4294967295 { return false; }
        index = 0; while index < load.opened { ptr byte state = load.states + index * 64; usize events = sh39_host_number(load.descriptors + index * 16, 10, 2);
            if memory.load_usize(state + 8) == 0 && events != 0 { if (events & 7) != 0 || !sh39_network_connected(load.api, memory.load_usize(state)) { return false; } memory.store_usize(state + 8, 1); load.connected = load.connected + 1; } index = index + 1; }
        if process.monotonic_milliseconds() - started > 30000 { return false; }
    } load.ready = true; return true;
}

unsafe usize sh39_network_response_size(ptr byte data, usize length, bool head) {
    usize boundary = length; usize index = 0; while index + 3 < length { if *(data + index) == cast(byte, 13) && *(data + index + 1) == cast(byte, 10) && *(data + index + 2) == cast(byte, 13) && *(data + index + 3) == cast(byte, 10) { boundary = index; break; } index = index + 1; }
    if boundary == length { return 0; } text header = text.from_utf8(data, boundary + 4);
    if !cli_has_prefix(header, "HTTP/1.1 200 ") || !native_contains(header, "\r\nContent-Length: 12\r\n") { return ~cast(usize, 0); }
    usize end = boundary + 4; if !head { end = end + 12; } if length < end { return 0; }
    if length != end || (!head && text.from_utf8(data + boundary + 4, 12) != "OpenC SH-38\n") { return ~cast(usize, 0); } return end;
}

unsafe bool sh39_network_load_pump(ref Sh39NetworkLoad load, usize now) {
    text request = "GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n"; usize request_length = text.byte_length(request); ptr byte request_data = sh28_pointer(memory.load_usize(reinterpret(ptr byte, &request)));
    usize index = 0;
    while index < load.connections {
        ptr byte state = load.states + index * 64; usize phase = memory.load_usize(state + 8);
        if phase == 1 && now < load.deadline && now >= memory.load_usize(state + 40) { memory.store_usize(state + 8, 2); memory.store_usize(state + 16, 0); memory.store_usize(state + 24, 0); usize ticks = sh39_network_load_ticks(load); if ticks == 0 { return false; } memory.store_usize(state + 32, ticks); phase = 2; }
        ptr byte descriptor = load.descriptors + index * 16; sh39_network_clear(descriptor, 16); memory.store_usize(descriptor, memory.load_usize(state));
        if phase == 2 { *(descriptor + 8) = cast(byte, 16); } else if phase == 3 { *(descriptor + 9) = cast(byte, 1); } index = index + 1;
    }
    usize[3] arguments = {sh28_address(load.descriptors), load.connections, 1}; usize polled = sh39_network_proc(load.api, 10, reinterpret(ptr byte, &arguments), 3); if (polled & 4294967295) == 4294967295 { return false; }
    index = 0;
    while index < load.connections {
        ptr byte state = load.states + index * 64; usize phase = memory.load_usize(state + 8); usize events = sh39_host_number(load.descriptors + index * 16, 10, 2); usize socket = memory.load_usize(state);
        if (events & 7) != 0 { return false; }
        if phase == 2 && events != 0 {
            usize offset = memory.load_usize(state + 16); usize sent = sh39_network_send(load.api, socket, request_data + offset, request_length - offset);
            if sent == 4294967295 { if sh39_network_proc(load.api, 13, null, 0) != 10035 { return false; } }
            else { if sent == 0 || sent > request_length - offset { return false; } offset = offset + sent; memory.store_usize(state + 16, offset); if offset == request_length { memory.store_usize(state + 8, 3); } }
        } else if phase == 3 && events != 0 {
            usize used = memory.load_usize(state + 24); if used >= 4096 { return false; } usize received = sh39_network_receive(load.api, socket, load.buffers + index * 4096 + used, 4096 - used);
            if received == 4294967295 { if sh39_network_proc(load.api, 13, null, 0) != 10035 { return false; } }
            else { if received == 0 || received > 4096 - used { return false; } used = used + received; memory.store_usize(state + 24, used); usize complete = sh39_network_response_size(load.buffers + index * 4096, used, false);
                if complete == ~cast(usize, 0) { return false; }
                if complete != 0 { usize ticks = sh39_network_load_ticks(load); usize began = memory.load_usize(state + 32); if ticks < began || load.sample_count >= 4000000 { return false; }
                    usize micros = ((ticks - began) * 1000000 + load.frequency - 1) / load.frequency; if micros > 10000000 { return false; } sh28_u32(load.samples, load.sample_count * 4, micros); load.sample_count = load.sample_count + 1;
                    memory.store_usize(state + 48, memory.load_usize(state + 48) + 1); memory.store_usize(state + 8, 1); memory.store_usize(state + 40, now + 20);
                }
            }
        }
        if (phase == 2 || phase == 3) && sh39_network_load_ticks(load) - memory.load_usize(state + 32) > load.frequency * 10 { return false; } index = index + 1;
    } return true;
}

unsafe usize sh39_network_adversary_connect(ref Sh39NetworkLoad load, usize port) {
    usize socket = sh39_network_connect(load.api, port); if socket == ~cast(usize, 0) { return socket; }
    if sh39_network_poll_one(load.api, socket, 16, 1000) == 0 || !sh39_network_connected(load.api, socket) { sh39_network_socket_close(load.api, socket); return ~cast(usize, 0); } return socket;
}

unsafe bool sh39_network_load_adversary(ref Sh39NetworkLoad load, usize port, usize now) {
    if load.slow_started == 0 {
        usize index = 0; text partial = "GET /health HTTP/1.1\r\nHost:"; ptr byte partial_data = sh28_pointer(memory.load_usize(reinterpret(ptr byte, &partial)));
        while index < 32 { usize socket = sh39_network_adversary_connect(load, port); if socket == ~cast(usize, 0) { return false; } bool sent = sh39_network_send_all(load.api, socket, partial_data, text.byte_length(partial), 1000); sh39_network_socket_close(load.api, socket); if !sent { return false; } load.disconnects = load.disconnects + 1; index = index + 1; }
        load.malformed_socket = sh39_network_adversary_connect(load, port); load.cancelled_socket = sh39_network_adversary_connect(load, port); if load.malformed_socket == ~cast(usize, 0) || load.cancelled_socket == ~cast(usize, 0) { return false; }
        text malformed = "GET / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: chunked\r\n\r\n"; text cancelled = "GET /cancel HTTP/1.1\r\nHost: localhost\r\n\r\n";
        if !sh39_network_send_all(load.api, load.malformed_socket, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &malformed))), text.byte_length(malformed), 1000) || !sh39_network_send_all(load.api, load.cancelled_socket, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &cancelled))), text.byte_length(cancelled), 1000) { return false; }
        text request = "GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n"; index = 0;
        while index < 4 { load.slow[index] = sh39_network_adversary_connect(load, port); if load.slow[index] == ~cast(usize, 0) { return false; } usize receive_size = 1024;
            usize[5] arguments = {load.slow[index], 65535, 4098, sh28_address(reinterpret(ptr byte, &receive_size)), 4}; if sh39_network_proc(load.api, 11, reinterpret(ptr byte, &arguments), 5) != 0 { return false; }
            if !sh39_network_send_all(load.api, load.slow[index], sh28_pointer(memory.load_usize(reinterpret(ptr byte, &request))), text.byte_length(request), 1000) { return false; } index = index + 1; }
        load.slow_started = now;
    }
    ptr byte scratch = memory.alloc(32); if scratch == null { return false; } scope memory.free(scratch);
    if load.malformed == 0 { usize received = sh39_network_receive(load.api, load.malformed_socket, scratch, 32); if received == 0 { load.malformed = 1; }
        else if received != 4294967295 { return false; } else { usize error = sh39_network_proc(load.api, 13, null, 0); if error == 10054 || error == 10053 { load.malformed = 1; } else if error != 10035 { return false; } } }
    if load.cancelled == 0 { usize received = sh39_network_receive(load.api, load.cancelled_socket, scratch, 32); if received == 0 { load.cancelled = 1; }
        else if received != 4294967295 { return false; } else { usize error = sh39_network_proc(load.api, 13, null, 0); if error == 10054 || error == 10053 { load.cancelled = 1; } else if error != 10035 { return false; } } }
    if now - load.slow_started > 5000 && (load.malformed == 0 || load.cancelled == 0) { return false; }
    if !load.slow_second && now - load.slow_started >= 200 { text request = "GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n"; usize index = 0;
        while index < 4 { if !sh39_network_send_all(load.api, load.slow[index], sh28_pointer(memory.load_usize(reinterpret(ptr byte, &request))), text.byte_length(request), 1000) { return false; } index = index + 1; } load.slow_second = true;
    } return true;
}

unsafe usize sh39_network_latency_select(ptr byte samples, usize count, usize wanted) {
    usize first = 0; usize end = count;
    while end - first > 1 { usize pivot = sh39_host_number(samples, (first + (end - first) / 2) * 4, 4); usize low = first; usize current = first; usize high = end;
        while current < high { usize value = sh39_host_number(samples, current * 4, 4); if value < pivot { usize other = sh39_host_number(samples, low * 4, 4); sh28_u32(samples, current * 4, other); sh28_u32(samples, low * 4, value); low = low + 1; current = current + 1; }
            else if value > pivot { high = high - 1; usize other = sh39_host_number(samples, high * 4, 4); sh28_u32(samples, current * 4, other); sh28_u32(samples, high * 4, value); } else { current = current + 1; } }
        if wanted < low { end = low; } else if wanted >= high { first = high; } else { return pivot; }
    } return sh39_host_number(samples, first * 4, 4);
}

unsafe void sh39_network_milliseconds(ref DBuffer report, usize micros) { d_put_usize(report, micros / 1000); d_put_byte(report, 46); usize fraction = micros % 1000; d_put_byte(report, cast(u8, 48 + fraction / 100)); d_put_byte(report, cast(u8, 48 + (fraction / 10) % 10)); d_put_byte(report, cast(u8, 48 + fraction % 10)); }

unsafe void sh39_network_median_milliseconds(ref DBuffer report, usize twice_micros) {
    d_put_usize(report, twice_micros / 2000); d_put_byte(report, 46); usize fraction = (twice_micros % 2000) * 5;
    d_put_byte(report, cast(u8, 48 + fraction / 1000)); d_put_byte(report, cast(u8, 48 + (fraction / 100) % 10)); d_put_byte(report, cast(u8, 48 + (fraction / 10) % 10)); d_put_byte(report, cast(u8, 48 + fraction % 10));
}

unsafe bool sh39_network_load_core(usize port, text profile_path, text output, ref DBuffer report) {
    DBuffer profile = sh39_library_read(profile_path, 131072); ptr byte profile_owner = reinterpret(ptr byte, &profile); scope d_buffer_destroy_owner(profile_owner); text spec = d_buffer_text(profile);
    DBuffer hardware = d_buffer_create(4096); bool observed = sh39_network_hardware(hardware); bool valid = profile.ok && sh39_network_profile_valid(spec) && observed && sh39_library_raw(spec, "hardware") == d_buffer_text(hardware); d_buffer_destroy(hardware);
    if !valid { return false; } usize connections = sh39_json_integer(spec, "minimum_simultaneous_connections"); usize duration = sh39_json_integer(spec, "minimum_duration_seconds") * 1000;
    Sh39NetworkLoad load = sh39_network_load_create(); ptr byte load_owner = reinterpret(ptr byte, &load); scope sh39_network_load_close(load_owner);
    bool okay = sh39_network_load_open(port, connections, load); load.started = process.monotonic_milliseconds(); load.deadline = load.started + duration; usize minimum = ~cast(usize, 0);
    while okay { usize now = process.monotonic_milliseconds(); okay = sh39_network_load_pump(load, now); if now - load.started >= 200 { okay = sh39_network_load_adversary(load, port, now) && okay; }
        bool pending = false; usize index = 0; while index < connections { if memory.load_usize(load.states + index * 64 + 8) != 1 { pending = true; } index = index + 1; }
        if now >= load.deadline && !pending { break; } if now > load.deadline + 10000 { okay = false; }
    }
    usize elapsed = process.monotonic_milliseconds() - load.started; usize summary_index = 0; while summary_index < load.opened { usize count = memory.load_usize(load.states + summary_index * 64 + 48); if count < minimum { minimum = count; } summary_index = summary_index + 1; }
    usize median = 0; usize percentile95 = 0; usize percentile99 = 0; usize maximum = 0; DBuffer digest = d_buffer_create(65); text samples_path = sh39_library_join(output, "load-latencies.u32le");
    if load.sample_count != 0 { status written = file.write_bytes(samples_path, load.samples, load.sample_count * 4); okay = written.ok && cli_workflow_sha256(samples_path, digest) && okay;
        summary_index = 0; while summary_index < load.sample_count { usize sample = sh39_host_number(load.samples, summary_index * 4, 4); if sample > maximum { maximum = sample; } summary_index = summary_index + 1; }
        median = sh39_network_latency_select(load.samples, load.sample_count, load.sample_count / 2) * 2; if load.sample_count % 2 == 0 { median = median / 2 + sh39_network_latency_select(load.samples, load.sample_count, load.sample_count / 2 - 1); } percentile95 = sh39_network_latency_select(load.samples, load.sample_count, (load.sample_count * 95) / 100); percentile99 = sh39_network_latency_select(load.samples, load.sample_count, (load.sample_count * 99) / 100);
    }
    okay = load.ready && elapsed >= duration && load.connected == connections && minimum >= 10 && load.sample_count >= sh39_json_integer(spec, "minimum_completed_requests") && percentile95 <= 1000000 && percentile99 <= sh39_json_integer(spec, "maximum_p99_latency_ms") * 1000 && load.disconnects == 32 && load.malformed == 1 && load.cancelled == 1 && load.slow_second && okay;
    d_put(report, "{\"implementation_language\":\"OpenC\",\"foreign_driver_invoked\":false,\"simultaneous_connections\":"); d_put_usize(report, load.connected); d_put(report, ",\"completed_requests\":"); d_put_usize(report, load.sample_count);
    d_put(report, ",\"minimum_requests_per_connection\":"); d_put_usize(report, minimum); d_put(report, ",\"duration_ms\":"); d_put_usize(report, elapsed); d_put(report, ",\"median_ms\":"); sh39_network_median_milliseconds(report, median); d_put(report, ",\"p95_ms\":"); sh39_network_milliseconds(report, percentile95);
    d_put(report, ",\"p99_latency_ms\":"); sh39_network_milliseconds(report, percentile99); d_put(report, ",\"max_ms\":"); sh39_network_milliseconds(report, maximum); d_put(report, ",\"latency_samples\":{\"path\":"); sh39_library_json(report, samples_path); d_put(report, ",\"encoding\":\"u32le microseconds, QPC rounded upward\",\"sha256\":"); sh39_library_json(report, d_buffer_text(digest)); d_buffer_destroy(digest);
    d_put(report, "},\"scenarios\":{\"active-traffic\":"); sh39_put_status(report, load.ready && minimum >= 10 && load.sample_count >= 20000); d_put(report, ",\"slow-readers\":"); sh39_put_status(report, load.slow_second); d_put(report, ",\"disconnects\":"); sh39_put_status(report, load.disconnects == 32); d_put(report, ",\"malformed-input\":"); sh39_put_status(report, load.malformed == 1); d_put(report, ",\"cancellation\":"); sh39_put_status(report, load.cancelled == 1);
    d_put(report, "},\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); return okay && report.ok;
}

unsafe i32 sh39_network_actor() {
    if process.argument_count() != 6 || process.argument(2) != "load" { return 64; } usize port = native_parse_usize(process.argument(3)); if port == 0 || port > 65535 { return 64; }
    DBuffer report = d_buffer_create(1048576); ptr byte owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(owner);
    DBuffer profile = sh39_library_read(process.argument(4), 131072); ptr byte profile_owner = reinterpret(ptr byte, &profile); scope d_buffer_destroy_owner(profile_owner);
    text spec = d_buffer_text(profile); if !profile.ok || text.byte_length(sh39_library_field(spec, "source_fingerprint")) != 64 || !sh39_library_hash(sh39_library_field(spec, "source_freeze"), sh39_library_field(spec, "source_fingerprint")) || !sh39_frozen_matches(process.current_directory(), sh39_library_field(spec, "source_freeze")) { io.error("native load requires current complete source freeze\n"); return 1; }
    bool good = sh39_network_load_core(port, process.argument(4), process.argument(5), report); if report.length == 0 { d_put(report, "{\"status\":\"FAIL\",\"error\":\"native load profile or hardware binding rejected\"}"); }
    io.print(d_buffer_text(report)); if good { return 0; } return 1;
}
