import system.memory;
import system.text;

text sh39_deferred_manifest_path() { return "docs/sh39/deferred-research.json"; }
text sh39_deferred_manifest_sha256() { return "3394eb275e39e70ef3be9c9597d41a3567fad9ec061302d7f75f08ae245f6e0c"; }

unsafe bool sh39_deferred_manifest_bytes(text source) {
    DBuffer digest = d_buffer_create(65);
    winmd_sha256_hex(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))), text.byte_length(source), digest);
    bool valid = digest.ok && d_buffer_text(digest) == sh39_deferred_manifest_sha256();
    d_buffer_destroy(digest); return valid;
}

unsafe bool sh39_deferred_script(text source, text path, text sha256) {
    JsonState state = JsonState{cursor = 0, failed = false}; text entries = sh39_library_raw(source, "scripts");
    while !state.failed {
        text row = sh39_library_next(entries, state); if row == "" { break; }
        if sh39_library_field(row, "path") == path { return sh39_library_field(row, "sha256") == sha256; }
    }
    return false;
}

unsafe DBuffer sh39_deferred_manifest(text root) {
    DBuffer source = sh39_library_read(sh39_audit_path(root, sh39_deferred_manifest_path()), 65536);
    bool valid = source.ok && sh39_deferred_manifest_bytes(d_buffer_text(source));
    JsonState state = JsonState{cursor = 0, failed = false}; text workflows = sh39_library_raw(d_buffer_text(source), "workflows"); usize count = 0;
    while valid && !state.failed {
        text row = sh39_library_next(workflows, state); if row == "" { break; }
        text original = sh39_library_field(row, "original_path"); text archived = sh39_library_field(row, "archived_path"); text digest = sh39_library_field(row, "sha256");
        valid = sh39_library_attributes(sh39_audit_path(root, original)) == 4294967295 && sh39_library_hash(sh39_audit_path(root, archived), digest);
        count = count + 1;
    }
    source.ok = valid && !state.failed && count == 8; return source;
}

unsafe bool sh39_deferred_contracts(text root) {
    DBuffer source = sh39_deferred_manifest(root); DBuffer changed = d_buffer_create(65536);
    text first = "@repository/.github/scripts/sh27_cache_portfolio.py";
    bool passed = source.ok && sh39_deferred_script(d_buffer_text(source), first, "fdbcb7a2707a6ae62cba1894b677f23b423d900b1ed74fbb309e816e2c9a2e84") &&
        !sh39_deferred_script(d_buffer_text(source), first, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa") &&
        !sh39_deferred_script(d_buffer_text(source), "compiler/selfhost/verify_sh28_eval.py", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa") &&
        !sh39_deferred_script(d_buffer_text(source), "compiler/selfhost/sh28_offline_rule.ps1", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
    text[4] fields = {"\"required_product_gates\": 87", "\"severity\": \"warning\"", "\"deferred_is_not_pass\": true", "\"required_bootstrap_generations\": 20"};
    usize index = 0;
    while index < 4 {
        changed.length = 0; sh39_library_replace(changed, d_buffer_text(source), fields[index], "\"unsupported\": 0");
        passed = passed && changed.ok && d_buffer_text(changed) != d_buffer_text(source) && !sh39_deferred_manifest_bytes(d_buffer_text(changed)); index = index + 1;
    }
    d_buffer_destroy(source); d_buffer_destroy(changed); return passed;
}
