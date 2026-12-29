import system.io;
import system.memory;
import system.process;
import system.text;

unsafe void lifetime_test_word(ref DBuffer bytes, usize value) {
    d_put_byte(bytes, cast(u8, value & 255)); d_put_byte(bytes, cast(u8, (value >> 8) & 255));
    d_put_byte(bytes, cast(u8, (value >> 16) & 255)); d_put_byte(bytes, cast(u8, (value >> 24) & 255));
}

unsafe void lifetime_test_frame(ref DBuffer bytes, usize kind, text payload) {
    d_put(bytes, "SH28"); lifetime_test_word(bytes, 1); lifetime_test_word(bytes, kind); lifetime_test_word(bytes, text.byte_length(payload)); d_put(bytes, payload);
}

unsafe void lifetime_test_done(ref DBuffer bytes, usize code) {
    d_put(bytes, "SH28"); lifetime_test_word(bytes, 1); lifetime_test_word(bytes, 5); lifetime_test_word(bytes, 4); lifetime_test_word(bytes, code);
}

unsafe void lifetime_test_checkpoints(ref DBuffer output, usize after) {
    d_put_byte(output, 91); usize index = 0;
    while index < 16 {
        if index != 0 { d_put_byte(output, 44); } d_put(output, "{\"cell\":"); d_put_usize(output, index);
        d_put(output, ",\"private_bytes\":"); usize current = 16777216; if index % 2 == 1 { current = after; } d_put_usize(output, current);
        d_put(output, ",\"peak_private_bytes\":16777216,\"working_set_bytes\":4096,\"peak_working_set_bytes\":8192,\"sampled_before_next_request\":true}"); index = index + 1;
    }
    d_put_byte(output, 93);
}

unsafe i32 main() {
    DBuffer bytes = d_buffer_create(1024); ptr byte owner = reinterpret(ptr byte, &bytes); scope d_buffer_destroy_owner(owner);
    text empty = "{\"done\":0,\"stdout\":\"\",\"stderr\":\"\",\"result\":null,\"diagnostic\":null}";
    usize cursor = 0; lifetime_test_done(bytes, 0);
    if !sh39_lifetime_worker_exchange(bytes, empty, cursor) || cursor != bytes.length { return 1; }
    cursor = 0; *(bytes.data + 4) = cast(byte, 2); if sh39_lifetime_worker_exchange(bytes, empty, cursor) { return 2; } *(bytes.data + 4) = cast(byte, 1);
    cursor = 0; bytes.length = bytes.length - 1; if sh39_lifetime_worker_exchange(bytes, empty, cursor) { return 3; } bytes.length = bytes.length + 1;
    cursor = 0; *(bytes.data + 8) = cast(byte, 7); if sh39_lifetime_worker_exchange(bytes, empty, cursor) { return 4; } *(bytes.data + 8) = cast(byte, 5);
    cursor = 0; *(bytes.data + 16) = cast(byte, 1); if sh39_lifetime_worker_exchange(bytes, empty, cursor) { return 5; } *(bytes.data + 16) = cast(byte, 0);
    bytes.length = 0; lifetime_test_frame(bytes, 2, "ab"); lifetime_test_frame(bytes, 2, "cd"); lifetime_test_frame(bytes, 6, "err"); lifetime_test_frame(bytes, 4, "42"); lifetime_test_done(bytes, 0);
    text effects = "{\"done\":0,\"stdout\":\"abcd\",\"stderr\":\"err\",\"result\":\"42\",\"diagnostic\":null}";
    cursor = 0; if !sh39_lifetime_worker_exchange(bytes, effects, cursor) || cursor != bytes.length { return 6; }
    cursor = 0; if sh39_lifetime_worker_exchange(bytes, empty, cursor) { return 7; }
    bytes.length = 0; lifetime_test_frame(bytes, 4, "42"); lifetime_test_frame(bytes, 4, "42"); lifetime_test_done(bytes, 0);
    cursor = 0; if sh39_lifetime_worker_exchange(bytes, effects, cursor) { return 8; }
    bytes.length = 0; lifetime_test_frame(bytes, 3, "error[SH28-RUNTIME]"); lifetime_test_done(bytes, 1);
    text fault = "{\"done\":1,\"stdout\":\"\",\"stderr\":\"\",\"result\":null,\"diagnostic\":\"SH28-RUNTIME\"}";
    cursor = 0; if !sh39_lifetime_worker_exchange(bytes, fault, cursor) { return 9; }
    bytes.length = 0; lifetime_test_frame(bytes, 3, "error[SH28-CHECK]"); lifetime_test_done(bytes, 1);
    cursor = 0; if sh39_lifetime_worker_exchange(bytes, fault, cursor) { return 10; }
    bytes.length = 0; lifetime_test_frame(bytes, 2, "xxxx"); lifetime_test_done(bytes, 0);
    text repeat = "{\"done\":0,\"stdout\":\"\",\"stdout_repeat\":{\"byte\":120,\"count\":4},\"stderr\":\"\",\"result\":null,\"diagnostic\":null}";
    cursor = 0; if !sh39_lifetime_worker_exchange(bytes, repeat, cursor) { return 11; }
    *(bytes.data + 16) = cast(byte, 121); cursor = 0; if sh39_lifetime_worker_exchange(bytes, repeat, cursor) { return 12; }
    bytes.length = 0; lifetime_test_done(bytes, 0); *(bytes.data + 15) = cast(byte, 1); cursor = 0;
    if sh39_lifetime_worker_exchange(bytes, empty, cursor) { return 13; }
    text request = "{\"request_count\":1,\"cells\":[{\"source\":\"42\"}]}";
    bytes.length = 0; usize count = 0; if !sh39_lifetime_worker_requests(request, bytes, count) || count != 1 || bytes.length != 18 { return 14; }
    usize payload = 0; if !sh39_lifetime_worker_word(bytes, 12, payload) || payload != 2 || *(bytes.data + 16) != cast(byte, 52) || *(bytes.data + 17) != cast(byte, 50) { return 15; }
    bytes.length = 0; if sh39_lifetime_worker_requests("{\"request_count\":2,\"cells\":[{\"source\":\"42\"}]}", bytes, count) { return 16; }
    bytes.length = 0; lifetime_test_done(bytes, 0); DBuffer errors = d_buffer_create(32); ptr byte errors_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(errors_owner);
    text response = "{\"completed_cells\":1,\"cells\":[{\"done\":0,\"stdout\":\"\",\"stderr\":\"\",\"result\":null,\"diagnostic\":null}]}";
    if !sh39_lifetime_worker_responses(bytes, errors, response, count) || count != 1 { return 17; }
    lifetime_test_done(bytes, 0); if sh39_lifetime_worker_responses(bytes, errors, response, count) { return 18; }
    bytes.length = 20; d_put(errors, "err"); if sh39_lifetime_worker_responses(bytes, errors, response, count) { return 19; }
    text checkpoint = "[{\"cell\":0,\"private_bytes\":4096,\"peak_private_bytes\":8192,\"working_set_bytes\":4096,\"peak_working_set_bytes\":8192,\"sampled_before_next_request\":true}]";
    if !sh39_lifetime_worker_checkpoints(response, checkpoint) { return 20; }
    if sh39_lifetime_worker_checkpoints(response, "[{\"cell\":0,\"private_bytes\":4096,\"peak_private_bytes\":8192,\"working_set_bytes\":4096,\"peak_working_set_bytes\":8192}]") { return 21; }
    text reset = "{\"completed_cells\":16,\"minimum_release_bytes\":12582912,\"reset_pairs\":[[0,1],[2,3],[4,5],[6,7],[8,9],[10,11],[12,13],[14,15]]}";
    DBuffer samples = d_buffer_create(4096); ptr byte samples_owner = reinterpret(ptr byte, &samples); scope d_buffer_destroy_owner(samples_owner);
    lifetime_test_checkpoints(samples, 4194304); if !sh39_lifetime_worker_checkpoints(reset, d_buffer_text(samples)) { return 22; }
    samples.length = 0; lifetime_test_checkpoints(samples, 4194305); if sh39_lifetime_worker_checkpoints(reset, d_buffer_text(samples)) { return 23; }
    if process.argument_count() == 1 {
        text path = sh39_library_join(process.argument(0), "tests/sh39/lifetime-gates/worker-resources/author.golden.json");
        DBuffer golden = sh39_library_read(path, 2097152); ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
        DBuffer requests = d_buffer_create(262144); ptr byte requests_owner = reinterpret(ptr byte, &requests); scope d_buffer_destroy_owner(requests_owner);
        text rows = sh39_library_raw(d_buffer_text(golden), "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize scenarios = 0; usize cells = 0;
        while !state.failed {
            text row = sh39_library_next(rows, state); if row == "" { break; } requests.length = 0;
            if !sh39_lifetime_worker_requests(row, requests, count) { return 24; } scenarios = scenarios + 1; cells = cells + count;
        }
        if !golden.ok || state.failed || scenarios != 9 || cells != 1425 { return 25; }
        io.println("worker request vectors PASS 9 scenarios / 1425 requests");
    }
    io.println("worker frame/checkpoint contracts PASS 23 positive/adversarial checks"); return 0;
}
