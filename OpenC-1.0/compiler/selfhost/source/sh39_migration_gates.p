import system.memory;

unsafe bool sh39_migration_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    if gate_name == "sh39-filesystem" { return sh39_migration_filesystem(compiler, root, output, report); }
    if gate_name == "sh39-foreign-runtime-unavailable" { return sh39_migration_foreign(compiler, root, output, report); }
    d_put(report, "{\"schema\":\"openc.sh39.migration_unknown.v1\",\"partial\":true,\"status\":\"FAIL\",\"overall_sh39_qualified\":false}\n"); return false;
}
