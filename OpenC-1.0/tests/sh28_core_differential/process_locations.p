import system.process;
import system.path;
import system.text;
import system.io;
i32 main() {
    text cwd=process.current_directory(); text directory=process.executable_directory();
    text executable=process.executable_path();
    io.print(text.byte_length(cwd)>0); io.print(":");
    io.print(text.byte_length(directory)>0); io.print(":");
    io.print(text.byte_length(executable)>0); io.println(""); return 0;
}
