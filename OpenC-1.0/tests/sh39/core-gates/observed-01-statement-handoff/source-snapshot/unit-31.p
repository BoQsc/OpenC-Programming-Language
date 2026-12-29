import system.file;
import system.memory;
import system.text;

text sh39_retention_name(usize index) {
    if index == 0 { return "small_single_file"; }
    if index == 1 { return "many_files"; }
    if index == 2 { return "large_functions"; }
    if index == 3 { return "control_flow"; }
    return "startup_file_allocation";
}

usize sh39_retention_files(usize index) {
    if index == 1 { return 24; } if index == 2 { return 8; } if index == 3 { return 4; } return 1;
}

usize sh39_retention_functions(usize index) {
    if index == 0 { return 24; } if index == 1 { return 16; } if index == 2 { return 256; } return 64;
}

usize sh39_retention_operations(usize index) {
    if index == 0 { return 4; } if index == 1 { return 6; } if index == 2 { return 12; } return 9;
}

unsafe void sh39_retention_pad(ref DBuffer target, usize value, usize digits) {
    usize divisor = 1; usize position = 1;
    while position < digits { divisor = divisor * 10; position = position + 1; }
    while divisor > 1 { if value < divisor { d_put_byte(target, 48); } divisor = divisor / 10; }
    d_put_usize(target, value);
}

unsafe text sh39_retention_filename(usize index) {
    DBuffer name = d_buffer_create(32); d_put(name, "source_"); sh39_retention_pad(name, index, 4); d_put(name, ".p"); return d_buffer_text(name);
}

unsafe void sh39_retention_function_name(ref DBuffer target, usize index) {
    d_put(target, "sh27_work_"); sh39_retention_pad(target, index, 6);
}

unsafe i64 sh39_retention_function(ref DBuffer target, usize index, usize operations, bool control, i64 expected) {
    d_put(target, "i64 "); sh39_retention_function_name(target, index); d_put(target, "(i64 value) {\n");
    usize operation = 0;
    while operation < operations {
        usize amount = ((index + 1) * (operation + 3)) % 97 + 1;
        if control && operation % 3 == 0 {
            d_put(target, "    if value % 2 == 0 {\n        value = value + "); d_put_usize(target, amount);
            d_put(target, ";\n    } else {\n        value = value - "); d_put_usize(target, amount); d_put(target, ";\n    }\n");
            if expected % 2 == 0 { expected = expected + cast(i64, amount); } else { expected = expected - cast(i64, amount); }
        } else if control && operation % 3 == 1 {
            d_put(target, "    i64 cursor_"); d_put_usize(target, operation); d_put(target, " = 0;\n    while cursor_"); d_put_usize(target, operation);
            d_put(target, " < 2 {\n        value = value + cursor_"); d_put_usize(target, operation); d_put(target, " + "); d_put_usize(target, amount);
            d_put(target, ";\n        cursor_"); d_put_usize(target, operation); d_put(target, " = cursor_"); d_put_usize(target, operation); d_put(target, " + 1;\n    }\n");
            expected = expected + cast(i64, amount * 2 + 1);
        } else if operation % 3 == 0 {
            d_put(target, "    value = value + "); d_put_usize(target, amount); d_put(target, ";\n"); expected = expected + cast(i64, amount);
        } else if operation % 3 == 1 {
            d_put(target, "    value = value * 1 + "); d_put_usize(target, amount); d_put(target, ";\n"); expected = expected + cast(i64, amount);
        } else {
            d_put(target, "    value = value - "); d_put_usize(target, amount / 2); d_put(target, ";\n"); expected = expected - cast(i64, amount / 2);
        }
        operation = operation + 1;
    }
    d_put(target, "    return value;\n}\n\n"); return expected;
}

unsafe bool sh39_retention_generate(text directory, usize workload) {
    if !sh39_library_mkdir(directory) { return false; }
    if workload == 4 { return false; }
    usize files = sh39_retention_files(workload); usize functions = sh39_retention_functions(workload); usize operations = sh39_retention_operations(workload);
    usize file_index = 0; i64 expected = 0; bool good = true;
    DBuffer project = d_buffer_create(65536);
    d_put(project, "{\n  \"name\": \"sh27-"); d_put(project, sh39_retention_name(workload));
    d_put(project, "\",\n  \"version\": \"1.0.0\",\n  \"edition\": \"OpenC 1.0\",\n  \"profile\": \"standard\",\n  \"target\": \"windows-x86_64\",\n  \"modules\": {\n");
    while file_index < files && good {
        DBuffer source = d_buffer_create(1048576); usize local = 0;
        while local < functions {
            i64 calculated = sh39_retention_function(source, file_index * functions + local, operations, workload == 3, expected);
            if file_index == 0 { expected = calculated; } local = local + 1;
        }
        if file_index == 0 {
            d_put(source, "i32 main() {\n    i64 value = 0;\n"); local = 0;
            while local < functions { d_put(source, "    value = "); sh39_retention_function_name(source, local); d_put(source, "(value);\n"); local = local + 1; }
            d_put(source, "    if value != "); if expected < 0 { d_put_byte(source, 45); d_put_usize(source, cast(usize, -expected)); } else { d_put_usize(source, cast(usize, expected)); }
            d_put(source, " { return 1; }\n    return 0;\n}\n");
        }
        text filename = sh39_retention_filename(file_index);
        good = source.ok && sh39_library_write(sh39_library_join(directory, filename), source);
        d_put(project, "    \"sh27.source_"); sh39_retention_pad(project, file_index, 4); d_put(project, "\": [\n      "); cli_json_text(project, filename); d_put(project, "\n    ]");
        if file_index + 1 != files { d_put_byte(project, 44); } d_put_byte(project, 10);
        sh28_platform_release_text(filename); d_buffer_destroy(source); file_index = file_index + 1;
    }
    d_put(project, "  },\n  \"output_directory\": \"build\"\n}\n");
    good = good && project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return good;
}

unsafe bool sh39_retention_input_valid(text directory, text spec, usize workload) {
    text workloads = sh39_library_raw(spec, "workloads"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; bool found = false;
    while !state.failed {
        text row = sh39_library_next(workloads, state); if row == "" { break; }
        if sh39_library_field(row, "name") == sh39_retention_name(workload) {
            if found { return false; } found = true; text files = sh39_library_raw(row, "files"); JsonState entries = JsonState{cursor = 0, failed = false};
            while !entries.failed {
                text entry = sh39_library_next(files, entries); if entry == "" { break; }
                text filename = sh39_library_field(entry, "name");
                if !sh39_relative_safe(filename) || cli_contains_byte(filename, 47) ||
                    !sh39_library_hash(sh39_library_join(directory, filename), sh39_library_field(entry, "sha256")) { return false; }
                count = count + 1;
            }
            if entries.failed { return false; }
        }
    }
    return !state.failed && found && count == sh39_retention_files(workload) + 1;
}

unsafe bool sh39_retention_runtime_input(text root, text directory) {
    if !sh39_library_mkdir(directory) { return false; }
    text original = sh39_library_join(root, "benchmarks/sh27/runtime/openc");
    text[2] names = {"main.p", "openc.project.json"};
    text[2] hashes = {"121b608336e4f0825e9eabb49fa66db34c36537f2cb79bc03e5ae47f448f2666", "2d688615765ccb2aab187c34a32f5ce64af79b27828c26f55343b7ef681cf40b"};
    usize index = 0;
    while index < 2 {
        text path = sh39_library_join(original, names[index]);
        DBuffer data = sh39_library_read(path, 131072);
        bool copied = data.ok && sh39_library_hash(path, hashes[index]) && sh39_library_write(sh39_library_join(directory, names[index]), data);
        d_buffer_destroy(data); if !copied { return false; } index = index + 1;
    }
    return true;
}
