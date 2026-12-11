import system.data;
import system.file;
import system.io;
import system.process;
import system.text;

i32 main() {
    if process.argument_count() != 1 {
        io.error("usage: data-report DIRECTORY\n");
        return 2;
    }
    text folder = process.argument(0);
    file.Directory directory;
    status opened = file.open_directory(folder, out directory);
    if !opened.ok { io.error("Cannot read directory\n"); return 3; }
    scope file.close_directory(directory);
    data.TextList names;
    status created = data.text_list(4093, 1048576, out names);
    if !created.ok { io.error("Cannot create name list\n"); return 3; }
    scope data.list_destroy(names);
    while true {
        file.DirectoryEntry entry;
        status next = file.next_entry(directory, out entry);
        if !next.ok {
            if next.code == 1 { break; }
            io.error("Directory enumeration failed\n");
            return 3;
        }
        if !entry.is_directory && !entry.is_symlink {
            status appended = data.list_append(names, entry.name);
            if !appended.ok { io.error("Report entry limit exceeded\n"); return 4; }
        }
    }
    data.JsonDocument report;
    status parsed = data.json_parse("{\"count\":0,\"files\":[]}", 1048576, 4096, 8, out report);
    if !parsed.ok { io.error("Cannot create report\n"); return 3; }
    scope data.json_destroy(report);
    usize index = 0;
    while index < data.list_count(names) {
        text name;
        status selected = data.list_at(names, index, out name);
        if !selected.ok { io.error("Cannot read report entry\n"); return 3; }
        data.JsonNode root = data.json_root(report);
        data.JsonNode files;
        status found = data.json_member(report, root, "files", out files);
        if !found.ok { io.error("Report has no files array\n"); return 3; }
        status added = data.json_array_append_string(report, files, name);
        if !added.ok { io.error("Report JSON capacity exceeded\n"); return 4; }
        index = index + 1;
    }
    text count;
    status formatted = text.format_u64(cast(u64, data.list_count(names)), out count);
    if !formatted.ok { io.error("Cannot format report count\n"); return 3; }
    data.JsonNode final_root = data.json_root(report);
    data.JsonNode count_node;
    status found_count = data.json_member(report, final_root, "count", out count_node);
    if !found_count.ok { io.error("Report has no count\n"); return 3; }
    status changed = data.json_set_number(report, count_node, count);
    if !changed.ok { io.error("Cannot set report count\n"); return 4; }
    text output;
    status serialized = data.json_serialize(report, 1048576, out output);
    if !serialized.ok { io.error("Serialized report limit exceeded\n"); return 4; }
    io.println(output);
    return 0;
}
