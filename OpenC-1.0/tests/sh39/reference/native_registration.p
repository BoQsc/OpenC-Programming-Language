import system.file;
import system.io;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_registration_fixture(text root, text relative, text source) {
    text filename = sh39_reference_path(root, relative);
    if !cli_release_ensure_directory(path.directory(filename)) { return false; }
    status written = file.write_text(filename, source); return written.ok;
}

unsafe bool sh39_registration_test(text root) {
    bool ok = sh39_registration_fixture(root, "VERSION", "0.1.0-test\n") &&
        sh39_registration_fixture(root, "compiler/selfhost/source/fixture.p", "i32 main() { return 0; }\r\n") &&
        sh39_registration_fixture(root, "standard_library/system.fixture/source/fixture.p", "export i32 answer() { return 7; }\n") &&
        sh39_registration_fixture(root, "compiler/selfhost/openc.project.json", "{\"modules\":{\"openc.selfhost.main\":[\"source/fixture.p\",\"source/sh28_content_data_01.p\"]}}\n") &&
        sh39_registration_fixture(root, "compiler/selfhost/sh28_content_manifest.json", "{\"schema\":\"openc.sh28.content.v1\",\"resources\":[{\"id\":0},{\"id\":1}]}\n") &&
        sh39_registration_fixture(root, "compiler/selfhost/source/sh28_content_data_00.p", "text first_resource() { return \"first\"; }\n") &&
        sh39_registration_fixture(root, "compiler/selfhost/source/sh28_content_data_01.p", "text second_resource() { return \"second\"; }\n") &&
        sh39_registration_fixture(root, "standard_library/openc.project.json", "{\"modules\":{\"system.fixture\":[\"system.fixture/source/fixture.p\"]}}\n") &&
        sh39_registration_fixture(root, "docs/fixture.md", "Authored fixture; not execution qualification.\n") &&
        sh39_registration_fixture(root, "tests/sh39/reference/empty.stderr", "") &&
        sh39_registration_fixture(root, "SOURCE_COMPLETENESS_CONTRACT.json", "{\"version\":\"old\",\"claim\":\"SOURCE_COMPLETE_BY_AUTHORED_INVENTORY\",\"groups\":{\"compiler_selfhost\":[\"compiler/selfhost/source/fixture.p\"]},\"required_non_source\":[\"VERSION\"]}\n") &&
        sh39_registration_fixture(root, "release/SH21_NATIVE_RELEASE_PLAN.tsv", "openc.native_release_plan.v1\t1\t1\nVERSION\n");
    if !ok { return false; }
    Sh39ReferenceOutputs generated = sh39_ref_outputs();
    ok = sh39_register_generate(root, generated) && generated.records.length == 6;
    if ok { ok = sh39_ref_publish(root, generated, false); }
    sh39_ref_outputs_destroy(generated);
    Sh39ReferenceOutputs checked = sh39_ref_outputs();
    ok = ok && sh39_register_generate(root, checked);
    if ok { ok = sh39_ref_publish(root, checked, true); }
    sh39_ref_outputs_destroy(checked);
    ok = ok && sh39_registration_fixture(root, "compiler/selfhost/source/fixture.p", "i32 main() { return 9; }\r\n");
    Sh39ReferenceOutputs drift = sh39_ref_outputs();
    ok = ok && sh39_register_generate(root, drift);
    if ok { ok = !sh39_ref_publish(root, drift, true); }
    sh39_ref_outputs_destroy(drift);
    Sh39ReferenceOutputs repeated = sh39_ref_outputs();
    ok = ok && sh39_register_generate(root, repeated);
    if ok { ok = !sh39_ref_publish(root, repeated, true); }
    sh39_ref_outputs_destroy(repeated);
    ok = ok && sh39_registration_fixture(root, "compiler/selfhost/source/fixture.p", "");
    Sh39ReferenceOutputs invalid = sh39_ref_outputs();
    ok = ok && !sh39_register_generate(root, invalid);
    sh39_ref_outputs_destroy(invalid);
    return ok;
}

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    if !sh39_registration_test(process.argument(0)) { io.error("native registration fixture failed\n"); return 1; }
    io.println("SH39 native registration regeneration/drift/empty-input fixtures PASS"); return 0;
}
