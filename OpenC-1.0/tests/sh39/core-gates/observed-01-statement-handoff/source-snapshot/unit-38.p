import system.io;
import system.memory;
import system.text;

bool sh39_foundation_id(text identifier) {
    if !starts_with_ascii(identifier, 0, "gui-") || text.byte_length(identifier) <= 4 { return false; }
    usize cursor = 4;
    while cursor < text.byte_length(identifier) {
        u8 value = byte_at_or_zero(identifier, cursor);
        if !(value >= 97 && value <= 122) && value != 45 { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe void sh39_foundation_readme(ref Sh39ReferenceJson catalog, usize row, text identifier,
    usize rows, text source_sha, text host_sha, ref DBuffer readme) {
    d_put(readme, "# "); d_put(readme, sh39_jget(catalog, row, "title")); d_put(readme, "\n\n");
    d_put(readme, sh39_jget(catalog, row, "focus"));
    d_put(readme, "\n\n## Run\n\nOpen `example."); d_put(readme, identifier);
    d_put(readme, "` in Reference, choose **Open example**, then **Run (F5)**.\nThe separate, fixed-size window stays open until you close it. Type in the editor;\nF6 changes its layout. F5 acknowledges changes, or queues events in the event lesson.\nOpening the source does not run it. The window does not request foreground activation.\n\n```powershell\nopenc script task.p\nopenc script task.p -- --hidden\n```\n\nThe explicit hidden mode creates real native controls, checks ");
    d_put_usize(readme, rows);
    d_put(readme, " text rows,\nprocesses 32 ordered application events in batches of at most eight, and normally\ndestroys its windows. Success prints `"); d_put(readme, identifier);
    d_put(readme, " result=0`. A nonzero printed\nresult is a failed lesson even if the script command itself exits zero.\nDo not treat terminating the process as successful cleanup.\n\n## Scope and authority\n\nThis is a Windows x64 **script-evaluator scalar FFI** lesson using system window\nclasses. It does not depend on compiler-private callback hooks. It is not a native\nlinker, arbitrary callback, resizable-editor framework, Night-mode, or flash-free\ntransition qualification. Those remain separate engineering gates.\nNo timer, Sleep polling, automatic close, registry change, or file save is used.\nOne bounded UTF-16 allocation is published once. Application code does not read or\ncopy the entire document per keystroke; native EDIT manages its own text storage.\nThe native EDIT control manages editing and scrolling. Fonts/colors are Windows defaults.\n\nThe canonical host is `docs/sh29_examples/gui-foundations/host.p.in`; the lesson\nconfiguration is `catalog.json` beside it. `openc tool reference --phase=foundations`\ngenerates this self-contained source and README. Edit the canonical inputs, not\ngenerated copies. Generation is not execution evidence. The verifier records the\nexact compiler/source hashes, behavior, CPU time, memory and USER/GDI counts.\nPhysical-frame evidence is explicitly not supplied by private-desktop tests.\n\nSource SHA-256: `");
    d_put(readme, source_sha); d_put(readme, "`.\nShared host SHA-256: `"); d_put(readme, host_sha);
    d_put(readme, "`.\nThe repository also keeps `provenance.json`; export needs only this README and `task.p`.\n");
}

unsafe bool sh39_reference_foundations(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer catalog_raw = d_buffer_create(1048576); DBuffer host = d_buffer_create(262144);
    DBuffer manifest_raw = d_buffer_create(4194304);
    bool ok = sh39_ref_read_lf(root, "docs/sh29_examples/gui-foundations/catalog.json", 1048575, catalog_raw) &&
        sh39_ref_read_lf(root, "docs/sh29_examples/gui-foundations/host.p.in", 262143, host) &&
        sh39_ref_read_lf(root, "docs/sh29_examples/manifest.json", 4194303, manifest_raw);
    Sh39ReferenceJson catalog = sh39_jcreate(d_buffer_text(catalog_raw));
    Sh39ReferenceJson manifest = sh39_jcreate(d_buffer_text(manifest_raw));
    d_buffer_destroy(catalog_raw); d_buffer_destroy(manifest_raw);
    ok = ok && catalog.ok && manifest.ok && sh39_jget(catalog, 0, "schema") == "openc.gui_foundations.v1" &&
        sh39_jget(manifest, 0, "schema") == "openc.sh29.examples.v1";
    usize marker = native_find(d_buffer_text(host), "@CONFIG@");
    if marker >= host.length { ok = false; }
    else if native_contains(text.from_utf8(host.data + marker + 8, host.length - marker - 8), "@CONFIG@") { ok = false; }
    DBuffer host_sha = d_buffer_create(64); winmd_sha256_hex(host.data, host.length, host_sha);
    DBuffer examples = d_buffer_create(4194304); d_put(examples, "["); usize emitted = 0;
    usize old_examples = sh39_jfield(manifest, 0, "examples"); usize index = 0;
    while ok && index < sh39_jcount(manifest, old_examples) {
        usize entry = sh39_jat(manifest, old_examples, index);
        if !starts_with_ascii(sh39_jget(manifest, entry, "id"), 0, "gui-") {
            if emitted != 0 { d_put(examples, ",\n"); }
            sh39_jemit(manifest, entry, examples, true, false, 1); emitted = emitted + 1;
        }
        index = index + 1;
    }
    usize lessons = sh39_jfield(catalog, 0, "examples"); index = 0;
    while ok && index < sh39_jcount(catalog, lessons) {
        usize row = sh39_jat(catalog, lessons, index);
        text identifier = sh39_jget(catalog, row, "id");
        usize mode = sh39_jnumber(catalog, row, "mode"); usize rows = sh39_jnumber(catalog, row, "rows");
        usize cycles = sh39_jnumber(catalog, row, "cycles");
        ok = catalog.ok && sh39_foundation_id(identifier) && mode <= 5 && rows >= 1 && rows <= 8192 && cycles <= 128;
        usize prior = 0;
        while ok && prior < index {
            if sh39_jget(catalog, sh39_jat(catalog, lessons, prior), "id") == identifier { ok = false; }
            prior = prior + 1;
        }
        if !ok { break; }
        DBuffer config = d_buffer_create(4096);
        d_put(config, "text sample_id() { return "); sh39_json_text(config, identifier); d_put(config, "; }\ntext sample_title() { return ");
        sh39_json_text(config, sh39_jget(catalog, row, "title")); d_put(config, "; }\nusize sample_mode() { return ");
        d_put_usize(config, mode); d_put(config, "; }\nusize sample_rows() { return "); d_put_usize(config, rows);
        d_put(config, "; }\nusize sample_cycles() { return "); d_put_usize(config, cycles); d_put(config, "; }");
        DBuffer source = d_buffer_create(262144); d_put_raw(source, host.data, marker); d_put(source, d_buffer_text(config));
        d_put_raw(source, host.data + marker + 8, host.length - marker - 8);
        DBuffer source_sha = d_buffer_create(64); winmd_sha256_hex(source.data, source.length, source_sha);
        DBuffer readme = d_buffer_create(8192);
        sh39_foundation_readme(catalog, row, identifier, rows, d_buffer_text(source_sha), d_buffer_text(host_sha), readme);
        DBuffer provenance = d_buffer_create(8192);
        d_put(provenance, "{\"schema\": \"openc.gui_foundation_source.v1\", \"id\": "); sh39_json_text(provenance, identifier);
        d_put(provenance, ", \"host_sha256\": "); sh39_json_text(provenance, d_buffer_text(host_sha));
        d_put(provenance, ", \"configuration\": "); sh39_jemit(catalog, row, provenance, true, false, 1);
        d_put(provenance, ", \"source_sha256\": "); sh39_json_text(provenance, d_buffer_text(source_sha));
        d_put(provenance, ", \"execution_verified\": false}\n");
        DBuffer folder = d_buffer_create(1024); d_put(folder, "docs/sh29_examples/"); d_put(folder, identifier);
        usize prefix_length = folder.length; d_put(folder, "/task.p"); ok = sh39_ref_add(outputs, d_buffer_text(folder), source);
        folder.length = prefix_length; d_put(folder, "/README.md"); ok = ok && sh39_ref_add(outputs, d_buffer_text(folder), readme);
        folder.length = prefix_length; d_put(folder, "/provenance.json"); ok = ok && sh39_ref_add(outputs, d_buffer_text(folder), provenance);
        if emitted != 0 { d_put(examples, ",\n"); }
        DBuffer stdout = d_buffer_create(512); d_put(stdout, identifier); d_put(stdout, " result=0\n");
        d_put(examples, "{\"id\": "); sh39_json_text(examples, identifier); d_put(examples, ", \"title\": "); sh39_json_text(examples, sh39_jget(catalog, row, "title"));
        d_put(examples, ", \"source\": \"task.p\", \"mode\": \"script\", \"subsystem\": \"window\", \"directory\": "); sh39_json_text(examples, identifier);
        d_put(examples, ", \"entry_relative_path\": \"task.p\", \"project\": null, \"target\": \"windows-x86_64\", \"run_timeout_seconds\": 30, \"args\": [\"--hidden\"], \"expected_stdout\": ");
        sh39_json_text(examples, d_buffer_text(stdout)); d_put(examples, ", \"expected_stderr\": \"\", \"expected_exit\": 0, \"cases\": [{\"id\": \"hidden-contract\", \"args\": [\"--hidden\"], \"expected_stdout\": ");
        sh39_json_text(examples, d_buffer_text(stdout)); d_put(examples, ", \"expected_stderr\": \"\", \"expected_exit\": 0}], \"resource_files\": [\"task.p\", \"README.md\"]}");
        emitted = emitted + 1;
        d_buffer_destroy(stdout); d_buffer_destroy(config); d_buffer_destroy(source); d_buffer_destroy(source_sha);
        d_buffer_destroy(readme); d_buffer_destroy(provenance); d_buffer_destroy(folder);
        index = index + 1;
    }
    d_put(examples, "]");
    DBuffer manifest_output = d_buffer_create(4194304); d_put(manifest_output, "{\n"); index = 0;
    while ok && index < sh39_jcount(manifest, 0) {
        usize key = sh39_jat(manifest, 0, index);
        if index != 0 { d_put(manifest_output, ",\n"); }
        d_put(manifest_output, "  "); text name = sh39_jstr(manifest, key); sh39_json_text(manifest_output, name); d_put(manifest_output, ": ");
        if name == "examples" { d_put(manifest_output, d_buffer_text(examples)); }
        else { sh39_jemit(manifest, key + 1, manifest_output, true, false, 1); }
        index = index + 1;
    }
    d_put(manifest_output, "\n}\n");
    ok = ok && catalog.ok && manifest.ok && examples.ok && sh39_ref_add(outputs, "docs/sh29_examples/manifest.json", manifest_output);
    d_buffer_destroy(host); d_buffer_destroy(host_sha); d_buffer_destroy(examples); d_buffer_destroy(manifest_output);
    sh39_jdestroy(catalog); sh39_jdestroy(manifest);
    if !ok { io.error("reference: invalid GUI foundation catalog/host/manifest\n"); }
    return ok;
}
