import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_audit_match_compare(ref Sh39AuditMatcher matcher, text scripts, text line, ref usize comparisons) {
    if !sh39_audit_match_line(matcher, line) { return false; } usize cursor = 0; usize index = 0; usize expected_hits = 0;
    while cursor < text.byte_length(scripts) {
        text script = sh39_audit_line(scripts, cursor); text base = sh39_audit_basename(script);
        bool expected = native_contains(line, base);
        if sh39_audit_suffix(base, ".py") && sh39_audit_import_reference(line, sh39_audit_slice(base, 0, text.byte_length(base) - 3)) { expected = true; }
        bool actual = sh39_audit_match_referenced(matcher, scripts, line, index); if actual != expected { return false; }
        if expected { expected_hits = expected_hits + 1; } comparisons = comparisons + 1; index = index + 1;
    }
    usize observed = 0; index = 0;
    while index < matcher.hits { usize hit = read_usize(matcher.matched, index * 8); if sh39_audit_match_referenced(matcher, scripts, line, hit) { observed = observed + 1; } index = index + 1; }
    return observed == expected_hits;
}

unsafe bool sh39_audit_match_contracts(ref DBuffer report) {
    text scripts = "first/a.py\nsecond/a.py\nfirst/ba.py\nscript/aba.py\nscript/aaba.py\nfolder/check.ps1\nfolder/test.cmd\nfolder/世界.py\nfolder/.py\n";
    Sh39AuditMatcher matcher = sh39_audit_match_create(scripts); ptr byte owner = reinterpret(ptr byte, &matcher); scope sh39_audit_match_destroy(owner);
    bool valid = matcher.ok && matcher.script_count == 9; usize comparisons = 0;
    text[18] lines = {"", "nothing at all", "a.py a.py a.py", "aaba.py ba.py", "import a", "from pkg import a", "import package.a as name, ba", "from . import a, ba", "from . import value", "   import 世界", "世界.py", "echo check.ps1 test.cmd", "A.PY", "ordinary text mentions a but is not import", "import not_a", "import a_extra", "from a import value", "abcaba.py and aaba.py"};
    usize index = 0;
    while valid && index < 18 { valid = sh39_audit_match_compare(matcher, scripts, lines[index], comparisons); index = index + 1; }
    DBuffer generated_scripts = d_buffer_create(65536); DBuffer line = d_buffer_create(1048704);
    usize count = 0;
    while count < 512 { d_put(generated_scripts, "directory-"); d_put_usize(generated_scripts, count); d_put(generated_scripts, "/shared.py\n"); count = count + 1; }
    Sh39AuditMatcher duplicates = sh39_audit_match_create(d_buffer_text(generated_scripts)); ptr byte duplicates_owner = reinterpret(ptr byte, &duplicates); scope sh39_audit_match_destroy(duplicates_owner);
    bool shared = generated_scripts.ok && duplicates.ok && duplicates.script_count == 512 && sh39_audit_match_compare(duplicates, d_buffer_text(generated_scripts), "from . import shared", comparisons) && duplicates.hits == 512;
    count = 0; while count < 1048576 { d_put_byte(line, 120); count = count + 1; } d_put(line, " aaba.py 世界.py");
    bool large = line.ok && sh39_audit_match_compare(matcher, scripts, d_buffer_text(line), comparisons);
    matcher.epoch = ~cast(usize, 0); bool overflow = !sh39_audit_match_line(matcher, "a.py");
    Sh39AuditMatcher empty = sh39_audit_match_create(""); bool empty_rejected = !empty.ok; sh39_audit_match_destroy(reinterpret(ptr byte, &empty));
    DBuffer excessive = d_buffer_create(32768); count = 0; while count < 4097 { d_put(excessive, "a.py\n"); count = count + 1; }
    Sh39AuditMatcher bounded = sh39_audit_match_create(d_buffer_text(excessive)); bool bounded_rejected = excessive.ok && !bounded.ok; sh39_audit_match_destroy(reinterpret(ptr byte, &bounded));
    text paths = "z\nab\na\n世界\nA\n.p\n"; Sh39AuditPaths sorted = sh39_audit_sort_paths(paths); scope memory.free(sorted.rows);
    text previous = ""; usize path_index = 0; bool sort_exact = sorted.ok && sorted.count == 6;
    while sort_exact && path_index < sorted.count { text expected = sh39_audit_next_path(paths, previous); sort_exact = expected != "" && expected == sh39_audit_sorted_path(paths, sorted, path_index); previous = expected; path_index = path_index + 1; }
    Sh39AuditPaths repeated = sh39_audit_sort_paths("same\nsame\n"); scope memory.free(repeated.rows); sort_exact = sort_exact && !repeated.ok;
    bool passed = valid && index == 18 && shared && large && overflow && empty_rejected && bounded_rejected && sort_exact;
    d_put(report, "{\"schema\":\"openc.sh39.audit_match_contract.v1\",\"implementation_language\":\"OpenC\",\"naive_reference_comparisons\":"); d_put_usize(report, comparisons);
    d_put(report, ",\"import-and-full-name-equivalence\":"); native_put_bool(report, valid); d_put(report, ",\"512-identical-basenames\":"); native_put_bool(report, shared);
    d_put(report, ",\"one-MiB-line-equivalence\":"); native_put_bool(report, large); d_put(report, ",\"epoch-overflow-rejected\":"); native_put_bool(report, overflow);
    d_put(report, ",\"empty-and-over-bound-rejected\":"); native_put_bool(report, empty_rejected && bounded_rejected);
    d_put(report, ",\"path-sort-byte-order-and-duplicate-rejection\":"); native_put_bool(report, sort_exact); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    d_buffer_destroy(generated_scripts); d_buffer_destroy(line); d_buffer_destroy(excessive); return passed && report.ok;
}

unsafe i32 sh39_audit_match_check_command() {
    if process.argument_count() != 2 { return 64; } DBuffer report = d_buffer_create(16384); bool passed = sh39_audit_match_contracts(report);
    io.print(d_buffer_text(report)); d_buffer_destroy(report); if passed { return 0; } return 1;
}
