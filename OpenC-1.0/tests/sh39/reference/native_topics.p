import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_topics_test_json() {
    Sh39ReferenceJson document = sh39_jcreate("{\"long\":\"a long cached value\",\"short\":\"x\",\"unicode\":\"\\uD83D\\uDE42\",\"nul\":\"a\\u0000b\"}");
    bool ok = document.ok && sh39_jget(document, 0, "long") == "a long cached value" && sh39_jget(document, 0, "short") == "x" && sh39_jget(document, 0, "long") == "a long cached value" && sh39_jget(document, 0, "unicode") == "🙂" && text.byte_length(sh39_jget(document, 0, "nul")) == 3;
    sh39_jdestroy(document);
    Sh39ReferenceJson malformed = sh39_jcreate("{\"a\": [1,]}"); ok = ok && !malformed.ok; sh39_jdestroy(malformed);
    Sh39ReferenceJson duplicate = sh39_jcreate("{\"a\": 1, \"a\": 2}"); sh39_jfield(duplicate, 0, "a"); ok = ok && !duplicate.ok; sh39_jdestroy(duplicate);
    return ok;
}

unsafe bool sh39_topics_test_plain() {
    DBuffer output = d_buffer_create(4096);
    sh39_topics_plain("# Heading\n\n<a id=\"sample.fn\"></a>\n\n### OPENC-SAMPLE-001 Rule\n\n```openc\ntext value = \"**all** `bytes`\";\n```\n", output);
    bool ok = native_contains(d_buffer_text(output), "[anchor:sample.fn]") && native_contains(d_buffer_text(output), "[anchor:OPENC-SAMPLE-001]") && native_contains(d_buffer_text(output), "text value = \"**all** `bytes`\";");
    ok = ok && sh39_links_anchor("# Same\n\n# Same\n", "same-1") && !sh39_links_anchor("```text\n# Fake\n```\n", "fake");
    DBuffer path = d_buffer_create(512); ok = ok && sh39_links_resolve("docs/reference/a.md", "../../README.md", path) && d_buffer_text(path) == "README.md";
    path.length = 0; ok = ok && !sh39_links_resolve("docs/a.md", "../../../secret", path);
    d_buffer_destroy(path); d_buffer_destroy(output); return ok;
}

unsafe bool sh39_topics_test_core(text root, text destination, bool check) {
    Sh39ReferenceBuild build = sh39_topics_create(); sh39_topics_core(root, build);
    bool ok = build.ok && build.core_chapters == 21 && build.core_rules == 466 && build.alias_count == 466;
    text body = sh39_topics_read(root, "docs/REFERENCE.md", build);
    sh39_topics_add(build, "reference", "Full reference", "docs/REFERENCE.md", "", body, "topic", false);
    if ok { sh39_topics_finish(build); sh39_topics_manifest(build); ok = build.ok; }
    usize index = sh39_ref_lookup(build.outputs, "docs/reference/sh29/resources/index.tsv");
    ok = ok && index < build.outputs.records.length && starts_with_ascii(sh39_ref_value(build.outputs, index), 0, "reference\tFull reference\t");
    usize alias_index = 0;
    while ok && alias_index < build.alias_count {
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + alias_index * size_of(Sh39ReferenceAlias)));
        ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + alias.topic * size_of(Sh39ReferenceTopic)));
        ok = alias.start < text.byte_length(topic.page) && alias.length <= text.byte_length(topic.page) - alias.start; alias_index = alias_index + 1;
    }
    if ok { ok = sh39_ref_publish(destination, build.outputs, check); }
    if !ok { io.print("Core component: chapters="); io.print(build.core_chapters); io.print(" rules="); io.print(build.core_rules); io.print(" aliases="); io.print(build.alias_count); io.print(" ok="); io.println(build.ok); }
    sh39_topics_destroy(build); return ok;
}

unsafe bool sh39_topics_test_commands(text root) {
    Sh39ReferenceBuild build = sh39_topics_create(); DBuffer descriptor = d_buffer_create(4194304);
    sh39_commands_refresh(root, build, descriptor); Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(descriptor));
    usize names = sh39_jfield(document, 0, "dispatch_names");
    bool ok = build.ok && document.ok && sh39_guide_allowed(document, names, "tool") && sh39_jcount(document, sh39_jfield(document, 0, "bindings")) == 19 && sh39_jcount(document, sh39_jfield(document, 0, "parser_sources")) > 20;
    if !ok { io.error("native frontend command observation failed\n"); }
    sh39_jdestroy(document); d_buffer_destroy(descriptor); sh39_topics_destroy(build); return ok;
}

unsafe bool sh39_topics_test_json_arenas() {
    DBuffer wide = d_buffer_create(1048600); d_put(wide, "[\""); usize index = 0;
    while index < 1048576 { d_put_byte(wide, 120); index = index + 1; } d_put(wide, "\"]");
    Sh39ReferenceJson sparse = sh39_jcreate(d_buffer_text(wide));
    bool ok = wide.ok && sparse.ok && sparse.nodes.length == 2 && sparse.nodes.capacity == 256;
    sh39_jdestroy(sparse); d_buffer_destroy(wide);
    DBuffer dense = d_buffer_create(65536); d_put(dense, "["); index = 0;
    while index < 600 { if index != 0 { d_put(dense, ","); } d_put(dense, "{\"name\":\"retained\"}"); index = index + 1; } d_put(dense, "]");
    Sh39ReferenceJson grown = sh39_jcreate(d_buffer_text(dense));
    ok = ok && dense.ok && grown.ok && sh39_jcount(grown, 0) == 600 && grown.nodes.length == 1801 && grown.nodes.capacity == 2048 &&
        sh39_jget(grown, sh39_jat(grown, 0, 599), "name") == "retained";
    sh39_jdestroy(grown); d_buffer_destroy(dense); return ok;
}

unsafe i32 main() {
    if process.argument_count() != 2 { return 64; }
    if !sh39_topics_test_json() { io.error("JSON fixture failed\n"); return 1; }
    if !sh39_topics_test_json_arenas() { io.error("JSON allocation fixture failed\n"); return 6; }
    if !sh39_topics_test_plain() { io.error("render/link fixture failed\n"); return 2; }
    if !sh39_topics_test_core(process.argument(0), process.argument(1), false) { return 3; }
    if !sh39_topics_test_core(process.argument(0), process.argument(1), true) { return 4; }
    if !sh39_topics_test_commands(process.argument(0)) { return 5; }
    io.println("SH39 native Core/topics/aliases/search/manifest/command-observation component fixtures PASS"); return 0;
}
