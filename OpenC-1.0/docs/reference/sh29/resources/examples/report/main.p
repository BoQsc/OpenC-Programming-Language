import system.file;
import system.io;
import system.process;
import lesson.summary;

status write_report(text path, text content) {
    file.File output;
    status opened = file.open_write(path, true, out output);
    if !opened.ok { return opened; }
    scope file.close(output);
    status header = file.write_all(output, "OpenC UTF-8 report\n");
    if !header.ok { return header; }
    status body = file.write_all(output, content);
    if !body.ok { return body; }
    return file.flush(output);
}

i32 main() {
    if process.argument_count() != 2 {
        io.println("usage: report INPUT.txt OUTPUT.txt");
        return 2;
    }
    text input_path = process.argument(0);
    text output_path = process.argument(1);
    if input_path == output_path {
        io.println("input and output must be different paths");
        return 6;
    }
    text content;
    status read = file.read_text(input_path, out content);
    if !read.ok {
        io.println("could not read UTF-8 input");
        return 3;
    }
    summary.Counts counts;
    status analyzed = summary.analyze(content, out counts);
    if !analyzed.ok {
        io.println("could not analyze input");
        return 4;
    }
    status written = write_report(output_path, content);
    if !written.ok {
        io.println("could not write report");
        return 5;
    }
    io.println("Report written");
    io.print("lines="); io.print(counts.lines); io.println("");
    io.print("scalars="); io.print(counts.scalars); io.println("");
    io.print("bytes="); io.print(counts.bytes); io.println("");
    return 0;
}
