import system.memory;
import system.text;

text sh39_resources_expected_codec_hash(usize index) {
    if index == 0 { return "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"; }
    if index == 1 { return "9d8c61fe4b159eeccf42555888fbd5c5f39da635b19b812b131f475bd0c56a7a"; }
    if index == 2 { return "bc8917f2dd230f06706b3f761d43e9a82329c168a566f892e9d23abd52fb0b07"; }
    if index == 3 { return "ee961b3ac35268f0bbade82451366ff3519e43b62b13b8a40ff49f0e9ed1b79a"; }
    if index == 4 { return "1b0fe752919bbb300280de6c4685b4c56223ac248af21d7e1ba0d5ddd177b681"; }
    if index == 5 { return "1ba3a833be97c975fa5998499e58a55b836eeebb94b16f8626528c16d51524ef"; }
    if index == 6 { return "903cc2453355a629a55dae8bb6536749e1a11d44448ee1196fbf5c7665bd39ac"; }
    return "";
}

unsafe bool sh39_resources_codec_tests() {
    usize[7] lengths = {0, 6, 128, 129, 4096, 262144, 80000};
    usize[7] packed_lengths = {0, 5, 129, 131, 98, 264192, 2856};
    usize scenario = 0;
    while scenario < 7 {
        usize length = lengths[scenario];
        DBuffer raw = d_buffer_create(length + 1); DBuffer packed = d_buffer_create(length + length / 128 + 16);
        DBuffer decoded = d_buffer_create(length + 1); DBuffer digest = d_buffer_create(65);
        if raw.data == null || packed.data == null || decoded.data == null || digest.data == null { return false; }
        usize index = 0; usize seed = 123456789;
        while index < length {
            usize value = 0;
            if scenario == 1 { value = 97; }
            if scenario == 2 || scenario == 3 { value = index; }
            if scenario == 5 { seed = (seed * 1664525 + 1013904223) & 4294967295; value = seed >> 24; }
            if scenario == 6 {
                value = 97 + index % 4;
                if index % 4 == 3 { value = (index / 4) % 256; }
            }
            d_put_byte(raw, cast(u8, value)); index = index + 1;
        }
        bool valid = sh39_resources_compress(raw.data, raw.length, packed);
        winmd_sha256_hex(packed.data, packed.length, digest);
        valid = valid && packed.length == packed_lengths[scenario] && d_buffer_text(digest) == sh39_resources_expected_codec_hash(scenario) &&
            sh39_resources_decompress(packed.data, packed.length, length, decoded) && d_buffer_text(raw) == d_buffer_text(decoded);
        d_buffer_destroy(raw); d_buffer_destroy(packed); d_buffer_destroy(decoded); d_buffer_destroy(digest);
        if !valid { return false; }
        scenario = scenario + 1;
    }
    DBuffer malformed = d_buffer_create(8); DBuffer result = d_buffer_create(32);
    d_put_byte(malformed, 128); d_put_byte(malformed, 0); d_put_byte(malformed, 0);
    bool final_valid = !sh39_resources_decompress(malformed.data, malformed.length, 3, result);
    malformed.length = 1;
    final_valid = final_valid && !sh39_resources_decompress(malformed.data, malformed.length, 3, result);
    malformed.length = 0; d_put_byte(malformed, 127); d_put_byte(malformed, 97);
    final_valid = final_valid && !sh39_resources_decompress(malformed.data, malformed.length, 128, result);
    malformed.length = 0; d_put_byte(malformed, 0); d_put_byte(malformed, 97);
    final_valid = final_valid && !sh39_resources_decompress(malformed.data, malformed.length, 0, result);
    d_buffer_destroy(malformed); d_buffer_destroy(result);
    DBuffer literal_packed = d_buffer_create(8); DBuffer literal = d_buffer_create(32);
    d_put_byte(literal_packed, 0); d_put_byte(literal_packed, 97); d_put_byte(literal_packed, 130); d_put_byte(literal_packed, 1); d_put_byte(literal_packed, 0);
    sh39_resources_base64(literal, literal_packed.data, literal_packed.length);
    final_valid = final_valid && literal.ok && d_buffer_text(literal) == "b64:AGGCAQA=";
    d_buffer_destroy(literal_packed); d_buffer_destroy(literal);
    return final_valid;
}

