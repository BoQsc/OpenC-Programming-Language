import system.file;
import system.memory;
import system.process;
import system.text;

text sh39_release_archive_fixture_plan() {
    return "openc.native_release_plan.v1\t1\t7\nREADME.md\ncompiler/selfhost/source/main.p\ncompiler/selfhost/openc.project.json\nSOURCE_COMPLETENESS_CONTRACT.json\nMANIFEST.sha256\nVERSION\nrelease/SH21_NATIVE_RELEASE_PLAN.tsv\n";
}

unsafe bool sh39_release_archive_fixture(text root) {
    return sh39_release_assembly_test_write(root, "README.md", "owned archive verification fixture\n") &&
        sh39_release_assembly_test_write(root, "compiler/selfhost/source/main.p", "i32 main() { return 0; }\n") &&
        sh39_release_assembly_test_write(root, "compiler/selfhost/openc.project.json", "{\"modules\":{\"fixture.main\":[\"source/main.p\"]}}\n") &&
        sh39_release_assembly_test_write(root, "SOURCE_COMPLETENESS_CONTRACT.json", "{\"groups\":{\"compiler_selfhost\":[\"compiler/selfhost/source/main.p\"]}}\n") &&
        sh39_release_assembly_test_write(root, "MANIFEST.sha256", "") && sh39_release_assembly_test_write(root, "VERSION", "1.0.1\n") &&
        sh39_release_assembly_test_write(root, "release/SH21_NATIVE_RELEASE_PLAN.tsv", sh39_release_archive_fixture_plan());
}

unsafe bool sh39_release_archive_fixture_source(text root, text target) {
    CliZipWriter writer = cli_zip_writer_create(target, "OpenC-1.0.1", true);
    text plan = sh39_release_archive_fixture_plan(); NativeCursor cursor = NativeCursor{value = 0}; native_next_line(plan, cursor); bool valid = true;
    while valid && cursor.value < text.byte_length(plan) {
        TextSpan span = native_next_line(plan, cursor); text name = project_slice(plan, span.start, span.length);
        if name != "MANIFEST.sha256" { text filename = sh39_library_join(root, name); valid = cli_zip_add_file(writer, name, filename, true); sh28_platform_release_text(filename); }
    }
    valid = valid && sh39_library_write(sh39_library_join(root, "MANIFEST.sha256"), writer.manifest) &&
        cli_zip_add_data(writer, "MANIFEST.sha256", writer.manifest.data, writer.manifest.length, false) && cli_zip_writer_finish(writer);
    cli_zip_writer_destroy(writer); return valid;
}

unsafe bool sh39_release_archive_fixture_standalone(text target, usize profile) {
    text root_name = "OpenC-1.0.1"; if profile == 15 { root_name = "OpenC-other"; }
    CliZipWriter writer = cli_zip_writer_create(target, root_name, true); bool valid = true;
    text first = "世界🙂.p"; text second = "";
    if profile == 1 { first = "a.p"; second = "A.p"; }
    if profile == 2 { first = "Straße.p"; second = "STRASSE.p"; }
    if profile == 3 { first = "Σ.p"; second = "ς.p"; }
    if profile == 4 { first = "ﬃ.p"; second = "ffi.p"; }
    if profile == 5 { first = "\u{10400}.p"; second = "\u{10428}.p"; }
    if profile == 6 { first = "İ.p"; second = "i\u{0307}.p"; }
    if profile == 7 { first = "same.p"; second = "same.p"; }
    if profile == 12 { first = "folder/legacy.D"; }
    if profile == 13 { first = "folder/DUB.JSON"; }
    if profile == 14 { first = "folder/TinyCC-WIN64/program"; }
    byte[5] content = {0, 1, 255, 13, 10};
    if profile != 18 { valid = cli_zip_add_data(writer, first, reinterpret(ptr byte, &content), 5, true); }
    if valid && second != "" { valid = cli_zip_add_data(writer, second, reinterpret(ptr byte, &content), 5, true); }
    if valid && profile == 9 { valid = cli_zip_add_data(writer, "unlisted.p", reinterpret(ptr byte, &content), 5, false); }
    if profile == 10 { usize length = writer.manifest.length; d_put_raw(writer.manifest, writer.manifest.data, length); }
    if profile == 11 && writer.manifest.length != 0 { u8 original = cast(u8, *(writer.manifest.data)); if original == 48 { *(writer.manifest.data) = cast(byte, 49); } else { *(writer.manifest.data) = cast(byte, 48); } }
    if profile == 16 { d_put(writer.manifest, "0000000000000000000000000000000000000000000000000000000000000000  STANDALONE-MANIFEST.sha256\n"); }
    if profile != 8 && profile != 18 { valid = valid && cli_zip_add_data(writer, "STANDALONE-MANIFEST.sha256", writer.manifest.data, writer.manifest.length, false); }
    bool finished = cli_zip_writer_finish(writer); if profile == 18 { valid = writer.ok && writer.entries == 0; } else { valid = valid && finished; }
    cli_zip_writer_destroy(writer); return valid;
}

unsafe bool sh39_release_archive_case(text root, text output, usize profile) {
    DBuffer name = d_buffer_create(64); d_put(name, "variant-"); d_put_usize(name, profile); d_put(name, ".zip");
    text archive = sh39_library_join(output, d_buffer_text(name)); d_put(name, ".manifest.txt"); text manifest = sh39_library_join(output, d_buffer_text(name)); d_buffer_destroy(name);
    scope sh28_platform_release_text(archive); scope sh28_platform_release_text(manifest);
    bool built = sh39_release_archive_fixture_standalone(archive, profile); Sh39ReleaseIndex plan = sh39_release_index_create();
    ptr byte owner = reinterpret(ptr byte, &plan); scope sh39_release_index_destroy(owner);
    DBuffer receipt = d_buffer_create(1024); bool observed = false; if built { observed = sh39_release_archive_verify(root, archive, "OpenC-1.0.1/", manifest, true, plan, receipt); }
    d_buffer_destroy(receipt); if profile == 0 { return built && observed; } return built && !observed;
}

unsafe bool sh39_release_archive_fold_contract() {
    Sh39ReleaseCaseFold fold = sh39_release_casefold_create(); scope memory.free(fold.rows); if !fold.ok { return false; }
    DBuffer input = d_buffer_create(16); DBuffer output = d_buffer_create(64); DBuffer again = d_buffer_create(64); usize index = 0; bool valid = true;
    while valid && index < fold.count {
        input.length = 0; valid = lsp_put_utf8(input, read_usize(fold.rows, index * 24)) && sh39_release_casefold(d_buffer_text(input), fold, output);
        text expected = sh39_library_slice(fold.data, read_usize(fold.rows, index * 24 + 8), read_usize(fold.rows, index * 24 + 16));
        valid = valid && d_buffer_text(output) == expected && sh39_release_casefold(expected, fold, again) && d_buffer_text(again) == expected; index = index + 1;
    }
    byte[1] invalid = {255}; valid = valid && !sh39_release_casefold(text.from_utf8(reinterpret(ptr byte, &invalid), 1), fold, output);
    d_buffer_destroy(input); d_buffer_destroy(output); d_buffer_destroy(again); return valid && index == 1585;
}

unsafe bool sh39_release_archive_plan_case(text root, text output, usize profile) {
    text relative = "release/SH21_NATIVE_RELEASE_PLAN.tsv"; text replacement = "openc.native_release_plan.v1\t1\t8\nREADME.md\n";
    if profile == 1 { replacement = "openc.native_release_plan.v1\t1\t2\nREADME.md\nREADME.md\n"; }
    if profile == 2 { replacement = "openc.native_release_plan.v1\t1\t1\n../outside\n"; }
    if profile == 3 { replacement = "openc.native_release_plan.v1\t1\t1\nmissing.p\n"; }
    if profile == 4 { relative = "SOURCE_COMPLETENESS_CONTRACT.json"; replacement = "{\"groups\":{\"empty\":[]}}\n"; }
    if profile == 5 { relative = "compiler/selfhost/openc.project.json"; replacement = "{\"modules\":{\"escape\":[\"../../../outside.p\"]}}\n"; }
    text filename = sh39_library_join(root, relative); scope sh28_platform_release_text(filename);
    DBuffer before = sh39_library_read(filename, 65536); status changed = file.write_text(filename, replacement);
    Sh39ReleaseIndex plan = sh39_release_index_create(); ptr byte owner = reinterpret(ptr byte, &plan); scope sh39_release_index_destroy(owner);
    DBuffer bindings = d_buffer_create(131072); usize sources = 0; bool observed = changed.ok && sh39_release_plan_coverage(root, plan, bindings, sources);
    bool restored = before.ok && sh39_library_write(filename, before); d_buffer_destroy(before); d_buffer_destroy(bindings); return changed.ok && !observed && restored;
}

unsafe void sh39_release_archive_verify_contracts(ref Sh39ReferenceGate gate) {
    text output = sh39_library_join(gate.output, "archive-verification"); text root = sh39_library_join(output, "root"); text archives = sh39_library_join(output, "archives");
    scope sh28_platform_release_text(output); scope sh28_platform_release_text(root); scope sh28_platform_release_text(archives);
    bool prepared = sh39_library_mkdir(output) && sh39_library_mkdir(root) && sh39_library_mkdir(archives) && sh39_release_archive_fixture(root);
    sh39_gate_case(gate, "independent-archive-verifier-fixture-created", prepared);
    sh39_gate_case(gate, "all-1585-full-casefold-mappings-and-idempotence-invalid-utf8", sh39_release_archive_fold_contract());
    text[18] names = {"unicode-binary-positive", "ASCII-case-duplicate", "sharp-s-expansion-duplicate", "Greek-final-sigma-duplicate", "ligature-expansion-duplicate", "astral-case-duplicate", "dotted-I-expansion-duplicate", "exact-duplicate", "missing-manifest", "unlisted-member", "duplicate-manifest-line", "wrong-manifest-hash", "uppercase-historical-extension", "nested-casefolded-dub-json", "casefolded-toolchain-directory", "wrong-distribution-prefix", "manifest-lists-itself", "empty-ZIP"};
    usize index = 0;
    while index < 18 { usize profile = index; if profile == 17 { profile = 18; } sh39_gate_case(gate, names[index], prepared && sh39_release_archive_case(root, output, profile)); index = index + 1; }
    text source_a = sh39_library_join(archives, "source-a.zip"); text source_b = sh39_library_join(archives, "source-b.zip");
    text standalone_a = sh39_library_join(archives, "standalone-a.zip"); text standalone_b = sh39_library_join(archives, "standalone-b.zip");
    bool built = prepared && sh39_release_archive_fixture_source(root, source_a) && sh39_release_archive_fixture_source(root, source_b) && sh39_release_archive_fixture_standalone(standalone_a, 0) && sh39_release_archive_fixture_standalone(standalone_b, 0);
    DBuffer receipt = d_buffer_create(65536); text verified = sh39_library_join(output, "verified");
    sh39_gate_case(gate, "source-plan-compiler-registration-and-both-real-archive-pairs", built && sh39_release_archive_pairs(root, archives, verified, receipt));
    text[6] negatives = {"plan-count-mismatch", "plan-duplicate", "plan-parent-escape", "plan-missing-file", "compiler-missing-from-contract", "compiler-project-escapes-root"}; index = 0;
    while index < 6 { sh39_gate_case(gate, negatives[index], prepared && sh39_release_archive_plan_case(root, output, index)); index = index + 1; }
    sh39_audit_reference_contracts(gate, root, output);
    d_buffer_destroy(receipt); sh28_platform_release_text(verified); sh28_platform_release_text(source_a); sh28_platform_release_text(source_b); sh28_platform_release_text(standalone_a); sh28_platform_release_text(standalone_b);
}
