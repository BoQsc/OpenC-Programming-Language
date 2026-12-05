import system.io;
import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

// All views below refer to immutable, hash-verified process-owned resources.
unsafe text sh29_resource(text name) {
    text value; status loaded = sh28_content_read(name, out value);
    if !loaded.ok { return ""; } return value;
}
unsafe text sh29_line(text value, usize number) {
    usize start = 0; usize row = 0; usize at = 0; usize size = text.byte_length(value);
    while at <= size {
        if at == size || byte_at_or_zero(value, at) == 10 {
            if row == number { return project_slice(value, start, at - start); }
            row = row + 1; start = at + 1;
        } at = at + 1;
    } return "";
}
// Advance through sequential rows without rescanning the preceding bytes.
unsafe text sh29_next_line(text value, ref usize at) {
    usize size = text.byte_length(value); usize cursor = at;
    if cursor >= size { return ""; }
    usize start = cursor;
    while cursor < size && byte_at_or_zero(value, cursor) != 10 { cursor = cursor + 1; }
    text line = project_slice(value, start, cursor - start);
    if cursor < size { cursor = cursor + 1; }
    at = cursor;
    return line;
}
unsafe text sh29_field(text value, usize number) {
    usize start = 0; usize field = 0; usize at = 0; usize size = text.byte_length(value);
    while at <= size {
        if at == size || byte_at_or_zero(value, at) == 9 {
            if field == number { return project_slice(value, start, at - start); }
            field = field + 1; start = at + 1;
        } at = at + 1;
    } return "";
}
unsafe usize sh29_line_count(text value) {
    usize rows = 1; usize at = 0;
    while at < text.byte_length(value) { if byte_at_or_zero(value, at) == 10 { rows = rows + 1; } at = at + 1; } return rows;
}
unsafe void sh29_tui_render(ref Sh28Host h, ref Sh28Workbench w, ref Sh28Tui t) {
    Sh28Bytes output = Sh28Bytes{data = t.screen.data, length = 0, capacity = t.screen.capacity, ok = true};
    sh28_put(output, "\u{1b}[?25l\u{1b}[H\u{1b}[0m\u{1b}[2J\u{1b}[7m");
    sh28_tui_clip(output, " OpenC reference | F1 index | Ctrl+O topic | Ctrl+F search | Esc editor ", t.columns - 1); sh28_put(output, "\u{1b}[0m");
    sh28_tui_position(output, 2, 1); sh28_tui_clip(output, "PgUp/PgDn/Up/Down scroll; Left/Right pan; Enter opens first topic; Ctrl+P commands", t.columns - 1);
    usize row = 0;
    while row + 4 < t.rows {
        text line = sh29_line(sh28_view(w.reference_body), w.reference_line + row); usize at = w.reference_column;
        if at > text.byte_length(line) { at = text.byte_length(line); }
        while at < text.byte_length(line) && byte_at_or_zero(line, at) >= 128 && byte_at_or_zero(line, at) < 192 { at = at + 1; }
        sh28_tui_position(output, row + 3, 1); sh28_tui_clip(output, project_slice(line, at, text.byte_length(line) - at), t.columns - 1); row = row + 1;
    }
    sh28_tui_position(output, t.rows - 1, 1); sh28_put(output, "Reference line "); sh28_number(output, w.reference_line + 1); sh28_put(output, " / "); sh28_number(output, sh29_line_count(sh28_view(w.reference_body)));
    sh28_put(output, " | Esc returns to unchanged source");
    sh28_tui_position(output, t.rows, 1);
    if t.prompt != 0 {
        text label = "Command> "; if t.prompt == 7 { label = "Search> "; } if t.prompt == 8 { label = "Topic> "; }
        sh28_put(output, label); usize start = 0;
        if t.line.length > t.columns - 12 { start = t.line.length - (t.columns - 12); }
        while start < t.line.length && byte_at_or_zero(sh28_view(t.line), start) >= 128 && byte_at_or_zero(sh28_view(t.line), start) < 192 { start = start + 1; }
        sh28_tui_clip(output, project_slice(sh28_view(t.line), start, t.line.length - start), t.columns - 10); sh28_put(output, "\u{1b}[?25h");
    }
    if output.ok { sh28_host_write(h, t.output, sh28_view(output)); }
    t.screen.length = output.length; t.screen.ok = output.ok;
}
u8 sh29_fold(u8 value) { if value >= 65 && value <= 90 { return value + 32; } return value; }
unsafe bool sh29_contains(text value, text query) {
    usize size = text.byte_length(value); usize n = text.byte_length(query);
    if n == 0 { return true; } if n > size || n > 1024 { return false; }
    usize at = 0; while at <= size - n {
        usize part = 0; while part < n && sh29_fold(byte_at_or_zero(value, at + part)) == sh29_fold(byte_at_or_zero(query, part)) { part = part + 1; }
        if part == n { return true; } at = at + 1;
    } return false;
}
unsafe text sh29_index() { return sh29_resource("@openc/docs/index.tsv"); }
unsafe text sh29_examples() { return sh29_resource("@openc/docs/examples/index.tsv"); }
unsafe usize sh29_topic(text name) {
    text index = sh29_index(); usize row = 0; usize at = 0;
    while at < text.byte_length(index) {
        text entry = sh29_next_line(index, at); if text.byte_length(entry) == 0 { break; }
        if sh29_field(entry, 0) == name || sh29_field(entry, 2) == name { return row; }
        row = row + 1;
    } return 4096;
}
unsafe text sh29_link_on_line(text line) {
    text first = sh29_field(line, 0); if sh29_topic(first) < 4096 { return first; }
    usize at = 0;
    while at + 3 < text.byte_length(line) {
        if byte_at_or_zero(line, at) == 91 && byte_at_or_zero(line, at + 1) == 91 {
            usize end = at + 2; while end + 1 < text.byte_length(line) && byte_at_or_zero(line, end) != 93 { end = end + 1; }
            if end + 1 < text.byte_length(line) && byte_at_or_zero(line, end + 1) == 93 {
                text id = project_slice(line, at + 2, end - at - 2); if sh29_topic(id) < 4096 { return id; }
            }
        } at = at + 1;
    } return "";
}
unsafe bool sh29_match(text entry, text query) {
    if sh29_field(entry, 3) == "alias" { return text.byte_length(query) > 0 && sh29_contains(sh29_field(entry, 0), query); }
    return sh29_contains(sh29_field(entry, 0), query) || sh29_contains(sh29_field(entry, 1), query) || sh29_contains(sh29_resource(sh29_field(entry, 2)), query);
}
unsafe usize sh29_offset(text value) {
    usize number = 0; usize at = 0;
    while at < text.byte_length(value) {
        u8 digit = byte_at_or_zero(value, at); if digit < 48 || digit > 57 { return 0; }
        number = number * 10 + cast(usize, digit - 48); if number > 262144 { return 0; } at = at + 1;
    } return number;
}
unsafe text sh29_topic_body(text entry) {
    text body = sh29_resource(sh29_field(entry, 2));
    usize offset = sh29_offset(sh29_field(entry, 4)); usize count = sh29_offset(sh29_field(entry, 5));
    if count > 0 && offset <= text.byte_length(body) && count <= text.byte_length(body) - offset { return project_slice(body, offset, count); }
    return body;
}
unsafe void sh29_list(ref Sh28Bytes output, text query) {
    sh28_put(output, "OpenC reference - capabilities, language, APIs and tools\n");
    sh28_put(output, "Read: openc docs TOPIC | Search: openc docs --search TEXT | Window: openc docs --gui\n\n");
    text index = sh29_index(); usize at = 0; usize found = 0;
    while at < text.byte_length(index) {
        text entry = sh29_next_line(index, at); if text.byte_length(entry) == 0 { break; }
        if sh29_match(entry, query) {
            sh28_put(output, sh29_field(entry, 0)); sh28_put(output, "\t"); sh28_put(output, sh29_field(entry, 1)); sh28_put(output, "\n"); found = found + 1;
        }
    }
    if found == 0 { sh28_put(output, "No matching reference topics.\n"); }
    sh28_put(output, "\nExamples: openc docs --examples | openc docs --open-example ID\n");
}
// Launch only this executable with fixed verbs and correctly quoted arguments.
// Independent reference/editor windows survive the originating editor closing.
struct Sh29Spawn {bool started;usize child;usize identity;}
unsafe Sh29Spawn sh29_spawn(ref Sh28Host h,text verb,text argument) {
    usize child=0;usize identity=0;
    Sh28Bytes command = sh28_bytes(65536); sh28_quote(command, process.executable_path());
    sh28_put(command, " "); sh28_put(command, verb);
    if text.byte_length(argument) > 0 { sh28_put(command, " "); sh28_quote(command, argument); }
    Sh28Bytes wide = sh28_wide(sh28_view(command)); sh28_free(command);
    ptr byte startup = memory.alloc(104); ptr byte information = memory.alloc(24);
    if startup == null || information == null || !wide.ok { memory.free(startup); memory.free(information); sh28_free(wide); return Sh29Spawn{started=false,child=0,identity=0}; }
    sh28_workbench_zero(startup, 104); sh28_workbench_zero(information, 24); sh28_u32(startup, 0, 104);
    bool started = sh28_os12(h, 13, 0, sh28_address(wide.data), 0, 0, 0, 134217728, 0, 0, sh28_address(startup), sh28_address(information), 0, 0) != 0;
    if started { sh28_close(h, memory.load_usize(information + 8));child=memory.load_usize(information);identity=sh28_read32(information,16); }
    memory.free(startup); memory.free(information); sh28_free(wide); return Sh29Spawn{started=started,child=child,identity=identity};
}
unsafe bool sh29_launch(ref Sh28Host h,text verb,text argument) {
    Sh29Spawn result=sh29_spawn(h,verb,argument);sh28_close(h,result.child);return result.started;
}
unsafe bool sh29_relative_file(text name) {
    usize n = text.byte_length(name); if n == 0 || n > 240 { return false; }
    usize start = 0; usize at = 0;
    while at <= n {
        if at == n || byte_at_or_zero(name, at) == 47 {
            if at == start { return false; }
            text part = project_slice(name, start, at - start);
            if part == "." || part == ".." { return false; } start = at + 1;
        } else {
            u8 b = byte_at_or_zero(name, at);
            if !((b >= 65 && b <= 90) || (b >= 97 && b <= 122) || (b >= 48 && b <= 57) || b == 46 || b == 45 || b == 95) { return false; }
        } at = at + 1;
    } return true;
}
unsafe text sh29_example(text id) {
    text index = sh29_examples(); usize row = 0;
    while text.byte_length(sh29_line(index, row)) > 0 {
        text entry = sh29_line(index, row); if sh29_field(entry, 0) == id { return entry; } row = row + 1;
    } return "";
}
// Validate the full allowlist before creating the destination. Existing
// destinations are always rejected, including empty directories.
unsafe bool sh29_export(ref Sh28Host h, text id, text destination, ref Sh28Bytes entry_path) {
    text example = sh29_example(id); text entry = sh29_field(example, 3);
    if text.byte_length(example) == 0 || !sh29_relative_file(entry) || text.byte_length(destination) == 0 { return false; }
    text files = sh29_resource("@openc/docs/examples/files.tsv"); usize row = 0; usize count = 0; bool has_entry = false;
    while text.byte_length(sh29_line(files, row)) > 0 {
        text item = sh29_line(files, row);
        if sh29_field(item, 0) == id {
            text relative = sh29_field(item, 1);
            if !sh29_relative_file(relative) || text.byte_length(sh29_resource(sh29_field(item, 2))) == 0 { return false; }
            if relative == entry { has_entry = true; } count = count + 1;
        } row = row + 1;
    }
    if count == 0 || !has_entry { return false; }
    status created = sh28_template_create_directory(destination); if !created.ok { return false; }
    row = 0;
    while text.byte_length(sh29_line(files, row)) > 0 {
        text item = sh29_line(files, row);
        if sh29_field(item, 0) == id {
            text relative = sh29_field(item, 1); usize at = 0;
            while at < text.byte_length(relative) {
                if byte_at_or_zero(relative, at) == 47 {
                    text sub = path.join(destination, project_slice(relative, 0, at));
                    if !sh28_workbench_directory(h, sub) { return false; }
                } at = at + 1;
            }
            status written = file.write_text(path.join(destination, relative), sh29_resource(sh29_field(item, 2)));
            if !written.ok { return false; }
        } row = row + 1;
    }
    sh28_set(entry_path, path.join(destination, entry)); return entry_path.ok;
}
unsafe bool sh29_open_example(ref Sh28Host h, text id, bool print_location) {
    if text.byte_length(sh29_example(id)) == 0 { return false; }
    sh28_host_bind(h, 91, "kernel32.dll", "GetEnvironmentVariableW");
    sh28_host_bind(h, 92, "kernel32.dll", "CreateDirectoryW");
    sh28_host_bind(h, 74, "kernel32.dll", "GetTempPathW");
    Sh28Bytes key = sh28_wide("LOCALAPPDATA");
    usize units = sh28_os(h, 91, sh28_address(key.data), sh28_address(h.scratch), 2048, 0, 0, 0); sh28_free(key);
    if units == 0 || units >= 2048 { units = sh28_os(h, 74, 2048, sh28_address(h.scratch), 0, 0, 0, 0); }
    if units == 0 || units >= 2048 { return false; }
    Sh28Bytes directory = sh28_bytes(32768); sh28_from_wide(directory, h.scratch, units); sh28_put(directory, "\\OpenC");
    bool okay = sh28_workbench_directory(h, sh28_view(directory)); sh28_put(directory, "\\Scratch");
    okay = okay && sh28_workbench_directory(h, sh28_view(directory));
    Sh28Bytes target = sh28_bytes(32768); Sh28Bytes entry = sh28_bytes(32768); usize attempt = 0; bool exported = false;
    while okay && attempt < 16 && !exported {
        sh28_set(target, sh28_view(directory)); sh28_put(target, "\\example-"); sh28_put(target, id); sh28_put(target, "-");
        sh28_number(target, sh28_os(h, 26, 0, 0, 0, 0, 0, 0)); sh28_put(target, "-"); sh28_number(target, sh28_os(h, 27, 0, 0, 0, 0, 0, 0)); sh28_put(target, "-"); sh28_number(target, attempt);
        exported = target.ok && sh29_export(h, id, sh28_view(target), entry); attempt = attempt + 1;
    }
    bool opened = exported && sh29_launch(h, "--open", sh28_view(entry));
    if opened && print_location { io.println(sh28_view(entry)); }
    sh28_free(directory); sh28_free(target); sh28_free(entry); return opened;
}
unsafe void sh29_terminal(ref Sh28Workbench w, text query, bool search) {
    Sh28Bytes output = sh28_bytes(524288); usize topic = sh29_topic(query);
    if !search && text.byte_length(query) > 0 && topic < 4096 {
        text row = sh29_line(sh29_index(), topic); sh28_put(output, sh29_topic_body(row));
    } else { sh29_list(output, query); }
    sh28_set(w.reference_body, sh28_view(output)); w.reference_line = 0; w.reference_column = 0; w.reference_mode = true;
    w.revision = w.revision + 1; sh28_free(output);
}
unsafe i32 sh29_docs_command() {
    usize argc = process.argument_count(); text option = ""; if argc > 1 { option = process.argument(1); }
    if option == "--gui" {
        if argc > 3 { return 64; } text topic = ""; if argc == 3 { topic = process.argument(2); }
        sh28_platform_detach_owned_console(); return sh29_gui_reference(topic);
    }
    if (option == "--open-example" && argc == 3) || (option == "--export-example" && argc == 4) {
        Sh28Host host = sh28_host(); sh28_host_bind(host, 92, "kernel32.dll", "CreateDirectoryW"); bool okay = false;
        if option == "--open-example" { okay = sh29_open_example(host, process.argument(2), true); }
        else { Sh28Bytes entry = sh28_bytes(32768); okay = sh29_export(host, process.argument(2), process.argument(3), entry); if okay { io.println(sh28_view(entry)); } sh28_free(entry); }
        sh28_host_free(host); if !okay { io.error("error[OPENC-DOCS]: unknown example, destination exists, or export/open failed\n"); return 1; } return 0;
    }
    if option == "--examples" && argc == 2 { io.print(sh29_examples()); return 0; }
    if (argc == 1) || (argc == 2 && option == "--list") || (argc == 3 && option == "--search") {
        if text.byte_length(sh29_index()) == 0 { io.error("error[OPENC-DOCS]: reference resources unavailable\n"); return 1; }
        Sh28Bytes output = sh28_bytes(524288); text query = ""; if argc == 3 { query = process.argument(2); }
        if text.byte_length(query) > 1024 { sh28_free(output); return 64; }
        sh29_list(output, query); io.print(sh28_view(output)); bool okay = output.ok; sh28_free(output); if !okay { return 1; } return 0;
    }
    if argc == 2 && !sh28_prefix(option, "--") {
        usize topic = sh29_topic(option);
        if topic < 4096 {
            text entry = sh29_line(sh29_index(), topic);
            if sh29_field(entry, 3) == "alias" { io.print("Reference entry: "); io.println(option); io.println("Consult its full module/chapter topic for target, mode and shared contract notes.\n"); }
            io.print(sh29_topic_body(entry)); return 0;
        }
        io.error("error[OPENC-DOCS]: unknown topic; use docs --search TEXT or docs --list\n"); return 1;
    }
    io.error("usage: openc docs [TOPIC|--list|--search TEXT|--gui [TOPIC]|--examples|--open-example ID|--export-example ID DEST]\n"); return 64;
}
