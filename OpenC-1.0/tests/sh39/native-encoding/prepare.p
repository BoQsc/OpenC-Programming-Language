import system.file;
import system.io;
import system.memory;
import system.text;

unsafe bool matches(text source, usize offset, text expected) {
    if offset > source.length || expected.length > source.length - offset { return false; }
    usize index = 0;
    while index < expected.length {
        if text.byte_at_unchecked(source, offset + index) != text.byte_at_unchecked(expected, index) { return false; }
        index = index + 1;
    }
    return true;
}

unsafe usize append(ptr byte output, usize offset, text value) {
    text.copy_utf8_unchecked(output + offset, value);
    return offset + value.length;
}

bool owned_source(text name) {
    return name == "backend_x64_encoder.p" || name == "backend_native_scalar_part1b.p" ||
        name == "backend_native_scalar_control.p" || name == "backend_native_scalar_analysis.p" ||
        name == "backend_native_scalar_emit_basic.p" || name == "backend_native_scalar_emit_composite.p" ||
        name == "backend_native_scalar_part3.p";
}

unsafe i32 main() {
    text project;
    status loaded = file.read_text("build-output/sh39-dev/openc.project.json", out project);
    if !loaded.ok { return 1; }
    ptr byte output = memory.alloc(project.length * 3 + 1024);
    scope memory.free(output);
    usize cursor = 0;
    usize written = 0;
    while cursor < project.length {
        if text.byte_at_unchecked(project, cursor) == 34 {
            usize end = cursor + 1;
            while end < project.length && text.byte_at_unchecked(project, end) != 34 {
                if text.byte_at_unchecked(project, end) == 92 { end = end + 1; }
                end = end + 1;
            }
            usize name_start = end;
            while name_start > cursor + 1 && text.byte_at_unchecked(project, name_start - 1) != 47 &&
                text.byte_at_unchecked(project, name_start - 1) != 92 { name_start = name_start - 1; }
            usize name_length = end - name_start;
            text.copy_utf8_slice_unchecked(output + written, project, name_start, name_length);
            text name = text.from_utf8(output + written, name_length);
            if name == "driver.p" {
                written = append(output, written, "\"driver_support.p\", \"probe.p\"");
            } else if owned_source(name) {
                written = append(output, written, "\"../../../compiler/selfhost/source/");
                text.copy_utf8_slice_unchecked(output + written, project, name_start, name_length);
                written = written + name_length;
                written = append(output, written, "\"");
            } else {
                text.copy_utf8_slice_unchecked(output + written, project, cursor, end + 1 - cursor);
                written = written + end + 1 - cursor;
            }
            cursor = end + 1;
        } else {
            *(output + written) = cast(byte, text.byte_at_unchecked(project, cursor));
            cursor = cursor + 1; written = written + 1;
        }
    }
    status saved = file.write_text("tests/sh39/native-encoding/generated.project.json", text.from_utf8(output, written));
    if !saved.ok { return 2; }
    text driver;
    status read_driver = file.read_text("build-output/sh39-dev/driver.p", out driver);
    if !read_driver.ok { return 3; }
    cursor = 0;
    while cursor < driver.length && !matches(driver, cursor, "unsafe i32 main() {") { cursor = cursor + 1; }
    if cursor == driver.length { return 4; }
    text.copy_utf8_slice_unchecked(output, driver, 0, cursor);
    status saved_driver = file.write_text("tests/sh39/native-encoding/driver_support.p", text.from_utf8(output, cursor));
    if !saved_driver.ok { return 5; }
    io.println("native encoding probe project prepared");
    return 0;
}
