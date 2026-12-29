import system.file;
import system.memory;
import system.text;

unsafe bool sh39_programs38_input_file(ref Sh39Programs38Suite suite) {
    bool all = true; usize scenario = 0;
    text[3] names = {"unicode", "empty", "replacement"}; text[3] values = {"世界🙂", "", "Ada"};
    while scenario < 3 {
        text directory = sh39_programs38_case_directory(suite, 0, names[scenario]); text filename = sh39_reference_path(directory, "greeting 世界🙂.txt");
        bool fixture = true; if scenario == 2 { fixture = sh39_gate_write(filename, "old contents must be replaced"); }
        text content = text.concat(text.concat("Hello, ", values[scenario]), "!\nSaved by OpenC.\n");
        DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, filename);
        DBuffer expected = d_buffer_create(128); d_put(expected, "Your name: Saved "); d_put_usize(expected, text.byte_length(content)); d_put(expected, " UTF-8 bytes\n");
        bool ran = sh39_programs38_run(suite, 0, names[scenario], directory, d_buffer_text(arguments), text.concat(values[scenario], "\n"), "Your name: ", 0, false, d_buffer_text(expected), "", 0);
        all = sh39_programs38_effect(suite, 0, text.concat(names[scenario], ":file-bytes"), fixture && ran && sh39_programs38_file_equal(filename, content)) && all;
        d_buffer_destroy(arguments); d_buffer_destroy(expected); scenario = scenario + 1;
    }
    text usage_directory = sh39_programs38_case_directory(suite, 0, "usage");
    all = sh39_programs38_run(suite, 0, "usage", usage_directory, "", "", "", 2, false, "", "usage: input-file DESTINATION\n", 0) && all;
    scenario = 0;
    while scenario < 2 {
        text name = "eof"; text diagnostic = "end of input"; DBuffer input = d_buffer_create(2);
        if scenario == 1 { name = "invalid-utf8"; diagnostic = "utf-8|input"; d_put_byte(input, 255); d_put_byte(input, 10); }
        text directory = sh39_programs38_case_directory(suite, 0, name); text filename = sh39_reference_path(directory, "absent.txt");
        DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, filename);
        bool ran = sh39_programs38_run(suite, 0, name, directory, d_buffer_text(arguments), d_buffer_text(input), "Your name: ", 0, true, "Your name: ", diagnostic, 1);
        all = sh39_programs38_effect(suite, 0, text.concat(name, ":file-absent"), ran && sh39_links_attributes(filename) == 4294967295) && all;
        d_buffer_destroy(input); d_buffer_destroy(arguments); scenario = scenario + 1;
    }
    return all;
}

unsafe bool sh39_programs38_data_report(ref Sh39Programs38Suite suite) {
    text directory = sh39_programs38_case_directory(suite, 1, "json-directory"); text tree = sh39_reference_path(directory, "files 世界🙂");
    bool seeded = cli_release_ensure_directory(tree) && sh39_gate_write(sh39_reference_path(tree, "first.txt"), "") &&
        sh39_gate_write(sh39_reference_path(tree, "世界🙂.txt"), "") && sh39_gate_write(sh39_reference_path(tree, "empty.txt"), "") && cli_release_ensure_directory(sh39_reference_path(tree, "ignored-directory"));
    DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, tree); text command = sh39_programs38_command(suite, 1, d_buffer_text(arguments));
    Sh39Programs38Host host = sh39_programs38_host_create();
    bool ran = suite.prepared[1] && seeded && sh39_programs38_host_start(command, directory, 90000, false, host) && sh39_programs38_wait(host);
    bool recorded = sh39_programs38_record(suite.gate, "SH38_DATA_REPORT:json-directory", command, directory, host, 0, false);
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(host.child.output)); usize files = sh39_jfield(document, 0, "files");
    bool shape = document.ok && sh39_jkind(document, 0, 1) && sh39_jcount(document, 0) == 2 && sh39_jraw(document, sh39_jfield(document, 0, "count")) == "3" &&
        sh39_jkind(document, files, 2) && sh39_jcount(document, files) == 3;
    Sh39ReferenceGateNames seen = sh39_gate_names_create(); usize index = 0;
    while shape && index < 3 {
        text name = sh39_jstr(document, sh39_jat(document, files, index));
        shape = (name == "first.txt" || name == "世界🙂.txt" || name == "empty.txt") && sh39_gate_name_find(seen, name) == seen.records.length && sh39_gate_name_add(seen, name); index = index + 1;
    }
    bool all = sh39_gate_case(suite.gate, "SH38_DATA_REPORT:json-directory", ran && recorded && shape && document.ok && host.child.errors.length == 0 &&
        host.child.output.length != 0 && *(host.child.output.data + host.child.output.length - 1) == cast(byte, 10));
    sh39_gate_names_destroy(seen); sh39_jdestroy(document); sh39_programs38_host_close(reinterpret(ptr byte, &host));
    directory = sh39_programs38_case_directory(suite, 1, "missing-directory"); arguments.length = 0; sh39_gate_arg(arguments, sh39_reference_path(directory, "missing"));
    all = sh39_programs38_run(suite, 1, "missing-directory", directory, d_buffer_text(arguments), "", "", 3, false, "", "Cannot read directory\n", 0) && all;
    directory = sh39_programs38_case_directory(suite, 1, "usage");
    all = sh39_programs38_run(suite, 1, "usage", directory, "", "", "", 2, false, "", "usage: data-report DIRECTORY\n", 0) && all;
    d_buffer_destroy(arguments); return all;
}

text sh39_programs38_child_source() {
    return "import system.io;\nimport system.process;\ni32 main() {\n    text value = \"\"; if process.argument_count() > 0 { value = process.argument(0); }\n    if value == \"hang\" { while true { } }\n    io.print(\"child:\"); io.println(value); io.error(\"child-error\\n\"); return 7;\n}\n";
}

unsafe bool sh39_programs38_binary(ref Sh39Programs38Suite suite) {
    text directory = sh39_programs38_case_directory(suite, 6, "pe-metadata"); text filename = sh39_reference_path(directory, "metadata.dll");
    DBuffer fixture = sh39_programs38_pe_fixture(); bool seeded = fixture.ok && sh39_gate_write_bytes(filename, fixture); d_buffer_destroy(fixture);
    sh39_programs38_effect(suite, 6, "pe-metadata:exact-fixture", seeded && sh39_gate_bind(suite.gate, "compiler/selfhost/verify_sh38_binary.py"));
    DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, "inspect"); sh39_gate_arg(arguments, filename);
    bool all = sh39_programs38_run(suite, 6, "pe-metadata", directory, d_buffer_text(arguments), "", "", 0, false,
        "format=PE32+\nmachine=34404\nsections=1\nimports=1\nexports=2\nsection=.rdata bytes=1536\nlibrary=KERNEL32.dll\n", "", 0);
    directory = sh39_programs38_case_directory(suite, 6, "malformed"); filename = sh39_reference_path(directory, "bad.exe");
    sh39_programs38_effect(suite, 6, "malformed:fixture", sh39_gate_write(filename, "MZ")); arguments.length = 0; sh39_gate_arg(arguments, "inspect"); sh39_gate_arg(arguments, filename);
    all = sh39_programs38_run(suite, 6, "malformed", directory, d_buffer_text(arguments), "", "", 3, false, "", "Could not inspect AMD64 PE/COFF file\n", 0) && all;
    directory = sh39_programs38_case_directory(suite, 6, "missing-program"); arguments.length = 0; sh39_gate_arg(arguments, "run"); sh39_gate_arg(arguments, sh39_reference_path(directory, "missing.exe")); sh39_gate_arg(arguments, "argument");
    all = sh39_programs38_run(suite, 6, "missing-program", directory, d_buffer_text(arguments), "", "", 4, false, "", "Supervised execution failed\n", 0) && all;
    directory = sh39_programs38_case_directory(suite, 6, "usage");
    all = sh39_programs38_run(suite, 6, "usage", directory, "", "", "", 2, false, "", "usage: binary-tool inspect PATH | run PROGRAM ARGUMENT\n", 0) && all;
    text helper = ""; bool prepared = sh39_programs38_prepare(suite, "child-helper", sh39_programs38_child_source(), false, helper);
    sh39_programs38_effect(suite, 6, "supervised-child:native-helper", prepared);
    directory = sh39_programs38_case_directory(suite, 6, "supervised-child"); arguments.length = 0; sh39_gate_arg(arguments, "run"); sh39_gate_arg(arguments, sh39_reference_path(suite.gate.output, "child-helper/program.exe")); sh39_gate_arg(arguments, "argument 世界🙂");
    all = sh39_programs38_run(suite, 6, "supervised-child", directory, d_buffer_text(arguments), "", "", 7, false, "child:argument 世界🙂\n", "child-error\n", 0) && all;
    d_buffer_destroy(arguments); return all;
}

text sh39_programs38_path_source() {
    return "import system.file;\nimport system.io;\nimport system.memory;\nimport system.path;\nimport system.process;\nimport system.text;\ni32 main() {\n    if path.is_absolute(\"C:relative\") || !path.is_absolute(\"C:/absolute\") { return 1; }\n    if path.normalize(\"folder/./first/../世界🙂.txt\") != \"folder/世界🙂.txt\" { return 2; }\n    Bytes joined; status combined = path.join(\"C:/base\", \"D:/root/世界🙂.txt\", out joined); if !combined.ok { return 3; } scope memory.bytes_destroy(joined);\n    text absolute; status decoded = text.decode_utf8(joined, out absolute); if !decoded.ok || absolute != \"D:/root/世界🙂.txt\" { return 4; }\n    Bytes relative; status relative_joined = path.join(\"folder\", \"child.txt\", out relative); if !relative_joined.ok { return 5; } scope memory.bytes_destroy(relative);\n    text child; status child_decoded = text.decode_utf8(relative, out child); if !child_decoded.ok || child != \"folder/child.txt\" { return 6; }\n    status made = file.create_directory(\"paths 世界🙂\"); if !made.ok { return 7; }\n    status written = file.write_text(\"paths 世界🙂/first.txt\", \"abc\"); if !written.ok { return 8; }\n    DirectoryEntry entry; status observed = file.info(\"paths 世界🙂/first.txt\", out entry); if !observed.ok || entry.size != 3 || entry.is_directory { return 9; }\n    status renamed = file.rename(\"paths 世界🙂/first.txt\", \"paths 世界🙂/second.txt\", false); if !renamed.ok { return 10; }\n    status duplicate = file.rename(\"paths 世界🙂/missing.txt\", \"paths 世界🙂/second.txt\", false); if duplicate.ok { return 11; }\n    text contents; status read = file.read_text(\"paths 世界🙂/second.txt\", out contents); if !read.ok || contents != \"abc\" { return 12; }\n    status removed = file.remove(\"paths 世界🙂/second.txt\"); if !removed.ok { return 13; }\n    status directory_removed = file.remove(\"paths 世界🙂\"); if !directory_removed.ok { return 14; }\n    io.println(\"paths-files-ok\"); return 0;\n}\n";
}

unsafe bool sh39_programs38_paths(ref Sh39Programs38Suite suite) {
    text command = ""; bool prepared = sh39_programs38_prepare(suite, "public-path-helper", sh39_programs38_path_source(), suite.gate.script, command);
    text directory = sh39_programs38_case_directory(suite, 0, "public-path-operations");
    Sh39Programs38Host host = sh39_programs38_host_create(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_programs38_host_close(host_owner);
    bool ran = prepared && sh39_programs38_host_start(command, directory, 90000, false, host) && sh39_programs38_wait(host);
    bool recorded = sh39_programs38_record(suite.gate, "SH38_INPUT_FILE:public-path-operations", command, directory, host, 0, false);
    return sh39_gate_case(suite.gate, "SH38_INPUT_FILE:public-path-operations", ran && recorded && sh39_gate_text_equal(host.child.output, "paths-files-ok\n") && host.child.errors.length == 0 && sh39_links_attributes(sh39_reference_path(directory, "paths 世界🙂")) == 4294967295);
}
