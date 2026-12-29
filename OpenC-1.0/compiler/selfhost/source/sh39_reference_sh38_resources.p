import system.file;
import system.memory;
import system.text;

unsafe void sh39_contract38_resources(ref Sh39ReferenceGate gate, ref Sh39ReferenceJson contract) {
    DBuffer index = sh39_gate_read(sh39_reference_path(gate.root, "compiler/selfhost/source/sh28_content_index.p"), 4194304);
    bool shape = index.ok && sh39_snapshot_resource_shape(d_buffer_text(index));
    text root = sh39_reference_path(gate.output, "full-payload-fixture"); text sources = sh39_reference_path(root, "compiler/selfhost/source");
    cli_release_ensure_directory(sources);
    text project = "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"openc.selfhost.main\":[\"source/main.p\",\"source/sh28_content_index.p\",\"source/sh28_content_data_00.p\",\"source/sh28_content_data_01.p\"]}}";
    text manifest = "{\"schema\":\"openc.sh28.content.v1\",\"resources\":[{\"id\":0},{\"id\":1}]}";
    bool prepared = shape && sh39_library_put_file(sh39_reference_path(root, "compiler/selfhost/openc.project.json"), project) &&
        sh39_library_put_file(sh39_reference_path(root, "compiler/selfhost/sh28_content_manifest.json"), manifest) &&
        sh39_library_put_file(sh39_reference_path(sources, "sh28_content_index.p"), d_buffer_text(index)) &&
        sh39_library_put_file(sh39_reference_path(sources, "main.p"), "i32 main() { return 0; }\n") &&
        sh39_library_put_file(sh39_reference_path(sources, "sh28_content_data_00.p"), "text sh28_content_blob_0() { return \"nonempty-unit-payload\"; }\n") &&
        sh39_library_put_file(sh39_reference_path(sources, "sh28_content_data_01.p"), "text sh28_content_blob_1() { return \"second-unit-payload\"; }\n");
    DBuffer snapshot = d_buffer_create(131072); text output = sh39_reference_path(gate.output, "full-payload-snapshot");
    bool copied = prepared && sh39_bootstrap_snapshot(root, output, true, snapshot);
    text[4] names = {"main.p", "sh28_content_index.p", "sh28_content_data_00.p", "sh28_content_data_01.p"}; usize position = 0;
    while copied && position < 4 {
        DBuffer original = sh39_gate_read(sh39_reference_path(sources, names[position]), 4194304);
        DBuffer saved = sh39_gate_read(sh39_reference_path(sh39_reference_path(output, "snapshot/compiler/selfhost/source"), names[position]), 4194304);
        copied = sh39_gate_bytes_equal(original, saved); d_buffer_destroy(original); d_buffer_destroy(saved); position = position + 1;
    }
    sh39_contract38_case(gate, "test_exact_thirteen_resource_signatures_stub_only_generated_inputs", copied);
    bool rejected = shape; usize mutation = 0;
    while mutation < 3 {
        DBuffer changed = d_buffer_create(index.length + 256); d_put_raw(changed, index.data, index.length);
        if mutation == 0 { d_put(changed, "usize sh28_content_unapproved() { return 0; }\n"); }
        if mutation == 1 { changed.length = 0; sh39_library_replace(changed, d_buffer_text(index), "usize sh28_content_module_count()", "usize sh28_changed_module_count()"); }
        if mutation == 2 { d_put(changed, "usize sh28_content_module_count() { return 0; }\n"); }
        rejected = changed.ok && !sh39_snapshot_resource_shape(d_buffer_text(changed)) && rejected;
        d_buffer_destroy(changed); mutation = mutation + 1;
    }
    sh39_contract38_case(gate, "test_unexpected_missing_or_duplicate_resource_helper_is_rejected", rejected);
    DBuffer omitted = d_buffer_create(131072); sh39_library_replace(omitted, project, ",\"source/sh28_content_data_01.p\"", "");
    sh39_contract38_case(gate, "test_omitted_resource_blob_cannot_enter_core_bridge", omitted.ok && sh39_snapshot_resource_members(project, manifest) && !sh39_snapshot_resource_members(d_buffer_text(omitted), manifest));
    d_buffer_destroy(omitted); d_buffer_destroy(snapshot); d_buffer_destroy(index);
}
