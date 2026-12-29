import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh28_eval_text(ref Sh28Session session, text source) {
    return sh28_session_compile(session, source, true) && sh28_session_execute(session);
}
unsafe text sh28_session_result(ref Sh28Session session) {
    session.result.length = 0; session.result.ok = true;
    if session.result_value != 0 { sh28_format(session, sh28_value(session, session.result_value), session.result); }
    return d_buffer_text(session.result);
}
unsafe i32 sh28_eval_command() {
    if process.argument_count() != 2 { io.error("usage: openc eval EXPRESSION\n"); return 2; }
    Sh28Session session = sh28_session_create();
    session.stream_output = true;
    if !sh28_eval_text(session, process.argument(1)) {
        io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session)); io.error(sh28_session_diagnostic(session)); io.error("\n"); sh28_session_destroy(session); return 1;
    }
    sh28_session_cleanup(session, 0);
    io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session));
    if session.valid && session.result_value != 0 { io.println(sh28_session_result(session)); }
    i32 code = 0;
    if text.byte_length(sh28_session_diagnostic(session)) != 0 { io.error(sh28_session_diagnostic(session)); io.error("\n"); }
    if !session.valid { code = 1; }
    sh28_session_destroy(session); return code;
}
unsafe i32 sh28_repl_command() {
    Sh28Session session = sh28_session_create();
    session.stream_output = true;
    DBuffer cell = d_buffer_create(65536);
    bool terminal = sh28_platform_is_terminal();
    while true {
        if terminal { if cell.length == 0 { io.print("openc> "); } else { io.print("...> "); } }
        text line; status input = sh28_platform_read_line(out line);
        if !input.ok {
            i32 result = 0;
            if input.code == 2 { io.error("error[SH28-LIMIT]: input line exceeds 64 KiB\n"); result = 1; }
            if cell.length != 0 { io.error("error[SH28-INCOMPLETE]: input ended inside a cell\n"); result = 1; }
            sh28_session_finish(session); io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session));
            d_buffer_destroy(cell); sh28_session_destroy(session); return result;
        }
        if cell.length == 0 && line == ":quit" { sh28_platform_release_text(line); break; }
        bool command = cell.length == 0 && starts_with_ascii(line, 0, ":");
        text submission = line;
        if !command {
            d_put(cell, line); d_put(cell, "\n");
            if !cell.ok {
                io.error("error[SH28-LIMIT]: cell exceeds 64 KiB\n");
                sh28_platform_release_text(line);
                sh28_session_finish(session); io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session));
                d_buffer_destroy(cell); sh28_session_destroy(session); return 1;
            }
            submission = d_buffer_text(cell);
        }
        bool ok = sh28_session_submit(session, submission);
        if !ok && session.needs_more && !command { sh28_platform_release_text(line); continue; }
        cell.length = 0;
        io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session));
        if text.byte_length(sh28_session_diagnostic(session)) != 0 { io.error(sh28_session_diagnostic(session)); io.error("\n"); }
        if ok && session.result_value != 0 { io.println(sh28_session_result(session)); }
        sh28_platform_release_text(line);
    }
    sh28_session_finish(session); io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session));
    d_buffer_destroy(cell); sh28_session_destroy(session); return 0;
}
