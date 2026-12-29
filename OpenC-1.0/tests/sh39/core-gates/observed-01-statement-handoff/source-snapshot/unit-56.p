import system.memory;
import system.text;

unsafe usize sh39_assets_method(usize object, usize slot) {
    if object == 0 { return 0; }
    ptr byte instance = sh28_platform_pointer(object);
    ptr byte table = sh28_platform_pointer(read_usize(instance, 0));
    if table == null { return 0; }
    return read_usize(table, slot * 8);
}

unsafe usize sh39_assets_call(usize function, usize count, usize first, usize second, usize third,
    usize fourth, usize fifth, usize sixth) {
    if function == 0 || count > 6 { return 2147500037; }
    usize[6] arguments = {first, second, third, fourth, fifth, sixth};
    return sh28_platform_call(function, reinterpret(ptr byte, &arguments), count) & 4294967295;
}

unsafe void sh39_assets_release(usize object) {
    if object != 0 { sh39_assets_call(sh39_assets_method(object, 2), 1, object, 0, 0, 0, 0, 0); }
}

unsafe bool sh39_assets_decode(text filename, ref DBuffer pixels, ref usize width, ref usize height) {
    usize ole; usize codecs;
    status opened_ole = sh28_platform_library_open("ole32.dll", out ole);
    if !opened_ole.ok { return false; }
    scope sh28_platform_library_close(ole);
    status opened_codecs = sh28_platform_library_open("windowscodecs.dll", out codecs);
    if !opened_codecs.ok { return false; }
    scope sh28_platform_library_close(codecs);
    usize initialize; usize uninitialize; usize create; usize convert;
    status got_initialize = sh28_platform_symbol(ole, "CoInitializeEx", out initialize);
    status got_uninitialize = sh28_platform_symbol(ole, "CoUninitialize", out uninitialize);
    status got_create = sh28_platform_symbol(ole, "CoCreateInstance", out create);
    status got_convert = sh28_platform_symbol(codecs, "WICConvertBitmapSource", out convert);
    if !got_initialize.ok || !got_uninitialize.ok || !got_create.ok || !got_convert.ok { return false; }
    usize initialized = sh39_assets_call(initialize, 2, 0, 2, 0, 0, 0, 0);
    if initialized != 0 && initialized != 1 && initialized != 2147549446 { return false; }
    bool owns_com = initialized < 2;
    scope sh39_assets_com_end(uninitialize, owns_com);
    u32[4] class_id = {3402297954, 1175819120, 1436498849, 172808761};
    u32[4] interface_id = {3965634729, 1125434261, 3612637084, 1895773609};
    u32[4] bgra = {1876804388, 1274957315, 2000520625, 264867190};
    usize factory = 0;
    usize result = sh39_assets_call(create, 5, sh28_platform_word(reinterpret(ptr byte, &class_id)), 0, 1,
        sh28_platform_word(reinterpret(ptr byte, &interface_id)), sh28_platform_word(reinterpret(ptr byte, &factory)), 0);
    if result >= 2147483648 || factory == 0 { return false; }
    scope sh39_assets_release(factory);
    ptr byte wide = sh28_platform_utf16(filename);
    if wide == null { return false; }
    scope memory.free(wide);
    usize decoder = 0;
    result = sh39_assets_call(sh39_assets_method(factory, 3), 6, factory, sh28_platform_word(wide), 0,
        2147483648, 0, sh28_platform_word(reinterpret(ptr byte, &decoder)));
    if result >= 2147483648 || decoder == 0 { return false; }
    scope sh39_assets_release(decoder);
    usize frame = 0;
    result = sh39_assets_call(sh39_assets_method(decoder, 13), 3, decoder, 0,
        sh28_platform_word(reinterpret(ptr byte, &frame)), 0, 0, 0);
    if result >= 2147483648 || frame == 0 { return false; }
    scope sh39_assets_release(frame);
    u32 decoded_width = 0; u32 decoded_height = 0;
    result = sh39_assets_call(sh39_assets_method(frame, 3), 3, frame,
        sh28_platform_word(reinterpret(ptr byte, &decoded_width)), sh28_platform_word(reinterpret(ptr byte, &decoded_height)), 0, 0, 0);
    if result >= 2147483648 || decoded_width == 0 || decoded_height == 0 || decoded_width > 4096 || decoded_height > 4096 { return false; }
    usize size = cast(usize, decoded_width) * cast(usize, decoded_height) * 4;
    if size > pixels.capacity || pixels.data == null { return false; }
    usize converted = 0;
    result = sh39_assets_call(convert, 3, sh28_platform_word(reinterpret(ptr byte, &bgra)), frame,
        sh28_platform_word(reinterpret(ptr byte, &converted)), 0, 0, 0);
    if result >= 2147483648 || converted == 0 { return false; }
    scope sh39_assets_release(converted);
    result = sh39_assets_call(sh39_assets_method(converted, 7), 5, converted, 0,
        cast(usize, decoded_width) * 4, size, sh28_platform_word(pixels.data), 0);
    if result >= 2147483648 { return false; }
    pixels.length = size; width = cast(usize, decoded_width); height = cast(usize, decoded_height);
    return true;
}

unsafe void sh39_assets_com_end(usize function, bool owned) {
    if owned { sh39_assets_call(function, 0, 0, 0, 0, 0, 0, 0); }
}
