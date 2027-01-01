import system.memory;
import system.process;
import system.text;

unsafe bool sh39_network_project(text root, text directory) {
    DBuffer registration = sh39_library_read(sh39_library_join(root, "standard_library/openc.project.json"), 131072); text modules = sh39_library_raw(d_buffer_text(registration), "modules");
    DBuffer project = d_buffer_create(32768); ptr byte owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(owner);
    d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text names = "io\0memory\0process\0text\0file\0path\0http\0net\0"; usize index = 0; bool okay = registration.ok;
    while index < 8 { text module = text.concat("system.", sh39_ci_table_value(names, index)); text list = sh39_library_raw(modules, module); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        d_put_byte(project, 44); sh39_library_json(project, module); d_put(project, ":[");
        while !state.failed { text raw = sh39_library_next(list, state); if raw == "" { break; } if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, text.concat("@openc/standard_library/", sh39_library_decode(raw))); count = count + 1; }
        d_put_byte(project, 93); if state.failed || count == 0 { okay = false; } index = index + 1;
    } d_put(project, "}}"); d_buffer_destroy(registration); return sh39_library_write(sh39_library_join(directory, "openc.project.json"), project) && okay;
}

unsafe bool sh39_network_prepare(text compiler, text root, text directory, text filename, text digest, bool script, ref DBuffer report) {
    bool okay = sh39_library_mkdir(directory) && sh39_library_hash(filename, digest); DBuffer source = sh39_library_read(filename, 131072); DBuffer generated = d_buffer_create(131136);
    d_put_raw(generated, source.data, source.length); okay = source.ok && sh39_library_write(sh39_library_join(directory, "main.p"), generated) && sh39_network_project(root, directory) && okay; d_buffer_destroy(source);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " check"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json")));
    Sh39Capture checked = sh39_capture_create(1048576); ptr byte checked_owner = reinterpret(ptr byte, &checked); scope sh39_capture_destroy_owner(checked_owner);
    d_put(report, "\"check\":"); bool ran = false;
    if okay && command.ok { ran = sh39_compiler_observation_run(compiler, sh39_library_join(directory, "openc.project.json"), d_buffer_text(command), root, checked, report); }
    else { d_put(report, "null"); }
    d_buffer_destroy(command);
    okay = ran && sh39_library_capture_ok(checked, 268435456, 1048576) && checked.exit_code == 0 && okay;
    if script { d_put(generated, "\nprocess.exit(main());\n"); okay = sh39_library_write(sh39_library_join(directory, "main.p"), generated) && okay; }
    else { d_put(report, ",\"build\":{"); if okay { okay = sh39_library_build(compiler, root, directory, false, report); } d_put_byte(report, 125); }
    d_buffer_destroy(generated); return okay && sh39_library_hash(filename, digest);
}

unsafe void sh39_network_command(text compiler, text directory, bool script, ref DBuffer command) {
    if script { sh39_host_quote(command, compiler); d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "main.p")); d_put(command, " --"); }
    else { sh39_host_quote(command, sh39_library_join(directory, "program.exe")); }
}

unsafe text sh39_network_base(text scheme, usize port) {
    DBuffer base = d_buffer_create(128); d_put(base, scheme); d_put(base, "://127.0.0.1:"); d_put_usize(base, port); text result = text.concat(d_buffer_text(base), ""); d_buffer_destroy(base); return result;
}

unsafe void sh39_network_payload(ref DBuffer payload) { d_put(payload, "network 世界🙂\n"); usize index = 0; while index < 256 { d_put_byte(payload, cast(u8, index)); index = index + 1; } }

unsafe bool sh39_network_oracle_http(ref Sh39NetworkApi api, usize socket, usize cancel_event, ref bool waited) {
    DBuffer request = d_buffer_create(65536); ptr byte request_owner = reinterpret(ptr byte, &request); scope d_buffer_destroy_owner(request_owner); usize started = process.monotonic_milliseconds(); bool header = false;
    while process.monotonic_milliseconds() - started < 5000 && request.length < request.capacity {
        usize received = sh39_network_receive(api, socket, request.data + request.length, request.capacity - request.length);
        if received == 4294967295 { if sh39_network_proc(api, 13, null, 0) != 10035 { return false; } sh39_network_poll_one(api, socket, 256, 1); continue; }
        if received == 0 || received > request.capacity - request.length { return false; } request.length = request.length + received;
        if native_contains(d_buffer_text(request), "\r\n\r\n") { header = true; break; }
    }
    if !header || !cli_has_prefix(d_buffer_text(request), "GET /") { return false; }
    bool waiting = cli_has_prefix(d_buffer_text(request), "GET /wait "); bool large = cli_has_prefix(d_buffer_text(request), "GET /large "); bool redirected = cli_has_prefix(d_buffer_text(request), "GET /redirect "); bool missing = cli_has_prefix(d_buffer_text(request), "GET /missing "); bool empty = cli_has_prefix(d_buffer_text(request), "GET /empty ");
    if waiting { waited = true; if cancel_event != 0 { sh39_capture_sleep(100); usize returned = 0; usize[1] arguments = {cancel_event}; status signalled = sh39_host_call("SetEvent", reinterpret(ptr byte, &arguments), 1, returned); if !signalled.ok || returned == 0 { return false; } } else { sh39_capture_sleep(2000); } }
    DBuffer body = d_buffer_create(65536); ptr byte body_owner = reinterpret(ptr byte, &body); scope d_buffer_destroy_owner(body_owner);
    usize code = 200; if redirected { code = 302; d_put(body, "redirect-not-followed"); } else if missing { code = 404; d_put(body, "missing"); } else if large { usize index = 0; while index < 65536 { d_put_byte(body, cast(u8, index % 256)); index = index + 1; } } else if !empty { sh39_network_payload(body); }
    usize length = body.length; if large { length = 1048576; } DBuffer response = d_buffer_create(1024); d_put(response, "HTTP/1.1 "); d_put_usize(response, code); d_put(response, " OpenC native oracle\r\nContent-Length: "); d_put_usize(response, length); d_put(response, "\r\nConnection: close\r\n"); if redirected { d_put(response, "Location: /payload\r\n"); } d_put(response, "\r\n");
    bool sent = sh39_network_send_all(api, socket, response.data, response.length, 3000); d_buffer_destroy(response); usize repeats = 1; if large { repeats = 16; } usize repetition = 0;
    while sent && repetition < repeats { sent = sh39_network_send_all(api, socket, body.data, body.length, 3000); repetition = repetition + 1; } return true;
}

unsafe bool sh39_network_oracle_step(ref Sh39NetworkApi api, ref Sh39NetworkTls tls, usize plain, usize secure, usize cancel_event, ref bool waited, ref bool certificate_sent) {
    usize accepted = sh39_network_accept(api, secure); if accepted != ~cast(usize, 0) { certificate_sent = sh39_network_tls_certificate_flight(api, tls, accepted); sh39_network_socket_close(api, accepted); if !certificate_sent { return false; } }
    accepted = sh39_network_accept(api, plain); if accepted != ~cast(usize, 0) { bool served = sh39_network_oracle_http(api, accepted, cancel_event, waited); sh39_network_socket_close(api, accepted); return served; } return true;
}

unsafe bool sh39_network_no_temporary(text directory) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; } scope sh28_platform_library_close(kernel);
    usize first; status found_first = sh28_platform_symbol(kernel, "FindFirstFileW", out first); if !found_first.ok { return false; }
    usize last; status found_last = sh28_platform_symbol(kernel, "GetLastError", out last); if !found_last.ok { return false; }
    ptr byte wide = sh28_platform_utf16(sh39_library_join(directory, "*.openc-*")); ptr byte data = memory.alloc(592); if wide == null || data == null { memory.free(wide); memory.free(data); return false; } scope memory.free(wide); scope memory.free(data);
    usize[2] arguments = {sh28_address(wide), sh28_address(data)}; usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle != ~cast(usize, 0) { sh39_audit_close(handle); return false; } usize error = sh28_platform_call(last, null, 0); return error == 2 || error == 18;
}

unsafe bool sh39_network_patterned(text filename) {
    DBuffer contents = sh39_library_read(filename, 1048576); bool okay = contents.ok && contents.length == 1048576; usize index = 0;
    while okay && index < contents.length { if cast(u8, *(contents.data + index)) != cast(u8, index % 256) { okay = false; } index = index + 1; } d_buffer_destroy(contents); return okay;
}

unsafe bool sh39_network_client_post(text directory, text post) {
    if post == "" { return true; } bool okay = sh39_network_no_temporary(directory);
    if post == "pattern" { return sh39_network_patterned(sh39_library_join(directory, "streamed.bin")) && okay; }
    DBuffer contents = sh39_library_read(sh39_library_join(directory, "download 世界🙂.bin"), 4096); DBuffer expected = d_buffer_create(1024);
    if post == "payload" { sh39_network_payload(expected); } bool same = contents.ok && sh39_library_same(contents, expected) && okay; d_buffer_destroy(contents); d_buffer_destroy(expected); return same;
}

unsafe bool sh39_network_trusted_provider(text url, ref usize code) {
    if !cli_has_prefix(url, "https://") || !sh39_capture_text_valid(url) { return false; }
    usize library; status library_opened = sh28_platform_library_open("wininet.dll", out library); if !library_opened.ok { return false; } scope sh28_platform_library_close(library);
    ptr byte agent = sh28_platform_utf16("OpenC SH39 independent WinINet status baseline"); ptr byte address = sh28_platform_utf16(url); if agent == null || address == null { memory.free(agent); memory.free(address); return false; } scope memory.free(agent); scope memory.free(address);
    usize returned = 0; usize[6] arguments = {sh28_address(agent), 1, 0, 0, 0, 0}; status opened = sh39_network_call("wininet.dll", "InternetOpenW", reinterpret(ptr byte, &arguments), 5, returned); if !opened.ok || returned == 0 { return false; } usize session = returned;
    usize timeout = 15000; arguments[0] = session; arguments[1] = 2; arguments[2] = sh28_address(reinterpret(ptr byte, &timeout)); arguments[3] = 4; sh39_network_call("wininet.dll", "InternetSetOptionW", reinterpret(ptr byte, &arguments), 4, returned);
    arguments[0] = session; arguments[1] = sh28_address(address); arguments[2] = 0; arguments[3] = 0; arguments[4] = 2225865216; arguments[5] = 0;
    status requested = sh39_network_call("wininet.dll", "InternetOpenUrlW", reinterpret(ptr byte, &arguments), 6, returned); usize request = returned; bool okay = requested.ok && request != 0;
    if okay { usize status_code = 0; usize length = 4; arguments[0] = request; arguments[1] = 536870931; arguments[2] = sh28_address(reinterpret(ptr byte, &status_code)); arguments[3] = sh28_address(reinterpret(ptr byte, &length)); arguments[4] = 0;
        status queried = sh39_network_call("wininet.dll", "HttpQueryInfoW", reinterpret(ptr byte, &arguments), 5, returned); okay = queried.ok && returned != 0 && status_code >= 200 && status_code < 300; code = status_code; arguments[0] = request; sh39_network_call("wininet.dll", "InternetCloseHandle", reinterpret(ptr byte, &arguments), 1, returned); }
    arguments[0] = session; sh39_network_call("wininet.dll", "InternetCloseHandle", reinterpret(ptr byte, &arguments), 1, returned); return okay;
}

unsafe bool sh39_network_client_case(text compiler, text directory, text row, bool script, text trusted_url, bool prepared, ref Sh39NetworkApi api, ref Sh39NetworkTls tls, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text mode = "native"; if script { mode = "script"; }
    d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"mode\":"); sh39_library_json(report, mode);
    usize plain_port = 0; usize secure_port = 0; usize plain = sh39_network_listener(api, plain_port); usize secure = sh39_network_listener(api, secure_port);
    bool okay = prepared && plain != ~cast(usize, 0) && secure != ~cast(usize, 0); text base = sh39_network_base("http", plain_port); text untrusted = sh39_network_base("https", secure_port);
    text url = sh39_library_field(row, "url"); if cli_has_prefix(url, "$BASE") { url = text.concat(base, cli_remove_prefix(url, "$BASE")); } else if cli_has_prefix(url, "$UNTRUSTED") { url = text.concat(untrusted, cli_remove_prefix(url, "$UNTRUSTED")); }
    else if cli_has_prefix(url, "$CREDENTIALS") { url = text.concat("http://user:password@", text.concat(cli_remove_prefix(base, "http://"), "/payload")); } else if url == "$TRUSTED" { url = trusted_url; }
    text destination = sh39_library_field(row, "destination"); if destination != "" { destination = sh39_library_join(directory, destination); }
    usize cancel_event = 0; text event_name = ""; text cancel = sh39_library_field(row, "cancel");
    if cancel != "" { DBuffer event = d_buffer_create(256); d_put(event, "Local\\OpenC-SH39-Network-"); usize returned = 0; sh39_host_call("GetCurrentProcessId", null, 0, returned); d_put_usize(event, returned); d_put_byte(event, 45); d_put(event, mode); d_put_byte(event, 45); d_put(event, name); event_name = text.concat(d_buffer_text(event), ""); d_buffer_destroy(event);
        ptr byte wide = sh28_platform_utf16(event_name); if wide == null { okay = false; } else { usize initial = 0; if cancel == "before" { initial = 1; } usize[4] arguments = {0, 1, initial, sh28_address(wide)}; status created = sh39_host_call("CreateEventW", reinterpret(ptr byte, &arguments), 4, cancel_event); if !created.ok || cancel_event == 0 { okay = false; } memory.free(wide); }
    }
    usize trusted_code = 0; if name == "trusted-https" { okay = sh39_network_trusted_provider(trusted_url, trusted_code) && okay; d_put(report, ",\"independent_status_baseline\":{\"provider\":\"Windows WinINet (SDK uses WinHTTP)\",\"status_code\":"); d_put_usize(report, trusted_code); d_put_byte(report, 125); }
    DBuffer command = d_buffer_create(32768); sh39_network_command(compiler, directory, script, command); sh39_library_arg(command, sh39_library_field(row, "operation")); sh39_library_arg(command, url); sh39_library_arg(command, destination);
    sh39_library_arg(command, sh39_library_field(row, "limit")); sh39_library_arg(command, sh39_library_field(row, "timeout")); sh39_library_arg(command, sh39_library_field(row, "scheme")); sh39_library_arg(command, event_name);
    Sh39NetworkChild child = sh39_network_child_create(); ptr byte child_owner = reinterpret(ptr byte, &child); scope sh39_network_child_close(child_owner);
    bool started = okay && command.ok && sh39_network_child_start(d_buffer_text(command), directory, 25000, child); bool waited = false; bool certificate_sent = false;
    while started && okay && !sh39_network_child_finished(child) { usize signal = 0; if cancel == "during" { signal = cancel_event; } okay = sh39_network_oracle_step(api, tls, plain, secure, signal, waited, certificate_sent) && sh39_network_child_step(child); sh39_capture_sleep(1); }
    sh39_network_socket_close(api, plain); sh39_network_socket_close(api, secure); sh39_capture_close_handle(cancel_event);
    DBuffer expected = d_buffer_create(4096); bool expected_read = sh39_library_unhex(sh39_library_field(row, "stdout_hex"), expected);
    bool output_match = expected_read && sh39_library_same(child.output, expected); if name == "trusted-https" { output_match = cli_has_prefix(d_buffer_text(child.output), "status=0 code=2") && native_contains(d_buffer_text(child.output), "\n"); }
    if sh39_library_raw(row, "certificate_required") == "true" { okay = certificate_sent && okay; } if cancel == "during" { okay = waited && okay; }
    okay = started && sh39_network_child_finished(child) && !child.failed && child.exit_code == 0 && child.errors.length == 0 && output_match && sh39_network_client_post(directory, sh39_library_field(row, "post")) && okay;
    d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command)); d_buffer_destroy(command); d_buffer_destroy(expected); d_put(report, ",\"certificate_flight_emitted\":"); native_put_bool(report, certificate_sent); d_put(report, ",\"wait_request_observed\":"); native_put_bool(report, waited);
    d_put(report, ",\"measurement\":"); sh39_network_child_json(report, child); d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); return okay && report.ok;
}
