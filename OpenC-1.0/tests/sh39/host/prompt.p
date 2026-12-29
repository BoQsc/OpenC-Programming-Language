import system.io;

i32 main() {
    io.print("Name: ");
    text value;
    status read = io.read_line(out value);
    if !read.ok { return 1; }
    io.println(value);
    return 0;
}
