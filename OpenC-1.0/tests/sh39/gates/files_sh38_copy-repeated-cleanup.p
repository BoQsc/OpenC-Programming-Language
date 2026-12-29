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
status warmed = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "copied.bin"), true, 64); if !warmed.ok { return 1; }
u32 before; status counted_before = observed_handles(out before); if !counted_before.ok { return 2; }
usize index = 0; while index < 128 {
status copied = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "copied.bin"), true, 64); if !copied.ok { return 3; }
status rejected = file.copy(fixture_path(root, "source.bin"), fixture_path(root, "must-not-exist.bin"), true, 63); if rejected.code != 2 { return 4; }
index = index + 1;
}
u32 after; status counted_after = observed_handles(out after); if !counted_after.ok { return 5; }
i32 recorded = record_handles(root, before, after); if recorded != 0 { return recorded; }
io.println("copy-repeated-cleanup-ok"); return 0;
}
