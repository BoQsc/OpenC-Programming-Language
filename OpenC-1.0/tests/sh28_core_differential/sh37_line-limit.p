import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
text line; status read = io.read_line(out line); io.print(read.code); io.println("");
return 0;
}
