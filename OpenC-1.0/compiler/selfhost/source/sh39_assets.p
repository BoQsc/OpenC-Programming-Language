import system.io;
import system.memory;
import system.text;

struct Sh39Asset {
    DBuffer name;
    DBuffer origin;
    DBuffer source_digest;
    DBuffer pixel_digest;
    DBuffer packed;
    usize source_bytes;
    u8 left;
    u8 top;
    u8 right;
    u8 bottom;
}

struct Sh39AssetBundle {
    ptr byte entries;
    usize count;
    usize packed;
}

unsafe void sh39_assets_destroy(ptr byte owner) {
    ref Sh39AssetBundle bundle = *reinterpret(ptr Sh39AssetBundle, owner);
    usize index = 0;
    while index < bundle.count {
        ref Sh39Asset entry = *reinterpret(ptr Sh39Asset, bundle.entries + index * size_of(Sh39Asset));
        d_buffer_destroy(entry.name); d_buffer_destroy(entry.origin); d_buffer_destroy(entry.source_digest);
        d_buffer_destroy(entry.pixel_digest); d_buffer_destroy(entry.packed); index = index + 1;
    }
    memory.free(bundle.entries); bundle.count = 0;
}

unsafe usize sh39_assets_png_integer(ptr byte data, usize offset) {
    return (cast(usize, *(data + offset)) << 24) | (cast(usize, *(data + offset + 1)) << 16) |
        (cast(usize, *(data + offset + 2)) << 8) | cast(usize, *(data + offset + 3));
}

unsafe bool sh39_assets_add(ref Sh39AssetBundle bundle, text root, text name, text origin) {
    if bundle.entries == null || bundle.count >= 64 || !sh39_resources_relative(name) ||
        !(starts_with_ascii(origin, 0, "icons/design-v1/source/") || starts_with_ascii(origin, 0, "icons/reference-v1/source/")) ||
        !sh39_resources_relative(origin) { return false; }
    usize earlier = 0;
    while earlier < bundle.count {
        ref Sh39Asset prior = *reinterpret(ptr Sh39Asset, bundle.entries + earlier * size_of(Sh39Asset));
        if d_buffer_text(prior.name) == name || d_buffer_text(prior.origin) == origin { return false; }
        earlier = earlier + 1;
    }
    DBuffer input = d_buffer_create(16777216);
    ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    if input.data == null || !sh39_resources_read(root, origin, 16777215, input) || input.length < 33 { return false; }
    if sh39_assets_png_integer(input.data, 0) != 2303741511 || sh39_assets_png_integer(input.data, 4) != 218765834 ||
        sh39_assets_png_integer(input.data, 8) != 13 || sh39_assets_png_integer(input.data, 12) != 1229472850 ||
        *(input.data + 24) != cast(byte, 8) || *(input.data + 25) != cast(byte, 6) { return false; }
    usize width = sh39_assets_png_integer(input.data, 16); usize height = sh39_assets_png_integer(input.data, 20);
    if width == 0 || height == 0 || width > 4096 || height > 4096 { return false; }
    DBuffer master = d_buffer_create(width * height * 4); DBuffer pixels = d_buffer_create(9216);
    ptr byte master_owner = reinterpret(ptr byte, &master); scope d_buffer_destroy_owner(master_owner);
    ptr byte pixels_owner = reinterpret(ptr byte, &pixels); scope d_buffer_destroy_owner(pixels_owner);
    usize decoded_width = 0; usize decoded_height = 0;
    if master.data == null || pixels.data == null ||
        !sh39_assets_decode(sh39_resources_join(root, origin), master, decoded_width, decoded_height) ||
        decoded_width != width || decoded_height != height { io.error("WIC decode failed: "); io.error(origin); io.error("\n"); return false; }
    u8[4] bounds = {0, 0, 0, 0};
    if !sh39_assets_resize(master, width, height, pixels, reinterpret(ptr byte, &bounds)) { return false; }
    ref Sh39Asset entry = *reinterpret(ptr Sh39Asset, bundle.entries + bundle.count * size_of(Sh39Asset));
    entry = Sh39Asset{name = d_buffer_create(text.byte_length(name) + 1), origin = d_buffer_create(text.byte_length(origin) + 1),
        source_digest = d_buffer_create(65), pixel_digest = d_buffer_create(65), packed = d_buffer_create(9408), source_bytes = input.length,
        left = bounds[0], top = bounds[1], right = bounds[2], bottom = bounds[3]};
    bundle.count = bundle.count + 1;
    if entry.name.data == null || entry.origin.data == null || entry.source_digest.data == null || entry.pixel_digest.data == null || entry.packed.data == null { return false; }
    d_put(entry.name, name); d_put(entry.origin, origin);
    winmd_sha256_hex(input.data, input.length, entry.source_digest);
    winmd_sha256_hex(pixels.data, pixels.length, entry.pixel_digest);
    if !sh39_resources_compress_compact(pixels.data, pixels.length, entry.packed) { return false; }
    DBuffer decoded = d_buffer_create(9216);
    ptr byte decoded_owner = reinterpret(ptr byte, &decoded); scope d_buffer_destroy_owner(decoded_owner);
    if !sh39_resources_decompress(entry.packed.data, entry.packed.length, 9216, decoded) || d_buffer_text(decoded) != d_buffer_text(pixels) { return false; }
    bundle.packed = bundle.packed + entry.packed.length;
    return entry.name.ok && entry.origin.ok && entry.source_digest.ok && entry.pixel_digest.ok;
}

unsafe bool sh39_assets_collect(ref Sh39AssetBundle bundle, text root, text relative) {
    DBuffer prompts = d_buffer_create(1048576);
    ptr byte prompts_owner = reinterpret(ptr byte, &prompts); scope d_buffer_destroy_owner(prompts_owner);
    if prompts.data == null || !sh39_resources_read(root, relative, 1048575, prompts) { return false; }
    text source = d_buffer_text(prompts);
    DBuffer schema = d_buffer_create(256); DBuffer license = d_buffer_create(64);
    bool descriptor = sh39_json_valid(source) && sh39_resources_string(source, "schema", schema) &&
        d_buffer_text(schema) == "openc.ui.icon-prompts.v1" && sh39_resources_string(source, "license", license) &&
        d_buffer_text(license) == "CC0-1.0";
    d_buffer_destroy(schema); d_buffer_destroy(license);
    if !descriptor { io.error("asset descriptor schema/license invalid: "); io.error(relative); io.error("\n"); return false; }
    TextSpan assets = sh39_resources_field(source, "assets");
    if assets.length == 0 { return false; }
    JsonState state = JsonState{cursor = assets.start, failed = false};
    if !project_json_take(source, state, 91) { return false; }
    while !state.failed {
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 93 { return true; }
        usize start = state.cursor; project_json_skip_value(source, state);
        if state.failed { return false; }
        text object = project_slice(source, start, state.cursor - start);
        DBuffer name = d_buffer_create(1024); DBuffer origin = d_buffer_create(2048);
        bool valid = name.data != null && origin.data != null && sh39_resources_string(object, "name", name) &&
            sh39_resources_string(object, "path", origin) && sh39_assets_add(bundle, root, d_buffer_text(name), d_buffer_text(origin));
        d_buffer_destroy(name); d_buffer_destroy(origin);
        if !valid { return false; }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 93 { return true; }
        if !project_json_take(source, state, 44) { return false; }
    }
    return false;
}

unsafe i32 sh39_assets_command() {
    text root = "."; bool check = false;
    if !sh39_resources_options(root, check) { io.error("usage: openc tool assets [--root=ROOT] [--check]\n"); return 64; }
    Sh39AssetBundle bundle = Sh39AssetBundle{entries = memory.alloc(64 * size_of(Sh39Asset)), count = 0, packed = 0};
    ptr byte owner = reinterpret(ptr byte, &bundle); scope sh39_assets_destroy(owner);
    if !sh39_assets_collect(bundle, root, "icons/design-v1/prompts.json") ||
        !sh39_assets_collect(bundle, root, "icons/reference-v1/prompts.json") { io.error("asset input/codec validation failed\n"); return 1; }
    io.print("icons="); io.print(bundle.count); io.print(" packed="); io.println(bundle.packed);
    if !sh39_assets_generate(bundle, root, check) { return 1; }
    return 0;
}
