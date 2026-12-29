import system.memory;
import system.text;

unsafe bool sh39_lifetime_worker_word(ref DBuffer bytes, usize offset, ref usize result) {
    if offset > bytes.length || bytes.length - offset < 4 { return false; }
    result = cast(usize, *(bytes.data + offset)) | (cast(usize, *(bytes.data + offset + 1)) << 8) |
        (cast(usize, *(bytes.data + offset + 2)) << 16) | (cast(usize, *(bytes.data + offset + 3)) << 24); return true;
}

unsafe void sh39_lifetime_worker_put_word(ref DBuffer bytes, usize value) {
    d_put_byte(bytes, cast(u8, value & 255)); d_put_byte(bytes, cast(u8, (value >> 8) & 255));
    d_put_byte(bytes, cast(u8, (value >> 16) & 255)); d_put_byte(bytes, cast(u8, (value >> 24) & 255));
}

unsafe bool sh39_lifetime_worker_requests(text row, ref DBuffer bytes, ref usize count) {
    text cells = sh39_library_raw(row, "cells"); JsonState state = JsonState{cursor = 0, failed = false}; count = 0;
    while !state.failed {
        text cell = sh39_library_next(cells, state); if cell == "" { break; } text source = sh39_library_field(cell, "source"); usize length = text.byte_length(source);
        if length > 65536 { return false; } d_put(bytes, "SH28"); sh39_lifetime_worker_put_word(bytes, 1);
        sh39_lifetime_worker_put_word(bytes, 1); sh39_lifetime_worker_put_word(bytes, length); d_put(bytes, source); count = count + 1;
        if !bytes.ok || count > 1104 { return false; }
    }
    return !state.failed && bytes.ok && count == sh39_json_integer(row, "request_count");
}

unsafe bool sh39_lifetime_worker_stream(ref DBuffer bytes, text cell, text channel) {
    text repeat = sh39_library_raw(cell, text.concat(channel, "_repeat"));
    if repeat == "" {
        DBuffer expected = d_buffer_create(1048577); d_put(expected, sh39_library_field(cell, channel));
        bool okay = expected.ok && sh39_library_same(bytes, expected); d_buffer_destroy(expected); return okay;
    }
    usize count = sh39_json_integer(repeat, "count"); usize value = sh39_json_integer(repeat, "byte");
    if count > 1048576 || value > 255 || bytes.length != count { return false; } usize cursor = 0;
    while cursor < count { if cast(usize, *(bytes.data + cursor)) != value { return false; } cursor = cursor + 1; } return true;
}

unsafe bool sh39_lifetime_worker_exchange(ref DBuffer bytes, text cell, ref usize cursor) {
    if !bytes.ok || bytes.length > 4194304 { return false; }
    DBuffer output = d_buffer_create(1048577); ptr byte output_owner = reinterpret(ptr byte, &output); scope d_buffer_destroy_owner(output_owner);
    DBuffer errors = d_buffer_create(1048577); ptr byte errors_owner = reinterpret(ptr byte, &errors); scope d_buffer_destroy_owner(errors_owner);
    DBuffer diagnostic = d_buffer_create(4194305); ptr byte diagnostic_owner = reinterpret(ptr byte, &diagnostic); scope d_buffer_destroy_owner(diagnostic_owner);
    usize results = 0; bool result_match = true; bool done = false; bool okay = bytes.ok;
    while okay && !done {
        if cursor > bytes.length || bytes.length - cursor < 16 { return false; }
        if *(bytes.data + cursor) != cast(byte, 83) || *(bytes.data + cursor + 1) != cast(byte, 72) ||
            *(bytes.data + cursor + 2) != cast(byte, 50) || *(bytes.data + cursor + 3) != cast(byte, 56) { return false; }
        usize version = 0; usize kind = 0; usize length = 0;
        if !sh39_lifetime_worker_word(bytes, cursor + 4, version) || !sh39_lifetime_worker_word(bytes, cursor + 8, kind) ||
            !sh39_lifetime_worker_word(bytes, cursor + 12, length) { return false; }
        cursor = cursor + 16;
        if version != 1 || kind < 2 || kind > 6 || length > 1048576 || length > bytes.length - cursor { return false; }
        if kind == 2 { d_put_raw(output, bytes.data + cursor, length); }
        if kind == 6 { d_put_raw(errors, bytes.data + cursor, length); }
        if kind == 3 { d_put_raw(diagnostic, bytes.data + cursor, length); }
        if kind == 4 {
            DBuffer actual = DBuffer{data = bytes.data + cursor, length = length, capacity = length, ok = true};
            DBuffer expected = d_buffer_create(1048577); d_put(expected, sh39_library_field(cell, "result"));
            result_match = expected.ok && sh39_library_same(actual, expected) && result_match; d_buffer_destroy(expected); results = results + 1;
        }
        if kind == 5 {
            usize code = 0; if length != 4 || !sh39_lifetime_worker_word(bytes, cursor, code) || code != sh39_json_integer(cell, "done") { return false; } done = true;
        }
        cursor = cursor + length; okay = output.ok && errors.ok && diagnostic.ok;
    }
    usize wanted_results = 1; if sh39_library_raw(cell, "result") == "null" { wanted_results = 0; }
    text wanted_diagnostic = sh39_library_field(cell, "diagnostic"); bool diagnostic_match = false;
    if sh39_library_raw(cell, "diagnostic") == "null" { diagnostic_match = diagnostic.length == 0; }
    else { diagnostic_match = wanted_diagnostic != "" && native_contains(d_buffer_text(diagnostic), wanted_diagnostic); }
    return okay && done && results == wanted_results && result_match && diagnostic_match &&
        sh39_lifetime_worker_stream(output, cell, "stdout") && sh39_lifetime_worker_stream(errors, cell, "stderr");
}

unsafe bool sh39_lifetime_worker_responses(ref DBuffer bytes, ref DBuffer errors, text row, ref usize completed) {
    completed = 0; if !errors.ok || errors.length != 0 { return false; }
    text cells = sh39_library_raw(row, "cells"); JsonState state = JsonState{cursor = 0, failed = false}; usize cursor = 0;
    usize required = sh39_json_integer(row, "completed_cells");
    while !state.failed && completed < required {
        text cell = sh39_library_next(cells, state); if cell == "" { break; }
        if !sh39_lifetime_worker_exchange(bytes, cell, cursor) { return false; } completed = completed + 1;
    }
    return !state.failed && completed == required && cursor == bytes.length;
}

unsafe bool sh39_lifetime_worker_checkpoints(text row, text checkpoints) {
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; bool okay = true;
    while !state.failed {
        text checkpoint = sh39_library_next(checkpoints, state); if checkpoint == "" { break; }
        usize current_private = sh39_json_integer(checkpoint, "private_bytes"); usize peak_private = sh39_json_integer(checkpoint, "peak_private_bytes");
        usize working = sh39_json_integer(checkpoint, "working_set_bytes"); usize peak_working = sh39_json_integer(checkpoint, "peak_working_set_bytes");
        if sh39_json_integer(checkpoint, "cell") != count || peak_private < current_private || peak_working < working ||
            sh39_library_raw(checkpoint, "sampled_before_next_request") != "true" { okay = false; }
        count = count + 1; if count > 1104 { return false; }
    }
    if state.failed || count != sh39_json_integer(row, "completed_cells") { return false; }
    text pairs = sh39_library_raw(row, "reset_pairs"); if pairs == "" { return okay; }
    JsonState pairs_state = JsonState{cursor = 0, failed = false}; usize pair_count = 0;
    while !pairs_state.failed {
        text pair = sh39_library_next(pairs, pairs_state); if pair == "" { break; }
        JsonState pair_state = JsonState{cursor = 0, failed = false};
        text before_raw = sh39_library_next(pair, pair_state); text after_raw = sh39_library_next(pair, pair_state); text extra = sh39_library_next(pair, pair_state);
        usize before = native_parse_usize(before_raw); usize after = native_parse_usize(after_raw);
        if pair_state.failed || before_raw == "" || after_raw == "" || extra != "" || before >= after || after >= count { return false; }
        JsonState samples_state = JsonState{cursor = 0, failed = false}; usize index = 0; usize before_private = 0; usize after_private = 0;
        while !samples_state.failed {
            text sample = sh39_library_next(checkpoints, samples_state); if sample == "" { break; }
            if index == before { before_private = sh39_json_integer(sample, "private_bytes"); }
            if index == after { after_private = sh39_json_integer(sample, "private_bytes"); } index = index + 1;
        }
        usize minimum = sh39_json_integer(row, "minimum_release_bytes");
        if samples_state.failed || minimum != 12582912 || before_private < after_private || before_private - after_private < minimum { okay = false; }
        pair_count = pair_count + 1;
    }
    return okay && !pairs_state.failed && pair_count == 8;
}

