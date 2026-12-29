import system.io;
import system.text;

text first() { return "same\0世界🙂\n"; }
text second() { return "same\0世界🙂\n"; }
text different() { return "same\0世界🙂\r"; }
text empty() { return ""; }

i32 main() {
    text left = first(); text right = second();
    if left != right || left == different() || empty() != "" { return 1; }
    if text.byte_length(left) != 16 { return 2; }
    u8 value;
    status read = text.byte_at(left, 4, out value);
    if !read.ok { return 3; }
    if value != 0 { return 4; }
    io.println("constant-pool-binary-unicode-ok");
    return 0;
}
