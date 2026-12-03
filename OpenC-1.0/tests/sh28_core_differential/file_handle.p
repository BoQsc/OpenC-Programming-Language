import system.file;
import system.memory;
import system.io;
i32 main() {
    file.File output; status opened=file.open_write("bytes.bin", true, out output);
    if !opened.ok {return 1;}
    status written=file.write_all(output, "abcd");
    if !written.ok { file.close(output); return 2; }
    status flushed=file.flush(output); file.close(output);
    if !flushed.ok {return 3;}
    file.File input; status read_open=file.open_read("bytes.bin", out input);
    if !read_open.ok {return 4;}
    memory.Bytes bytes; status read=file.read_all(input, out bytes);
    file.close(input); if !read.ok {return 5;}
    io.print(bytes.length); io.println(""); memory.bytes_destroy(bytes); return 0;
}
