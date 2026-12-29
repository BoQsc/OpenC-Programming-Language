import system.memory;
import system.text;

// Byte-for-byte construction of verify_sh38_binary.pe_fixture (2048 bytes).
unsafe void sh39_programs38_pe_word(ref DBuffer data, usize at, usize count, u64 value) {
    usize index = 0; while index < count { *(data.data + at + index) = cast(byte, value & 255); value = value >> 8; index = index + 1; }
}
unsafe void sh39_programs38_pe_text(ref DBuffer data, usize at, text value) {
    usize index = 0; while index < text.byte_length(value) { *(data.data + at + index) = cast(byte, byte_at_or_zero(value, index)); index = index + 1; }
}
unsafe DBuffer sh39_programs38_pe_fixture() {
    DBuffer data = d_buffer_create(2048); usize index = 0; while index < 2048 { d_put_byte(data, 0); index = index + 1; }
    sh39_programs38_pe_text(data, 0, "MZ"); sh39_programs38_pe_word(data, 60, 4, 128); sh39_programs38_pe_text(data, 128, "PE");
    sh39_programs38_pe_word(data, 132, 2, 34404); sh39_programs38_pe_word(data, 134, 2, 1); sh39_programs38_pe_word(data, 148, 2, 240); sh39_programs38_pe_word(data, 150, 2, 8226);
    sh39_programs38_pe_word(data, 152, 2, 523); sh39_programs38_pe_word(data, 168, 4, 4864); sh39_programs38_pe_word(data, 176, 8, 5368709120);
    sh39_programs38_pe_word(data, 184, 4, 4096); sh39_programs38_pe_word(data, 188, 4, 512); sh39_programs38_pe_word(data, 208, 4, 8192); sh39_programs38_pe_word(data, 212, 4, 512);
    sh39_programs38_pe_word(data, 260, 4, 16); sh39_programs38_pe_word(data, 264, 4, 4608); sh39_programs38_pe_word(data, 268, 4, 192); sh39_programs38_pe_word(data, 272, 4, 4352); sh39_programs38_pe_word(data, 276, 4, 40);
    sh39_programs38_pe_text(data, 392, ".rdata"); sh39_programs38_pe_word(data, 400, 4, 1536); sh39_programs38_pe_word(data, 404, 4, 4096); sh39_programs38_pe_word(data, 408, 4, 1536); sh39_programs38_pe_word(data, 412, 4, 512); sh39_programs38_pe_word(data, 428, 4, 1073741888);
    sh39_programs38_pe_word(data, 768, 4, 4448); sh39_programs38_pe_word(data, 780, 4, 4416); sh39_programs38_pe_word(data, 784, 4, 4480); sh39_programs38_pe_text(data, 832, "KERNEL32.dll");
    sh39_programs38_pe_word(data, 864, 8, 4512); sh39_programs38_pe_word(data, 872, 8, 9223372036854775825); sh39_programs38_pe_word(data, 896, 8, 4512); sh39_programs38_pe_word(data, 904, 8, 9223372036854775825); sh39_programs38_pe_text(data, 930, "ExitProcess");
    sh39_programs38_pe_word(data, 1036, 4, 4672); sh39_programs38_pe_word(data, 1040, 4, 7); sh39_programs38_pe_word(data, 1044, 4, 2); sh39_programs38_pe_word(data, 1048, 4, 1); sh39_programs38_pe_word(data, 1052, 4, 4704); sh39_programs38_pe_word(data, 1056, 4, 4720); sh39_programs38_pe_word(data, 1060, 4, 4736);
    sh39_programs38_pe_text(data, 1088, "example.dll"); sh39_programs38_pe_word(data, 1120, 4, 4864); sh39_programs38_pe_word(data, 1124, 4, 4768); sh39_programs38_pe_word(data, 1136, 4, 4752); sh39_programs38_pe_text(data, 1168, "hello"); sh39_programs38_pe_text(data, 1184, "OTHER.forward"); return data;
}
