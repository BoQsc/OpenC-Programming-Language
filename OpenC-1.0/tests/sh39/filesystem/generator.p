import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

void cleanup_file(text path) { file.remove(path); }

void cleanup_tree(text path) {
    text relative; status stripped = text.strip_prefix(path, "./", out relative);
    if stripped.ok { file.remove_tree(".", relative, 64, 1000000); }
}

status render(own File output, text source, text name, text relative) {
    scope file.close(output);
    Lines input; status opened = file.open_lines(source, 1, 1024, out input); if !opened.ok { return opened; }
    scope file.close_lines(input);
    while true {
        text line; status next = file.next_line(input, out line);
        if !next.ok { if next.code == 1 { break; } return next; }
        text named; status first = text.replace_all(line, "@NAME@", name, 4096, out named); if !first.ok { return first; }
        text sourced; status second = text.replace_all(named, "@SOURCE@", relative, 4096, out sourced); if !second.ok { return second; }
        Bytes bytes; status encoded = text.encode_utf8(text.concat(sourced, "\n"), out bytes); if !encoded.ok { return encoded; }
        scope memory.bytes_destroy(bytes);
        status written = file.write_chunk(output, bytes, bytes.length); if !written.ok { return written; }
    }
    return file.flush(output);
}

status generate(text root, out usize generated) {
    text source_root = text.concat(root, "/templates"); text destination_root = text.concat(root, "/generated");
    Walk inputs; status opened = file.open_walk(source_root, 8, 100, out inputs); if !opened.ok { return opened; }
    scope file.close_walk(inputs); usize count = 0;
    while true {
        WalkEntry entry; status next = file.next_glob(inputs, "**/*.in", out entry);
        if !next.ok { if next.code == 1 { break; } return next; }
        if entry.entry.is_directory || entry.entry.is_symlink { return status{code = 2}; }
        PathParts parts; status parsed = path.parts(entry.relative_path, out parts); if !parsed.ok { return parsed; }
        text parent = destination_root;
        if parts.directory != "." {
            status created = file.create_directories(destination_root, parts.directory); if !created.ok { return created; }
            parent = text.concat(text.concat(destination_root, "/"), parts.directory);
        }
        text target; status stripped = text.strip_suffix(entry.relative_path, ".in", out target); if !stripped.ok { return stripped; }
        File output; text staged; status temporary = file.temporary(parent, out output, out staged); if !temporary.ok { return temporary; }
        scope cleanup_file(staged);
        status rendered = render(output, text.concat(text.concat(source_root, "/"), entry.relative_path), parts.stem, entry.relative_path);
        if !rendered.ok { return rendered; }
        status published = file.rename(staged, text.concat(text.concat(destination_root, "/"), target), false); if !published.ok { return published; }
        count = count + 1;
    }
    generated = count; return status{code = 0};
}

i32 main() {
    text root; status temporary = file.temporary_directory(".", out root); if !temporary.ok { return 1; }
    scope cleanup_tree(root);
    status source = file.create_directories(root, "templates/世界"); if !source.ok { return 2; }
    status destination = file.create_directories(root, "generated"); if !destination.ok { return 3; }
    status first = file.write_text(text.concat(root, "/templates/alpha.in"), "name=@NAME@\r\nsource=@SOURCE@\n"); if !first.ok { return 4; }
    status second = file.write_text(text.concat(root, "/templates/世界/beta.in"), "name=@NAME@\nsource=@SOURCE@"); if !second.ok { return 5; }
    status ignored = file.write_text(text.concat(root, "/templates/ignored.bin"), "do not generate"); if !ignored.ok { return 6; }
    usize count; status built = generate(root, out count); if !built.ok { return 7; } if count != 2 { return 8; }
    text alpha; status read_alpha = file.read_text(text.concat(root, "/generated/alpha"), out alpha); if !read_alpha.ok { return 9; }
    if alpha != "name=alpha\nsource=alpha.in\n" { return 10; }
    text beta; status read_beta = file.read_text(text.concat(root, "/generated/世界/beta"), out beta); if !read_beta.ok { return 11; }
    if beta != "name=beta\nsource=世界/beta.in\n" { return 12; }
    io.println("SH39 native streaming template generator PASS"); return 0;
}
