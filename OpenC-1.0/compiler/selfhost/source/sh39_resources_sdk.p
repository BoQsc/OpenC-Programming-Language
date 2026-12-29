import system.io;
import system.memory;
import system.text;

struct Sh39ResourceModule {
    text name;
    text sources;
    usize count;
}

unsafe Sh39ResourceModule sh39_resources_sdk_at(ref Sh39ResourceBundle bundle, usize ordinal) {
    text source = d_buffer_text(bundle.sdk);
    JsonState state = JsonState{cursor = 0, failed = false};
    Sh39ResourceModule result = Sh39ResourceModule{name = "", sources = "", count = 0};
    if !project_json_take(source, state, 123) { return result; }
    usize index = 0;
    while !state.failed && byte_at_or_zero(source, state.cursor) != 125 {
        TextSpan name = project_json_string(source, state);
        if !project_json_take(source, state, 58) { return result; }
        usize start = state.cursor; project_json_skip_value(source, state);
        if state.failed { return result; }
        if index == ordinal {
            result.name = project_slice(source, name.start, name.length);
            result.sources = project_slice(source, start, state.cursor - start);
            JsonState members = JsonState{cursor = 0, failed = false};
            if !project_json_take(result.sources, members, 91) { return result; }
            while !members.failed && byte_at_or_zero(result.sources, members.cursor) != 93 {
                project_json_string(result.sources, members); result.count = result.count + 1;
                project_json_skip_space(result.sources, members);
                if byte_at_or_zero(result.sources, members.cursor) == 93 { break; }
                if !project_json_take(result.sources, members, 44) { result.count = 0; break; }
            }
            return result;
        }
        index = index + 1;
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return result; }
    }
    return result;
}

unsafe text sh39_resources_sdk_source(ref Sh39ResourceModule module, usize ordinal) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(module.sources, state, 91) { return ""; }
    usize index = 0;
    while !state.failed && byte_at_or_zero(module.sources, state.cursor) != 93 {
        TextSpan member = project_json_string(module.sources, state);
        if state.failed { return ""; }
        if index == ordinal { return project_slice(module.sources, member.start, member.length); }
        index = index + 1;
        if byte_at_or_zero(module.sources, state.cursor) == 93 { break; }
        if !project_json_take(module.sources, state, 44) { return ""; }
    }
    return "";
}

unsafe bool sh39_resources_sdk_load(ref Sh39ResourceBundle bundle, text root) {
    DBuffer project = d_buffer_create(262144);
    ptr byte project_owner = reinterpret(ptr byte, &project); scope d_buffer_destroy_owner(project_owner);
    if project.data == null || !sh39_resources_read(root, "standard_library/openc.project.json", 262143, project) { return false; }
    text source = d_buffer_text(project);
    TextSpan modules = sh39_resources_field(source, "modules");
    if modules.length == 0 { return false; }
    JsonState state = JsonState{cursor = modules.start, failed = false};
    if !project_json_take(source, state, 123) { return false; }
    d_put(bundle.sdk, "{");
    while !state.failed {
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        TextSpan name_span = project_json_string(source, state);
        text name = project_slice(source, name_span.start, name_span.length);
        if !project_json_take(source, state, 58) { return false; }
        project_json_skip_space(source, state);
        bool selected = starts_with_ascii(name, 0, "system.") || name == "windows.foundation" || name == "windows.window";
        if !selected { project_json_skip_value(source, state); }
        else {
            if !sh39_resources_relative(name) || bundle.modules >= 64 { return false; }
            if bundle.modules != 0 { d_put(bundle.sdk, ","); }
            cli_json_text(bundle.sdk, name); d_put(bundle.sdk, ":[");
            if !project_json_take(source, state, 91) { return false; }
            usize members = 0;
            while !state.failed {
                DBuffer member = d_buffer_create(2048); DBuffer prefix = d_buffer_create(2048);
                TextSpan span = project_json_string(source, state);
                bool decoded = member.data != null && prefix.data != null && !state.failed &&
                    lsp_decode_json_string(source, TextSpan{start = span.start - 1, length = span.length + 2}, member);
                d_put(prefix, name); d_put(prefix, "/source/");
                bool valid = decoded && sh39_resources_relative(d_buffer_text(member)) &&
                    starts_with_ascii(d_buffer_text(member), 0, d_buffer_text(prefix)) &&
                    text.byte_length(d_buffer_text(member)) > prefix.length + 2 &&
                    project_slice(d_buffer_text(member), member.length - 2, 2) == ".p";
                if valid {
                    if members != 0 { d_put(bundle.sdk, ","); }
                    d_put(bundle.sdk, "\"standard_library/"); d_put(bundle.sdk, d_buffer_text(member)); d_put(bundle.sdk, "\"");
                }
                d_buffer_destroy(member); d_buffer_destroy(prefix);
                if !valid { return false; }
                members = members + 1;
                project_json_skip_space(source, state);
                if byte_at_or_zero(source, state.cursor) == 93 { state.cursor = state.cursor + 1; break; }
                if members >= 64 || !project_json_take(source, state, 44) { return false; }
            }
            if members == 0 { return false; }
            d_put(bundle.sdk, "]"); bundle.modules = bundle.modules + 1;
        }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return false; }
    }
    d_put(bundle.sdk, "}");
    if state.failed || !bundle.sdk.ok || bundle.modules == 0 { return false; }
    usize index = 0;
    while index < bundle.modules {
        Sh39ResourceModule module = sh39_resources_sdk_at(bundle, index);
        usize member_index = 0;
        while member_index < module.count {
            text relative = sh39_resources_sdk_source(module, member_index);
            DBuffer logical = d_buffer_create(2048);
            d_put(logical, "@openc/"); d_put(logical, relative);
            bool added = logical.ok && sh39_resources_add_file(bundle, root, d_buffer_text(logical), relative);
            d_buffer_destroy(logical);
            if !added { return false; }
            member_index = member_index + 1;
        }
        if module.count == 0 { return false; }
        index = index + 1;
    }
    return sh39_resources_sdk_inventory(bundle, root);
}

unsafe void sh39_resources_project(ref Sh39ResourceBundle bundle, ref DBuffer output, text kind) {
    DBuffer compact = d_buffer_create(32768);
    ptr byte compact_owner = reinterpret(ptr byte, &compact); scope d_buffer_destroy_owner(compact_owner);
    d_put(compact, "{\"name\":\"openc-starter\",\"version\":\"0.1.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"starter.main\":[\"main.p\"]");
    usize index = 0;
    while index < bundle.modules {
        Sh39ResourceModule module = sh39_resources_sdk_at(bundle, index);
        if kind == "window" || starts_with_ascii(module.name, 0, "system.") {
            d_put(compact, ","); cli_json_text(compact, module.name); d_put(compact, ":[");
            usize member = 0;
            while member < module.count {
                if member != 0 { d_put(compact, ","); }
                d_put(compact, "\"@openc/"); d_put(compact, sh39_resources_sdk_source(module, member)); d_put(compact, "\"");
                member = member + 1;
            }
            d_put(compact, "]");
        }
        index = index + 1;
    }
    d_put(compact, "},\"output_directory\":\"build\"}");
    if !compact.ok { output.ok = false; return; }
    sh39_resources_pretty(d_buffer_text(compact), output);
}

unsafe void sh39_resources_sdk_index(ref Sh39ResourceBundle bundle, ref DBuffer output) {
    d_put(output, "text sh28_content_module_path(text module) {\n    return sh28_content_module_source_path(module, 0);\n}\nusize sh28_content_module_count() { return ");
    d_put_usize(output, bundle.modules); d_put(output, "; }\n");
    usize pass = 0;
    while pass < 2 {
        if pass == 0 { d_put(output, "usize sh39_embedded_module_id(text module) {\n"); }
        else { d_put(output, "text sh28_content_module_name(usize index) {\n    if index >= "); d_put_usize(output, bundle.modules); d_put(output, " { return \"\"; }\n"); }
        d_put(output, "    text["); d_put_usize(output, bundle.modules); d_put(output, "] names = {");
        usize ordinal = 0;
        while ordinal < bundle.modules {
            Sh39ResourceModule selected = sh39_resources_sdk_at(bundle, ordinal);
            if ordinal != 0 { d_put(output, ", "); } cli_json_text(output, selected.name); ordinal = ordinal + 1;
        }
        d_put(output, "};\n");
        if pass == 0 {
            d_put(output, "    usize index = 0;\n    while index < "); d_put_usize(output, bundle.modules);
            d_put(output, " { if names[index] == module { return index; } index = index + 1; }\n    return ");
            d_put_usize(output, bundle.modules); d_put(output, ";\n}\n");
        } else { d_put(output, "    return names[index];\n}\n"); }
        pass = pass + 1;
    }
    d_put(output, "usize sh28_content_module_source_count(text module) {\n    usize ordinal = sh39_embedded_module_id(module);\n    if ordinal >= ");
    d_put_usize(output, bundle.modules); d_put(output, " { return 0; }\n    usize["); d_put_usize(output, bundle.modules);
    d_put(output, "] counts = {");
    usize index = 0; usize total = 0;
    while index < bundle.modules {
        Sh39ResourceModule selected = sh39_resources_sdk_at(bundle, index);
        if index != 0 { d_put(output, ", "); } d_put_usize(output, selected.count); total = total + selected.count; index = index + 1;
    }
    d_put(output, "};\n    return counts[ordinal];\n}\ntext sh28_content_module_source_path(text module, usize index) {\n    usize ordinal = sh39_embedded_module_id(module);\n    if ordinal >= ");
    d_put_usize(output, bundle.modules); d_put(output, " { return \"\"; }\n    usize["); d_put_usize(output, bundle.modules + 1);
    d_put(output, "] offsets = {0"); index = 0; usize offset = 0;
    while index < bundle.modules {
        Sh39ResourceModule selected = sh39_resources_sdk_at(bundle, index);
        offset = offset + selected.count; d_put(output, ", "); d_put_usize(output, offset); index = index + 1;
    }
    d_put(output, "};\n    usize first = offsets[ordinal];\n    if index >= offsets[ordinal + 1] - first { return \"\"; }\n");
    DBuffer joined = d_buffer_create(262144); DBuffer starts = d_buffer_create(8192); index = 0; usize emitted = 0;
    while index < bundle.modules {
        Sh39ResourceModule selected = sh39_resources_sdk_at(bundle, index); usize member = 0;
        while member < selected.count {
            d_put(joined, "@openc/"); d_put(joined, sh39_resources_sdk_source(selected, member)); d_put(starts, ", "); d_put_usize(starts, joined.length);
            emitted = emitted + 1; member = member + 1;
        }
        index = index + 1;
    }
    if emitted != total { output.ok = false; }
    sh39_resources_text_table(joined, starts, total, "first + index", output); d_buffer_destroy(joined); d_buffer_destroy(starts);
}
