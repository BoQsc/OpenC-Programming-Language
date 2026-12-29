import system.file;
import system.io;
import system.process;
import system.text;

i32 main() {
    if process.argument_count() != 1 { return 1; } text root = process.argument(0);
    status created = file.create_directories(root, "linked/sub"); if created.code != 2 { return 2; }
    status leaf = file.remove_tree(root, "linked", 8, 100); if leaf.code != 2 { return 3; }
    status ancestor = file.remove_tree(root, "linked/sentinel.txt", 8, 100); if ancestor.code != 2 { return 4; }
    Walk walk; status opened = file.open_walk(root, 8, 100, out walk); if !opened.ok { return 5; }
    scope file.close_walk(walk);
    WalkEntry link; status next = file.next_walk(walk, out link); if !next.ok { return 6; }
    if link.relative_path != "linked" || !link.entry.is_directory || !link.entry.is_symlink { return 7; }
    WalkEntry eof; status ended = file.next_walk(walk, out eof); if ended.code != 1 { return 8; }
    text sentinel; status read = file.read_text(text.concat(root, "/linked/sentinel.txt"), out sentinel); if !read.ok { return 9; }
    if sentinel != "untouched" { return 10; }
    io.println("SH39 junction refusal/non-following walk PASS"); return 0;
}
