import system.process;
import system.io;
i32 main(){usize before=process.monotonic_milliseconds();usize after=process.monotonic_milliseconds();io.print(after>=before);io.println("");return 0;}
