import system.text;
import system.memory;
import system.io;
i32 main() {
    memory.Bytes bytes; status encoded=text.encode_utf8("A🙂",out bytes);
    if !encoded.ok { return 1; }
    text decoded; status read=text.decode_utf8(bytes,out decoded);
    memory.bytes_destroy(bytes); if !read.ok { return 2; }
    io.print(text.equal(decoded,"A🙂")); io.print(":");
    io.print(text.compare("a","b")); io.println(""); return 0;
}
