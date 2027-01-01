import system.io;
import system.process;

unsafe bool sh39_production_contracts() {
    text base = "{\"schema\":\"openc.native_build_timings.v1\",\"status\":\"PASS\",\"cache_modes\":{\"object_enabled\":false,\"frontend_enabled\":false}}";
    DBuffer changed = d_buffer_create(4096); bool passed = sh39_production_cache_cold(base);
    text[6] before = {"\"cache_modes\"", "\"object_enabled\":false", "\"frontend_enabled\":false", "\"status\":\"PASS\"", "\"object_enabled\":false", "\"frontend_enabled\":false"};
    text[6] after = {"\"missing_modes\"", "\"object_enabled\":true", "\"frontend_enabled\":true", "\"status\":\"FAIL\"", "\"object_enabled\":\"false\"", "\"frontend_enabled\":null"}; usize index = 0;
    while index < 6 { changed.length = 0; sh39_library_replace(changed, base, before[index], after[index]); passed = passed && changed.ok && !sh39_production_cache_cold(d_buffer_text(changed)); index = index + 1; }
    text enabled = "{\"schema\":\"openc.native_build_timings.v1\",\"status\":\"PASS\",\"cache_modes\":{\"object_enabled\":true,\"frontend_enabled\":true},\"object_cache\":{\"hits\":0},\"frontend_cache\":{\"predeclare_hits\":0,\"resolution_hits\":0}}";
    passed = passed && sh39_production_cache_cold(enabled);
    text[3] hit_fields = {"\"hits\":0", "\"predeclare_hits\":0", "\"resolution_hits\":0"}; index = 0;
    while index < 3 { changed.length = 0; sh39_library_replace(changed, enabled, hit_fields[index], "\"unexpected_cache_hit\":1"); passed = passed && changed.ok && !sh39_production_cache_cold(d_buffer_text(changed)); index = index + 1; }
    DBuffer openc = d_buffer_create(4096); DBuffer c_source = d_buffer_create(4096); DBuffer d_source = d_buffer_create(4096);
    i64 expected = sh39_retention_function(openc, 0, 3, true, 0);
    text golden = "long long sh27_work_000000(long long value) {\n    if (value % 2 == 0) {\n        value = value + 4;\n    } else {\n        value = value - 4;\n    }\n    long long cursor_1 = 0;\n    while (cursor_1 < 2) {\n        value = value + cursor_1 + 5;\n        cursor_1 = cursor_1 + 1;\n    }\n    value = value - 3;\n    return value;\n}\n\n";
    passed = passed && expected == 12 && sh39_production_translate(d_buffer_text(openc), 1, c_source) && d_buffer_text(c_source) == golden && sh39_production_translate(d_buffer_text(openc), 2, d_source);
    changed.length = 0; sh39_library_replace(changed, golden, "long long", "long"); passed = passed && changed.ok && d_buffer_text(d_source) == d_buffer_text(changed);
    text request = "{\"schema\":\"openc.sh39.production_corpus_request.v1\",\"root\":\".\",\"output\":\"fresh\",\"compiler\":\"openc.exe\",\"comparators\":{\"msvc\":null,\"clang\":null,\"ldc\":null,\"dmd\":null},\"runs\":20,\"source_chunks\":\"auto\"}";
    passed = passed && sh39_production_shape(request);
    text invalid_before = "\"runs\":20\0\"runs\":20\0\"runs\":20\0\"source_chunks\":\"auto\"\0\"root\":\".\"\0\"dmd\":null\0\"compiler\":\"openc.exe\"\0\"output\":\"fresh\"\0\"schema\":\"openc.sh39.production_corpus_request.v1\"\0";
    text invalid_after = "\"runs\":2\0\"runs\":32\0\"runs\":\"20\"\0\"source_chunks\":3\0\"root\":\"\"\0\"dmd\":12\0\"compiler\":null\0\"output\":\"fresh\",\"output\":\"other\"\0\"schema\":\"unknown\"\0"; index = 0;
    while index < 9 { changed.length = 0; sh39_library_replace(changed, request, sh39_ci_table_value(invalid_before, index), sh39_ci_table_value(invalid_after, index)); passed = passed && changed.ok && !sh39_production_shape(d_buffer_text(changed)); index = index + 1; }
    d_buffer_destroy(changed); d_buffer_destroy(openc); d_buffer_destroy(c_source); d_buffer_destroy(d_source); return passed;
}

unsafe i32 sh39_production_check_command() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_production_contracts() { io.error("production corpus/cache contracts: FAIL\n"); return 1; }
    io.println("production corpus/cache contracts: PASS"); return 0;
}
