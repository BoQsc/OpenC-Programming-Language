import system.data;
import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

text join(text root, text relative) { return text.concat(text.concat(root, "/"), relative); }
bool contains(text source, text needle) { usize offset; status found = text.find(source, needle, 0, out offset); return found.ok; }
bool put(ref data.TextBuilder target, text value) { status written = data.append(target, value); return written.ok; }

status quoted(text value, out text result) {
    data.JsonStreamWriter writer;
    status created = data.json_stream_writer(16384, 16384, 1, out writer);
    if !created.ok { return created; }
    scope data.json_stream_writer_destroy(writer);
    status written = data.json_stream_write(writer, data.JsonEvent{kind = 4, value = value, boolean = false});
    if !written.ok { return written; }
    status finished = data.json_stream_finish(writer);
    if !finished.ok { return finished; }
    return data.json_stream_drain(writer, out result);
}

status normalized(text source, out text result) {
    memory.Bytes input;
    status encoded = text.encode_utf8(source, out input);
    if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(input);
    memory.Bytes output;
    status allocated = memory.allocate(input.length, out output);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(output);
    usize index = 0; usize used = 0;
    while index < input.length {
        u8 character; status read = memory.byte_at(input, index, out character);
        if !read.ok { return read; }
        bool skip = false;
        if character == 13 && index + 1 < input.length {
            u8 next; status selected = memory.byte_at(input, index + 1, out next);
            if !selected.ok { return selected; }
            skip = next == 10;
        }
        if !skip {
            status stored = memory.set_byte(output, used, character);
            if !stored.ok { return stored; }
            used = used + 1;
        }
        index = index + 1;
    }
    output.length = used;
    return text.decode_utf8(output, out result);
}

status invoke(text compiler, const text[] arguments, text directory, out i32 code, out text output, out text errors) {
    text[1] variables = {""};
    i32 exit_code;
    memory.Bytes stdout_bytes;
    memory.Bytes stderr_bytes;
    status ran = process.execute(compiler, arguments, directory, variables[0..0], 300000, 262144, out exit_code, out stdout_bytes, out stderr_bytes);
    if !ran.ok { return ran; }
    scope memory.bytes_destroy(stdout_bytes);
    scope memory.bytes_destroy(stderr_bytes);
    text stdout_text; status decoded_out = text.decode_utf8(stdout_bytes, out stdout_text);
    if !decoded_out.ok { return decoded_out; }
    text stderr_text; status decoded_error = text.decode_utf8(stderr_bytes, out stderr_text);
    if !decoded_error.ok { return decoded_error; }
    code = exit_code; output = stdout_text; errors = stderr_text;
    return status{code = 0};
}

status manifest(text root, text destination, text caller, text definitions, bool imported, bool sdk) {
    data.TextBuilder builder;
    status created = data.builder(32768, out builder);
    if !created.ok { return created; }
    scope data.builder_destroy(builder);
    text main_path; status main_quoted = quoted(caller, out main_path);
    if !main_quoted.ok { return main_quoted; }
    if !put(builder, "{\"name\":\"SH39DataNativeVerifier\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[") || !put(builder, main_path) { return status{code = 2}; }
    if definitions != "" && !imported {
        text path; status converted = quoted(definitions, out path);
        if !converted.ok { return converted; }
        if !put(builder, ",") || !put(builder, path) { return status{code = 2}; }
    }
    if !put(builder, "]") { return status{code = 2}; }
    if imported {
        text path; status converted = quoted(definitions, out path);
        if !converted.ok { return converted; }
        if !put(builder, ",\"test.owner\":[") || !put(builder, path) || !put(builder, "]") { return status{code = 2}; }
    }
    if sdk {
        text[5] names = {"data", "utility", "memory", "text", "io"};
        usize index = 0;
        while index < 5 {
            text prefix = text.concat(text.concat("standard_library/system.", names[index]), "/source/");
            text path; status converted = quoted(join(root, text.concat(text.concat(prefix, names[index]), ".p")), out path);
            if !converted.ok { return converted; }
            if !put(builder, text.concat(text.concat(",\"system.", names[index]), "\":[")) || !put(builder, path) { return status{code = 2}; }
            if index == 0 {
                text collections; status list_path = quoted(join(root, text.concat(prefix, "collections.p")), out collections);
                if !list_path.ok { return list_path; }
                text streaming; status stream_path = quoted(join(root, text.concat(prefix, "stream_json.p")), out streaming);
                if !stream_path.ok { return stream_path; }
                if !put(builder, ",") || !put(builder, collections) || !put(builder, ",") || !put(builder, streaming) { return status{code = 2}; }
            }
            if !put(builder, "]") { return status{code = 2}; }
            index = index + 1;
        }
    }
    if !put(builder, "}}") { return status{code = 2}; }
    text json; status finished = data.finish(builder, out json);
    if !finished.ok { return finished; }
    return file.write_text(destination, json);
}

bool identifier(u8 character) {
    return (character >= 65 && character <= 90) || (character >= 97 && character <= 122) ||
        (character >= 48 && character <= 57) || character == 95;
}

status imported_caller(text source, out text result) {
    data.TextBuilder builder; status created = data.builder(16384, out builder);
    if !created.ok { return created; }
    scope data.builder_destroy(builder);
    if !put(builder, "import test.owner;\n") { return status{code = 2}; }
    usize index = 0;
    while index < text.byte_length(source) {
        u8 character; status read = text.byte_at(source, index, out character);
        if !read.ok { return read; }
        if character >= 128 || character == 34 || character == 39 || character == 47 { return status{code = 3}; }
        usize begin = index;
        if identifier(character) {
            while index < text.byte_length(source) {
                u8 next; status selected = text.byte_at(source, index, out next);
                if !selected.ok { return selected; }
                if !identifier(next) { break; }
                index = index + 1;
            }
        } else { index = index + 1; }
        text token; status sliced = text.slice(source, begin, index, out token);
        if !sliced.ok { return sliced; }
        if token == "Token" || token == "create" || token == "acquire" || token == "acquire_if" || token == "release" || token == "inspect" {
            if !put(builder, "owner.") { return status{code = 2}; }
        }
        if !put(builder, token) { return status{code = 2}; }
    }
    return data.finish(builder, out result);
}

bool compile_case(text root, text compiler, text directory, text name, text project, text diagnostic, bool execute, text golden) {
    i32 checked_code; text checked_output; text checked_errors;
    text[2] check_args = {"--native-check", project};
    status checked = invoke(compiler, check_args, root, out checked_code, out checked_output, out checked_errors);
    if !checked.ok { io.print("launch/check: "); io.println(name); return false; }
    status check_log = file.write_text(join(directory, text.concat(name, ".check.log")), text.concat(checked_output, checked_errors));
    if !check_log.ok { return false; }
    bool negative = diagnostic != "";
    if negative {
        if checked_code == 0 || !contains(text.concat(checked_output, checked_errors), diagnostic) { io.print("unexpected check: "); io.println(name); return false; }
    } else if checked_code != 0 { io.print("check failed: "); io.println(name); return false; }
    text binary = join(directory, text.concat(name, ".exe"));
    text[4] build_args = {"build", text.concat("--project=", project), text.concat("--output=", binary), "--no-cache"};
    i32 built_code; text built_output; text built_errors;
    status built = invoke(compiler, build_args, root, out built_code, out built_output, out built_errors);
    if !built.ok { return false; }
    status build_log = file.write_text(join(directory, text.concat(name, ".build.log")), text.concat(built_output, built_errors));
    if !build_log.ok { return false; }
    if negative {
        file.DirectoryEntry artifact; status published = file.info(binary, out artifact);
        return built_code != 0 && contains(text.concat(built_output, built_errors), diagnostic) && !published.ok;
    }
    if built_code != 0 { return false; }
    if !execute { return true; }
    text[1] arguments = {""};
    i32 run_code; text output; text errors;
    status ran = invoke(binary, arguments[0..0], root, out run_code, out output, out errors);
    if !ran.ok { return false; }
    status run_log = file.write_text(join(directory, text.concat(name, ".run.log")), text.concat(output, errors));
    if !run_log.ok { return false; }
    text actual; status actual_normalized = normalized(output, out actual);
    if !actual_normalized.ok { return false; }
    text expected; status expected_normalized = normalized(golden, out expected);
    if !expected_normalized.ok { return false; }
    return run_code == 0 && errors == "" && actual == expected;
}

bool record(ref data.TextBuilder rows, text name, bool passed, usize total) {
    if total != 0 && !put(rows, ",") { return false; }
    if !put(rows, "{\"name\":\"") || !put(rows, name) || !put(rows, "\",\"passed\":") { return false; }
    if passed { return put(rows, "true}"); }
    return put(rows, "false}");
}

bool report(text directory, text compiler, text group, ref data.TextBuilder rows, usize total, usize failures) {
    text observations; status finished = data.finish(rows, out observations);
    if !finished.ok { return false; }
    text identity; status escaped = quoted(compiler, out identity);
    if !escaped.ok { return false; }
    text count; status counted = text.format_u64(cast(u64, total), out count);
    if !counted.ok { return false; }
    text passed; status formatted = text.format_u64(cast(u64, total - failures), out passed);
    if !formatted.ok { return false; }
    data.TextBuilder result; status created = data.builder(16384, out result);
    if !created.ok { return false; }
    scope data.builder_destroy(result);
    if !put(result, "{\"schema\":\"openc.sh39.data_observations.v1\",\"compiler\":") || !put(result, identity) ||
        !put(result, ",\"group\":\"") || !put(result, group) || !put(result, "\",\"partial\":false,\"cases_total\":") ||
        !put(result, count) || !put(result, ",\"cases_passed\":") || !put(result, passed) ||
        !put(result, ",\"observations\":[") || !put(result, observations) || !put(result, "],\"status\":\"") { return false; }
    if failures == 0 { if !put(result, "PASS") { return false; } }
    else { if !put(result, "FAIL") { return false; } }
    if !put(result, "\"}\n") { return false; }
    text json; status rendered = data.finish(result, out json);
    if !rendered.ok { return false; }
    status written = file.write_text(join(directory, "observations.json"), json);
    return written.ok;
}

i32 main() {
    if process.argument_count() != 3 && process.argument_count() != 4 {
        io.error("usage: data-native-verifier ROOT COMPILER FRESH-OUTPUT-DIRECTORY [ownership|sdk]\n"); return 64;
    }
    text root = process.argument(0); text compiler = process.argument(1); text directory = process.argument(2);
    text group = "all";
    if process.argument_count() == 4 {
        group = process.argument(3);
        if group != "ownership" && group != "sdk" { return 64; }
    }
    file.DirectoryEntry existing; status inspected = file.info(directory, out existing);
    if inspected.ok { return 2; }
    status created = file.create_directory(directory);
    if !created.ok { return 2; }
    data.TextBuilder rows; status allocated = data.builder(16384, out rows);
    if !allocated.ok { return 2; }
    scope data.builder_destroy(rows);
    usize total = 0; usize failures = 0;
    text[10] sdk = {"collections", "legacy", "negative_after_destroy", "negative_double_destroy", "negative_private_buffer", "negative_reserved_destroy", "sha256", "stream_limits", "stream_scalars", "streaming"};
    usize index = 0;
    while index < 10 && group != "ownership" {
        text name = sdk[index];
        text source = join(root, text.concat(text.concat("tests/sh39/data/", name), ".p"));
        text golden; status read = file.read_text(join(root, text.concat(text.concat("tests/sh39/data/", name), ".golden")), out golden);
        if !read.ok { return 2; }
        text project = join(directory, text.concat(name, ".json"));
        status written = manifest(root, project, source, "", false, true);
        if !written.ok { return 2; }
        text diagnostic = "";
        if contains(name, "negative_") { diagnostic = text.trim(golden); }
        bool passed = compile_case(root, compiler, directory, name, project, diagnostic, diagnostic == "", golden);
        if !record(rows, name, passed, total) { return 2; }
        total = total + 1;
        if !passed { failures = failures + 1; io.print("FAIL "); } else { io.print("PASS "); }
        io.println(name); index = index + 1;
    }
    text definitions_path = join(root, "tests/sh39/data/ownership/definitions.p");
    text definitions; status loaded = file.read_text(definitions_path, out definitions);
    if !loaded.ok { return 2; }
    text[15] names = {"direct_after_bad", "direct_double_bad", "direct_good", "direct_reserved_bad", "out_after_bad", "out_branch_good", "out_double_bad", "out_failure_edge_bad", "out_failure_good", "out_good", "out_reserved_bad", "out_unproven_bad", "out_wrong_guard_bad", "return_double_bad", "return_good"};
    index = 0;
    while index < 15 && group != "sdk" {
        text fixture; status read = file.read_text(join(root, text.concat(text.concat("tests/sh39/data/ownership/", names[index]), ".p")), out fixture);
        if !read.ok { return 2; }
        usize layout = 0;
        while layout < 3 {
            text suffix; status formatted = text.format_u64(cast(u64, layout), out suffix);
            if !formatted.ok { return 2; }
            text name = text.concat(text.concat(names[index], "."), suffix);
            text caller = fixture; text owner = definitions_path;
            if layout == 0 { caller = text.concat(text.concat(definitions, "\n"), fixture); owner = ""; }
            if layout == 2 {
                text imported; status qualified = imported_caller(fixture, out imported);
                if !qualified.ok { return 2; }
                caller = imported;
            }
            text source = join(directory, text.concat(name, ".p"));
            status stored = file.write_text(source, caller);
            if !stored.ok { return 2; }
            text project = join(directory, text.concat(name, ".json"));
            status written = manifest(root, project, source, owner, layout == 2, false);
            if !written.ok { return 2; }
            text diagnostic = "";
            if contains(name, "_bad") {
                diagnostic = "OPENC-OWN-USE-AFTER-MOVE-001";
                if contains(name, "reserved") { diagnostic = "OPENC-OWN-CLEANUP-RESERVED-001"; }
                if contains(name, "unproven") || contains(name, "wrong_guard") || contains(name, "failure_edge") { diagnostic = "OPENC-SAFE-INIT-001"; }
            }
            bool passed = compile_case(root, compiler, directory, name, project, diagnostic, diagnostic == "", "");
            if !record(rows, name, passed, total) { return 2; }
            total = total + 1;
            if !passed { failures = failures + 1; io.print("FAIL "); } else { io.print("PASS "); }
            io.println(name); layout = layout + 1;
        }
        index = index + 1;
    }
    usize required = 55;
    if group == "sdk" { required = 10; }
    if group == "ownership" { required = 45; }
    if total != required { return 2; }
    if !report(directory, compiler, group, rows, total, failures) { return 2; }
    io.print("native data verification: "); io.print(total - failures); io.print("/"); io.print(total); io.println("");
    if failures != 0 { return 1; }
    return 0;
}
