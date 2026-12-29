import system.file;
import system.io;
import system.path;
import system.process;
import system.text;

bool sh39_test_contains(text source, text needle) {
    usize cursor = 0;
    usize length = text.byte_length(source);
    usize count = text.byte_length(needle);
    while cursor <= length && count <= length - cursor {
        if starts_with_ascii(source, cursor, needle) { return true; }
        cursor = cursor + 1;
    }
    return false;
}

unsafe bool sh39_test_unit() {
    text source = "// café 🙂 export void fiction();\r\nimport system.memory;\r\nexternal(c, \"private\") void hidden();\r\nexport external(c, \"provider\") unsafe i32 visible(ref const memory.Bytes input);\r\nexport resource Owner { own ptr byte data; usize length; }\r\nexport enum u32 Choice { first = 2, second = 7 }\r\nexport const usize limit = 16;\r\nexport unsafe own Owner make(out usize count);\r\nexport i32 overload(i32 input) { return input; }\r\nexport i32 overload(u32 input) { return 0; }\r\n";
    Sh39MetadataUnit unit = sh39_unit_create(source);
    bool ok = unit.ok && unit.exports == 7 && unit.private_external == 1 && unit.members == 4;
    if !ok {
        io.print("unit ok="); io.print(unit.ok); io.print(" exports="); io.print(unit.exports);
        io.print(" private="); io.print(unit.private_external); io.print(" members="); io.println(unit.members);
    }
    DBuffer output = d_buffer_create(65536);
    usize node = 0;
    while node < unit.syntax.length {
        if sh39_unit_exported(unit, node) { sh39_put_declaration(unit, node, "system.fixture", output); }
        node = node + 1;
    }
    ok = ok && output.ok && sh39_test_contains(d_buffer_text(output), "\"return_type\": \"i32\"") &&
        sh39_test_contains(d_buffer_text(output), "\"type_spelling\": \"ref const memory.Bytes\"") &&
        sh39_test_contains(d_buffer_text(output), "\"source_line\": 4") &&
        sh39_test_contains(d_buffer_text(output), "\"name\": \"second\"") &&
        sh39_test_contains(d_buffer_text(output), "\"signature\": \"second = 7\"") &&
        sh39_test_contains(d_buffer_text(output), "\"returns_owned\": true") &&
        sh39_test_contains(d_buffer_text(output), "\"execution_verified\": false") &&
        !sh39_test_contains(d_buffer_text(output), "fiction") && !sh39_test_contains(d_buffer_text(output), "hidden");
    if !ok { io.println(d_buffer_text(output)); }
    d_buffer_destroy(output); sh39_unit_destroy(unit);
    DBuffer digest = d_buffer_create(64);
    sh39_sha_text("abc", digest);
    ok = ok && d_buffer_text(digest) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
    d_buffer_destroy(digest);
    return ok;
}

unsafe bool sh39_test_projection_size() {
    DBuffer source = d_buffer_create(1049600);
    d_put(source, "/* export void comment_only(); ");
    usize index = 0;
    while index < 1048576 { d_put_byte(source, 120); index = index + 1; }
    d_put(source, " */\nexport text raw_module_name() { return \"fixture\"; }\nexport usize raw_record_count() { return 60000; }\nexport usize raw_type_count() { return 64; }\nexport usize raw_function_count() { return 22; }\n");
    Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(source));
    bool ok = source.ok && unit.ok && unit.exports == 4 && unit.tokens.capacity < 256;
    d_buffer_destroy(source); sh39_unit_destroy(unit);
    DBuffer embedded = d_buffer_create(3147000); d_put(embedded, "import system.memory;\n/* ");
    index = 0; while index < 3145728 { d_put_byte(embedded, 120); index = index + 1; }
    d_put(embedded, " */\nexport usize retained() { return 7; }\n");
    Sh39MetadataUnit after_import = sh39_unit_create(d_buffer_text(embedded));
    ok = ok && embedded.ok && after_import.ok && after_import.exports == 1 && after_import.tokens.capacity < 64;
    d_buffer_destroy(embedded); sh39_unit_destroy(after_import); return ok;
}

unsafe bool sh39_test_negative() {
    Sh39MetadataUnit conditional = sh39_unit_create("when true { export void conditional(); }");
    bool ok = !conditional.ok;
    sh39_unit_destroy(conditional);
    Sh39MetadataUnit malformed = sh39_unit_create("export i32 broken( { return 1; }");
    ok = ok && !malformed.ok; sh39_unit_destroy(malformed);
    Sh39MetadataUnit unclosed = sh39_unit_create("/* unfinished export void fake();");
    ok = ok && !unclosed.ok; sh39_unit_destroy(unclosed);
    Sh39MetadataUnit lexical = sh39_unit_create("export text broken() { return \"\\q\\q\\q\\q\"; }");
    ok = ok && !lexical.ok; sh39_unit_destroy(lexical);
    Sh39MetadataUnit numeric = sh39_unit_create("export const usize bad = 0x___z;");
    ok = ok && !numeric.ok; sh39_unit_destroy(numeric);
    ok = ok && sh39_relative_path("system.fixture/source/fixture.p") &&
        !sh39_relative_path("../fixture.p") && !sh39_relative_path("C:/fixture.p") &&
        !sh39_relative_path("a//fixture.p") && !sh39_relative_path("a/./fixture.p") &&
        !sh39_relative_path("a\\fixture.p");
    DBuffer escaped = d_buffer_create(128);
    sh39_json_text(escaped, "café 🙂\n\t\"\\");
    ok = ok && d_buffer_text(escaped) == "\"café 🙂\\n\\t\\\"\\\\\"";
    d_buffer_destroy(escaped);
    return ok;
}

unsafe bool sh39_test_drift(text folder) {
    text filename = path.join(folder, "native-reference-check.txt");
    status seeded = file.write_text(filename, "sentinel\n");
    if !seeded.ok { return false; }
    DBuffer expected = d_buffer_create(128);
    d_put(expected, "sentinel\n");
    bool ok = sh39_reference_output(filename, expected, true);
    d_put(expected, "changed\n");
    ok = ok && !sh39_reference_output(filename, expected, true);
    text retained;
    status read = file.read_text(filename, out retained);
    if !read.ok { d_buffer_destroy(expected); return false; }
    ok = ok && retained == "sentinel\n";
    d_buffer_destroy(expected);
    return ok;
}

unsafe bool sh39_test_regeneration(text folder) {
    text source_path = path.join(folder, "fixture.p");
    text project_path = path.join(folder, "fixture.project.json");
    status source_written = file.write_text(source_path, "export struct Pair { i32 left; i32 right; }\nexport i32 answer() { return 7; }\n");
    if !source_written.ok { return false; }
    status project_written = file.write_text(project_path, "{\"modules\":{\"system.fixture\":[\"fixture.p\"]}}\n");
    if !project_written.ok { return false; }
    DBuffer first = d_buffer_create(65536); DBuffer catalog = d_buffer_create(65536);
    bool ok = sh39_reference_inventory(project_path, first, catalog);
    ok = ok && sh39_test_contains(d_buffer_text(first), "\"declarations\": 2") &&
        sh39_test_contains(d_buffer_text(catalog), "export i32 answer();");
    status changed = file.write_text(source_path, "export struct Pair { i32 left; i32 right; }\nexport i32 changed() { return 9; }\n");
    if !changed.ok { d_buffer_destroy(first); d_buffer_destroy(catalog); return false; }
    DBuffer second = d_buffer_create(65536); catalog.length = 0;
    ok = ok && sh39_reference_inventory(project_path, second, catalog) &&
        d_buffer_text(first) != d_buffer_text(second) &&
        sh39_test_contains(d_buffer_text(catalog), "export i32 changed();") &&
        !sh39_test_contains(d_buffer_text(catalog), "export i32 answer();");
    d_buffer_destroy(first); d_buffer_destroy(second); d_buffer_destroy(catalog);
    return ok;
}

unsafe bool sh39_test_mutable_paths(text folder) {
    status first = file.write_text(sh39_reference_path(folder, "input-a.txt"), "first input\n");
    if !first.ok { return false; }
    status second = file.write_text(sh39_reference_path(folder, "input-b.txt"), "second input\n");
    if !second.ok { return false; }
    DBuffer name = d_buffer_create(32); DBuffer value = d_buffer_create(128);
    d_put(name, "input-a.txt");
    bool ok = sh39_ref_read(folder, d_buffer_text(name), 128, value) && d_buffer_text(value) == "first input\n";
    name.length = 0; value.length = 0; d_put(name, "input-b.txt");
    ok = ok && sh39_ref_read(folder, d_buffer_text(name), 128, value) && d_buffer_text(value) == "second input\n";
    d_buffer_destroy(name); d_buffer_destroy(value); return ok;
}

unsafe bool sh39_test_pipeline(text root, text destination) {
    Sh39ReferenceOutputs foundations = sh39_ref_outputs();
    bool ok = sh39_reference_foundations(root, foundations) && foundations.records.length == 19;
    if ok { ok = sh39_ref_publish(destination, foundations, false); }
    sh39_ref_outputs_destroy(foundations);
    Sh39ReferenceOutputs regenerated = sh39_ref_outputs();
    ok = ok && sh39_reference_foundations(root, regenerated);
    if ok { ok = sh39_ref_publish(destination, regenerated, true); }
    sh39_ref_outputs_destroy(regenerated);
    Sh39ReferenceOutputs guides = sh39_ref_outputs();
    ok = ok && sh39_reference_guides(root, guides) && guides.records.length == 4;
    if ok { ok = sh39_ref_publish(destination, guides, false); }
    sh39_ref_outputs_destroy(guides);
    Sh39ReferenceOutputs checked = sh39_ref_outputs();
    ok = ok && sh39_reference_guides(root, checked);
    if ok { ok = sh39_ref_publish(destination, checked, true); }
    sh39_ref_outputs_destroy(checked);
    return ok;
}

unsafe i32 main() {
    if process.argument_count() == 3 && process.argument(0) == "--pipeline" {
        if !sh39_test_pipeline(process.argument(1), process.argument(2)) { return 5; }
        io.println("SH39 foundations/guides native regeneration CHECK PASS"); return 0;
    }
    if process.argument_count() != 1 { io.error("provide an existing disposable output directory\n"); return 64; }
    if !sh39_test_unit() { io.error("metadata unit fixture failed\n"); return 1; }
    if !sh39_test_projection_size() { io.error("large raw projection declaration fixture failed\n"); return 7; }
    if !sh39_test_negative() { io.error("metadata negative fixture failed\n"); return 2; }
    if !sh39_test_drift(process.argument(0)) { io.error("read-only drift fixture failed\n"); return 3; }
    if !sh39_test_regeneration(process.argument(0)) { io.error("real input regeneration fixture failed\n"); return 4; }
    if !sh39_test_mutable_paths(process.argument(0)) { io.error("mutable path input fixture failed\n"); return 6; }
    io.println("SH39 native reference fixtures PASS (not runtime API qualification)");
    return 0;
}
