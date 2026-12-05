import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh28Workbench {
    Sh28Document document; Sh28Terminal terminal; Sh28Child program; Sh28Child evaluator;
    Sh28Bytes notice; Sh28Bytes diagnostics; Sh28Bytes browser; Sh28Bytes query;
    Sh28Bytes repl_history; Sh28Bytes project; Sh28Bytes executable;
    Sh28Bytes session_frame; Sh28Bytes automatic_path;
    Sh28Bytes manifest; Sh28Bytes session_manifest; Sh28Bytes session_source;
    Sh28Bytes diagnostic_source; Sh28Bytes diagnostic_manifest; bool diagnostic_build;
    Sh28Bytes diagnostic_manifest_bytes; Sh28Bytes diagnostic_paths; Sh28Bytes diagnostic_bytes;
    ptr byte diagnostic_records; usize diagnostic_count;
    bool context_retiring; usize context_stop;
    usize focus; usize diagnostic_at; bool run_after_build; bool building; bool evaluating;
    bool quit; usize revision;
    Sh28Bytes reference_body; usize reference_line; usize reference_column; bool reference_mode;
    ptr byte gui_tabs; Sh28Bytes run_source; bool log_repl;
}
unsafe Sh28Workbench sh28_workbench() {
    return Sh28Workbench{document = sh28_document(), terminal = sh28_terminal(80, 12),
        program = sh28_child(), evaluator = sh28_child(), notice = sh28_bytes(4096),
        diagnostics = sh28_bytes(1048576), browser = sh28_bytes(262144), query = sh28_bytes(4096),
        repl_history = sh28_bytes(1048576), project = sh28_bytes(32768), executable = sh28_bytes(32768), session_frame = sh28_bytes(1048592), automatic_path = sh28_bytes(32768),
        manifest = sh28_bytes(32768), session_manifest = sh28_bytes(32768), session_source = sh28_bytes(32768), context_retiring = false, context_stop = 0,
        diagnostic_source = sh28_bytes(32768), diagnostic_manifest = sh28_bytes(32768), diagnostic_build = false,
        diagnostic_manifest_bytes=sh28_bytes(1048576),diagnostic_paths=sh28_bytes(1048576),diagnostic_bytes=sh28_bytes(8388608),diagnostic_records=null,diagnostic_count=0,
        focus = 0, diagnostic_at = 0, run_after_build = false, building = false, evaluating = false,
        quit = false, revision = 1, reference_body = sh28_bytes(524288), reference_line = 0, reference_column = 0, reference_mode = false,
        gui_tabs = null, run_source = sh28_bytes(32768), log_repl=false};
}
unsafe void sh28_workbench_free(ref Sh28Host h, ref Sh28Workbench w) {
    // Let an idle persistent worker discharge language-owned resources on a
    // normal close. Busy/unresponsive user code still has a bounded shutdown.
    if w.evaluator.running && !w.evaluating {
        sh28_workbench_evaluate(h, w, ":quit");
        usize stop = sh28_os(h, 27, 0, 0, 0, 0, 0, 0);
        while w.evaluator.running && sh28_os(h, 27, 0, 0, 0, 0, 0, 0) - stop < 200 {
            sh28_child_tick(h, w.evaluator); sh28_os(h, 9, 1, 0, 0, 0, 0, 0);
        }
    }
    sh28_child_free(h, w.program); sh28_child_free(h, w.evaluator);
    sh28_terminal_free(w.terminal); sh28_document_free(w.document);
    sh28_free(w.notice); sh28_free(w.diagnostics); sh28_free(w.browser); sh28_free(w.query);
    sh28_free(w.repl_history); sh28_free(w.project); sh28_free(w.executable);
    sh28_free(w.session_frame); sh28_free(w.automatic_path);
    sh28_free(w.reference_body);
    sh28_free(w.run_source);
    sh28_free(w.manifest); sh28_free(w.session_manifest); sh28_free(w.session_source);
    sh28_free(w.diagnostic_source);sh28_free(w.diagnostic_manifest);
    sh28_free(w.diagnostic_manifest_bytes);sh28_free(w.diagnostic_paths);sh28_free(w.diagnostic_bytes);memory.free(w.diagnostic_records);
}
unsafe void sh28_status(ref Sh28Workbench w, text value) { sh28_set(w.notice, value); w.revision = w.revision + 1; }
unsafe void sh28_log(ref Sh28Workbench w, text value) {
    if !sh31_capture_log(w,value,false) {sh28_terminal_feed(w.terminal,value);}w.revision=w.revision+1;
}
unsafe void sh28_log_text(ref Sh28Workbench w, text value) {
    if sh31_capture_log(w,value,true) {w.revision=w.revision+1;return;}
    // Piped compiler/REPL output has logical LF newlines. ConPTY output is VT
    // and goes through sh28_log unchanged; only plain streams get ONLCR here.
    usize i = 0; while i < text.byte_length(value) {
        u8 b = sh28_byte(value, i); if b == 10 { sh28_terminal_byte(w.terminal, 13); }
        sh28_terminal_byte(w.terminal, b); i = i + 1;
    }
    w.terminal.generation = w.terminal.generation + 1; w.revision = w.revision + 1;
}
unsafe void sh28_diagnostics_append(ref Sh28Workbench w, text value) {
    if text.byte_length(value) > w.diagnostics.capacity - w.diagnostics.length { sh28_clear(w.diagnostics); sh28_put(w.diagnostics, "[older diagnostics discarded: 1 MiB limit]\n"); w.diagnostic_at = 0; }
    sh28_put(w.diagnostics, value);
}
unsafe void sh28_browser(ref Sh28Host h, ref Sh28Workbench w, text directory) {
    sh28_clear(w.browser); Sh28Bytes pattern = sh28_bytes(32768); sh28_put(pattern, directory); sh28_put(pattern, "\\*");
    Sh28Bytes wide = sh28_wide(sh28_view(pattern)); sh28_free(pattern);
    ptr byte data = memory.alloc(592); scope memory.free(data); sh28_workbench_zero(data, 592);
    usize handle = sh28_os(h, 52, sh28_address(wide.data), sh28_address(data), 0, 0, 0, 0); sh28_free(wide);
    if handle == ~cast(usize, 0) || handle == 0 { sh28_status(w, "Cannot enumerate directory"); return; }
    Sh28Bytes name = sh28_bytes(4096);
    while true {
        sh28_from_wide(name, data + 44, 260);
        if sh28_view(name) != "." && sh28_view(name) != ".." && w.browser.capacity - w.browser.length > name.length + 4 {
            if (sh28_read32(data, 0) & 16) != 0 { sh28_put(w.browser, "[D] "); } else { sh28_put(w.browser, "    "); }
            sh28_put(w.browser, sh28_view(name)); sh28_put(w.browser, "\n");
        }
        if sh28_os(h, 53, handle, sh28_address(data), 0, 0, 0, 0) == 0 { break; }
    }
    sh28_os(h, 54, handle, 0, 0, 0, 0, 0); sh28_free(name); sh28_set(w.project, directory);
    sh28_workbench_context(h, w);
}
unsafe bool sh28_workbench_save(ref Sh28Workbench w, text destination) {
    if sh28_prefix(destination,"@openc/") {sh28_status(w,"Embedded source is read-only; save a copy to a disk path");return false;}
    if text.byte_length(destination) == 0 { sh28_status(w, "Save needs a file name"); return false; }
    if w.gui_tabs!=null {
        ref Sh28Gui gui=*(reinterpret(ptr Sh28Gui,w.gui_tabs));ref Sh28Host guard=*(reinterpret(ptr Sh28Host,gui.host));
        if !gui.editor_valid {sh28_status(w,"Source exceeds 1 MiB; shorten it before saving");return false;}
        bool allowed=sh28_gui_tab_can_save(guard,w,gui,destination);
        if !allowed {return false;}
    }
    if !sh28_save(w.document, destination) { sh28_status(w, "Save failed; source remains in editor"); return false; }
    if w.gui_tabs!=null {
        ref Sh28Gui gui=*(reinterpret(ptr Sh28Gui,w.gui_tabs));ref Sh28Host guard=*(reinterpret(ptr Sh28Host,gui.host));sh28_gui_tab_saved(guard,w,gui);
    }
    sh28_status(w, "Saved"); return true;
}
unsafe bool sh28_workbench_open(ref Sh28Host h, ref Sh28Workbench w, text source) {
    if w.gui_tabs!=null {return sh28_gui_tab_open(h,w,*(reinterpret(ptr Sh28Gui,w.gui_tabs)),source);}
    if !sh28_open_bounded(h, w.document, source) { sh28_status(w, "Open failed, invalid UTF-8, or file exceeds 1 MiB"); return false; }
    w.focus=0;
    if sh28_workbench_context(h, w) { sh28_status(w, "Opened; REPL context changed, previous bindings cleared"); return true; }
    sh28_status(w, "Opened"); return true;
}
unsafe bool sh28_workbench_is_scratch(ref Sh28Workbench w) {
    return w.document.path.length > 0 && text.equal(sh28_view(w.document.path), sh28_view(w.automatic_path));
}
// Resolve a disk location without writing over edits to an existing file.
// Untitled documents need a recovery file before Explorer can select them.
unsafe bool sh28_workbench_location(ref Sh28Host h, ref Sh28Workbench w) {
    if w.document.path.length == 0 && !sh28_workbench_autosave(h,w) { return false; }
    if sh28_prefix(sh28_view(w.document.path),"@openc/") {
        sh28_status(w,"Embedded source has no Explorer location; use Save As to keep a disk copy");return false;
    }
    bool automatic=sh28_workbench_is_scratch(w);
    Sh28Bytes full=sh28_absolute_path(h,sh28_view(w.document.path));
    if !full.ok || full.length==0 {sh28_free(full);sh28_status(w,"Cannot resolve this file location");return false;}
    bool exists=sh28_disk_file(h,sh28_view(full));
    if exists {
        sh28_set(w.document.path,sh28_view(full));
        if automatic {sh28_set(w.automatic_path,sh28_view(full));}
    }
    sh28_free(full);
    if !exists {sh28_status(w,"This file is no longer on disk; save it before showing its location");return false;}
    return true;
}
unsafe bool sh28_workbench_directory(ref Sh28Host h, text name) {
    Sh28Bytes wide = sh28_wide(name);
    usize attributes = sh28_os(h,87,sh28_address(wide.data),0,0,0,0,0);
    bool okay = cast(u32,attributes) != 4294967295 && (attributes & 16) != 0;
    if cast(u32,attributes) == 4294967295 {
        okay = sh28_os(h,92,sh28_address(wide.data),0,0,0,0,0) != 0;
        if !okay { attributes=sh28_os(h,87,sh28_address(wide.data),0,0,0,0,0);okay=cast(u32,attributes)!=4294967295 && (attributes&16)!=0; }
    }
    sh28_free(wide); return okay;
}
unsafe bool sh28_workbench_autosave(ref Sh28Host h, ref Sh28Workbench w) {
    text preferred="";if w.gui_tabs!=null {ref Sh28Gui gui=*reinterpret(ptr Sh28Gui,w.gui_tabs);if gui.tab_count>0 {preferred=sh28_view((*sh28_gui_tab_at(gui,gui.tab_active)).untitled_name);}}
    return sh28_workbench_autosave_named(h,w,preferred);
}
unsafe bool sh28_untitled_name(ref Sh28Host h,ref Sh28Bytes name,usize serial) {
    sh28_clear(name);sh28_put(name,"untitled-");sh28_number(name,serial);
    usize library;status loaded=sh28_platform_library_open("bcrypt.dll",out library);if !loaded.ok {sh28_put(name,".p");return false;}
    usize random_api;status resolved=sh28_platform_symbol(library,"BCryptGenRandom",out random_api);ptr byte random=memory.alloc(16);bool okay=false;
    if resolved.ok && random!=null {memory.store_usize(h.args,0);memory.store_usize(h.args+8,sh28_address(random));memory.store_usize(h.args+16,16);memory.store_usize(h.args+24,2);okay=sh28_platform_call(random_api,h.args,4)==0;}
    if okay {sh28_put(name,"-");sh28_number(name,memory.load_usize(random));sh28_put(name,"-");sh28_number(name,memory.load_usize(random+8));}
    memory.free(random);sh28_platform_library_close(library);sh28_put(name,".p");return okay && name.ok;
}
unsafe bool sh28_workbench_autosave_named(ref Sh28Host h,ref Sh28Workbench w,text preferred) {
    if w.document.path.length != 0 { return sh28_workbench_save(w,sh28_view(w.document.path)); }
    sh28_host_bind(h,91,"kernel32.dll","GetEnvironmentVariableW");
    sh28_host_bind(h,92,"kernel32.dll","CreateDirectoryW");
    sh28_host_bind(h,74,"kernel32.dll","GetTempPathW");
    sh28_host_bind(h,75,"kernel32.dll","DeleteFileW");
    Sh28Bytes key=sh28_wide("LOCALAPPDATA");
    usize units=sh28_os(h,91,sh28_address(key.data),sh28_address(h.scratch),2048,0,0,0);sh28_free(key);
    Sh28Bytes directory=sh28_bytes(32768);
    if units==0 || units>=2048 {
        units=sh28_os(h,74,2048,sh28_address(h.scratch),0,0,0,0);
        if units==0 || units>=2048 {sh28_free(directory);sh28_status(w,"Cannot find a writable recovery folder; Save As to a file and try Run again");return false;}
    }
    sh28_from_wide(directory,h.scratch,units);sh28_put(directory,"\\OpenC");
    bool okay=directory.ok && sh28_workbench_directory(h,sh28_view(directory));
    sh28_put(directory,"\\Scratch");okay=okay && directory.ok && sh28_workbench_directory(h,sh28_view(directory));
    if !okay {sh28_free(directory);sh28_status(w,"Cannot create the recovery folder; Save As to a writable file and try Run again");return false;}
    Sh28Bytes base=sh28_bytes(128);Sh28Bytes name=sh28_bytes(32768);
    bool saved=false;usize attempt=0;
    while attempt<16 && !saved {
        if text.byte_length(preferred)>0 {if attempt!=0 {break;}sh28_set(base,preferred);}
        else if !sh28_untitled_name(h,base,1) {break;}
        sh28_clear(name);sh28_put(name,sh28_view(directory));sh28_put(name,"\\");sh28_put(name,sh28_view(base));if !name.ok {break;}
        Sh28Bytes wide=sh28_wide(sh28_view(name));
        // CREATE_NEW reserves only our random file; an existing file is never overwritten.
        usize handle=sh28_os12(h,11,sh28_address(wide.data),1073741824,1,0,1,128,0,0,0,0,0,0);sh28_free(wide);
        if handle!=0 && handle!=~cast(usize,0) {
            sh28_close(h,handle);saved=sh28_workbench_save(w,sh28_view(name));
            if saved {sh28_set(w.automatic_path,sh28_view(name));sh28_status(w,"Saved automatically");}
            else {Sh28Bytes failed_name=sh28_wide(sh28_view(name));sh28_os(h,75,sh28_address(failed_name.data),0,0,0,0,0);sh28_free(failed_name);break;}
        }
        attempt=attempt+1;
    }
    sh28_free(base);sh28_free(name);sh28_free(directory);
    if !saved {sh28_status(w,"Could not save your recovery file; code remains in the editor. Use Save As and retry Run");}
    return saved;
}
unsafe bool sh28_workbench_build(ref Sh28Host h, ref Sh28Workbench w, bool run) {
    if w.program.running { sh28_status(w, "Cancel the active build/program first"); return false; }
    if !sh28_workbench_autosave(h,w) { return false; }
    sh28_set(w.run_source,sh28_view(w.document.path));
    sh28_workbench_context(h, w);
    sh28_diagnostic_snapshot(h,w);
    if run && w.manifest.length==0 && !sh28_source_has_entry(sh28_view(w.document.body)) {
        if w.document.body.length>65536 {sh28_status(w,"Quick Run supports scripts up to 64 KiB; use a main program or project for larger code");return false;}
        Sh28Bytes script=sh28_bytes(131072);sh28_quote(script,process.executable_path());
        sh28_put(script," --sh28-run-snippet ");sh28_quote(script,sh28_view(w.document.path));
        sh28_clear(w.diagnostics);w.diagnostic_at=0;w.diagnostic_build=false;
        bool snippet_started=sh28_child_start(h,w.program,sh28_view(script),true,w.terminal.columns,w.terminal.rows);sh28_free(script);
        if !snippet_started {sh28_status(w,"Cannot start your script; code is saved and ready to retry");return false;}
        w.terminal.viewport=0;sh28_log(w,"\u{1b}[0m\u{1b}[2J\u{1b}[H");
        w.building=false;w.run_after_build=false;w.focus=1;
        sh28_status(w,"Running your code — F8 stops it");return true;
    }
    sh28_clear(w.executable); sh28_put(w.executable, sh28_view(w.document.path)); sh28_put(w.executable, ".exe");
    Sh28Bytes command = sh28_bytes(131072); sh28_quote(command, process.executable_path()); sh28_put(command, " build ");
    if w.manifest.length > 0 {
        Sh28Bytes project_option = sh28_bytes(32780); sh28_put(project_option, "--project="); sh28_put(project_option, sh28_view(w.manifest));
        sh28_quote(command, sh28_view(project_option)); sh28_free(project_option);
        sh28_log(w, "\r\n[build project: "); sh28_log_text(w, sh28_view(w.manifest)); sh28_log(w, "]\r\n");
    } else { sh28_quote(command, sh28_view(w.document.path)); }
    sh28_put(command, " ");
    Sh28Bytes option = sh28_bytes(32780); sh28_put(option, "--output="); sh28_put(option, sh28_view(w.executable));
    sh28_quote(command, sh28_view(option)); sh28_free(option);
    bool started = sh28_child_start(h, w.program, sh28_view(command), false, w.terminal.columns, w.terminal.rows); sh28_free(command);
    if !started { sh28_status(w, "Could not start owned compiler worker"); return false; }
    w.terminal.viewport=0;sh28_log(w,"\u{1b}[0m\u{1b}[2J\u{1b}[H");
    w.building = true; w.run_after_build = run; sh28_clear(w.diagnostics); w.diagnostic_at = 0;
    sh28_set(w.diagnostic_source,sh28_view(w.document.path));sh28_set(w.diagnostic_manifest,sh28_view(w.manifest));w.diagnostic_build=true;
    sh28_status(w, "Building (F8 cancels)"); return true;
}
unsafe bool sh28_workbench_evaluate(ref Sh28Host h, ref Sh28Workbench w, text cell) {
    sh28_workbench_context(h, w);
    if w.context_retiring { sh28_status(w, "Previous project session is closing; retry shortly or F8 to stop"); return false; }
    if w.evaluating { sh28_status(w, "Evaluation pending; F8 cancels and resets session"); return false; }
    if text.byte_length(cell) > 65536 { sh28_status(w, "REPL cell exceeds 64 KiB"); return false; }
    if !w.evaluator.running {
        sh28_clear(w.session_frame);
        Sh28Bytes command = sh28_bytes(131072); sh28_quote(command, process.executable_path());
        sh28_put(command, " --sh28-session-worker");
        sh28_workbench_worker_flags(w, command);
        bool started = sh28_child_start(h, w.evaluator, sh28_view(command), false, 80, 24); sh28_free(command);
        if !started { sh28_status(w, "Cannot start session worker"); return false; }
        sh28_set(w.session_manifest, sh28_view(w.manifest)); sh28_set(w.session_source, sh28_view(w.document.path));
    }
    // Version 1 worker requests: 16-byte little-endian header, magic SH28,
    // version=1(u32), kind=1(u32 evaluate), byte_length(u32), UTF-8 payload.
    Sh28Bytes request = sh28_bytes(65552); sh28_put(request, "SH28");
    sh28_u32(request.data, 4, 1); sh28_u32(request.data, 8, 1); sh28_u32(request.data, 12, text.byte_length(cell)); request.length = 16;
    sh28_put(request, cell); bool sent = sh28_child_input(w.evaluator, sh28_view(request)); sh28_free(request);
    if !sent { sh28_status(w, "Session input queue is full"); return false; }
    if text.byte_length(cell) + 2 > w.repl_history.capacity - w.repl_history.length {
        sh28_clear(w.repl_history); sh28_log(w, "\r\n[older input history discarded at 1 MiB; session values retained]\r\n");
    }
    sh28_put(w.repl_history, cell); sh28_put(w.repl_history, "\n");
    w.evaluating = true; sh28_status(w, "Evaluating (F8 cancels and resets session)"); return true;
}
unsafe void sh28_workbench_cancel(ref Sh28Host h, ref Sh28Workbench w) {
    if w.program.running { sh28_child_cancel(h, w.program); }
    if w.evaluator.running && (w.evaluating || w.context_retiring) { sh28_child_cancel(h, w.evaluator); sh28_child_close(h, w.evaluator); w.evaluating = false; sh28_clear(w.session_frame); sh28_log(w, "\r\n[session stopped; bindings lost, source/history preserved]\r\n"); }
    w.context_retiring = false;
    sh28_status(w, "Cancellation requested"); w.run_after_build = false;
}
unsafe void sh28_workbench_tick(ref Sh28Host h, ref Sh28Workbench w) {
    bool was_running = w.program.running; sh28_child_tick(h, w.program);
    if w.program.read.length > 0 {
        if w.building { sh28_log_text(w, sh28_view(w.program.read)); sh28_diagnostics_append(w, sh28_view(w.program.read)); }
        else { sh28_log(w, sh28_view(w.program.read)); }
        if w.program.pty != 0 && w.terminal.replies.length > 0 { sh28_child_input(w.program, sh28_view(w.terminal.replies)); }
        sh28_clear(w.terminal.replies);
    }
    if was_running && !w.program.running {
        sh28_terminal_finish(w.terminal);w.revision=w.revision+1;
        bool was_building=w.building;
        bool run = w.building && w.run_after_build && w.program.exit_code == 0;
        w.building = false; w.run_after_build = false;
        if run {
            Sh28Bytes command = sh28_bytes(32768); sh28_quote(command, sh28_view(w.executable));
            bool started = sh28_child_start(h, w.program, sh28_view(command), true, w.terminal.columns, w.terminal.rows); sh28_free(command);
            if started { w.focus = 1; sh28_status(w, "Program terminal active; F2 switches editor"); }
            else { sh28_status(w, "Program terminal failed to start (ConPTY required)"); }
        } else {
            Sh28Bytes message = sh28_bytes(256);
            if was_building {if w.program.exit_code==0 {sh28_put(message,"Build finished");}else {sh28_put(message,"Build failed — see Output for errors (F4 next diagnostic)");}}
            else if w.program.cancelled {sh28_put(message,"Stopped");}
            else if w.program.exit_code==0 {sh28_put(message,"Run finished successfully");}
            else {sh28_put(message,"Run failed — see Output for errors; exit code ");sh28_number(message,w.program.exit_code);}
            sh28_status(w, sh28_view(message));if !was_building && !w.program.cancelled && w.program.exit_code==0 {sh28_log(w,"\u{1b}[92m");}sh28_log(w,"\r\n[");sh28_log_text(w,sh28_view(message));sh28_log(w,"]\u{1b}[0m\r\n");sh28_free(message);
        }
    }
    bool was_evaluating = w.evaluator.running; sh28_child_tick(h, w.evaluator);
    if w.evaluator.read.length > 0 {w.log_repl=true;sh28_workbench_session_feed(w,sh28_view(w.evaluator.read));w.log_repl=false;}
    if !w.session_frame.ok {
        sh28_child_cancel(h, w.evaluator); sh28_child_close(h, w.evaluator);
        w.evaluating = false; sh28_clear(w.session_frame);
        sh28_log(w, "\r\n[invalid session protocol; worker stopped, bindings lost]\r\n");
    }
    if was_evaluating && !w.evaluator.running {
        if !w.program.running {sh28_terminal_finish(w.terminal);w.revision=w.revision+1;}
        w.evaluating = false;
        if w.context_retiring { w.context_retiring = false; if !sh28_diagnostic_notice(w) {sh28_status(w, "REPL context reset; next evaluation uses the selected project");} }
        else { sh28_status(w, "Session worker exited; next evaluation starts fresh"); sh28_log(w, "\r\n[session lost; previous cells will not replay]\r\n"); }
    }
    if w.context_retiring && sh28_os(h,27,0,0,0,0,0,0)-w.context_stop>250 {
        sh28_child_cancel(h,w.evaluator);sh28_child_close(h,w.evaluator);w.context_retiring=false;w.evaluating=false;sh28_clear(w.session_frame);
        if !sh28_diagnostic_notice(w) {sh28_status(w,"Previous project session stopped; next evaluation starts fresh");}
    }
}
unsafe bool sh28_diagnostic_notice(ref Sh28Workbench w) {
    text notice=sh28_view(w.notice);
    return sh28_prefix(notice,"Compiler diagnostic selected") || sh28_prefix(notice,"Navigated diagnostic") || sh28_prefix(notice,"Project manifest changed") || sh28_prefix(notice,"Diagnostic source changed");
}
unsafe void sh28_diagnostic_next(ref Sh28Host h, ref Sh28Workbench w) {
    if sh28_dirty(w.document) {sh28_status(w,"Rebuild after editing before navigating old diagnostics");return;}
    // Navigate conventional path:line:column and path(line,column) diagnostics.
    text data = sh28_view(w.diagnostics); usize n = w.diagnostics.length; usize at = w.diagnostic_at;
    usize scanned = 0;
    while scanned < n {
        if at >= n { at = 0; }
        u8 before = sh28_byte(data, at); usize begin = at; at = at + 1; scanned = scanned + 1;
        if before == 58 || before == 40 {
            usize line = 0; usize digits = 0;
            while at < n && sh28_byte(data, at) >= 48 && sh28_byte(data, at) <= 57 && digits < 8 { line = line * 10 + cast(usize, sh28_byte(data, at) - 48); at = at + 1; digits = digits + 1; }
            if digits > 0 && (sh28_byte(data, at) == 58 || sh28_byte(data, at) == 44) {
                at = at + 1; usize column = 0; digits = 0;
                while at < n && sh28_byte(data, at) >= 48 && sh28_byte(data, at) <= 57 && digits < 8 { column = column * 10 + cast(usize, sh28_byte(data, at) - 48); at = at + 1; digits = digits + 1; }
                if digits > 0 {
                    usize path_start=begin;
                    while path_start>0 && sh28_byte(data,path_start-1)!=10 && sh28_byte(data,path_start-1)!=13 {path_start=path_start-1;}
                    while path_start<begin && sh28_byte(data,path_start)==32 {path_start=path_start+1;}
                    usize path_end=begin;
                    if sh28_byte(data,path_start)==34 && path_end>path_start+1 && sh28_byte(data,path_end-1)==34 {path_start=path_start+1;path_end=path_end-1;}
                    if path_end>path_start && path_end-path_start<32768 {
                        Sh28Bytes named=sh28_bytes(32768);text.copy_utf8_slice_unchecked(named.data,data,path_start,path_end-path_start);named.length=path_end-path_start;
                        bool opened=sh28_diagnostic_open(h,w,sh28_view(named));sh28_free(named);
                        if opened {sh28_goto(w.document,line,column);w.diagnostic_at=at;sh28_status(w,"Navigated diagnostic location");w.focus=0;return;}
                        if sh28_prefix(sh28_view(w.notice),"Project manifest changed") || sh28_prefix(sh28_view(w.notice),"Diagnostic source changed") {return;}
                    }
                }
            }
            at = begin + 1;
        }
    }
    // The existing native compiler reports exact byte ranges rather than
    // filename/line records: ACCEPTANCE_DETAIL stage rule source start length.
    // Resolve only the source records captured before this build started.
    at = w.diagnostic_at; if at >= n { at = 0; } scanned = 0;
    while scanned < n {
        if at >= n { at = 0; }
        if sh28_prefix(text.from_utf8(w.diagnostics.data + at, n - at), "ACCEPTANCE_DETAIL ") {
            usize position = at; usize token = 0;
            while token < 3 && position < n {
                while position < n && sh28_byte(data, position) > 32 { position = position + 1; }
                while position < n && sh28_byte(data, position) == 32 { position = position + 1; } token = token + 1;
            }
            usize source = 0; usize digits_source = 0;
            while position < n && sh28_byte(data, position) >= 48 && sh28_byte(data, position) <= 57 && digits_source<8 {
                source = source * 10 + cast(usize, sh28_byte(data, position) - 48); position = position + 1; digits_source = digits_source + 1;
            }
            while position < n && sh28_byte(data, position) == 32 { position = position + 1; }
            usize offset = 0; usize offset_digits = 0;
            while position < n && sh28_byte(data, position) >= 48 && sh28_byte(data, position) <= 57 && offset_digits < 8 {
                offset = offset * 10 + cast(usize, sh28_byte(data, position) - 48); position = position + 1; offset_digits = offset_digits + 1;
            }
            while position < n && sh28_byte(data, position) == 32 { position = position + 1; }
            usize length = 0; usize length_digits = 0;
            while position < n && sh28_byte(data, position) >= 48 && sh28_byte(data, position) <= 57 && length_digits < 8 {
                length = length * 10 + cast(usize, sh28_byte(data, position) - 48); position = position + 1; length_digits = length_digits + 1;
            }
            if digits_source > 0 && offset_digits > 0 && length_digits > 0 && w.diagnostic_build {
                // Open first, then read the recorded document's bounds.
                bool opened=sh28_diagnostic_index_open(h,w,source);
                if !opened && (sh28_prefix(sh28_view(w.notice),"Project manifest changed") || sh28_prefix(sh28_view(w.notice),"Diagnostic source changed") || sh28_prefix(sh28_view(w.notice),"Embedded diagnostic source unavailable")) {return;}
                if opened {
                    usize finish=sh28_diagnostic_offset(h,w,source,offset+length);
                    offset=sh28_diagnostic_offset(h,w,source,offset);
                    if offset <= w.document.body.length {
                        if finish>=offset && finish<=w.document.body.length {length=finish-offset;}
                        w.document.cursor = offset; if length > w.document.body.length - offset { length = w.document.body.length - offset; }
                        w.document.anchor = offset + length; w.diagnostic_at = position;
                        sh28_status(w, "Compiler diagnostic selected"); w.focus = 0; return;
                    }
                }
            }
        }
        at = at + 1; scanned = scanned + 1;
    }
    sh28_status(w, "Diagnostic file is unmapped or unavailable; no location was guessed");
}
unsafe void sh28_workbench_help(ref Sh28Workbench w) {
    if w.gui_tabs!=null {sh28_log(w,"\r\nOpenC Editor\r\nRun (F5 / Ctrl+Enter) starts a fresh program or script. F8 stops.\r\nConsole shows compiler messages and program output; type answers there only while a program runs. F2 focuses Console.\r\nTools > Interactive Session (F6 / Ctrl+R) accepts OpenC code and retains values.\r\nRight-click a source selection to evaluate only that selection. Clear removes the visible transcript; Reset Session discards bindings. Close Session hides the optional tool.\r\nF1 opens the full reference. F3 finds; F4 selects an error; F7 builds without running.\r\n:help, :reset, :history, :vars, :type EXPR, :save/:export PATH; :eof closes program input.\r\n");return;}
    sh29_terminal(w, "", false);
    sh28_log(w,"\r\nWrite code, then Run (F5). Example: io.println(\"Hello\")\r\nRun saves untitled code to a unique recovery .p file without a dialog.\r\nEach Run starts fresh; Save As keeps a named copy. Errors appear in Output.\r\n");
    // Host help must remain readable after malformed/unfinished child output.
    w.terminal.state=0;w.terminal.utf_left=0;
    sh28_log(w, "\r\nOpenC workbench\r\nCtrl+N new, Ctrl+O open, Ctrl+S save, Ctrl+Z undo, Ctrl+Y redo\r\nF3 search, F4 next diagnostic, F5 build/run, F6 evaluate, F7 build, F8 cancel\r\nF2 editor/program terminal; Ctrl+R REPL cell; Ctrl+Q close\r\nCommands: :open PATH, :write PATH, :find TEXT, :browse DIRECTORY, :newproject PATH\r\n:help, :reset, :save/:export PATH exports normalized session; :eof closes program input.\r\nSource 1 MiB; undo 256 edits/4 MiB; terminal 240x100 +512 scrollback rows.\r\n");
}
unsafe void sh28_workbench_command(ref Sh28Host h, ref Sh28Workbench w, text command) {
    if command == ":docs" { sh29_terminal(w, "", false); return; }
    if sh28_prefix(command, ":docs ") { sh29_terminal(w, project_slice(command, 6, text.byte_length(command) - 6), false); return; }
    if sh28_prefix(command, ":search ") { sh29_terminal(w, project_slice(command, 8, text.byte_length(command) - 8), true); return; }
    if sh28_prefix(command, ":example ") {
        if !sh29_open_example(h, project_slice(command, 9, text.byte_length(command) - 9), false) { sh28_status(w, "Unknown example or could not open a new example editor"); }
        return;
    }
    if command == ":help" { sh28_workbench_help(w); return; }
    if command == ":context" { sh28_workbench_context(h,w);sh28_log(w,"\r\nSource: ");sh28_log_text(w,sh28_view(w.document.path));sh28_log(w,"\r\nProject: ");sh28_log_text(w,sh28_view(w.manifest));sh28_log(w,"\r\n");return; }
    if command == ":history" { sh28_log(w, "\r\nInput history:\r\n"); sh28_log_text(w, sh28_view(w.repl_history)); return; }
    if command == ":reset" { sh28_workbench_evaluate(h, w, command); return; }
    if command == ":discard" { sh28_new(w.document); sh28_status(w, "Discarded document changes"); return; }
    if command == ":eof" { sh28_child_eof(h, w.program); return; }
    if command == ":cancel" { sh28_workbench_cancel(h, w); return; }
    if command == ":build" { sh28_workbench_build(h, w, false); return; }
    if command == ":run" { sh28_workbench_build(h, w, true); return; }
    if w.gui_tabs==null && (sh28_prefix(command, ":open ") || sh28_prefix(command, ":newproject ")) && sh28_dirty(w.document) {
        sh28_status(w, "Unsaved source: Ctrl+S or :write PATH saves; :discard discards"); return;
    }
    if sh28_prefix(command, ":save ") { sh28_workbench_evaluate(h, w, command); return; }
    if sh28_prefix(command, ":export ") {
        Sh28Bytes request = sh28_bytes(65536); sh28_put(request, ":save ");
        text.copy_utf8_slice_unchecked(request.data + request.length, command, 8, text.byte_length(command) - 8); request.length = request.length + text.byte_length(command) - 8;
        sh28_workbench_evaluate(h, w, sh28_view(request)); sh28_free(request); return;
    }
    Sh28Bytes value = sh28_bytes(65536);
    usize prefix = 0;
    if sh28_prefix(command, ":open ") || sh28_prefix(command, ":find ") { prefix = 6; }
    if sh28_prefix(command, ":write ") { prefix = 7; }
    if sh28_prefix(command, ":browse ") || sh28_prefix(command, ":export ") { prefix = 8; }
    if sh28_prefix(command, ":newproject ") { prefix = 12; }
    if prefix > 0 {
        usize length = text.byte_length(command) - prefix;
        text.copy_utf8_slice_unchecked(value.data, command, prefix, length); value.length = length;
        if sh28_prefix(command, ":open ") { sh28_workbench_open(h, w, sh28_view(value)); }
        if sh28_prefix(command, ":write ") { sh28_workbench_save(w, sh28_view(value)); }
        if sh28_prefix(command, ":find ") { sh28_set(w.query, sh28_view(value)); if !sh28_find(w.document, sh28_view(value)) { sh28_status(w, "No match"); } else { sh28_status(w, "Match selected"); } }
        if sh28_prefix(command, ":browse ") { sh28_browser(h, w, sh28_view(value)); sh28_log(w, "\r\n"); sh28_log_text(w, sh28_view(w.browser)); }
        if sh28_prefix(command, ":newproject ") { if sh28_template_create(sh28_view(value), "console") == 0 { sh28_workbench_open(h, w, path.join(sh28_view(value), "main.p")); sh28_browser(h, w, sh28_view(value)); } else { sh28_status(w, "Project creation failed"); } }
    } else { sh28_workbench_evaluate(h, w, command); }
    sh28_free(value);
}
