import system.process;
import system.text;
import system.io;
i32 main() {
    i32 code; text output;
    status result=process.run("cmd /d /c \"echo child&exit /b 7\"", out code, out output);
    if !result.ok {return 1;}
    io.print(code); io.print(":"); io.println(text.trim(output)); return 0;
}
