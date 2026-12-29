import system.text;

struct Sh39Language37Case { text name; text source; bool accepted; i32 exit_code; }

Sh39Language37Case sh39_language37_case(usize index) {
    text[23] names = {"own-type-overrides-imports", "own-constructor-overrides-imports", "initializer-diagnostic-lf", "initializer-diagnostic-crlf", "loop-failed-output-publication", "imported-type", "missing-type-import", "imported-call", "missing-call-import", "missing-full-call-import", "private-call", "short-constructor", "mixed-constructor", "qualified-constructor", "ambiguous-type", "qualified-collision", "private-type", "idempotent-import", "unknown-type", "comment-is-not-import", "separate-success-and-failure", "failed-output-publication", "conditional-failed-output-publication"};
    text[23] sources = {
        "import library.alpha;\nimport library.beta;\nstruct Item { u64 number; }\ni32 main() { return cast(i32, size_of(Item)); }",
        "import library.alpha;\nimport library.beta;\nstruct Item { i32 number; }\ni32 main() { Item value = Item{number = 9}; return value.number; }",
        "// Unicode 世界🙂\ni32 main() {\n    i32 invalid = true;\n    return 0;\n}",
        "// Unicode 世界🙂\r\ni32 main() {\r\n    i32 invalid = true;\r\n    return 0;\r\n}",
        "status example(bool first, bool second, out i32 result) { while first { result = 7; if second { break; } return status{code = 0}; } return status{code = 3}; }\ni32 main() { return 0; }",
        "import library.alpha;\ni32 main() { return cast(i32, size_of(Item)); }",
        "i32 main() { return cast(i32, size_of(Item)); }",
        "import library.alpha;\ni32 main() { return alpha.visible(); }",
        "i32 main() { return alpha.visible(); }",
        "i32 main() { return library.alpha.visible(); }",
        "import library.alpha;\ni32 main() { return alpha.hidden(); }",
        "import library.alpha;\ni32 main() { Item value = Item{number = 7}; return value.number; }",
        "import library.alpha;\ni32 main() { Item value = alpha.Item{number = 7}; return value.number; }",
        "import library.alpha;\ni32 main() { alpha.Item value = alpha.Item{number = 7}; return value.number; }",
        "import library.alpha;\nimport library.beta;\ni32 main() { return cast(i32, size_of(Item)); }",
        "import library.alpha;\nimport library.beta;\ni32 main() { return cast(i32, size_of(beta.Item)); }",
        "import library.alpha;\ni32 main() { return cast(i32, size_of(Secret)); }",
        "import library.alpha;\nimport library.alpha;\ni32 main() { return alpha.visible(); }",
        "i32 main() { return cast(i32, size_of(Unknown)); }",
        "// import library.alpha;\ni32 main() { return alpha.visible(); }",
        "status example(bool success, out i32 result) { if success { result = 7; return status{code = 0}; } return status{code = 3}; }\ni32 main() { i32 result; status attempted = example(false, out result); if attempted.ok { return result; } return 0; }",
        "status example(out i32 result) { result = 7; return status{code = 3}; }\ni32 main() { return 0; }",
        "status example(bool success, out i32 result) { if success { result = 7; } return status{code = 3}; }\ni32 main() { return 0; }"
    };
    i32[23] exits = {8, 9, -1, -1, -1, 4, -1, 7, -1, -1, -1, 7, 7, 7, -1, 8, -1, 7, -1, -1, 0, -1, -1};
    if index >= 23 { return Sh39Language37Case{name = "", source = "", accepted = false, exit_code = -1}; }
    return Sh39Language37Case{name = names[index], source = sources[index], accepted = exits[index] >= 0, exit_code = exits[index]};
}

unsafe bool sh39_language37_project(text directory, text name, bool reversed, bool script) {
    DBuffer project = d_buffer_create(4096);
    ptr byte owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(owner);
    d_put(project, "{\"name\":"); cli_json_text(project, name);
    d_put(project, ",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{");
    text app = "\"app.main\":[\"main.p\"]"; if script { app = "\"app.main\":[\"script.p\"]"; }
    if reversed { d_put(project, "\"library.beta\":[\"beta.p\"],\"library.alpha\":[\"alpha.p\"],"); d_put(project, app); }
    else { d_put(project, app); d_put(project, ",\"library.alpha\":[\"alpha.p\"],\"library.beta\":[\"beta.p\"]"); }
    if script { d_put(project, ",\"system.file\":[],\"system.io\":[],\"system.memory\":[],\"system.path\":[],\"system.process\":[],\"system.text\":[]"); }
    d_put(project, "}}\n");
    text filename = "native.project.json"; if script { filename = "openc.project.json"; }
    return project.ok && sh39_write_new(sh39_library_join(directory, filename), d_buffer_text(project));
}

unsafe bool sh39_language37_prepare(text directory, Sh39Language37Case item, bool reversed, ref DBuffer bindings) {
    bool written = sh39_library_mkdir(directory) &&
        sh39_write_new(sh39_library_join(directory, "main.p"), text.concat(item.source, "\n")) &&
        sh39_write_new(sh39_library_join(directory, "alpha.p"), "export struct Item { i32 number; }\nstruct Secret { i32 number; }\nexport i32 visible() { return 7; }\ni32 hidden() { return 9; }\n") &&
        sh39_write_new(sh39_library_join(directory, "beta.p"), "export struct Item { u64 other; }\n") &&
        sh39_write_new(sh39_library_join(directory, "script.p"), text.concat(text.concat("import system.io;\n", item.source), "\ni32 sh37_result = main(); io.print(sh37_result);\n")) &&
        sh39_language37_project(directory, item.name, reversed, false) && sh39_language37_project(directory, item.name, reversed, true);
    text[6] files = {"main.p", "alpha.p", "beta.p", "script.p", "native.project.json", "openc.project.json"};
    usize index = 0;
    while index < 6 { written = sh39_library_hash_input(sh39_library_join(directory, files[index]), 131072, bindings) && written; index = index + 1; }
    return written;
}
