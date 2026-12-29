import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// Use the shared Win64 bridge. Unlike cli_file_create_directory, existing
// destinations (including empty directories) are errors. No shell is launched.
unsafe status sh28_template_create_directory(text destination) {
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok {
        return status{ code = 1 };
    }
    scope sh28_platform_library_close(kernel);
    usize create;
    status resolved = sh28_platform_symbol(kernel, "CreateDirectoryW", out create);
    if !resolved.ok {
        return status{ code = 1 };
    }
    ptr byte wide = sh28_platform_path_utf16(destination);
    if wide == null { return status{ code = 1 }; }
    scope memory.free(wide);
    ptr byte arguments = memory.alloc(16);
    if arguments == null { return status{ code = 1 }; }
    scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(wide));
    write_usize(arguments, 8, 0);
    usize created = sh28_platform_call(create, arguments, 2);
    if created == 0 { return status{ code = 1 }; }
    return status{ code = 0 };
}

bool sh28_template_kind(text kind) {
    return kind == "console" || kind == "window" || kind == "script";
}

unsafe text sh28_template_path(text kind, bool manifest) {
    if kind == "window" {
        if manifest { return "@openc/templates/window/openc.project.json"; }
        return "@openc/templates/window/main.p";
    }
    if kind == "script" {
        if manifest { return "@openc/templates/script/openc.project.json"; }
        return "@openc/templates/script/main.p";
    }
    if manifest { return "@openc/templates/console/openc.project.json"; }
    return "@openc/templates/console/main.p";
}

unsafe status sh28_template_script_source(text kind, out text task) {
    text result = "";
    if kind == "script" {
        text script_source;
        status loaded = sh28_content_read("@openc/templates/script/task.p", out script_source);
        if !loaded.ok { return loaded; }
        result = script_source;
    }
    task = result;
    return status{ code = 0 };
}

unsafe i32 sh28_template_create(text destination, text kind) {
    if !sh28_template_kind(kind) || text.byte_length(destination) == 0 ||
        text.byte_length(destination) > 1024 { return 2; }
    usize at = 0;
    while at < text.byte_length(destination) {
        if byte_at_or_zero(destination, at) < 32 { return 2; }
        at = at + 1;
    }
    // Load and verify everything before the first filesystem mutation.
    text source;
    text manifest;
    text task;
    status source_read = sh28_content_read(sh28_template_path(kind, false), out source);
    status manifest_read = sh28_content_read(sh28_template_path(kind, true), out manifest);
    status task_read = sh28_template_script_source(kind, out task);
    if !source_read.ok || !manifest_read.ok || !task_read.ok {
        io.error("error[OPENC-CONTENT]: embedded template unavailable\n");
        return 1;
    }
    status created = sh28_template_create_directory(destination);
    if !created.ok {
        io.error("error: new destination already exists or could not be created\n");
        return 1;
    }
    status source_written = file.write_text(path.join(destination, "main.p"), source);
    if !source_written.ok {
        io.error("error: could not write starter source; destination may be incomplete\n");
        return 1;
    }
    if kind == "script" {
        status task_written = file.write_text(path.join(destination, "task.p"), task);
        if !task_written.ok {
            io.error("error: could not write script; destination may be incomplete\n");
            return 1;
        }
    }
    // Publish the project manifest last. Never write embedded library sources.
    status manifest_written = file.write_text(
        path.join(destination, "openc.project.json"), manifest
    );
    if !manifest_written.ok {
        io.error("error: could not write project manifest; destination may be incomplete\n");
        return 1;
    }
    io.print("Created "); io.print(kind); io.print(" project: ");
    io.println(path.join(destination, "openc.project.json"));
    return 0;
}

unsafe i32 sh28_new_command() {
    if process.argument_count() < 2 {
        io.error("usage: openc new DESTINATION [--template=console|window|script]\n");
        return 2;
    }
    text destination = process.argument(1);
    text kind = "console";
    bool seen_template = false;
    usize at = 2;
    while at < process.argument_count() {
        text argument = process.argument(at);
        if !starts_with_ascii(argument, 0, "--template=") || seen_template {
            io.error("error: unknown or duplicate new option\n");
            return 2;
        }
        kind = project_slice(argument, 11, text.byte_length(argument) - 11);
        seen_template = true;
        at = at + 1;
    }
    if !sh28_template_kind(kind) || starts_with_ascii(destination, 0, "-") {
        io.error("error: expected a destination and console, window, or script template\n");
        return 2;
    }
    return sh28_template_create(destination, kind);
}
