import system.document;
import system.data;
import system.io;
import system.process;
import system.text;

status replace_first(ref Document value, text needle, text replacement) {
    text original; status captured = document.snapshot(value, out original); if !captured.ok { return captured; }
    usize first; status found = text.find(original, needle, 0, out first);
    if !found.ok { return found; }
    u64 revision = document.revision(value);
    status begun = document.begin(value, revision); if !begun.ok { return begun; }
    status edited = document.edit(value, revision, first, first + text.byte_length(needle), replacement);
    if !edited.ok { status cancelled = document.cancel(value, revision); if !cancelled.ok { return cancelled; } return edited; }
    status committed = document.commit(value, revision);
    if !committed.ok { status cancelled = document.cancel(value, revision); if !cancelled.ok { return cancelled; } }
    return committed;
}

i32 replace_file(text source, text destination, text needle, text replacement) {
    if text.byte_length(needle) == 0 { io.error("Needle must not be empty\n"); return 2; }
    Document value; status loaded = document.load(source, 1048576, out value);
    if !loaded.ok { io.error("Could not load UTF-8 document\n"); return 3; }
    scope document.close(value);
    u64 revision = document.revision(value);
    status changed = replace_first(value, needle, replacement);
    if !changed.ok { if changed.code == 1 { io.error("Text not found\n"); return 4; } io.error("Could not edit text document\n"); return 3; }
    Change change; status observed = document.observe(value, revision, out change); if !observed.ok { return 3; }
    status saved = document.save(value, change.revision, destination, false);
    if !saved.ok { io.error("Could not save new destination; existing files are not replaced\n"); return 5; }
    io.print("revision="); io.print(change.revision); io.print(" bytes="); io.print(change.after_bytes); io.println("");
    return 0;
}

i32 edit_json(text source, text destination, text member, text replacement) {
    Document value; status loaded = document.load(source, 1048576, out value);
    if !loaded.ok { io.error("Could not load UTF-8 document\n"); return 3; }
    scope document.close(value);
    text original; status captured = document.snapshot(value, out original); if !captured.ok { return 3; }
    data.JsonDocument json; status parsed = document.json_snapshot(value, 1048576, 4096, 64, out json);
    if !parsed.ok { io.error("Could not parse JSON document\n"); return 6; }
    scope data.json_destroy(json);
    data.JsonNode root = data.json_root(json);
    data.JsonNode node; status selected = data.json_member(json, root, member, out node);
    if !selected.ok { io.error("JSON string member not found\n"); return 7; }
    usize kind; status inspected = data.json_kind(json, node, out kind);
    if !inspected.ok || kind != 4 { io.error("JSON member must be a string\n"); return 7; }
    status changed = data.json_set_string(json, node, replacement);
    if !changed.ok { io.error("Could not edit JSON string member\n"); return 7; }
    text stale_text; status stale_node = data.json_string(json, node, out stale_text);
    if stale_node.code != 5 { io.error("JSON stale-handle check failed\n"); return 8; }
    u64 revision = document.revision(value);
    status begun = document.begin(value, revision); if !begun.ok { return 3; }
    status applied = document.json_apply(value, revision, json, 1048576);
    if !applied.ok {
        status cancelled = document.cancel(value, revision); if !cancelled.ok { return 3; }
        io.error("Could not apply JSON document\n"); return 3;
    }
    status committed = document.commit(value, revision);
    if !committed.ok { status cancelled = document.cancel(value, revision); if !cancelled.ok { return 3; } return 3; }
    status stale_revision = document.edit(value, revision, 0, 0, "");
    if stale_revision.code != 4 { io.error("Document stale-revision check failed\n"); return 8; }
    u64 committed_revision = document.revision(value);
    status undone = document.undo(value, committed_revision); if !undone.ok { return 3; }
    text restored; status restored_snapshot = document.snapshot(value, out restored); if !restored_snapshot.ok { return 3; }
    if restored != original { io.error("Undo did not restore the original document\n"); return 8; }
    u64 undone_revision = document.revision(value);
    status redone = document.redo(value, undone_revision); if !redone.ok { return 3; }
    text result; status result_snapshot = document.snapshot(value, out result); if !result_snapshot.ok { return 3; }
    u64 result_revision = document.revision(value);
    status saved = document.save(value, result_revision, destination, false);
    if !saved.ok { io.error("Could not save new destination; existing files are not replaced\n"); return 5; }
    io.print("json revision="); io.print(document.revision(value)); io.print(" bytes="); io.print(text.byte_length(result));
    io.println(" stale=4 node-stale=5 undo=restored");
    return 0;
}

i32 checked_replace(text path, text needle, text replacement) {
    if text.byte_length(needle) == 0 { io.error("Needle must not be empty\n"); return 2; }
    FileWatch watched; status watching = document.watch(path, 1048576, out watched);
    if !watching.ok { io.error("Could not watch UTF-8 document\n"); return 3; }
    scope document.watch_close(watched);
    text initial; status snapshot = document.watch_snapshot(watched, out initial);
    if !snapshot.ok { io.error("Could not watch UTF-8 document\n"); return 3; }
    Document value; status created = document.create(initial, 1048576, out value); if !created.ok { return 3; }
    scope document.close(value);
    status changed = replace_first(value, needle, replacement);
    if !changed.ok { if changed.code == 1 { io.error("Text not found\n"); return 4; } io.error("Could not edit text document\n"); return 3; }
    u64 file_revision = document.watch_revision(watched);
    u64 result_revision = document.revision(value);
    status stale = document.save_checked(value, result_revision, watched, file_revision + 1);
    if stale.code != 4 { io.error("Watch stale-revision check failed\n"); return 8; }
    io.println("Ready to save; press Enter after any external edits.");
    text confirmation; status confirmed = io.read_line(out confirmation);
    if !confirmed.ok { io.error("Save cancelled: no confirmation\n"); return 9; }
    status saved = document.save_checked(value, result_revision, watched, file_revision);
    if !saved.ok {
        if saved.code == 8 { io.error("External file conflict; external contents preserved\n"); return 8; }
        io.error("Could not save checked document\n"); return 5;
    }
    text result; status captured = document.snapshot(value, out result); if !captured.ok { return 3; }
    io.print("checked revision="); io.print(document.revision(value)); io.print(" bytes="); io.print(text.byte_length(result)); io.println(" stale=4");
    return 0;
}

i32 main() {
    usize count = process.argument_count();
    if count > 0 && process.argument(0) == "--json" {
        if count != 5 { io.error("usage: live-document --json INPUT OUTPUT MEMBER VALUE\n"); return 2; }
        return edit_json(process.argument(1), process.argument(2), process.argument(3), process.argument(4));
    }
    if count > 0 && process.argument(0) == "--checked" {
        if count != 4 { io.error("usage: live-document --checked PATH NEEDLE REPLACEMENT\n"); return 2; }
        return checked_replace(process.argument(1), process.argument(2), process.argument(3));
    }
    if count != 4 { io.error("usage: live-document INPUT OUTPUT NEEDLE REPLACEMENT\n"); return 2; }
    return replace_file(process.argument(0), process.argument(1), process.argument(2), process.argument(3));
}
