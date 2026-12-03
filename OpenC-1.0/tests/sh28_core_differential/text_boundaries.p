import system.text;
import system.memory;
import system.io;

unsafe i32 main() {
    text value = "A🙂";
    u32 scalar;
    status first = text.scalar_at(value, 0, out scalar);
    if !first.ok { return 1; }
    if scalar != 65 { return 2; }
    status last = text.scalar_at(value, 1, out scalar);
    if !last.ok { return 3; }
    if scalar != 128578 { return 4; }
    status past = text.scalar_at(value, 2, out scalar);
    if past.ok { return 5; }
    u8 octet;
    status byte_last = text.byte_at(value, 4, out octet);
    if !byte_last.ok { return 6; }
    if octet != 130 { return 7; }
    status byte_past = text.byte_at(value, 5, out octet);
    if byte_past.ok { return 8; }
    if text.length("") != 0 || text.byte_length("") != 0 { return 9; }
    if text.compare("a", "a") != 0 || text.compare("b", "a") <= 0 { return 10; }
    if text.equal("A", "a") { return 11; }
    memory.Bytes invalid;
    status allocated = memory.allocate(2, out invalid);
    if !allocated.ok { return 12; }
    *invalid.data = cast(byte, 192);
    *(invalid.data + 1) = cast(byte, 175);
    text rejected;
    status decoded = text.decode_utf8(invalid, out rejected);
    memory.bytes_destroy(invalid);
    if decoded.ok { return 13; }
    memory.Bytes empty;
    status encoded = text.encode_utf8("", out empty);
    if !encoded.ok { return 14; }
    text roundtrip;
    status read = text.decode_utf8(empty, out roundtrip);
    memory.bytes_destroy(empty);
    if !read.ok { return 15; }
    if !text.equal(roundtrip, "") { return 16; }
    io.println("text-boundaries-ok");
    return 0;
}
