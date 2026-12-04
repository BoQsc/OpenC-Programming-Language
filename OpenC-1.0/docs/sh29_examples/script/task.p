import system.io;
import system.process;

i32 twice(i32 value) {
    return value * 2;
}

io.println("Script 世界🙂");
io.print("twice(21)=");
io.print(twice(21));
io.println("");
io.print("arguments=");
io.print(process.argument_count());
io.println("");
if process.argument_count() > 0 {
    io.println(process.argument(0));
}
