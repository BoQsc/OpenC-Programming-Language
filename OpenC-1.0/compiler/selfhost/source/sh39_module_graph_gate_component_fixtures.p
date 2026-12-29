import system.file;
import system.text;

unsafe text sh39_mgc_name(usize ordinal) {
    text[18] names = {"transitive-real-records", "private-export-rejected", "missing-import", "imported-source-read-error", "imported-syntax-error", "cycle-three-modules", "explicit-content-override", "empty-project-absolute-source", "embedded-memory-module", "ambiguous-import-qualifier", "cross-source-import-qualifier", "imported-source-parser-budget", "ambiguous-entry-identity", "required-manifest-missing", "aggregate-ast-budget", "buffered-imported-flow-diagnostic", "root-validation-deferred-to-caller", "all-source-gate-still-checks-root"};
    if ordinal >= 18 { return ""; } return names[ordinal];
}

unsafe text sh39_mgc_expected_rule(usize ordinal) {
    if ordinal == 1 || ordinal == 15 || ordinal == 17 { return "SH28-MODULE-CHECK"; }
    if ordinal == 2 { return "OPENC-MODULE-IMPORT-MISSING-001"; }
    if ordinal == 3 { return "OPENC-PROJECT-SOURCE-READ-001"; }
    if ordinal == 4 { return "SH28-MODULE-SYNTAX"; }
    if ordinal == 5 { return "OPENC-MODULE-CYCLE-001"; }
    if ordinal == 9 || ordinal == 10 { return "OPENC-MODULE-QUALIFIER-AMBIGUOUS-001"; }
    if ordinal == 11 || ordinal == 14 { return "SH28-MODULE-LIMIT"; }
    if ordinal == 12 || ordinal == 13 { return "SH28-MODULE-PROJECT"; }
    return "";
}

unsafe bool sh39_mgc_required(usize ordinal, text output, text errors) {
    if ordinal == 0 { return native_contains(output, "GRAPH 3 4 ") && native_contains(output, "MODULE 0 app\n") && native_contains(output, "MODULE 1 calc\n") && native_contains(output, "MODULE 2 constants\n"); }
    if ordinal == 4 { return native_contains(errors, "calc.p") && native_contains(errors, " rule=") && native_contains(errors, " byte=") && native_contains(errors, " length=") && native_contains(errors, " line=") && native_contains(errors, " column="); }
    if ordinal == 6 { return native_contains(output, "GRAPH 2 2 ") && native_contains(output, "MODULE 1 windows.foundation\n"); }
    if ordinal == 7 { return native_contains(output, "GRAPH 1 1 ") && native_contains(output, "MODULE 0 sh28.session\n"); }
    if ordinal == 8 { return native_contains(output, "GRAPH 2 2 ") && native_contains(output, "@openc/standard_library/system.memory/source/memory.p"); }
    if ordinal == 14 { return native_contains(errors, "16384 AST nodes"); }
    if ordinal == 15 { return native_contains(errors, "OPENC-SAFE-INIT-001") && native_contains(errors, "source=1") && native_contains(errors, " byte=") && native_contains(errors, " length=") && native_contains(errors, " line=") && native_contains(errors, " column=") && native_contains(errors, " phase=") && native_contains(errors, " path=") && native_contains(errors, "bad.p"); }
    if ordinal == 16 { return native_contains(output, "CONTEXTS 2\n") && native_contains(output, "GRAPH 2 2 "); }
    if ordinal == 17 { return native_contains(errors, "OPENC-SAFE-INIT-001") && native_contains(errors, "source=0") && native_contains(errors, "generated=true"); }
    return true;
}

unsafe bool sh39_mgc_file(text folder, text filename, text source) {
    status written = file.write_text(sh39_library_join(folder, filename), source); return written.ok;
}

unsafe text sh39_mgc_modules(usize ordinal) {
    if ordinal == 0 { return "{\"calc\":[\"calc.p\"],\"app\":[\"entry.p\",\"sibling.p\"],\"constants\":[\"constants.p\"]}"; }
    if ordinal == 1 || ordinal == 4 || ordinal == 16 || ordinal == 17 { return "{\"app\":[\"entry.p\"],\"calc\":[\"calc.p\"]}"; }
    if ordinal == 2 { return "{\"app\":[\"entry.p\"]}"; }
    if ordinal == 3 { return "{\"app\":[\"entry.p\"],\"calc\":[\"absent.p\"]}"; }
    if ordinal == 5 { return "{\"app\":[\"entry.p\"],\"a\":[\"a.p\"],\"b\":[\"b.p\"]}"; }
    if ordinal == 6 { return "{\"app\":[\"entry.p\"],\"windows.foundation\":[\"override.p\"]}"; }
    if ordinal == 9 { return "{\"app\":[\"entry.p\"],\"one.lib\":[\"one.p\"],\"two.lib\":[\"two.p\"]}"; }
    if ordinal == 10 { return "{\"app\":[\"entry.p\",\"sibling.p\"],\"one.lib\":[\"one.p\"],\"two.lib\":[\"two.p\"]}"; }
    if ordinal == 11 { return "{\"app\":[\"entry.p\"],\"large\":[\"large.p\"]}"; }
    if ordinal == 12 { return "{\"app\":[\"entry.p\"],\"other\":[\"entry.p\"]}"; }
    if ordinal == 14 { return "{\"app\":[\"entry.p\"],\"many\":[\"many.p\"]}"; }
    if ordinal == 15 { return "{\"app\":[\"entry.p\"],\"bad\":[\"bad.p\"]}"; }
    return "{}";
}

unsafe bool sh39_mgc_fixture(usize ordinal, text folder) {
    bool okay = true;
    if ordinal != 7 && ordinal != 8 && ordinal != 13 {
        DBuffer manifest = d_buffer_create(4096);
        d_put(manifest, "{\"name\":"); sh39_library_json(manifest, sh39_mgc_name(ordinal)); d_put(manifest, ",\"modules\":"); d_put(manifest, sh39_mgc_modules(ordinal)); d_put_byte(manifest, 125);
        okay = sh39_library_write(sh39_library_join(folder, "openc.project.json"), manifest); d_buffer_destroy(manifest);
    }
    if ordinal == 0 {
        okay = sh39_mgc_file(folder, "entry.p", "import calc; i32 main(){return calc.answer()-42;}\n") && okay;
        okay = sh39_mgc_file(folder, "sibling.p", "i32 sibling(){return 2;}\n") && okay;
        okay = sh39_mgc_file(folder, "calc.p", "import constants; export i32 answer(){return constants.number();}\n") && okay;
        okay = sh39_mgc_file(folder, "constants.p", "export i32 number(){return 42;}\n") && okay;
    } else if ordinal == 1 {
        okay = sh39_mgc_file(folder, "entry.p", "import calc; i32 main(){return calc.secret();}\n") && okay;
        okay = sh39_mgc_file(folder, "calc.p", "i32 secret(){return 42;}\n") && okay;
    } else if ordinal == 2 {
        okay = sh39_mgc_file(folder, "entry.p", "import missing.library; i32 main(){return 0;}\n") && okay;
    } else if ordinal == 3 || ordinal == 4 {
        okay = sh39_mgc_file(folder, "entry.p", "import calc; i32 main(){return 0;}\n") && okay;
        if ordinal == 4 { okay = sh39_mgc_file(folder, "calc.p", "export i32 broken( {\n") && okay; }
    } else if ordinal == 5 {
        okay = sh39_mgc_file(folder, "entry.p", "import a; i32 main(){return 0;}\n") && okay;
        okay = sh39_mgc_file(folder, "a.p", "import b; export i32 a(){return 1;}\n") && okay;
        okay = sh39_mgc_file(folder, "b.p", "import app; export i32 b(){return 1;}\n") && okay;
    } else if ordinal == 6 {
        okay = sh39_mgc_file(folder, "entry.p", "import windows.foundation; i32 main(){return foundation.custom();}\n") && okay;
        okay = sh39_mgc_file(folder, "override.p", "export i32 custom(){return 0;}\n") && okay;
    } else if ordinal == 7 || ordinal == 12 || ordinal == 13 {
        okay = sh39_mgc_file(folder, "entry.p", "i32 main(){return 0;}\n") && okay;
    } else if ordinal == 8 {
        okay = sh39_mgc_file(folder, "entry.p", "import system.memory; i32 main(){return 0;}\n") && okay;
    } else if ordinal == 9 || ordinal == 10 {
        if ordinal == 9 { okay = sh39_mgc_file(folder, "entry.p", "import one.lib; import two.lib; i32 main(){return 0;}\n") && okay; }
        else {
            okay = sh39_mgc_file(folder, "entry.p", "import one.lib; i32 main(){return 0;}\n") && okay;
            okay = sh39_mgc_file(folder, "sibling.p", "import two.lib; i32 sibling(){return 0;}\n") && okay;
        }
        okay = sh39_mgc_file(folder, "one.p", "export i32 one(){return 1;}\n") && okay;
        okay = sh39_mgc_file(folder, "two.p", "export i32 two(){return 2;}\n") && okay;
    } else if ordinal == 11 {
        okay = sh39_mgc_file(folder, "entry.p", "import large; i32 main(){return 0;}\n") && okay;
        DBuffer large = d_buffer_create(65542); d_put(large, "/*"); usize at = 0;
        while at < 65536 { d_put_byte(large, 120); at = at + 1; } d_put(large, "*/\n");
        okay = sh39_library_write(sh39_library_join(folder, "large.p"), large) && okay; d_buffer_destroy(large);
    } else if ordinal == 14 {
        okay = sh39_mgc_file(folder, "entry.p", "import many; i32 main(){return 0;}\n") && okay;
        DBuffer many = d_buffer_create(65536); usize at = 0;
        while at < 2000 { d_put(many, "i32 g"); d_put_usize(many, at); d_put(many, "(){0;0;return 0;}\n"); at = at + 1; }
        okay = sh39_library_write(sh39_library_join(folder, "many.p"), many) && okay; d_buffer_destroy(many);
    } else if ordinal == 15 {
        okay = sh39_mgc_file(folder, "entry.p", "import bad; i32 main(){return 0;}\n") && okay;
        okay = sh39_mgc_file(folder, "bad.p", "export i32 bad(){ i32 uninitialized; return uninitialized; }\n") && okay;
    } else if ordinal == 16 || ordinal == 17 {
        okay = sh39_mgc_file(folder, "entry.p", "import calc; i32 main(){i32 uninitialized;return uninitialized;}\n") && okay;
        okay = sh39_mgc_file(folder, "calc.p", "export i32 okay(){return 1;}\n") && okay;
    } else { return false; }
    return okay;
}
