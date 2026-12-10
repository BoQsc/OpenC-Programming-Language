import system.io;
import system.text;

io.print("What is your name? ");
text name;
status entered = io.read_line(out name);
if entered.ok {
    if text.byte_length(name) > 1024 {
        io.println("Input is too long.");
    } else if text.length(name) == 0 {
        io.println("Hello, stranger!");
    } else {
        io.print("Hello, ");
        io.print(name);
        io.println("!");
    }
} else if entered.code == 1 {
    io.println("No input received.");
} else if entered.code == 2 {
    io.println("Input is too long.");
} else {
    io.println("Could not read valid text.");
}
