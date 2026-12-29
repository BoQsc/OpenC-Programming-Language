import system.file;
import system.memory;
import system.process;
import system.text;

struct RevisionProjection { ptr byte data; usize length; }
unsafe bool revision_projection_put(ref RevisionProjection target, text value) {
    usize count = text.byte_length(value); if count > 4194304 - target.length { return false; }
    text.copy_utf8_unchecked(target.data + target.length, value); target.length = target.length + count; return true;
}
unsafe bool revision_projection_matches(ptr byte source, usize length, usize offset, text value) {
    usize count = text.byte_length(value); return offset + count <= length && text.from_utf8(source + offset, count) == value;
}
text revision_projection_unit(usize index) {
    if index == 0 { return "sh39_benchmark_portfolio.p"; }
    if index == 1 { return "sh39_benchmark_portfolio_policy.p"; }
    if index == 2 { return "sh39_benchmark_portfolio_report.p"; }
    if index == 3 { return "sh39_benchmark_portfolio_statistics.p"; }
    if index == 4 { return "sh39_benchmark_portfolio_prepare.p"; }
    if index == 5 { return "sh39_benchmark_portfolio_bootstrap.p"; }
    if index == 6 { return "sh39_benchmark_portfolio_fixture.p"; }
    if index == 7 { return "sh39_benchmark_portfolio_pairs.p"; }
    if index == 8 { return "sh39_benchmark_portfolio_contract.p"; }
    if index == 9 { return "sh39_benchmark_revision.p"; }
    if index == 10 { return "sh39_benchmark_revision_model.p"; }
    if index == 11 { return "sh39_benchmark_revision_policy.p"; }
    if index == 12 { return "sh39_benchmark_revision_process.p"; }
    if index == 13 { return "sh39_benchmark_revision_fixture.p"; }
    return "sh39_benchmark_revision_report.p";
}
i32 main() {
    if process.argument_count() != 2 { return 64; }
    text root = process.argument(0); text filename = process.argument(1); text source;
    status read = file.read_text(text.concat(root, "/compiler/selfhost/openc.project.json"), out source); if !read.ok { return 1; }
    unsafe {
        usize length = text.byte_length(source); ptr byte input = memory.alloc(length);
        RevisionProjection target = RevisionProjection{data = memory.alloc(4194304), length = 0};
        if input == null || target.data == null { memory.free(input); memory.free(target.data); return 2; }
        scope memory.free(input); scope memory.free(target.data); text.copy_utf8_unchecked(input, source);
        bool[15] present = {false, false, false, false, false, false, false, false, false, false, false, false, false, false, false};
        usize unit = 0;
        while unit < 15 {
            text needle = text.concat("\"source/", text.concat(revision_projection_unit(unit), "\"")); usize scan = 0;
            while scan < length { if revision_projection_matches(input, length, scan, needle) { present[unit] = true; break; } scan = scan + 1; }
            unit = unit + 1;
        }
        usize cursor = 0; bool passed = true; usize main_count = 0;
        while passed && cursor < length {
            if revision_projection_matches(input, length, cursor, "\"source/main.p\"") {
                main_count = main_count + 1; passed = revision_projection_put(target, text.concat(text.concat("\"", root), "/compiler/selfhost/source/main.p\""));
                unit = 0;
                while passed && unit < 15 {
                    if !present[unit] { passed = revision_projection_put(target, text.concat(text.concat(",\"", root), text.concat("/compiler/selfhost/source/", text.concat(revision_projection_unit(unit), "\"")))); }
                    unit = unit + 1;
                }
                cursor = cursor + 15;
            } else if revision_projection_matches(input, length, cursor, "\"source/") {
                passed = revision_projection_put(target, text.concat(text.concat("\"", root), "/compiler/selfhost/source/")); cursor = cursor + 8;
            } else if revision_projection_matches(input, length, cursor, "\"../../runtime\"") {
                passed = revision_projection_put(target, text.concat(text.concat("\"", root), "/runtime\"")); cursor = cursor + 15;
            } else if revision_projection_matches(input, length, cursor, "\"../../standard_library\"") {
                passed = revision_projection_put(target, text.concat(text.concat("\"", root), "/standard_library\"")); cursor = cursor + 24;
            } else if revision_projection_matches(input, length, cursor, "\"openc.windows.manifest\"") {
                passed = revision_projection_put(target, text.concat(text.concat("\"", root), "/compiler/selfhost/openc.windows.manifest\"")); cursor = cursor + 24;
            } else { passed = revision_projection_put(target, text.from_utf8(input + cursor, 1)); cursor = cursor + 1; }
        }
        if !passed || main_count != 1 { return 3; } status written = file.write_bytes(filename, target.data, target.length); if !written.ok { return 4; }
    }
    return 0;
}
