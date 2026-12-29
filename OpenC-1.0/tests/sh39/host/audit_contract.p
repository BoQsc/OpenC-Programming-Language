import system.io;
import system.text;

i32 main() {
    unsafe {
        if !sh39_audit_script("build.cmd") || !sh39_audit_script("test.py") || !sh39_audit_script("run.ps1") || !sh39_audit_script("run.bat") || !sh39_audit_script("RUN.PS1") || sh39_audit_script("build.p") { return 1; }
        if sh39_audit_excluded("bin") || sh39_audit_excluded("compiler/bootstrap") || !sh39_audit_excluded("third_party") { return 2; }
        if sh39_audit_hash("") != 2166136261 || sh39_audit_hash("abc") == sh39_audit_hash("abd") { return 3; }
        text object = "{\"path\":\"first.py\",\"note\":\"a \\\"path\\\": \\\"fake.py\\\"\",\"classification\":\"CONVERT\"}";
        if sh39_audit_field(object, "path") != "first.py" || sh39_audit_field(object, "classification") != "CONVERT" { return 4; }
        if sh39_audit_field("{\"path\":\"a.py\",\"path\":\"b.py\"}", "path") != "" { return 5; }
        text entries; status parsed = sh39_audit_entries("{\"schema\":\"openc.dependencies.v1\",\"entries\":[{\"path\":\"first.py\"}]}", out entries); if !parsed.ok { return 6; }
        text row; usize count; status found = sh39_audit_find(entries, "first.py", out row, out count); if !found.ok { return 7; } if count != 1 { return 8; }
        text missing_row; usize missing_count; status missing = sh39_audit_find(entries, "other.py", out missing_row, out missing_count); if !missing.ok { return 9; } if missing_count != 0 { return 10; }
        text duplicates; status duplicate_entries = sh39_audit_entries("{\"entries\":[],\"entries\":[]}", out duplicates); if duplicate_entries.ok { return 11; }
        text invalid; status rejected = sh39_audit_entries("{} garbage", out invalid); if rejected.ok { return 12; }
    }
    io.println("dependency-audit-contract-ok"); return 0;
}
