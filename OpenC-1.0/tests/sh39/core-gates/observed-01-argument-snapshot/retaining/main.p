import system.memory;
import system.text;

external(c, "LoadLibraryExW") unsafe usize argument_retaining_load(ptr byte name, usize file, u32 flags);

export unsafe usize snapshot_count() {
    text name = "shell32.dll"; ptr byte wide = memory.alloc(24); usize index = 0;
    while index < 11 { *(wide + index * 2) = cast(byte, text.byte_at_unchecked(name, index)); *(wide + index * 2 + 1) = cast(byte, 0); index = index + 1; }
    *(wide + 22) = cast(byte, 0); *(wide + 23) = cast(byte, 0); usize handle = argument_retaining_load(wide, 0, 2048); memory.free(wide); if handle != 0 { return 0; } return 1;
}

i32 main() { return 0; }
