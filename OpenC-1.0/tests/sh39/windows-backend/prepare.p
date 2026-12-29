import system.file;
import system.memory;
import system.process;
import system.text;

struct WindowsGateProjection { ptr byte data; usize length; }
unsafe bool windows_gate_put(ref WindowsGateProjection output, text value) {
    usize length = text.byte_length(value); if length > 4194304 - output.length { return false; }
    text.copy_utf8_unchecked(output.data + output.length, value); output.length = output.length + length; return true;
}
unsafe bool windows_gate_matches(ptr byte source, usize length, usize at, text value) {
    usize width = text.byte_length(value); return at + width <= length && text.from_utf8(source + at, width) == value;
}
text windows_gate_unit(usize index) {
    if index == 0 { return "sh39_windows_backend_gate.p"; }
    if index == 1 { return "sh39_windows_backend_gate_files.p"; }
    if index == 2 { return "sh39_windows_backend_gate_fixtures.p"; }
    if index == 3 { return "sh39_windows_backend_gate_windows.p"; }
    return "sh39_windows_backend_gate_bootstrap.p";
}
i32 main() {
    if process.argument_count() != 3 { return 64; }
    text root = process.argument(0); text base = process.argument(1); text output_directory = process.argument(2);
    text manifest; status read = file.read_text(text.concat(base, "/openc.project.json"), out manifest); if !read.ok { return 1; }
    text original; status driver = file.read_text(text.concat(base, "/snapshot/compiler/selfhost/source/main_driver.p"), out original); if !driver.ok { return 2; }
    unsafe {
        WindowsGateProjection changed = WindowsGateProjection{data = memory.alloc(4194304), length = 0};
        WindowsGateProjection project = WindowsGateProjection{data = memory.alloc(4194304), length = 0};
        ptr byte input = memory.alloc(text.byte_length(original)); ptr byte json = memory.alloc(text.byte_length(manifest));
        if changed.data == null || project.data == null || input == null || json == null { memory.free(changed.data); memory.free(project.data); memory.free(input); memory.free(json); return 3; }
        scope memory.free(changed.data); scope memory.free(project.data); scope memory.free(input); scope memory.free(json);
        text.copy_utf8_unchecked(input, original); text.copy_utf8_unchecked(json, manifest);
        usize at = 0; usize renamed = 0; bool okay = true;
        while okay && at < text.byte_length(original) {
            if windows_gate_matches(input, text.byte_length(original), at, "unsafe i32 main()") { okay = windows_gate_put(changed, "unsafe i32 windows_backend_unused_driver()"); renamed = renamed + 1; at = at + 17; }
            else { okay = windows_gate_put(changed, text.from_utf8(input + at, 1)); at = at + 1; }
        }
        if !okay || renamed != 1 { return 4; }
        status staged = file.write_bytes(text.concat(output_directory, "/evidence-main-driver.p"), changed.data, changed.length); if !staged.ok { return 5; }
        at = 0; usize appended = 0;
        while okay && at < text.byte_length(manifest) {
            if windows_gate_matches(json, text.byte_length(manifest), at, "\"snapshot/compiler/selfhost/source/main.p\"") {
                text main = text.concat(text.concat("\"", base), "/snapshot/compiler/selfhost/source/main.p\""); okay = windows_gate_put(project, main);
                usize index = 0;
                while okay && index < 5 { okay = windows_gate_put(project, text.concat(text.concat(",\"", root), text.concat("/compiler/selfhost/source/", text.concat(windows_gate_unit(index), "\"")))); index = index + 1; }
                okay = okay && windows_gate_put(project, text.concat(text.concat(",\"", output_directory), "/driver.p\"")); at = at + 42; appended = appended + 1;
            } else if windows_gate_matches(json, text.byte_length(manifest), at, "\"snapshot/compiler/selfhost/source/main_driver.p\"") {
                okay = windows_gate_put(project, text.concat(text.concat("\"", output_directory), "/evidence-main-driver.p\"")); at = at + 49;
            } else if windows_gate_matches(json, text.byte_length(manifest), at, "\"snapshot/") {
                okay = windows_gate_put(project, text.concat(text.concat("\"", base), "/snapshot/")); at = at + 10;
            } else { okay = windows_gate_put(project, text.from_utf8(json + at, 1)); at = at + 1; }
        }
        if !okay || appended != 1 { return 6; }
        status written = file.write_bytes(text.concat(output_directory, "/host.project.json"), project.data, project.length); if !written.ok { return 7; }
    }
    return 0;
}
