import system.memory;
import system.text;

external(c, "LoadLibraryExW") unsafe usize argument_loader_load(ptr byte name, usize file, u32 flags);
external(c, "GetProcAddress") unsafe usize argument_loader_symbol(usize library, ptr byte name);
external(c, "MultiByteToWideChar") unsafe i32 argument_loader_wide(u32 page, u32 flags, ptr byte input, i32 length, ptr byte output, i32 capacity);
unsafe usize sh28_platform_word(ptr byte value) { return 0; }
unsafe ptr byte sh28_platform_pointer(usize value) { return null; }
unsafe usize sh28_platform_call(usize address, ptr byte arguments, usize count) { return 0; }

unsafe i32 main() {
    text path = argument_loader_target(); usize length = text.byte_length(path); ptr byte input = sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &path)));
    i32 units = argument_loader_wide(65001, 8, input, cast(i32, length), null, 0); if units <= 0 { return 1; }
    ptr byte wide = memory.alloc((cast(usize, units) + 1) * 2); if wide == null { return 1; }
    if argument_loader_wide(65001, 8, input, cast(i32, length), wide, units) != units { return 1; }
    *(wide + cast(usize, units) * 2) = cast(byte, 0); *(wide + cast(usize, units) * 2 + 1) = cast(byte, 0);
    usize library = argument_loader_load(wide, 0, 2304); memory.free(wide); if library == 0 { return 1; }
    text name = "argument_host_entry"; ptr byte encoded = memory.alloc(20); text.copy_utf8_unchecked(encoded, name); *(encoded + 19) = cast(byte, 0);
    usize function = argument_loader_symbol(library, encoded); memory.free(encoded); if function == 0 { return 1; }
    usize[1] arguments = {library}; return cast(i32, sh28_platform_call(function, reinterpret(ptr byte, &arguments), 1));
}

text argument_loader_target() { return "C:\\Users\\windows10\\Documents\\OpenC Programming Language\\OpenC-1.0/tests/sh39/core-gates/observed-01-argument-snapshot/balance-host/host.dll"; }
