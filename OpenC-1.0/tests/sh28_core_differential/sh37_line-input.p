import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
io.print("prompt>");
text first; status read_first = io.read_line(out first); if !read_first.ok { return 1; } io.println(first);
text second; status read_second = io.read_line(out second); if !read_second.ok { return 2; } io.println(second);
text third; status read_third = io.read_line(out third); if !read_third.ok { return 3; } io.println(third);
text end; status eof = io.read_line(out end); io.print(eof.code); io.println("");
return 0;
}
