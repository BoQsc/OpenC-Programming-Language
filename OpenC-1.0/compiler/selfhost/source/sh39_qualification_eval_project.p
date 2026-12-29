import system.file;
import system.memory;
import system.path;
import system.text;

unsafe bool sh39_eval_public_project(text root, text directory, text name) {
    text registry;
    status loaded = file.read_text(sh39_workflow_join(root, "standard_library/openc.project.json"), out registry);
    if !loaded.ok { return false; }
    scope sh28_platform_release_text(registry);
    if !sh39_json_valid(registry) { return false; }
    text modules = sh39_json_field(registry, "modules");
    DBuffer project = d_buffer_create(65536); ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    d_put(project, "{\"name\":"); cli_json_text(project, name);
    d_put(project, ",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"test.main\":[\"main.p\"]");
    text[6] selected = {"system.io", "system.text", "system.memory", "system.path", "system.file", "system.process"};
    usize index = 0; bool valid = true;
    while index < 6 {
        text list = sh39_json_field(modules, selected[index]); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        d_put(project, ","); cli_json_text(project, selected[index]); d_put(project, ":[");
        while !state.failed {
            text raw = sh39_scripting_next(list, state); if raw == "" { break; }
            DBuffer member = d_buffer_create(32768);
            bool decoded = sh39_json_string(raw, member) && sh39_relative_safe(d_buffer_text(member)) &&
                starts_with_ascii(d_buffer_text(member), 0, selected[index]) && byte_at_or_zero(d_buffer_text(member), text.byte_length(selected[index])) == 47;
            if decoded {
                if count != 0 { d_put(project, ","); }
                text filename = sh39_workflow_join(sh39_workflow_join(root, "standard_library"), d_buffer_text(member));
                cli_json_text(project, filename); sh28_platform_release_text(filename); count = count + 1;
            } else { valid = false; }
            d_buffer_destroy(member);
        }
        if state.failed || count == 0 { valid = false; }
        d_put(project, "]"); index = index + 1;
    }
    d_put(project, "}}");
    return valid && project.ok && sh39_write_new(sh39_workflow_join(directory, "openc.project.json"), d_buffer_text(project));
}

unsafe bool sh39_eval_prepare(ref Sh39RetainedRun run) {
    text scripts = sh39_workflow_join(run.output, "scripts");
    text modules = sh39_workflow_join(run.output, "module-execution");
    status scripts_created = sh28_template_create_directory(scripts);
    status modules_created = sh28_template_create_directory(modules);
    if !scripts_created.ok || !modules_created.ok { return false; }
    return sh39_write_new(sh39_workflow_join(scripts, "arguments.p"), "io.println(process.argument(0)); io.print(process.argument_count());") &&
        sh39_write_new(sh39_workflow_join(scripts, "load-first.p"), "i32 loaded=17; loaded") &&
        sh39_write_new(sh39_workflow_join(scripts, "load-other.p"), "i32 other=23; other") &&
        sh39_write_new(sh39_workflow_join(modules, "script.p"), "import calc; calc.Pair p=calc.make(7); calc.bump(p); scope calc.show(p); io.println(\"once\");") &&
        sh39_write_new(sh39_workflow_join(modules, "calc.p"), "import constants; import system.io; export struct Pair{i32 x;i32 y;} export i32 add(i32 a,i32 b){return a+b+constants.zero();} export Pair make(i32 x){return Pair{x=x,y=x+1};} export void bump(ref Pair p){p.y=p.y+1;} export void show(Pair p){io.print(p.y);}") &&
        sh39_write_new(sh39_workflow_join(modules, "constants.p"), "export i32 zero(){return 0;}") &&
        sh39_write_new(sh39_workflow_join(modules, "openc.project.json"), "{\"name\":\"real-module-execution\",\"modules\":{\"app\":[\"script.p\"],\"calc\":[\"calc.p\"],\"constants\":[\"constants.p\"],\"system.io\":[],\"system.text\":[],\"system.memory\":[],\"system.path\":[],\"system.file\":[],\"system.process\":[]}}");
}

unsafe void sh39_eval_substitute(ref Sh39RetainedRun run, text value, ref DBuffer output) {
    text[5] markers = {"@@ARGUMENTS@@", "@@EXPORT@@", "@@FIRST@@", "@@OTHER@@", "@@MODULE@@"};
    text[5] members = {"scripts/arguments.p", "scripts/exported.p", "scripts/load-first.p", "scripts/load-other.p", "module-execution/script.p"};
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        usize marker = 0; bool replaced = false;
        while marker < 5 {
            if starts_with_ascii(value, cursor, markers[marker]) {
                text replacement = sh39_workflow_join(run.output, members[marker]); d_put(output, replacement); sh28_platform_release_text(replacement);
                cursor = cursor + text.byte_length(markers[marker]); replaced = true; break;
            }
            marker = marker + 1;
        }
        if !replaced { d_put_byte(output, byte_at_or_zero(value, cursor)); cursor = cursor + 1; }
    }
}

bool sh39_eval_unsafe_vector(text name) {
    return name == "raw-pointer-arithmetic" || name == "pointer-equality" || name == "raw-memory" || name == "address-local" ||
        name == "pointer-store" || name == "float64-bits" || name == "float32-bits" || name == "integer-to-float-bits" || name == "unchecked-narrowing";
}

unsafe void sh39_eval_vector_sources(Sh39EvalVector vector, ref DBuffer program, ref DBuffer cell) {
    d_put(program, "import system.io; import system.text; import system.path; import system.memory; import system.file; import system.process;\n");
    d_put(program, vector.declarations); d_put(program, "\nunsafe i32 main() {\n"); d_put(program, vector.body);
    d_put(program, "\nio.print("); d_put(program, vector.expression); d_put(program, "); io.println(\"\"); return 0; }\n");
    d_put(cell, vector.declarations);
    if sh39_eval_unsafe_vector(vector.name) {
        d_put(cell, "\nunsafe {\n"); d_put(cell, vector.body); d_put(cell, "\nio.print("); d_put(cell, vector.expression); d_put(cell, "); io.println(\"\");\n}");
    } else { d_put(cell, "\n"); d_put(cell, vector.body); d_put(cell, "\n"); d_put(cell, vector.expression); }
}
