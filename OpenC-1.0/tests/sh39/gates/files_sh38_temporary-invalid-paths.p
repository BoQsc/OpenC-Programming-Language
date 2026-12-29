import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
external(c, "GetProcessHandleCount") unsafe i32 process_handles(usize process, ptr u32 count);
text fixture_path(text root, text name) { return text.concat(text.concat(root, "/"), name); }
status temporary_cycle(text root, out text result) {
    File value; text selected; status created = file.temporary(root, out value, out selected);
    if !created.ok { return created; } scope file.close(value);
    status written = file.write_all(value, "temporary 世界🙂"); if !written.ok { return written; }
    status flushed = file.flush(value); if !flushed.ok { return flushed; }
    result = selected; return status{code = 0};
}
status exclusive_cycle(text root, out text first, out text second) {
    File value; text selected; status created = file.temporary(root, out value, out selected);
    if !created.ok { return created; } scope file.close(value);
    File other; status opened = file.open_read(selected, out other);
    if opened.ok { file.close(other); return status{code = 7}; }
    File concurrent; text another; status acquired = file.temporary(root, out concurrent, out another);
    if !acquired.ok { return acquired; } scope file.close(concurrent);
    if another == selected { return status{code = 8}; }
    first = selected; second = another; return status{code = 0};
}
status observed_handles(out u32 result) {
    u32 count = 0; i32 observed;
    unsafe { observed = process_handles(~cast(usize, 0), &count); }
    if observed == 0 || count == 0 { return status{code = 9}; }
    result = count; return status{code = 0};
}
i32 record_handles(text root, u32 before, u32 after) {
    text first; status formatted_first = text.format_u64(cast(u64, before), out first); if !formatted_first.ok { return 81; }
    text second; status formatted_second = text.format_u64(cast(u64, after), out second); if !formatted_second.ok { return 82; }
    status written = file.write_text(fixture_path(root, "handles.txt"), text.concat(text.concat(first, "/"), second));
    if !written.ok { return 83; } if after > before + 2 { return 84; } return 0;
}
i32 reject_copy_path(text root, text invalid) {
    status source = file.copy(invalid, fixture_path(root, "must-not-exist.bin"), false, 64);
    if source.code != 2 { return 1; }
    status destination = file.copy(fixture_path(root, "source.bin"), invalid, false, 64);
    if destination.code != 2 { return 2; } return 0;
}

i32 main() {
text root = process.argument(0);
File empty; text empty_path; status empty_status = file.temporary("", out empty, out empty_path); if empty_status.ok { file.close(empty); return 1; } if empty_status.code != 2 { return 1; }
File nul; text nul_path; status nul_status = file.temporary("bad\0path", out nul, out nul_path); if nul_status.ok { file.close(nul); return 2; } if nul_status.code != 2 { return 2; }
File wildcard; text wildcard_path; status wildcard_status = file.temporary("bad*path", out wildcard, out wildcard_path); if wildcard_status.ok { file.close(wildcard); return 3; } if wildcard_status.code != 2 { return 3; }
File device; text device_path; status device_status = file.temporary("\\\\?\\C:\\bad", out device, out device_path); if device_status.ok { file.close(device); return 4; } if device_status.code != 2 { return 4; }
File oversized; text oversized_path; status oversized_status = file.temporary(process.argument(1), out oversized, out oversized_path); if oversized_status.ok { file.close(oversized); return 5; } if oversized_status.code != 2 { return 5; }
io.println("temporary-invalid-paths-ok"); return 0;
}
