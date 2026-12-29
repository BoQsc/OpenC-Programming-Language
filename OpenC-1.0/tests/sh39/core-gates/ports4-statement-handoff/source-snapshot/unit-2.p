import system.memory;
import system.text;

unsafe bool sh39_size_layout(ptr byte data, usize length, ref usize table, ref usize count, ref usize headers) {
    bool valid = true;
    if length < 64 || cli_pe_u16(data, length, 0, valid) != 23117 { return false; }
    usize pe = cli_pe_u32(data, length, 60, valid);
    if pe > length || length - pe < 24 || cli_pe_u32(data, length, pe, valid) != 17744 { return false; }
    count = cli_pe_u16(data, length, pe + 6, valid);
    usize optional_size = cli_pe_u16(data, length, pe + 20, valid);
    if optional_size < 112 || optional_size > length - pe - 24 || count == 0 || count > 96 { return false; }
    usize magic = cli_pe_u16(data, length, pe + 24, valid);
    if magic != 523 && magic != 267 { return false; }
    table = pe + 24 + optional_size;
    headers = cli_pe_u32(data, length, pe + 84, valid);
    if table > length || count > (length - table) / 40 || headers < table + count * 40 || headers > length { return false; }
    usize index = 0; usize previous_end = headers;
    while valid && index < count {
        usize entry = table + index * 40;
        usize size = cli_pe_u32(data, length, entry + 16, valid);
        usize at = cli_pe_u32(data, length, entry + 20, valid);
        if size != 0 {
            if at < previous_end || at > length || size > length - at { return false; }
            previous_end = at + size;
        }
        usize name = 0;
        while name < 8 && *(data + entry + name) != cast(byte, 0) {
            u8 value = cast(u8, *(data + entry + name));
            if value < 32 || value > 126 { return false; }
            name = name + 1;
        }
        if name == 0 { return false; }
        index = index + 1;
    }
    return valid;
}

unsafe void sh39_size_sections(text input, usize expected, ref DBuffer report) {
    ptr byte data; usize length;
    status loaded = cli_coff_read_bounded_object(input, 33554432, out data, out length);
    if !loaded.ok {
        d_put(report, ",\"pe_section_layout_valid\":false,\"section_analysis\":\"unavailable-or-over-32-MiB-read-bound\",\"sections\":[]");
        return;
    }
    scope memory.free(data);
    usize table = 0; usize count = 0; usize headers = 0;
    bool valid = length == expected && sh39_size_layout(data, length, table, count, headers);
    d_put(report, ",\"pe_section_layout_valid\":");
    if valid { d_put(report, "true"); } else { d_put(report, "false"); }
    d_put(report, ",\"sections\":[");
    usize total = 0; usize index = 0;
    while valid && index < count {
        usize entry = table + index * 40; usize name_length = 0;
        while name_length < 8 && *(data + entry + name_length) != cast(byte, 0) { name_length = name_length + 1; }
        if index != 0 { d_put(report, ","); }
        d_put(report, "{\"name\":"); cli_json_text(report, text.from_utf8(data + entry, name_length));
        usize size = cli_pe_u32(data, length, entry + 16, valid);
        d_put(report, ",\"file_bytes\":"); d_put_usize(report, size);
        d_put(report, ",\"virtual_bytes\":"); d_put_usize(report, cli_pe_u32(data, length, entry + 8, valid));
        d_put(report, "}"); total = total + size; index = index + 1;
    }
    d_put(report, "]");
    if valid {
        d_put(report, ",\"headers_bytes\":"); d_put_usize(report, headers);
        d_put(report, ",\"section_file_bytes\":"); d_put_usize(report, total);
        d_put(report, ",\"padding_overlay_bytes\":"); d_put_usize(report, length - total - headers);
    }
}

unsafe void sh39_size_bundle(ref DBuffer report) {
    usize packed = 0; usize literals = 0; usize index = 0;
    while index < sh28_content_count() {
        packed = packed + sh28_content_packed_bytes(index);
        literals = literals + text.byte_length(sh28_content_packed(index));
        index = index + 1;
    }
    usize icon_packed = 0; usize icon_literals = 0; index = 0;
    while index < sh31_icon_count() {
        text data = sh31_icon_data(index);
        icon_packed = icon_packed + sh39_content_packed_size(data);
        icon_literals = icon_literals + text.byte_length(data); index = index + 1;
    }
    d_put(report, ",\"executing_image_resources\":{\"scope\":\"payload-bytes-within-rdata-not-an-additional-PE-section\",\"content_count\":");
    d_put_usize(report, sh28_content_count());
    d_put(report, ",\"content_decoded_bytes\":"); d_put_usize(report, sh28_content_total_decoded_bytes());
    d_put(report, ",\"content_packed_bytes\":"); d_put_usize(report, packed);
    d_put(report, ",\"content_literal_bytes\":"); d_put_usize(report, literals);
    d_put(report, ",\"icon_count\":"); d_put_usize(report, sh31_icon_count());
    d_put(report, ",\"icon_packed_bytes\":"); d_put_usize(report, icon_packed);
    d_put(report, ",\"icon_literal_bytes\":"); d_put_usize(report, icon_literals);
    d_put(report, "}");
}
