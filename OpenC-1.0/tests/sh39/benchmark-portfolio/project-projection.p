import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

struct PortfolioProjectionBuffer { ptr byte data; usize length; usize capacity; }

unsafe bool portfolio_projection_matches(ptr byte source, usize length, usize offset, text needle) {
    usize count = text.byte_length(needle);
    if offset + count > length { return false; }
    return text.from_utf8(source + offset, count) == needle;
}

unsafe bool portfolio_projection_put(ref PortfolioProjectionBuffer output, text value) {
    usize count = text.byte_length(value);
    if count > output.capacity - output.length { return false; }
    text.copy_utf8_unchecked(output.data + output.length, value); output.length = output.length + count; return true;
}

text portfolio_projection_unit(usize index) {
    if index == 0 { return "sh39_benchmark_portfolio.p"; }
    if index == 1 { return "sh39_benchmark_portfolio_policy.p"; }
    if index == 2 { return "sh39_benchmark_portfolio_report.p"; }
    if index == 3 { return "sh39_benchmark_portfolio_statistics.p"; }
    if index == 4 { return "sh39_benchmark_portfolio_prepare.p"; }
    if index == 5 { return "sh39_benchmark_portfolio_bootstrap.p"; }
    if index == 6 { return "sh39_benchmark_portfolio_fixture.p"; }
    if index == 7 { return "sh39_benchmark_portfolio_pairs.p"; }
    return "sh39_benchmark_portfolio_contract.p";
}

i32 main() {
    if process.argument_count() != 2 { return 64; }
    text root = process.argument(0); text target = process.argument(1);
    text source; status loaded = file.read_text(text.concat(root, "/compiler/selfhost/openc.project.json"), out source);
    if !loaded.ok { return 1; }
    unsafe {
        ptr byte input = memory.alloc(text.byte_length(source));
        PortfolioProjectionBuffer output = PortfolioProjectionBuffer{data = memory.alloc(4194304), length = 0, capacity = 4194304};
        if input == null || output.data == null { memory.free(input); memory.free(output.data); return 2; }
        scope memory.free(input); scope memory.free(output.data); text.copy_utf8_unchecked(input, source);
        usize cursor = 0; usize main_count = 0; bool passed = true; bool portfolio_present = false;
        usize scan = 0;
        while scan < text.byte_length(source) {
            if portfolio_projection_matches(input, text.byte_length(source), scan, "\"source/sh39_benchmark_portfolio.p\"") { portfolio_present = true; }
            scan = scan + 1;
        }
        while passed && cursor < text.byte_length(source) {
            if portfolio_projection_matches(input, text.byte_length(source), cursor, "\"source/main.p\"") {
                main_count = main_count + 1;
                passed = portfolio_projection_put(output, text.concat(text.concat("\"", root), "/compiler/selfhost/source/main.p\""));
                usize index = 0;
                while passed && !portfolio_present && index < 9 {
                    passed = portfolio_projection_put(output, text.concat(text.concat(",\"", root), text.concat("/compiler/selfhost/source/", text.concat(portfolio_projection_unit(index), "\"")))); index = index + 1;
                }
                cursor = cursor + 15;
            } else if portfolio_projection_matches(input, text.byte_length(source), cursor, "\"source/") {
                passed = portfolio_projection_put(output, text.concat(text.concat("\"", root), "/compiler/selfhost/source/")); cursor = cursor + 8;
            } else if portfolio_projection_matches(input, text.byte_length(source), cursor, "\"../../runtime\"") {
                passed = portfolio_projection_put(output, text.concat(text.concat("\"", root), "/runtime\"")); cursor = cursor + 15;
            } else if portfolio_projection_matches(input, text.byte_length(source), cursor, "\"../../standard_library\"") {
                passed = portfolio_projection_put(output, text.concat(text.concat("\"", root), "/standard_library\"")); cursor = cursor + 24;
            } else if portfolio_projection_matches(input, text.byte_length(source), cursor, "\"openc.windows.manifest\"") {
                passed = portfolio_projection_put(output, text.concat(text.concat("\"", root), "/compiler/selfhost/openc.windows.manifest\"")); cursor = cursor + 24;
            } else {
                passed = portfolio_projection_put(output, text.from_utf8(input + cursor, 1)); cursor = cursor + 1;
            }
        }
        if !passed || main_count != 1 { return 3; }
        status written = file.write_bytes(target, output.data, output.length); if !written.ok { return 4; }
    }
    io.println("benchmark-portfolio-semantic-projection-only"); return 0;
}
