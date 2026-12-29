import system.memory;
import system.text;

unsafe usize sh39_content_gate_rva(ref DBuffer image, usize rva) {
    bool valid = true; usize pe = cli_zip_read_u32(image.data, image.length, 60, valid);
    usize count = cli_zip_read_u16(image.data, image.length, pe + 6, valid);
    usize table = pe + 24 + cli_zip_read_u16(image.data, image.length, pe + 20, valid);
    usize index = 0;
    while valid && index < count {
        usize at = table + index * 40; usize size = cli_zip_read_u32(image.data, image.length, at + 8, valid);
        usize address = cli_zip_read_u32(image.data, image.length, at + 12, valid); usize raw = cli_zip_read_u32(image.data, image.length, at + 16, valid);
        usize offset = cli_zip_read_u32(image.data, image.length, at + 20, valid); if raw > size { size = raw; }
        if rva >= address && rva - address < size && offset + rva - address < image.length { return offset + rva - address; }
        index = index + 1;
    }
    return image.length;
}

unsafe bool sh39_content_gate_imports(text path, bool window) {
    DBuffer image = d_buffer_create(16777216); bool valid = sh39_content_gate_read(path, 16777216, image) && sh39_content_gate_pe(image);
    if !valid { d_buffer_destroy(image); return false; }
    usize pe = cli_zip_read_u32(image.data, image.length, 60, valid); usize rva = cli_zip_read_u32(image.data, image.length, pe + 144, valid);
    bool user32 = false; bool terminated = rva == 0; usize at = image.length;
    if rva != 0 { at = sh39_content_gate_rva(image, rva); }
    usize index = 0;
    while valid && !terminated && index < 128 {
        if at > image.length || image.length - at < 20 { valid = false; break; }
        bool empty = true; usize field = 0;
        while field < 5 { if cli_zip_read_u32(image.data, image.length, at + field * 4, valid) != 0 { empty = false; } field = field + 1; }
        if empty { terminated = true; break; }
        usize name_at = sh39_content_gate_rva(image, cli_zip_read_u32(image.data, image.length, at + 12, valid));
        DBuffer name = d_buffer_create(1024);
        while name_at < image.length && *(image.data + name_at) != cast(byte, 0) {
            u8 value = cast(u8, *(image.data + name_at)); if value >= 65 && value <= 90 { value = value + 32; }
            if value > 127 { valid = false; break; } d_put_byte(name, value); name_at = name_at + 1;
        }
        text dll = d_buffer_text(name);
        valid = valid && name.ok && name_at < image.length && (dll == "kernel32.dll" || dll == "user32.dll" || dll == "gdi32.dll" || dll == "advapi32.dll" || dll == "shell32.dll" || dll == "ole32.dll" || dll == "combase.dll");
        if dll == "user32.dll" { user32 = true; } d_buffer_destroy(name); at = at + 20; index = index + 1;
    }
    if window && !user32 {
        usize cursor = 0;
        while cursor + 20 <= image.length && !user32 {
            bool ascii = true; bool wide = true; text wanted = "user32.dll"; usize character = 0;
            while character < 10 {
                u8 first = cast(u8, *(image.data + cursor + character)); u8 second = cast(u8, *(image.data + cursor + character * 2));
                if first >= 65 && first <= 90 { first = first + 32; } if second >= 65 && second <= 90 { second = second + 32; }
                if first != byte_at_or_zero(wanted, character) { ascii = false; }
                if second != byte_at_or_zero(wanted, character) || *(image.data + cursor + character * 2 + 1) != cast(byte, 0) { wide = false; }
                character = character + 1;
            }
            user32 = ascii || wide; cursor = cursor + 1;
        }
    }
    d_buffer_destroy(image); return valid && terminated && (!window || user32);
}
