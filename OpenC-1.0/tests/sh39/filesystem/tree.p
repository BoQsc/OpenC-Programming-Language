import system.file;
import system.io;
import system.text;

void cleanup(text path) {
    text relative; status stripped = text.strip_prefix(path, "./", out relative);
    if stripped.ok { file.remove_tree(".", relative, 64, 1000000); }
}

i32 main() {
    text root; status temporary = file.temporary_directory(".", out root); if !temporary.ok { return 1; }
    scope cleanup(root);
    status made = file.create_directories(root, "nested/世界/deep"); if !made.ok { return 2; }
    status repeated = file.create_directories(root, "nested/世界/deep"); if !repeated.ok { return 3; }
    status first = file.write_text(text.concat(root, "/top.p"), "first\n"); if !first.ok { return 4; }
    status second = file.write_text(text.concat(root, "/nested/世界/second.p"), "second\n"); if !second.ok { return 5; }
    status third = file.write_text(text.concat(root, "/nested/世界/deep/other.txt"), "third\n"); if !third.ok { return 6; }
    Walk walk; status opened = file.open_walk(root, 8, 100, out walk); if !opened.ok { return 7; }
    usize files = 0; usize directories = 0; bool unicode = false;
    while true {
        WalkEntry entry; status next = file.next_walk(walk, out entry);
        if !next.ok { if next.code != 1 { file.close_walk(walk); return 8; } break; }
        if entry.entry.is_directory { directories = directories + 1; } else { files = files + 1; }
        if entry.relative_path == "nested/世界/second.p" && entry.depth == 2 { unicode = true; }
    }
    file.close_walk(walk);
    if files != 3 || directories != 3 || !unicode { return 9; }
    Walk glob; status globbed = file.open_walk(root, 8, 100, out glob); if !globbed.ok { return 10; }
    usize matches = 0;
    while true {
        WalkEntry entry; status next = file.next_glob(glob, "**/*.p", out entry);
        if !next.ok { if next.code != 1 { file.close_walk(glob); return 11; } break; }
        if entry.entry.is_directory { file.close_walk(glob); return 12; } matches = matches + 1;
    }
    file.close_walk(glob); if matches != 2 { return 13; }
    status escaped = file.create_directories(root, "../escape"); if escaped.code != 2 { return 14; }
    status rooted = file.create_directories(root, "/escape"); if rooted.code != 2 { return 15; }
    status alias = file.create_directories(root, "NUL.txt"); if alias.code != 2 { return 16; }
    status trailing = file.create_directories(root, "bad. "); if trailing.code != 2 { return 17; }
    status stream = file.create_directories(root, "file:stream"); if stream.code != 2 { return 18; }
    status self = file.remove_tree(root, ".", 8, 100); if self.code != 2 { return 19; }
    status parent = file.remove_tree(root, "nested/../..", 8, 100); if parent.code != 2 { return 20; }
    status bounded = file.remove_tree(root, "nested", 0, 100); if bounded.code != 2 { return 21; }
    status removed = file.remove_tree(root, "nested", 8, 100); if !removed.ok { return 22; }
    DirectoryEntry absent; status missing = file.info(text.concat(root, "/nested"), out absent); if missing.ok { return 23; }
    io.println("SH39 recursive walk/glob/guarded tree PASS"); return 0;
}
