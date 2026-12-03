import system.memory;
import system.text;

unsafe void sh28_workbench_session_feed(ref Sh28Workbench w, text chunk) {
    // Exactly one bounded frame is assembled at a time; large/malformed frames
    // stop this session. No terminal escape or sentinel can terminate a frame.
    usize at = 0;
    while at < text.byte_length(chunk) {
        if w.session_frame.length == w.session_frame.capacity {
            w.evaluating = false; w.session_frame.ok = false; sh28_status(w, "Session protocol limit exceeded; reset required"); return;
        }
        sh28_octet(w.session_frame, sh28_byte(chunk, at)); at = at + 1;
        if w.session_frame.length >= 16 {
            ptr byte header = w.session_frame.data;
            if sh28_read32(header, 0) != 942819411 || sh28_read32(header, 4) != 1 || sh28_read32(header, 12) > 1048576 {
                w.evaluating = false; w.session_frame.ok = false; sh28_status(w, "Malformed session frame; reset required"); return;
            }
            usize size = sh28_read32(header, 12);
            if w.session_frame.length == 16 + size {
                usize kind = sh28_read32(header, 8); text value = text.from_utf8(header + 16, size);
                if kind == 2 || kind == 4 { sh28_log_text(w, value); if kind == 4 { sh28_log(w, "\r\n"); } }
                if kind == 3 || kind == 6 {
                    // Every completion (including :quit) carries a stderr
                    // frame, often empty. It must not erase a build's source
                    // identity merely because a context worker is retiring.
                    if size>0 && !w.building && !w.context_retiring {
                        if w.diagnostic_build || !text.equal(sh28_view(w.diagnostic_source),sh28_view(w.session_source)) || !text.equal(sh28_view(w.diagnostic_manifest),sh28_view(w.session_manifest)) {
                            sh28_clear(w.diagnostics);w.diagnostic_at=0;sh28_diagnostic_snapshot_clear(w);
                        }
                        w.diagnostic_build=false;sh28_set(w.diagnostic_source,sh28_view(w.session_source));sh28_set(w.diagnostic_manifest,sh28_view(w.session_manifest));
                        sh28_diagnostics_append(w,value);
                    }
                    sh28_log_text(w,value);if kind==3 {sh28_log(w,"\r\n");}
                }
                if kind < 2 || kind > 6 || (kind == 5 && size != 4) {
                    w.session_frame.ok = false; w.evaluating = false; sh28_status(w, "Invalid session response kind or completion size"); return;
                }
                if kind == 5 {
                    w.evaluating = false;
                    if !w.context_retiring {
                        if size == 4 && sh28_read32(header, 16) == 0 { sh28_status(w, "Cell completed; session retained"); }
                        else { sh28_status(w, "Cell failed; see diagnostics"); }
                    }
                }
                sh28_clear(w.session_frame);
            }
        }
    }
}
