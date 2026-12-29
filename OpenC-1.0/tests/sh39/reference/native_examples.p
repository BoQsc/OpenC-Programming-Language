import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_examples_parser_fixtures() {
    text markdown = "```openc\nfirst\n\nthird\n```\n\n~~~json\n[\"世界🙂\", \"quoted\\\"value\"]\n~~~\n";
    Sh39ExampleBlocks blocks = sh39_examples_blocks(markdown);
    bool ok = blocks.ok && blocks.records.length == 2 && sh39_examples_block(blocks, 0, false) == "first\n\nthird\n" &&
        sh39_examples_whole_block(blocks, "first\n\nthird") && !sh39_examples_whole_block(blocks, "first\n\nthird") &&
        !sh39_examples_whole_block(blocks, "first\nthird");
    Sh39ReferenceJson document = sh39_jcreate("{\"args\":[\"世界🙂\",\"quoted\\\"value\"]}");
    ok = ok && sh39_examples_json_block(blocks, document, sh39_jfield(document, 0, "args")) &&
        !sh39_examples_json_equal(document, sh39_jfield(document, 0, "args"), "[\"different\"]");
    memory.free(blocks.data); sh39_jdestroy(document);
    Sh39ExampleBlocks malformed = sh39_examples_blocks("```text\nunclosed\n");
    ok = ok && !malformed.ok; memory.free(malformed.data);
    document = sh39_jcreate("{\"cases\":[{\"id\":\"one\",\"args\":[\"\",\"世界🙂\"],\"expected_exit\":-3,\"expected_stdout\":\"line\\n\\nlast\",\"expected_stderr\":\"\",\"stdin\":\"Ada\\r\\n\",\"absent_files\":[\"absent.txt\"]}]}");
    usize cases = sh39_jfield(document, 0, "cases"); usize entry = sh39_jat(document, cases, 0);
    text section = "Arguments: `[\"\", \"世界🙂\"]`. Exit: `-3`.\n\nStandard input:\n```json\n\"Ada\\r\\n\"\n```\n\nStandard output:\n```text\nline\n\nlast\n```\n\nStandard error: empty.\n\nFiles that must stay absent: `[\"absent.txt\"]`.\n";
    ok = ok && sh39_examples_case_contract(section, document, 0, entry) &&
        !sh39_examples_case_contract(text.concat(section, "\n"), document, 0, 0);
    text wrong = "Arguments: `[\"\", \"世界🙂\"]`. Exit: `-3`.\n\nStandard output:\n```text\nline\nlast\n```\n\nStandard error: empty.\n";
    ok = ok && !sh39_examples_case_contract(wrong, document, 0, entry);
    sh39_jdestroy(document); return ok;
}

unsafe i32 main() {
    if process.argument_count() == 1 && process.argument(0) == "--parser-fixtures" {
        if !sh39_examples_parser_fixtures() { return 1; } io.println("Independent example/guide parser fixtures PASS"); return 0;
    }
    if process.argument_count() != 4 { return 64; }
    text compiler = process.argument(0); text root = process.argument(1); text output = process.argument(2); text mode = process.argument(3);
    DBuffer report = d_buffer_create(8388608); bool passed = false;
    if mode == "reference-examples" { passed = sh39_reference_examples_gate(compiler, root, output, report); }
    else if mode == "guides-component" {
        Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "independent-guides-component-not-qualification", false);
        DBuffer raw = sh39_gate_read(sh39_reference_path(root, "docs/sh29_examples/manifest.json"), 1048576);
        Sh39ReferenceJson manifest = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
        bool verified = sh39_reference_examples_guides(gate, manifest); sh39_gate_case(gate, "independent-guide-authority", verified);
        passed = sh39_gate_finish(gate, 1, report); sh39_jdestroy(manifest); sh39_gate_destroy(gate);
    }
    else if mode == "export-components" {
        Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "independent-exports-component-not-qualification", false);
        DBuffer raw = sh39_gate_read(sh39_reference_path(root, "docs/sh29_examples/manifest.json"), 1048576);
        Sh39ReferenceJson manifest = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
        raw = sh39_gate_read(sh39_reference_path(root, "docs/reference/sh29_manifest.json"), 4194304);
        Sh39ReferenceJson publication = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
        DBuffer files = sh39_examples_resource_read(gate, publication, "@openc/docs/examples/files.tsv");
        usize examples = sh39_jfield(manifest, 0, "examples"); usize index = 0;
        bool ready = manifest.ok && publication.ok && files.ok && sh39_jcount(manifest, examples) == 15;
        while ready && index < sh39_jcount(manifest, examples) {
            usize example = sh39_jat(manifest, examples, index); text id = sh39_jget(manifest, example, "id");
            bool exported = sh39_examples_export(gate, manifest, example, publication, d_buffer_text(files), sh39_reference_path(output, id));
            sh39_gate_case(gate, text.concat("export:", id), exported); index = index + 1;
        }
        text tree = sh39_reference_path(output, "hello"); DBuffer before = d_buffer_create(1048576); DBuffer after = d_buffer_create(1048576);
        bool before_ok = sh39_examples_tree(tree, before);
        bool extra = sh39_gate_write(sh39_reference_path(tree, "extra.exe"), "not silently excluded from export inventory");
        bool after_ok = sh39_examples_tree(tree, after);
        sh39_gate_assert(gate, "extra-executable-is-not-hidden-by-global-freeze-exclusions", before_ok && extra && after_ok && !sh39_gate_bytes_equal(before, after));
        passed = sh39_gate_finish(gate, 15, report);
        d_buffer_destroy(before); d_buffer_destroy(after); d_buffer_destroy(files); sh39_jdestroy(manifest); sh39_jdestroy(publication); sh39_gate_destroy(gate);
    }
    else { d_buffer_destroy(report); return 64; }
    d_buffer_destroy(report); if !passed { return 1; } io.println("Native example component PASS"); return 0;
}
