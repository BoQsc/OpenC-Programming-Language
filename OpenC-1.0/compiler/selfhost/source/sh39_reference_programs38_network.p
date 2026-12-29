import system.memory;
import system.process;
import system.text;

unsafe text sh39_programs38_cancel_name(text label) {
    usize identifier = 0;
    status queried = sh39_host_call("GetCurrentProcessId", null, 0, identifier);
    DBuffer name = d_buffer_create(192);
    if !queried.ok { name.ok = false; }
    d_put(name, "Local\\OpenC.SH39.programs."); d_put_usize(name, identifier);
    d_put_byte(name, 46); d_put_usize(name, process.monotonic_milliseconds());
    d_put_byte(name, 46); d_put(name, label);
    return d_buffer_text(name);
}

unsafe usize sh39_programs38_cancel_event(text name, bool signalled) {
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return 0; } scope memory.free(wide);
    usize initial = 0; if signalled { initial = 1; }
    usize[4] arguments = {0, 1, initial, sh28_address(wide)}; usize handle = 0;
    status created = sh39_host_call("CreateEventW", reinterpret(ptr byte, &arguments), 4, handle);
    if !created.ok { return 0; } return handle;
}

unsafe usize sh39_programs38_staged_bytes(text directory) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 0; }
    scope sh28_platform_library_close(kernel); usize first; usize close; usize query;
    status found = sh28_platform_symbol(kernel, "FindFirstFileW", out first); status closing = sh28_platform_symbol(kernel, "FindClose", out close);
    status queried = sh28_platform_symbol(kernel, "GetFileAttributesExW", out query);
    if !found.ok || !closing.ok || !queried.ok { return 0; }
    ptr byte wide = sh28_platform_utf16(sh39_library_join(directory, "*.openc-*"));
    ptr byte data = memory.alloc(592); if wide == null || data == null { memory.free(wide); memory.free(data); return 0; }
    scope memory.free(wide); scope memory.free(data);
    usize[2] arguments = {sh28_address(wide), sh28_address(data)};
    usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { return 0; }
    usize bytes = 0; DBuffer name = d_buffer_create(1041);
    bool regular = (sh28_read32(data, 0) & 1040) == 0 && sh39_wide_name(data, name);
    ptr byte selected = null;
    if regular { selected = sh28_platform_utf16(sh39_library_join(directory, d_buffer_text(name))); }
    if selected != null {
        usize[3] probe = {sh28_address(selected), 0, sh28_address(data)};
        if sh28_platform_call(query, reinterpret(ptr byte, &probe), 3) != 0 && sh28_read32(data, 28) == 0 { bytes = sh28_read32(data, 32); }
        memory.free(selected);
    }
    d_buffer_destroy(name);
    usize[1] release = {handle}; sh28_platform_call(close, reinterpret(ptr byte, &release), 1); return bytes;
}

unsafe bool sh39_programs38_cancel_case(ref Sh39Programs38Suite suite, ref Sh39NetworkApi api, bool ready, bool during, bool existing) {
    text name = "pre-cancel-new";
    if during { name = "during-cancel-new"; }
    if existing { name = "pre-cancel-existing"; if during { name = "during-cancel-existing"; } }
    text directory = sh39_programs38_case_directory(suite, 2, name);
    text destination = sh39_reference_path(directory, "cancelled 世界🙂.bin");
    text event_name = sh39_programs38_cancel_name(name);
    usize event_handle = sh39_programs38_cancel_event(event_name, !during); scope sh39_capture_close_handle(event_handle);
    usize port = 0; usize listener = ~cast(usize, 0);
    if ready { listener = sh39_network_listener(api, port); }
    bool prepared = ready && event_handle != 0 && listener != ~cast(usize, 0);
    if existing { prepared = sh39_gate_write(destination, "preserve destination") && prepared; }
    DBuffer arguments = d_buffer_create(32768);
    sh39_gate_arg(arguments, text.concat(sh39_network_base("http", port), "/payload")); sh39_gate_arg(arguments, destination);
    if existing { sh39_gate_arg(arguments, "--cancel-event"); sh39_gate_arg(arguments, event_name); sh39_gate_arg(arguments, "--allow-http"); }
    else { sh39_gate_arg(arguments, "--allow-http"); sh39_gate_arg(arguments, "--cancel-event"); sh39_gate_arg(arguments, event_name); }
    text command = sh39_programs38_command(suite, 2, d_buffer_text(arguments));
    Sh39Programs38Host host = sh39_programs38_host_create(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_programs38_host_close(host_owner);
    bool started = prepared && suite.prepared[2] && sh39_programs38_host_start(command, directory, 90000, false, host);
    usize peer = ~cast(usize, 0); usize requests = 0; usize staged = 0; bool sent = false; bool triggered = false;
    DBuffer request = d_buffer_create(65536); DBuffer body = d_buffer_create(32768);
    usize index = 0; while index < 32768 { d_put_byte(body, 97); index = index + 1; }
    usize began = process.monotonic_milliseconds(); bool okay = started;
    while okay && !sh39_network_child_finished(host.child) {
        if peer == ~cast(usize, 0) { peer = sh39_network_accept(api, listener); }
        if peer != ~cast(usize, 0) && !sent {
            usize count = sh39_network_receive(api, peer, request.data + request.length, request.capacity - request.length);
            if count == 4294967295 { okay = sh39_network_proc(api, 13, null, 0) == 10035; }
            else if count == 0 || count > request.capacity - request.length { okay = false; }
            else { request.length = request.length + count; }
            if native_contains(d_buffer_text(request), "\r\n\r\n") {
                requests = requests + 1;
                text header = "HTTP/1.1 200 OK\r\nContent-Length: 65536\r\nConnection: close\r\n\r\n";
                okay = during && sh39_network_send_all(api, peer, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &header))), text.byte_length(header), 5000) &&
                    sh39_network_send_all(api, peer, body.data, body.length, 5000);
                sent = okay;
            }
        }
        if during && sent && !triggered {
            staged = sh39_programs38_staged_bytes(directory);
            if staged > 0 {
                usize returned = 0; usize[1] signal = {event_handle};
                status signalled = sh39_host_call("SetEvent", reinterpret(ptr byte, &signal), 1, returned);
                triggered = signalled.ok && returned != 0; okay = okay && triggered;
                index = 0; while index < body.length { *(body.data + index) = cast(byte, 98); index = index + 1; }
                sh39_network_send_all(api, peer, body.data, body.length, 5000);
                sh39_network_socket_close(api, peer); peer = ~cast(usize, 0);
            }
        }
        okay = sh39_programs38_host_step(host) && okay;
        if process.monotonic_milliseconds() - began >= 30000 && during && !triggered { okay = false; }
        if okay { sh39_capture_sleep(1); }
    }
    usize pending = ~cast(usize, 0); if ready && listener != ~cast(usize, 0) { pending = sh39_network_accept(api, listener); }
    if pending != ~cast(usize, 0) { requests = requests + 1; sh39_network_socket_close(api, pending); }
    sh39_network_socket_close(api, peer); sh39_network_socket_close(api, listener);
    usize event_state = 0; usize[2] wait = {event_handle, 0}; status waited = sh39_host_call("WaitForSingleObject", reinterpret(ptr byte, &wait), 2, event_state);
    bool effect = sh39_links_attributes(destination) == 4294967295;
    if existing { effect = sh39_programs38_file_equal(destination, "preserve destination"); }
    bool cancellation = requests == 0; if during { cancellation = triggered && sent && staged > 0 && requests == 1; }
    bool proof = sh39_gate_row_begin(suite.gate, text.concat(sh39_programs38_id(2, name), ":cancellation-observation"), cancellation);
    d_put(suite.gate.rows, ",\"requests\":"); d_put_usize(suite.gate.rows, requests);
    d_put(suite.gate.rows, ",\"staged_bytes_before_cancellation\":"); d_put_usize(suite.gate.rows, staged); d_put(suite.gate.rows, "}");
    bool result = sh39_programs38_network_result(suite, 2, name, command, directory, host, 6, "", "Download failed (status 6)\n",
        okay && proof && cancellation && waited.ok && event_state == 0 && effect && sh39_programs38_no_stages(directory, "*.openc-*"));
    d_buffer_destroy(arguments); d_buffer_destroy(request); d_buffer_destroy(body); return result;
}

unsafe bool sh39_programs38_cancellations(ref Sh39Programs38Suite suite, ref Sh39NetworkApi api, bool ready) {
    bool complete = true; usize scenario = 0;
    while scenario < 4 { bool passed = sh39_programs38_cancel_case(suite, api, ready, scenario >= 2, scenario % 2 == 1); complete = passed && complete; scenario = scenario + 1; }
    DBuffer source = d_buffer_create(16384); DBuffer literal = d_buffer_create(16384);
    bool loaded = sh39_windows_backend_gate_literal(sh39_library_join(suite.gate.root, "compiler/selfhost/verify_sh38_programs.py"), "CANCEL_SIGNAL_CHECK = '''", literal);
    usize cursor = 0;
    while loaded && cursor < literal.length {
        u8 value = cast(u8, *(literal.data + cursor)); cursor = cursor + 1;
        if value == 92 {
            if cursor >= literal.length || *(literal.data + cursor) != cast(byte, 92) { loaded = false; }
            else { cursor = cursor + 1; }
        }
        d_put_byte(source, value);
    }
    d_buffer_destroy(literal);
    text invocation = ""; bool prepared = loaded && sh39_programs38_prepare(suite, "cancel-signal-public-contract-helper", d_buffer_text(source), suite.gate.script, invocation);
    text event_name = sh39_programs38_cancel_name("public"); usize event_handle = sh39_programs38_cancel_event(event_name, true); scope sh39_capture_close_handle(event_handle);
    usize port = 0; usize listener = ~cast(usize, 0); if ready { listener = sh39_network_listener(api, port); }
    text directory = sh39_programs38_case_directory(suite, 2, "cancel-signal-public-contract");
    DBuffer command = d_buffer_create(32768); d_put(command, invocation); sh39_gate_arg(command, event_name); sh39_gate_arg(command, text.concat(sh39_network_base("http", port), "/payload"));
    Sh39Programs38Host host = sh39_programs38_host_create(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_programs38_host_close(host_owner);
    bool started = prepared && event_handle != 0 && listener != ~cast(usize, 0) && sh39_programs38_host_start(d_buffer_text(command), directory, 90000, false, host);
    bool finished = started && sh39_programs38_wait(host); usize pending = ~cast(usize, 0);
    if ready && listener != ~cast(usize, 0) { pending = sh39_network_accept(api, listener); }
    bool untouched = pending == ~cast(usize, 0); sh39_network_socket_close(api, pending); sh39_network_socket_close(api, listener);
    usize returned = 0; usize[2] wait = {event_handle, 0}; status waited = sh39_host_call("WaitForSingleObject", reinterpret(ptr byte, &wait), 2, returned);
    bool public_case = sh39_programs38_network_result(suite, 2, "cancel-signal-public-contract", d_buffer_text(command), directory, host, 0,
        "cancel-signal-ok\n", "", finished && untouched && waited.ok && returned == 0);
    d_buffer_destroy(source); d_buffer_destroy(command); return public_case && complete;
}

unsafe bool sh39_programs38_network_result(ref Sh39Programs38Suite suite, usize program, text name, text command,
    text directory, ref Sh39Programs38Host host, i32 code, text output, text errors, bool effects) {
    text prefix = "SH38_DOWNLOADER:"; if program == 5 { prefix = "SH38_HTTP_SERVICE:"; }
    text id = text.concat(prefix, name);
    bool recorded = sh39_programs38_record(suite.gate, id, command, directory, host, code, false);
    return sh39_gate_case(suite.gate, id, recorded && effects && sh39_gate_text_equal(host.child.output, output) && sh39_gate_text_equal(host.child.errors, errors));
}

unsafe bool sh39_programs38_download_effects(text directory, text name) {
    text destination = sh39_library_join(directory, "download 世界🙂.bin");
    bool okay = sh39_programs38_no_stages(directory, "*.openc-*");
    if name == "payload" {
        DBuffer actual = sh39_gate_read(destination, 4096); DBuffer expected = d_buffer_create(1024); sh39_network_payload(expected);
        okay = sh39_gate_bytes_equal(actual, expected) && okay; d_buffer_destroy(actual); d_buffer_destroy(expected);
    } else if name == "no-overwrite" { okay = sh39_programs38_file_equal(destination, "preserve this file") && okay; }
    else { okay = sh39_links_attributes(destination) == 4294967295 && okay; }
    return okay;
}

unsafe bool sh39_programs38_download_case(ref Sh39Programs38Suite suite, text name, text target, i32 code,
    ref Sh39NetworkApi api, ref Sh39NetworkTls tls, bool ready) {
    text directory = sh39_programs38_case_directory(suite, 2, name);
    usize plain_port = 0; usize secure_port = 0; usize plain = ~cast(usize, 0); usize secure = ~cast(usize, 0);
    if ready { plain = sh39_network_listener(api, plain_port); secure = sh39_network_listener(api, secure_port); }
    bool okay = ready && plain != ~cast(usize, 0) && secure != ~cast(usize, 0);
    text scheme = "http"; usize port = plain_port; if name == "certificate-validation" { scheme = "https"; port = secure_port; }
    text url = text.concat(sh39_network_base(scheme, port), target);
    text destination = sh39_library_join(directory, "download 世界🙂.bin");
    if name == "no-overwrite" { okay = sh39_gate_write(destination, "preserve this file") && okay; }
    DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, url); sh39_gate_arg(arguments, destination);
    if name != "http-opt-in-required" && name != "certificate-validation" { sh39_gate_arg(arguments, "--allow-http"); }
    text command = sh39_programs38_command(suite, 2, d_buffer_text(arguments));
    Sh39Programs38Host host = sh39_programs38_host_create(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_programs38_host_close(host_owner);
    bool started = okay && arguments.ok && suite.prepared[2] && sh39_programs38_host_start(command, directory, 90000, false, host);
    bool waited = false; bool certificate_sent = false; okay = started;
    while okay && !sh39_network_child_finished(host.child) {
        okay = sh39_network_oracle_step(api, tls, plain, secure, 0, waited, certificate_sent) && sh39_programs38_host_step(host);
        if okay { sh39_capture_sleep(1); }
    }
    sh39_network_socket_close(api, plain); sh39_network_socket_close(api, secure);
    if name == "certificate-validation" { okay = certificate_sent && okay; }
    okay = sh39_programs38_download_effects(directory, name) && okay;
    DBuffer output = d_buffer_create(128); DBuffer errors = d_buffer_create(128);
    if code == 0 { DBuffer payload = d_buffer_create(1024); sh39_network_payload(payload); d_put(output, "Downloaded "); d_put_usize(output, payload.length); d_put(output, " bytes\n"); d_buffer_destroy(payload); }
    else { d_put(errors, "Download failed (status "); d_put_usize(errors, cast(usize, code)); d_put(errors, ")\n"); }
    bool passed = sh39_programs38_network_result(suite, 2, name, command, directory, host, code, d_buffer_text(output), d_buffer_text(errors), okay);
    d_buffer_destroy(output); d_buffer_destroy(errors); d_buffer_destroy(arguments); return passed;
}

unsafe bool sh39_programs38_cancel_usage(ref Sh39Programs38Suite suite) {
    text usage = "usage: downloader URL DESTINATION [--allow-http] [--cancel-event NAME]\n";
    text[6] names = {"missing-event-name", "empty-event-name", "duplicate-http", "duplicate-event", "missing-named-event", "oversize-event-name"};
    text absent_event = sh39_programs38_cancel_name("missing"); DBuffer oversized = d_buffer_create(256); usize cursor = 0;
    while cursor < 256 { d_put(oversized, "x"); cursor = cursor + 1; }
    bool all = true; usize index = 0;
    while index < 6 {
        text directory = sh39_programs38_case_directory(suite, 2, names[index]);
        DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, "not-a-url"); sh39_gate_arg(arguments, "must-not-exist.bin");
        if index == 2 { sh39_gate_arg(arguments, "--allow-http"); sh39_gate_arg(arguments, "--allow-http"); }
        else {
            sh39_gate_arg(arguments, "--cancel-event");
            if index == 1 { sh39_gate_arg(arguments, ""); }
            else if index == 3 { sh39_gate_arg(arguments, "first"); sh39_gate_arg(arguments, "--cancel-event"); sh39_gate_arg(arguments, "second"); }
            else if index == 4 { sh39_gate_arg(arguments, absent_event); }
            else if index == 5 { sh39_gate_arg(arguments, d_buffer_text(oversized)); }
        }
        i32 code = 2; text diagnostic = usage; if index >= 4 { diagnostic = "Could not open cancellation event\n"; } if index == 4 { code = 3; }
        bool ran = sh39_programs38_run(suite, 2, names[index], directory, d_buffer_text(arguments), "", "", code, false, "", diagnostic, 0);
        bool effect = sh39_programs38_effect(suite, 2, text.concat(names[index], ":file-absent"), sh39_links_attributes(sh39_library_join(directory, "must-not-exist.bin")) == 4294967295);
        all = ran && effect && all; d_buffer_destroy(arguments); index = index + 1;
    }
    d_buffer_destroy(oversized); return all;
}

unsafe bool sh39_programs38_service(ref Sh39Programs38Suite suite, ref Sh39NetworkApi api, bool ready) {
    text name = "http-health-head-malformed-shutdown"; text directory = sh39_programs38_case_directory(suite, 5, name);
    text command = sh39_programs38_command(suite, 5, " 0 32 5000");
    Sh39Programs38Host host = sh39_programs38_host_create(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_programs38_host_close(host_owner);
    usize port = 0; bool started = ready && suite.prepared[5] && sh39_programs38_host_start(command, directory, 90000, false, host) && sh39_network_server_ready(host.child, port);
    bool okay = started; text[3] requests = {"GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n", "HEAD /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n", "GET /missing HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n"};
    text[3] labels = {"GET-health", "HEAD-health", "GET-missing"}; usize index = 0;
    while index < 3 {
        usize socket = ~cast(usize, 0); if started { socket = sh39_network_server_connect(api, port); }
        usize status_code = 200; if index == 2 { status_code = 404; }
        bool exchanged = socket != ~cast(usize, 0) && sh39_network_server_exchange(api, host.child, socket, requests[index], index == 1, status_code, false);
        sh39_network_socket_close(api, socket);
        okay = sh39_gate_assert(suite.gate, text.concat("SH38_HTTP_SERVICE:http-health-head-malformed-shutdown:", labels[index]), exchanged) && okay; index = index + 1;
    }
    usize malformed = ~cast(usize, 0); if started { malformed = sh39_network_server_connect(api, port); }
    text invalid = "GET /health HTTP/1.1\r\n\r\n";
    bool rejected = malformed != ~cast(usize, 0) && sh39_network_send_all(api, malformed, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &invalid))), text.byte_length(invalid), 10000) && sh39_network_server_drain(api, host.child, malformed, 10000, true);
    sh39_network_socket_close(api, malformed); bool alive = started && sh39_programs38_host_step(host) && !host.child.observed;
    bool stopped = started && sh39_network_server_stop(api, host.child, port);
    DBuffer expected = d_buffer_create(64); d_put(expected, "PORT="); d_put_usize(expected, port); d_put(expected, "\n");
    bool live = sh39_programs38_network_result(suite, 5, name, command, directory, host, 0, d_buffer_text(expected), "", okay && rejected && alive && stopped);
    d_buffer_destroy(expected);
    directory = sh39_programs38_case_directory(suite, 5, "usage");
    bool usage = sh39_programs38_run(suite, 5, "usage", directory, " 0 32 1000 extra", "", "", 2, false, "", "usage: http-service [PORT [CONNECTIONS [TIMEOUT_MS]]]\n", 0);
    directory = sh39_programs38_case_directory(suite, 5, "invalid-port");
    bool invalid_port = sh39_programs38_run(suite, 5, "invalid-port", directory, " 65536", "", "", 2, false, "", "", 0);
    directory = sh39_programs38_case_directory(suite, 5, "invalid-capacity");
    bool invalid_capacity = sh39_programs38_run(suite, 5, "invalid-capacity", directory, " 0 0", "", "", 2, false, "", "", 0);
    return live && usage && invalid_port && invalid_capacity;
}

unsafe bool sh39_programs38_network(ref Sh39Programs38Suite suite) {
    Sh39NetworkApi api = sh39_network_api_create(); ptr byte api_owner = reinterpret(ptr byte, &api); scope sh39_network_api_close(api_owner);
    Sh39NetworkTls tls = sh39_network_tls_create(); ptr byte tls_owner = reinterpret(ptr byte, &tls); scope sh39_network_tls_close(tls_owner);
    bool api_ready = sh39_network_api_open(api);
    bool bound = sh39_gate_bind(suite.gate, "tests/sh39/network-gates/tls-fixture.json") && sh39_gate_bind(suite.gate, "standard_library/system.http/tests/certificate.pem") && sh39_gate_bind(suite.gate, "standard_library/system.http/tests/key.pem");
    bool tls_ready = bound && sh39_network_tls_open(suite.gate.root, "0fdfadc81dd457c1e80e87ef3969b85f036c36ded9d9e3dc0a15b7df8cb535ed", tls);
    text[6] names = {"payload", "http-opt-in-required", "redirect", "not-found", "certificate-validation", "no-overwrite"};
    text[6] targets = {"/payload", "/payload", "/redirect", "/missing", "/payload", "/payload"}; i32[6] codes = {0, 2, 8, 8, 7, 3};
    bool all = true; usize index = 0;
    while index < 6 { bool passed = sh39_programs38_download_case(suite, names[index], targets[index], codes[index], api, tls, api_ready && tls_ready); all = passed && all; index = index + 1; }
    text directory = sh39_programs38_case_directory(suite, 2, "usage");
    bool usage = sh39_programs38_run(suite, 2, "usage", directory, "", "", "", 2, false, "", "usage: downloader URL DESTINATION [--allow-http] [--cancel-event NAME]\n", 0);
    all = sh39_programs38_cancel_usage(suite) && usage && all;
    bool cancellations = sh39_programs38_cancellations(suite, api, api_ready);
    bool service = sh39_programs38_service(suite, api, api_ready);
    bool released = sh39_network_tls_release(tls); sh39_gate_assert(suite.gate, "SH38_DOWNLOADER:temporary-tls-key-deleted", released);
    return all && cancellations && service && released;
}
