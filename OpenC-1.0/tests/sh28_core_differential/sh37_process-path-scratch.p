import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
text cwd = process.current_directory(); text executable = process.executable_path(); text directory = process.executable_directory(); usize index = 0;
while index < 512 { if process.current_directory() != cwd || process.executable_path() != executable || process.executable_directory() != directory { return 1; } index = index + 1; }
io.println("paths-ok");
return 0;
}
