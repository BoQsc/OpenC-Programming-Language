import system.file;
import system.memory;
import system.text;

unsafe void sh39_audit_reference_fixture_inventory(ref Sh39AuditCensus census, ref DBuffer inventory) {
    inventory.length = 0; d_put(inventory, "{\"schema\":\"openc.dependencies.v1\",\"reference_blob_encoding\":\"source-byte-range-sha256.v1\",\"reference_blobs\":{");
    d_put(inventory, d_buffer_text(census.reference_blobs)); d_put(inventory, "}}");
}

unsafe void sh39_audit_reference_contracts(ref Sh39ReferenceGate gate, text root, text output) {
    Sh39AuditCensus census = Sh39AuditCensus{scripts = d_buffer_create(1), sources = d_buffer_create(1), usages = d_buffer_create(1), reference_blobs = d_buffer_create(16384), errors = 0, files = 0, bytes = 0};
    DBuffer line = d_buffer_create(4096); DBuffer source = d_buffer_create(8192); DBuffer source_hash = d_buffer_create(65); DBuffer line_hash = d_buffer_create(65);
    DBuffer encoded = d_buffer_create(8192); DBuffer inventory = d_buffer_create(32768); DBuffer resolved = d_buffer_create(8192);
    usize index = 0; while index < 256 { d_put(line, "abc世界"); index = index + 1; }
    d_put(source, "世界\n"); usize offset = source.length; d_put(source, d_buffer_text(line)); d_put(source, "\nsuffix\n");
    text filename = sh39_library_join(root, "reference-source.txt"); scope sh28_platform_release_text(filename);
    bool prepared = line.ok && source.ok && sh39_write_new(filename, d_buffer_text(source));
    if prepared { winmd_sha256_hex(source.data, source.length, source_hash); winmd_sha256_hex(line.data, line.length, line_hash); }
    sh39_audit_reference(d_buffer_text(line), census, encoded, "reference-source.txt", d_buffer_text(source_hash), offset);
    sh39_audit_reference_fixture_inventory(census, inventory);
    bool roundtrip = prepared && inventory.ok && sh39_audit_reference_load(root, d_buffer_text(inventory), d_buffer_text(line_hash), resolved) && sh39_library_same(line, resolved);
    sh39_gate_case(gate, "source-addressed-long-reference-byte-exact-Unicode-roundtrip", roundtrip);
    usize blob_bytes = census.reference_blobs.length; encoded.length = 0;
    sh39_audit_reference(d_buffer_text(line), census, encoded, "reference-source.txt", d_buffer_text(source_hash), offset);
    sh39_gate_case(gate, "source-addressed-reference-deduplicates-without-copying-full-line", encoded.ok && census.reference_blobs.length == blob_bytes && blob_bytes < 512 && native_contains(d_buffer_text(encoded), d_buffer_text(line_hash)));
    DBuffer altered = d_buffer_create(32768); d_put(altered, d_buffer_text(source)); d_put(altered, "unrelated later change\n");
    bool changed = sh39_library_write(filename, altered); resolved.length = 0;
    bool rejected_changed = changed && !sh39_audit_reference_load(root, d_buffer_text(inventory), d_buffer_text(line_hash), resolved);
    bool restored = sh39_library_write(filename, source);
    sh39_gate_case(gate, "source-addressed-reference-rejects-whole-source-change-outside-line", rejected_changed && restored);
    altered.length = 0; sh39_library_replace(altered, d_buffer_text(inventory), "\"offset\":7", "\"offset\":8"); resolved.length = 0;
    sh39_gate_case(gate, "source-addressed-reference-rejects-nonline-boundary", altered.ok && !sh39_audit_reference_load(root, d_buffer_text(altered), d_buffer_text(line_hash), resolved));
    text blob = sh39_library_raw(sh39_library_raw(d_buffer_text(inventory), "reference_blobs"), d_buffer_text(line_hash));
    text wrong_hash = "0000000000000000000000000000000000000000000000000000000000000000";
    altered.length = 0; d_put(altered, "{\"schema\":\"openc.dependencies.v1\",\"reference_blob_encoding\":\"source-byte-range-sha256.v1\",\"reference_blobs\":{"); cli_json_text(altered, wrong_hash); d_put_byte(altered, 58); d_put(altered, blob); d_put(altered, "}}"); resolved.length = 0;
    sh39_gate_case(gate, "source-addressed-reference-rejects-line-digest-with-valid-source", altered.ok && !sh39_audit_reference_load(root, d_buffer_text(altered), wrong_hash, resolved));
    DBuffer raw = d_buffer_create(2048); index = 0; while index < 2048 { d_put_byte(raw, 255); index = index + 1; } *(raw.data + 1) = cast(byte, 0);
    text raw_path = sh39_library_join(root, "reference-raw.dat"); scope sh28_platform_release_text(raw_path);
    bool raw_written = raw.ok && sh39_library_write(raw_path, raw); source_hash.length = 0; line_hash.length = 0;
    if raw_written { winmd_sha256_hex(raw.data, raw.length, source_hash); winmd_sha256_hex(raw.data, raw.length, line_hash); }
    census.reference_blobs.length = 0; encoded.length = 0;
    sh39_audit_reference(d_buffer_text(raw), census, encoded, "reference-raw.dat", d_buffer_text(source_hash), 0);
    sh39_audit_reference_fixture_inventory(census, altered); resolved.length = 0;
    sh39_gate_case(gate, "source-addressed-reference-preserves-NUL-and-invalid-UTF8-bytes", raw_written && sh39_audit_reference_load(root, d_buffer_text(altered), d_buffer_text(line_hash), resolved) && sh39_library_same(raw, resolved));
    line_hash.length = 0; winmd_sha256_hex(line.data, line.length, line_hash);
    text request = sh39_library_join(output, "reference-inventory.json"); text destination = sh39_library_join(output, "reference-public-result.bin");
    scope sh28_platform_release_text(request); scope sh28_platform_release_text(destination);
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, gate.compiler); d_put(command, " tool audit-reference"); sh39_gate_named(command, "--root=", root);
    sh39_gate_named(command, "--inventory=", request); sh39_gate_named(command, "--sha256=", d_buffer_text(line_hash)); sh39_gate_named(command, "--output=", destination);
    DBuffer stdout = d_buffer_create(4096); DBuffer stderr = d_buffer_create(4096); bool retained = sh39_write_new(request, d_buffer_text(inventory));
    bool ran = retained && sh39_gate_run(gate, "source-reference-public-command", command, gate.root, "", 0, 10000, stdout, stderr);
    DBuffer actual = sh39_library_read(destination, 8192);
    sh39_gate_case(gate, "source-addressed-reference-real-same-image-CLI-roundtrip", ran && stdout.length == 0 && stderr.length == 0 && actual.ok && sh39_library_same(actual, line));
    d_buffer_destroy(actual); d_buffer_destroy(stdout); d_buffer_destroy(stderr); d_buffer_destroy(command); d_buffer_destroy(raw); d_buffer_destroy(altered);
    d_buffer_destroy(line); d_buffer_destroy(source); d_buffer_destroy(source_hash); d_buffer_destroy(line_hash); d_buffer_destroy(encoded); d_buffer_destroy(inventory); d_buffer_destroy(resolved);
    d_buffer_destroy(census.scripts); d_buffer_destroy(census.sources); d_buffer_destroy(census.usages); d_buffer_destroy(census.reference_blobs);
}
