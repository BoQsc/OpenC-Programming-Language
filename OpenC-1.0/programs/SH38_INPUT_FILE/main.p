i32 main() {
    if argument_count() != 1 { io.error("usage: input-file DESTINATION\n"); return 2; }
    text name = input("Your name: ");
    text path = argument(0);
    write(path, "Hello, ", name, "!\n");
    append(path, "Saved by OpenC.\n");
    text saved = read(path);
    println("Saved ", text.byte_length(saved), " UTF-8 bytes");
    return 0;
}
