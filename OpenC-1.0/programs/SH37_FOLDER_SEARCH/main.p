import system.file;
import system.io;
import system.process;
import system.text;

i32 search_folder(text root, text needle, usize depth) {
    if depth > 32 { io.error("Directory depth limit exceeded\n"); return 4; }
    Directory directory;
    status opened = file.open_directory(root, out directory);
    if !opened.ok { io.error("Could not open directory: "); io.error(root); io.error("\n"); return 3; }
    scope file.close_directory(directory);
    while true {
        DirectoryEntry entry;
        status next = file.next_entry(directory, out entry);
        if !next.ok {
            if next.code == 1 { break; }
            io.error("Could not enumerate directory\n"); return 3;
        }
        if entry.is_symlink { continue; }
        text path = text.concat(text.concat(root, "/"), entry.name);
        if entry.is_directory {
            i32 nested = search_folder(path, needle, depth + 1);
            if nested != 0 { return nested; }
        } else {
            if entry.size > 8388608 { io.error("File size limit exceeded: "); io.error(path); io.error("\n"); return 4; }
            text content;
            status read = file.read_text(path, out content);
            if !read.ok { io.error("Could not read UTF-8 file: "); io.error(path); io.error("\n"); return 3; }
            usize offset;
            status found = text.find(content, needle, 0, out offset);
            if found.ok { io.println(path); }
            else if found.code != 1 { io.error("Search failed\n"); return 3; }
        }
    }
    return 0;
}

i32 main() {
    if process.argument_count() != 2 { io.error("usage: folder-search DIRECTORY TEXT\n"); return 2; }
    return search_folder(process.argument(0), process.argument(1), 0);
}
