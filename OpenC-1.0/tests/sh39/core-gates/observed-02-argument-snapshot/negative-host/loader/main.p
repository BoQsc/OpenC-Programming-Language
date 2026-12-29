import system.memory;
import system.text;

unsafe usize argument_loader_load(ptr byte name, usize file, u32 flags) {
    usize[3] arguments = {sh28_platform_word(name), cast(usize, file), cast(usize, flags)};
    return argument_api("LoadLibraryExW", reinterpret(ptr byte, &arguments), 3);
}
unsafe usize argument_loader_symbol(usize library, ptr byte name) {
    usize[2] arguments = {cast(usize, library), sh28_platform_word(name)};
    return argument_api("GetProcAddress", reinterpret(ptr byte, &arguments), 2);
}
unsafe i32 argument_loader_wide(u32 page, u32 flags, ptr byte input, i32 length, ptr byte output, i32 capacity) {
    usize[6] arguments = {cast(usize, page), cast(usize, flags), sh28_platform_word(input), reinterpret(usize, cast(isize, length)), sh28_platform_word(output), reinterpret(usize, cast(isize, capacity))};
    return cast(i32, argument_api("MultiByteToWideChar", reinterpret(ptr byte, &arguments), 6));
}

unsafe i32 main() {
    ptr byte wide = sh28_platform_utf16(argument_loader_target()); if wide == null { return 1; }
    usize library = argument_loader_load(wide, 0, 2304); memory.free(wide); if library == 0 { return 1; }
    text name = "argument_host_entry"; ptr byte encoded = memory.alloc(20); text.copy_utf8_unchecked(encoded, name); *(encoded + 19) = cast(byte, 0);
    usize function = argument_loader_symbol(library, encoded); memory.free(encoded); if function == 0 { return 1; }
    usize[1] arguments = {library}; return cast(i32, sh28_platform_call(function, reinterpret(ptr byte, &arguments), 1));
}

text argument_loader_target() { return "C:\\Users\\windows10\\Documents\\OpenC Programming Language\\OpenC-1.0/tests/sh39/core-gates/observed-02-argument-snapshot/negative-host/host.dll"; }
