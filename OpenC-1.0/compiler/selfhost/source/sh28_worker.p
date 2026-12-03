import system.io;
import system.memory;
import system.process;
import system.text;

// Binary, length-delimited protocol: SH28, version, kind, payload bytes.
// Only this transport writes stdout in a worker. Source text cannot forge a frame.
unsafe void sh28_worker_u32(ref DBuffer buffer, usize value) {
    usize index = 0;
    while index < 4 {
        u8 octet = cast(u8, (value >> (index * 8)) & 255);
        d_put_byte(buffer, octet);
        index = index + 1;
    }
}

unsafe void sh28_worker_frame(usize kind, text payload) {
    usize length = text.byte_length(payload);
    if length > 1048576 { return; }
    DBuffer header = d_buffer_create(16);
    d_put(header, "SH28"); sh28_worker_u32(header, 1);
    sh28_worker_u32(header, kind); sh28_worker_u32(header, length);
    io.print(d_buffer_text(header)); io.print(payload);
    d_buffer_destroy(header);
}

unsafe void sh28_worker_done(usize result) {
    DBuffer payload = d_buffer_create(4);
    sh28_worker_u32(payload, result);
    sh28_worker_frame(5, d_buffer_text(payload));
    d_buffer_destroy(payload);
}

unsafe status sh28_worker_read_u32(out usize result) {
    usize value = 0; usize index = 0;
    while index < 4 {
        usize octet = sh28_platform_read_byte();
        if octet > 255 {
            if index != 0 { return status{code = 2}; }
            return status{code = 1};
        }
        value = value | (octet << (index * 8)); index = index + 1;
    }
    result = value; return status{code = 0};
}

unsafe i32 sh28_session_worker_command() {
    Sh28Session session = sh28_session_create();
    ptr byte session_owner = reinterpret(ptr byte, &session);
    scope sh28_session_destroy_owner(session_owner);
    text project = ""; text source = ""; usize option = 1;
    bool seen_project = false; bool seen_source = false;
    while option < process.argument_count() {
        text value = process.argument(option);
        if cli_has_prefix(value, "--project=") && !seen_project {
            project = cli_remove_prefix(value, "--project="); seen_project = true;
        } else if cli_has_prefix(value, "--source=") && !seen_source {
            source = cli_remove_prefix(value, "--source="); seen_source = true;
        } else {
            sh28_worker_frame(3, "error[SH28-PROTOCOL]: unknown or duplicate worker option");
            sh28_worker_done(2); return 2;
        }
        option = option + 1;
    }
    if (seen_project || seen_source) && !sh28_session_configure(session, project, source) {
        sh28_worker_frame(3, sh28_session_diagnostic(session)); sh28_worker_done(2); return 2;
    }
    while true {
        usize magic; status read_magic = sh28_worker_read_u32(out magic);
        if !read_magic.ok {
            if read_magic.code == 1 { break; }
            sh28_worker_frame(3, "error[SH28-PROTOCOL]: truncated request header");
            sh28_worker_done(2); return 2;
        }
        usize version; usize kind; usize length;
        status read_version = sh28_worker_read_u32(out version);
        status read_kind = sh28_worker_read_u32(out kind);
        status read_length = sh28_worker_read_u32(out length);
        if !read_version.ok || !read_kind.ok || !read_length.ok {
            sh28_worker_frame(3, "error[SH28-PROTOCOL]: truncated request frame");
            sh28_worker_done(2); return 2;
        }
        if magic != 942819411 || version != 1 || kind != 1 || length > 65536 {
            sh28_worker_frame(3, "error[SH28-PROTOCOL]: invalid request frame");
            sh28_worker_done(2); return 2;
        }
        DBuffer request = d_buffer_create(length + 1);
        usize index = 0;
        while index < length {
            usize octet = sh28_platform_read_byte();
            if octet > 255 { d_buffer_destroy(request); return 2; }
            u8 value = cast(u8, octet);
            d_put_byte(request, value);
            index = index + 1;
        }
        if !request.ok { d_buffer_destroy(request); return 2; }
        text input = d_buffer_text(request);
        if input == ":quit" {
            d_buffer_destroy(request); sh28_session_finish(session);
            sh28_worker_frame(2, sh28_session_output(session));
            sh28_worker_frame(6, sh28_session_error_output(session));
            sh28_worker_done(0); return 0;
        }
        bool ok = sh28_session_submit(session, input);
        d_buffer_destroy(request);
        sh28_worker_frame(2, sh28_session_output(session));
        sh28_worker_frame(6, sh28_session_error_output(session));
        if ok {
            if session.result_value != 0 { sh28_worker_frame(4, sh28_session_result(session)); }
            sh28_worker_done(0);
        } else {
            sh28_worker_frame(3, sh28_session_diagnostic(session));
            sh28_worker_done(1);
        }
        if !session.valid { return 1; }
    }
    sh28_session_finish(session);
    sh28_worker_frame(2, sh28_session_output(session));
    sh28_worker_frame(6, sh28_session_error_output(session));
    return 0;
}
