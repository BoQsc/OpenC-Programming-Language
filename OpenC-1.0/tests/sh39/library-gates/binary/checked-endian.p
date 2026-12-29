import system.binary;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
i32 binary_cleanup_once(text path) {
Image image; status loaded = binary.load(path, out image); if !loaded.ok { return 1; } scope binary.close(image);
Header header = binary.header(image); if header.sections != 1 { return 2; }
return 0;
}

i32 main() {
Bytes bytes; status allocated = memory.allocate(8, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
usize index = 0; while index < 8 { status stored = memory.set_byte(bytes, index, cast(u8, index + 1)); if !stored.ok { return 2; } index = index + 1; }
u8 first; status first_read = binary.read_u8(bytes, 0, out first); if !first_read.ok || first != 1 { return 3; }
u16 little; status short_read = binary.read_u16(bytes, 0, false, out little); if !short_read.ok || little != 513 { return 4; }
u16 big; status big_read = binary.read_u16(bytes, 0, true, out big); if !big_read.ok || big != 258 { return 5; }
u32 word; status word_read = binary.read_u32(bytes, 0, true, out word); if !word_read.ok || word != 16909060 { return 6; }
u64 wide; status wide_read = binary.read_u64(bytes, 0, false, out wide); if !wide_read.ok || wide != 578437695752307201 { return 7; }
u64 big_wide; status big_wide_read = binary.read_u64(bytes, 0, true, out big_wide); if !big_wide_read.ok || big_wide != 72623859790382856 { return 8; }
u64 absent; status past_end = binary.read_u64(bytes, 1, false, out absent); if past_end.code != 2 { return 9; }
u32 overflow; status rejected = binary.read_u32(bytes, ~cast(usize, 0), false, out overflow); if rejected.code != 2 { return 10; }
Bytes copied; status copy = binary.copy(bytes, 2, 3, out copied); if !copy.ok { return 11; } scope memory.bytes_destroy(copied);
u8 last; status read_last = binary.read_u8(copied, 2, out last); if !read_last.ok || last != 5 { return 12; }
Bytes invalid; status rejected_copy = binary.copy(bytes, 7, 2, out invalid); if rejected_copy.ok { memory.bytes_destroy(invalid); return 13; } if rejected_copy.code != 2 { return 13; }
io.println("endian-ok");
return 0;
}
