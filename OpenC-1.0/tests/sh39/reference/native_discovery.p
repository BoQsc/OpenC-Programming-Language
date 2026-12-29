import system.io;
import system.process;
import system.text;

unsafe bool sh39_discovery_policy_fixtures() {
    text[10] excluded = {"build-output", "build-output/source.p", "tests/sh39/core-gates/observed-01-x/main.p", "tests/sh39/core-gates/ports4-test/source.p",
        "tests/sh39/core-gates/ports123-fixture/main.p", "tests/sh39/core-gates/.local-debug/source.p", "tests/sh39/platform-gates/observed-01-x/source.p",
        "tests/sh39/platform-gates/ports4-winmd/main.p", "tests/sh39/platform-gates/ports100-winmd/source.p", "tests/sh39/core-gates/ports4-x/nested/maintained-looking.p"};
    text[13] maintained = {"tests/sh39/reference/ports4-fixture/main.p", "tests/sh39/core-gates/ports4-source.p", "tests/sh39/core-gates/maintained/source.p",
        "tests/sh39/platform-gates/fixture/ports4-source.p", "tests/sh39/platform-gates/ports_api/source.p", "tests/sh39/platform-gates/ports-template/source.p",
        "tests/sh39/platform-gates/.local-maintained/source.p", "tests/sh39/core-gates/observed/source.p", "tests/sh39/core-gates/ports4/source.p",
        "tests/sh39/core-gates/ports4-/source.p", "tests/sh39/core-gates/observation/source.p", "standard_library/system.file/source/file.p", "compiler/selfhost/source/ports4-main.p"};
    usize index = 0; bool ok = true;
    while index < 10 { ok = sh39_discovery_owned_output(excluded[index]) && ok; index = index + 1; }
    index = 0; while index < 13 { ok = !sh39_discovery_owned_output(maintained[index]) && ok; index = index + 1; }
    Sh39ReferenceJson descriptor = sh39_jcreate(sh39_discovery_policy());
    ok = ok && descriptor.ok && sh39_jget(descriptor, 0, "schema") == "openc.sh39.canonical_discovery.v1" &&
        sh39_jget(descriptor, 0, "policy_applies_to") == "filesystem_auto_discovery_only";
    sh39_jdestroy(descriptor); return ok;
}

unsafe bool sh39_discovery_tree_fixture(text destination) {
    bool ok = sh39_gate_write(sh39_reference_path(destination, "tests/sh39/core-gates/observed-01-test/noncompact-source/unit.p"), "generated\n") &&
        sh39_gate_write(sh39_reference_path(destination, "tests/sh39/platform-gates/ports4-winmd/unit.p"), "generated\n") &&
        sh39_gate_write(sh39_reference_path(destination, "build-output/temporary/source.p"), "generated\n") &&
        sh39_gate_write(sh39_reference_path(destination, "tests/sh39/core-gates/maintained/main.p"), "maintained\n") &&
        sh39_gate_write(sh39_reference_path(destination, "tests/sh39/core-gates/ports4-source.p"), "maintained\n") &&
        sh39_gate_write(sh39_reference_path(destination, "tests/sh39/platform-gates/fixture/ports4-source.p"), "maintained\n") &&
        sh39_gate_write(sh39_reference_path(destination, "tests/sh39/reference/ports4-fixture/main.p"), "maintained\n");
    DBuffer names = d_buffer_create(65536); Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    bool opened = sh39_directory_api(api); ok = ok && opened;
    if opened { ok = sh39_discovery_walk(destination, "", 0, api, names) && ok; sh28_platform_library_close(api.library); }
    NativeCursor cursor = NativeCursor{value = 0}; usize count = 0;
    while cursor.value < names.length {
        TextSpan line = native_next_line(d_buffer_text(names), cursor); text relative = text.from_utf8(names.data + line.start, line.length);
        ok = !sh39_discovery_owned_output(relative) && ok; count = count + 1;
    }
    ok = ok && count == 4;
    text explicit_path = "tests/sh39/platform-gates/ports4-winmd/unit.p";
    ok = ok && sh39_gate_write(sh39_reference_path(destination, "SOURCE_COMPLETENESS_CONTRACT.json"), text.concat(text.concat("{\"groups\":{\"tests_openc\":[\"", explicit_path), "\"]},\"required_non_source\":[]}")) &&
        sh39_gate_write(sh39_reference_path(destination, "compiler/selfhost/openc.project.json"), "{\"modules\":{}}") &&
        sh39_gate_write(sh39_reference_path(destination, "standard_library/openc.project.json"), "{\"modules\":{}}");
    Sh39ReferenceGateNames required = sh39_gate_names_create();
    ok = ok && sh39_discovery_explicit(destination, required) && sh39_gate_name_find(required, explicit_path) < required.records.length;
    sh39_gate_names_destroy(required); d_buffer_destroy(names); return ok;
}

unsafe i32 main() {
    if process.argument_count() == 2 && process.argument(0) == "--inventory" {
        DBuffer output = d_buffer_create(8388608); bool ok = sh39_discovery_inventory(process.argument(1), output);
        if ok { io.println(d_buffer_text(output)); } d_buffer_destroy(output); if !ok { return 1; } return 0;
    }
    if process.argument_count() != 1 { return 64; }
    if !sh39_discovery_policy_fixtures() || !sh39_discovery_tree_fixture(process.argument(0)) { return 1; }
    io.println("Explicit output-discovery policy, maintained siblings, and explicit-member exception fixtures PASS"); return 0;
}
