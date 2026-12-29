import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_register_walk(text root, text relative, usize depth, ref Sh39DirectoryApi api, ref DBuffer names) {
    if depth > 64 { return false; }
    text directory = root;
    if relative != "" { directory = sh39_reference_path(root, relative); }
    ptr byte pattern = sh28_platform_path_utf16(sh39_reference_path(directory, "*"));
    if pattern == null { return false; }
    scope memory.free(pattern);
    ptr byte data = memory.alloc(592); ptr byte arguments = memory.alloc(16);
    scope memory.free(data); scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(pattern)); write_usize(arguments, 8, sh28_platform_word(data));
    usize handle = sh28_platform_call(api.first, arguments, 2);
    if handle == ~cast(usize, 0) { return false; }
    bool ok = true; bool more = true;
    while ok && more {
        DBuffer name = d_buffer_create(1041); ok = sh39_wide_name(data, name);
        text basename = d_buffer_text(name);
        if ok && basename != "." && basename != ".." {
            text child = basename;
            if relative != "" { child = sh39_reference_path(relative, basename); }
            usize attributes = memory.load_usize(data) & 4294967295;
            bool directory_entry = (attributes & 16) != 0;
            if !sh39_freeze_excluded(child, basename, directory_entry) {
                ok = sh39_relative_path(child) && (attributes & 1024) == 0;
                if ok {
                    if directory_entry { ok = sh39_register_walk(root, child, depth + 1, api, names); }
                    else { d_put(names, child); d_put(names, "\n"); ok = names.ok; }
                }
            }
        }
        d_buffer_destroy(name);
        write_usize(arguments, 0, handle); write_usize(arguments, 8, sh28_platform_word(data));
        more = sh28_platform_call(api.next, arguments, 2) != 0;
        if !more && sh28_platform_call(api.error, null, 0) != 18 { ok = false; }
    }
    write_usize(arguments, 0, handle);
    if sh28_platform_call(api.close, arguments, 1) == 0 { ok = false; }
    return ok;
}

unsafe text sh39_register_group(text relative) {
    if cli_release_has_suffix(relative, ".p") {
        if starts_with_ascii(relative, 0, "compiler/selfhost/") { return "compiler_selfhost"; }
        if starts_with_ascii(relative, 0, "standard_library/") { return "standard_library_openc"; }
        if starts_with_ascii(relative, 0, "tests/") { return "tests_openc"; }
        return "demos";
    }
    if cli_release_has_suffix(relative, ".py") { return "tools_python"; }
    if cli_release_has_suffix(relative, ".d") {
        if starts_with_ascii(relative, 0, "runtime/") { return "runtime_d"; }
        if starts_with_ascii(relative, 0, "compiler/") { return "compiler_d"; }
        if starts_with_ascii(relative, 0, "standard_library/") { return "standard_library_d"; }
        if starts_with_ascii(relative, 0, "tests/") { return "tests_d"; }
        return "tools_d";
    }
    if cli_release_has_suffix(relative, ".c") || cli_release_has_suffix(relative, ".h") { return "runtime_c"; }
    if cli_release_has_suffix(relative, ".ps1") || cli_release_has_suffix(relative, ".bat") ||
        cli_release_has_suffix(relative, ".cmd") || cli_release_has_suffix(relative, ".sh") { return "build_release_source"; }
    return "";
}

bool sh39_register_scope(text relative) {
    return starts_with_ascii(relative, 0, "compiler/selfhost/source/") ||
        starts_with_ascii(relative, 0, "standard_library/") || starts_with_ascii(relative, 0, "scripts/") ||
        starts_with_ascii(relative, 0, "tests/sh39/") || starts_with_ascii(relative, 0, "tests/sh28") ||
        starts_with_ascii(relative, 0, "docs/") || starts_with_ascii(relative, 0, "programs/SH37_") || starts_with_ascii(relative, 0, "programs/SH38_") ||
        starts_with_ascii(relative, 0, "icons/") || starts_with_ascii(relative, 0, "release/") ||
        starts_with_ascii(relative, 0, "proposals/") || starts_with_ascii(relative, 0, "changes/");
}

bool sh39_register_generated(text relative) {
    return relative == "SOURCE_COMPLETENESS_CONTRACT.json" || relative == "SOURCE_IMPLEMENTATION_INVENTORY.json" ||
        relative == "SOURCE_COMPLETENESS_REPORT.json" || relative == "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv" ||
        relative == "release/SH21_NATIVE_RELEASE_PLAN.tsv";
}

unsafe bool sh39_register_add(ref Sh39ReferenceOutputs required, ref Sh39ReferenceOutputs groups, text relative, text group) {
    if !sh39_relative_path(relative) { return false; }
    if sh39_ref_lookup(required, relative) < required.records.length { return true; }
    DBuffer value = d_buffer_create(text.byte_length(group) + 1); d_put(value, group);
    bool ok = sh39_ref_add(required, relative, value);
    value.length = 0;
    if group != "" && sh39_ref_lookup(groups, group) == groups.records.length { ok = ok && sh39_ref_add(groups, group, value); }
    d_buffer_destroy(value); return ok;
}

unsafe bool sh39_register_project(text root, text project_path, text prefix, text group,
    ref Sh39ReferenceOutputs required, ref Sh39ReferenceOutputs groups) {
    DBuffer raw = d_buffer_create(262144);
    if !sh39_ref_read_lf(root, project_path, 262143, raw) { d_buffer_destroy(raw); return false; }
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    usize modules = sh39_jfield(project, 0, "modules"); usize module_index = 0; bool ok = project.ok;
    while ok && module_index < sh39_jcount(project, modules) {
        usize key = sh39_jat(project, modules, module_index); usize files = key + 1; usize index = 0;
        while ok && index < sh39_jcount(project, files) {
            text relative = sh39_jstr(project, sh39_jat(project, files, index));
            DBuffer normalized = d_buffer_create(4097); bool resolved = sh39_discovery_project_member(prefix, relative, normalized);
            text owner = group; if starts_with_ascii(d_buffer_text(normalized), 0, "standard_library/") { owner = "standard_library_openc"; }
            ok = resolved && sh39_register_add(required, groups, d_buffer_text(normalized), owner);
            if !ok { io.error("error[OPENC-REGISTER-MEMBER]: invalid or escaping project member "); io.error(relative); io.error("\n"); }
            d_buffer_destroy(normalized);
            index = index + 1;
        }
        module_index = module_index + 1;
    }
    ok = ok && project.ok; sh39_jdestroy(project); return ok;
}

unsafe void sh39_register_lf_hash(ptr byte data, usize length, ref DBuffer output) {
    DBuffer canonical = d_buffer_create(length + 1); usize cursor = 0;
    while cursor < length {
        u8 value = cast(u8, *(data + cursor));
        if value == 13 && cursor + 1 < length && *(data + cursor + 1) == cast(byte, 10) { cursor = cursor + 1; value = 10; }
        d_put_byte(canonical, value); cursor = cursor + 1;
    }
    winmd_sha256_hex(canonical.data, canonical.length, output); d_buffer_destroy(canonical);
}

unsafe bool sh39_register_content_project(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer project_raw = d_buffer_create(262144); DBuffer manifest_raw = d_buffer_create(4194304);
    bool ok = sh39_ref_read_lf(root, "compiler/selfhost/openc.project.json", 262143, project_raw) &&
        sh39_ref_read_lf(root, "compiler/selfhost/sh28_content_manifest.json", 4194303, manifest_raw);
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(project_raw));
    Sh39ReferenceJson manifest = sh39_jcreate(d_buffer_text(manifest_raw));
    d_buffer_destroy(project_raw); d_buffer_destroy(manifest_raw);
    usize modules = sh39_jfield(project, 0, "modules");
    usize files = sh39_jfield(project, modules, "openc.selfhost.main");
    usize resources = sh39_jfield(manifest, 0, "resources");
    ok = ok && project.ok && manifest.ok && files < project.nodes.length && resources < manifest.nodes.length &&
        sh39_jget(manifest, 0, "schema") == "openc.sh28.content.v1";
    DBuffer generated = d_buffer_create(262144); usize index = 0;
    while ok && index < sh39_jcount(manifest, resources) {
        usize entry = sh39_jat(manifest, resources, index);
        if sh39_jnumber(manifest, entry, "id") != index { ok = false; break; }
        DBuffer filename = d_buffer_create(128); d_put(filename, "source/sh28_content_data_");
        if index < 10 { d_put(filename, "0"); } d_put_usize(filename, index); d_put(filename, ".p");
        DBuffer full = d_buffer_create(256); d_put(full, "compiler/selfhost/"); d_put(full, d_buffer_text(filename));
        DBuffer source = d_buffer_create(4194304); ok = sh39_ref_read(root, d_buffer_text(full), 4194303, source) && source.length != 0;
        if index != 0 { d_put(generated, ", "); } sh39_json_text(generated, d_buffer_text(filename));
        d_buffer_destroy(source); d_buffer_destroy(full); d_buffer_destroy(filename); index = index + 1;
    }
    DBuffer members = d_buffer_create(262144); d_put(members, "["); index = 0; bool inserted = false; usize emitted = 0;
    while ok && index < sh39_jcount(project, files) {
        text filename = sh39_jstr(project, sh39_jat(project, files, index));
        if starts_with_ascii(filename, 0, "source/sh28_content_data_") {
            if !inserted {
                if generated.length != 0 { if emitted != 0 { d_put(members, ", "); } d_put(members, d_buffer_text(generated)); emitted = emitted + 1; }
                inserted = true;
            }
        } else {
            if emitted != 0 { d_put(members, ", "); } sh39_json_text(members, filename); emitted = emitted + 1;
        }
        index = index + 1;
    }
    if !inserted && generated.length != 0 { if emitted != 0 { d_put(members, ", "); } d_put(members, d_buffer_text(generated)); }
    d_put(members, "]");
    DBuffer updated = d_buffer_create(4194304); d_put(updated, "{\n"); index = 0;
    while ok && index < sh39_jcount(project, 0) {
        usize key = sh39_jat(project, 0, index); text name = sh39_jstr(project, key);
        if index != 0 { d_put(updated, ",\n"); }
        d_put(updated, "  "); sh39_json_text(updated, name); d_put(updated, ": ");
        if name != "modules" { sh39_jemit(project, key + 1, updated, true, false, 1); }
        else {
            d_put(updated, "{\n"); usize module_index = 0;
            while module_index < sh39_jcount(project, modules) {
                usize module_key = sh39_jat(project, modules, module_index); text module = sh39_jstr(project, module_key);
                if module_index != 0 { d_put(updated, ",\n"); }
                d_put(updated, "    "); sh39_json_text(updated, module); d_put(updated, ": ");
                if module == "openc.selfhost.main" { d_put(updated, d_buffer_text(members)); }
                else { sh39_jemit(project, module_key + 1, updated, true, false, 2); }
                module_index = module_index + 1;
            }
            d_put(updated, "\n  }");
        }
        index = index + 1;
    }
    d_put(updated, "\n}\n");
    ok = ok && project.ok && manifest.ok && generated.ok && members.ok && sh39_ref_add(outputs, "compiler/selfhost/openc.project.json", updated);
    d_buffer_destroy(updated); d_buffer_destroy(members); d_buffer_destroy(generated); sh39_jdestroy(project); sh39_jdestroy(manifest);
    return ok;
}

unsafe bool sh39_register_inventory_file(text root, text relative, text group, ref DBuffer inventory,
    ref usize source_count, ref usize metadata_count, ref usize total_bytes, ref usize empty_fixtures) {
    ptr byte data; usize length;
    status read = coff_read_bounded(sh39_reference_path(root, relative), 16777216, out data, out length);
    if !read.ok { io.error("register: missing required input "); io.error(relative); io.error("\n"); return false; }
    scope memory.free(data);
    if length == 0 {
        if group == "" && starts_with_ascii(relative, 0, "tests/") { empty_fixtures = empty_fixtures + 1; }
        else { io.error("register: empty required input "); io.error(relative); io.error("\n"); return false; }
    }
    if group == "" { metadata_count = metadata_count + 1; return true; }
    DBuffer hash = d_buffer_create(64); DBuffer canonical_hash = d_buffer_create(64);
    winmd_sha256_hex(data, length, hash); sh39_register_lf_hash(data, length, canonical_hash);
    if source_count != 0 { d_put(inventory, ",\n"); }
    d_put(inventory, "{\"evidence_state\": \"AUTHORED_PRESENT\", \"group\": "); sh39_json_text(inventory, group);
    d_put(inventory, ", \"path\": "); sh39_json_text(inventory, relative); d_put(inventory, ", \"present\": true, \"bytes\": "); d_put_usize(inventory, length);
    d_put(inventory, ", \"sha256\": "); sh39_json_text(inventory, d_buffer_text(hash));
    d_put(inventory, ", \"canonical_lf_sha256\": "); sh39_json_text(inventory, d_buffer_text(canonical_hash)); d_put(inventory, "}");
    total_bytes = total_bytes + length; source_count = source_count + 1;
    bool ok = hash.ok && canonical_hash.ok && inventory.ok;
    d_buffer_destroy(hash); d_buffer_destroy(canonical_hash); return ok;
}

unsafe bool sh39_register_generate(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer raw = d_buffer_create(4194304);
    if !sh39_ref_read_lf(root, "SOURCE_COMPLETENESS_CONTRACT.json", 4194303, raw) { d_buffer_destroy(raw); return false; }
    Sh39ReferenceJson contract = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    bool project_ok = sh39_register_content_project(root, outputs);
    if !contract.ok || !project_ok { io.error("error[OPENC-REGISTER-PROJECT]: invalid completeness contract or generated resource membership\n"); }
    Sh39ReferenceOutputs required = sh39_ref_outputs(); Sh39ReferenceOutputs groups = sh39_ref_outputs();
    usize contract_groups = sh39_jfield(contract, 0, "groups"); usize group_index = 0; bool ok = contract.ok && project_ok;
    while ok && group_index < sh39_jcount(contract, contract_groups) {
        usize key = sh39_jat(contract, contract_groups, group_index); text group = sh39_jstr(contract, key); usize members = key + 1; usize member_index = 0;
        DBuffer group_empty = d_buffer_create(1); ok = sh39_ref_add(groups, group, group_empty); d_buffer_destroy(group_empty);
        while ok && member_index < sh39_jcount(contract, members) {
            ok = sh39_register_add(required, groups, sh39_jstr(contract, sh39_jat(contract, members, member_index)), group); member_index = member_index + 1;
        }
        group_index = group_index + 1;
    }
    usize non_source = sh39_jfield(contract, 0, "required_non_source"); usize index = 0;
    while ok && index < sh39_jcount(contract, non_source) {
        ok = sh39_register_add(required, groups, sh39_jstr(contract, sh39_jat(contract, non_source, index)), ""); index = index + 1;
    }
    ok = ok && sh39_register_add(required, groups, "SOURCE_COMPLETENESS_CONTRACT.json", "") &&
        sh39_register_add(required, groups, "compiler/selfhost/openc.project.json", "") &&
        sh39_register_add(required, groups, "compiler/selfhost/sh28_content_manifest.json", "") &&
        sh39_register_add(required, groups, "standard_library/openc.project.json", "") &&
        sh39_register_add(required, groups, "VERSION", "") &&
        sh39_register_add(required, groups, "SOURCE_IMPLEMENTATION_INVENTORY.json", "") &&
        sh39_register_add(required, groups, "SOURCE_COMPLETENESS_REPORT.json", "") &&
        sh39_register_add(required, groups, "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv", "") &&
        sh39_register_add(required, groups, "release/SH21_NATIVE_RELEASE_PLAN.tsv", "");
    ok = ok && sh39_register_project(root, "compiler/selfhost/openc.project.json", "compiler/selfhost", "compiler_selfhost", required, groups) &&
        sh39_register_project(root, "standard_library/openc.project.json", "standard_library", "standard_library_openc", required, groups);
    DBuffer names = d_buffer_create(8388608);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    if ok {
        ok = sh39_directory_api(api);
        if ok { ok = sh39_discovery_walk(root, "", 0, api, names); sh28_platform_library_close(api.library); }
    }
    NativeCursor cursor = NativeCursor{value = 0};
    while ok && cursor.value < names.length {
        TextSpan line = native_next_line(d_buffer_text(names), cursor); text relative = text.from_utf8(names.data + line.start, line.length);
        if sh39_register_scope(relative) { ok = sh39_register_add(required, groups, relative, sh39_register_group(relative)); }
        if !ok { io.error("error[OPENC-REGISTER-INVENTORY]: cannot register canonical input "); io.error(relative); io.error("\n"); }
    }
    project_sort_modules(d_buffer_text(required.paths), required.data, required.records);
    project_sort_modules(d_buffer_text(groups.paths), groups.data, groups.records);
    DBuffer version = d_buffer_create(128); ok = ok && sh39_ref_read_lf(root, "VERSION", 127, version); sh39_ref_trim(version);
    DBuffer updated = d_buffer_create(8388608); d_put(updated, "{\n"); index = 0;
    while ok && index < sh39_jcount(contract, 0) {
        usize key = sh39_jat(contract, 0, index); text name = sh39_jstr(contract, key);
        if index != 0 { d_put(updated, ",\n"); }
        d_put(updated, "  "); sh39_json_text(updated, name); d_put(updated, ": ");
        if name == "version" { sh39_json_text(updated, d_buffer_text(version)); }
        else if name == "groups" {
            d_put(updated, "{\n"); group_index = 0;
            while group_index < groups.records.length {
                text group = text.from_utf8(groups.paths.data + read_record_field(groups.data, group_index, 0), read_record_field(groups.data, group_index, 1));
                if group_index != 0 { d_put(updated, ",\n"); }
                d_put(updated, "    "); sh39_json_text(updated, group); d_put(updated, ": ["); usize member = 0; usize emitted = 0;
                while member < required.records.length {
                    if sh39_ref_value(required, member) == group {
                        if emitted != 0 { d_put(updated, ","); }
                        d_put(updated, "\n      "); sh39_json_text(updated, text.from_utf8(required.paths.data + read_record_field(required.data, member, 0), read_record_field(required.data, member, 1))); emitted = emitted + 1;
                    }
                    member = member + 1;
                }
                if emitted != 0 { d_put(updated, "\n    "); } d_put(updated, "]"); group_index = group_index + 1;
            }
            d_put(updated, "\n  }");
        } else if name == "required_non_source" {
            d_put(updated, "["); usize member = 0; usize emitted = 0;
            while member < required.records.length {
                if sh39_ref_value(required, member) == "" {
                    if emitted != 0 { d_put(updated, ","); }
                    d_put(updated, "\n    "); sh39_json_text(updated, text.from_utf8(required.paths.data + read_record_field(required.data, member, 0), read_record_field(required.data, member, 1))); emitted = emitted + 1;
                }
                member = member + 1;
            }
            if emitted != 0 { d_put(updated, "\n  "); } d_put(updated, "]");
        } else { sh39_jemit(contract, key + 1, updated, true, true, 1); }
        index = index + 1;
    }
    d_put(updated, "\n}\n");
    DBuffer inventory = d_buffer_create(16777216); DBuffer fragment = d_buffer_create(4194304);
    d_put(inventory, "{\"schema\": \"openc.source_inventory.v2\", \"version\": "); sh39_json_text(inventory, d_buffer_text(version));
    d_put(inventory, ", \"evidence_state\": \"STRUCTURAL_SOURCE_INVENTORY\", \"files\": [\n");
    d_put(fragment, "openc.sh28.release_source_additions.v1\t1\t"); d_put_usize(fragment, required.records.length); d_put(fragment, "\n");
    usize source_count = 0; usize metadata_count = 0; usize total_bytes = 0; usize empty_fixtures = 0; index = 0;
    while ok && index < required.records.length {
        text relative = text.from_utf8(required.paths.data + read_record_field(required.data, index, 0), read_record_field(required.data, index, 1));
        text group = sh39_ref_value(required, index); d_put(fragment, relative); d_put(fragment, "\n");
        if group == "" && sh39_register_generated(relative) {
            metadata_count = metadata_count + 1; index = index + 1; continue;
        }
        ok = sh39_register_inventory_file(root, relative, group, inventory, source_count, metadata_count, total_bytes, empty_fixtures);
        index = index + 1;
    }
    d_put(inventory, "], \"missing\": [], \"empty\": [], \"totals\": {\"files\": "); d_put_usize(inventory, source_count);
    d_put(inventory, ", \"bytes\": "); d_put_usize(inventory, total_bytes); d_put(inventory, ", \"missing\": 0, \"empty\": 0}}\n");
    DBuffer report = d_buffer_create(4096);
    d_put(report, "{\"schema\": \"openc.source_completeness_result.v2\", \"version\": "); sh39_json_text(report, d_buffer_text(version));
    d_put(report, ", \"evidence_state\": \"STRUCTURAL_SOURCE_CHECK_ONLY\", \"claim\": "); sh39_json_text(report, sh39_jget(contract, 0, "claim"));
    d_put(report, ", \"required_source_files\": "); d_put_usize(report, source_count); d_put(report, ", \"required_non_source_files\": "); d_put_usize(report, metadata_count);
    d_put(report, ", \"required_files\": "); d_put_usize(report, required.records.length);
    d_put(report, ", \"empty_non_source_test_fixtures\": "); d_put_usize(report, empty_fixtures);
    d_put(report, ", \"empty_policy\": \"Source and documentation inputs must be nonempty; authored non-source test fixtures may be empty.\", \"missing\": [], \"empty\": [], \"source_complete_by_inventory\": true}\n");
    DBuffer plan_raw = d_buffer_create(4194304); ok = ok && sh39_ref_read_lf(root, "release/SH21_NATIVE_RELEASE_PLAN.tsv", 4194303, plan_raw);
    Sh39ReferenceOutputs plan = sh39_ref_outputs(); NativeCursor plan_cursor = NativeCursor{value = 0};
    TextSpan header = native_next_line(d_buffer_text(plan_raw), plan_cursor);
    if !starts_with_ascii(d_buffer_text(plan_raw), header.start, "openc.native_release_plan.v1\t1\t") { ok = false; }
    DBuffer empty = d_buffer_create(1);
    while ok && plan_cursor.value < plan_raw.length {
        TextSpan line = native_next_line(d_buffer_text(plan_raw), plan_cursor);
        ok = sh39_ref_add(plan, text.from_utf8(plan_raw.data + line.start, line.length), empty);
    }
    index = 0;
    while ok && index < required.records.length {
        text relative = text.from_utf8(required.paths.data + read_record_field(required.data, index, 0), read_record_field(required.data, index, 1));
        if sh39_ref_lookup(plan, relative) == plan.records.length { ok = sh39_ref_add(plan, relative, empty); }
        index = index + 1;
    }
    DBuffer plan_output = d_buffer_create(4194304); d_put(plan_output, "openc.native_release_plan.v1\t1\t"); d_put_usize(plan_output, plan.records.length); d_put(plan_output, "\n"); index = 0;
    while index < plan.records.length {
        d_put_raw(plan_output, plan.paths.data + read_record_field(plan.data, index, 0), read_record_field(plan.data, index, 1)); d_put(plan_output, "\n"); index = index + 1;
    }
    ok = ok && contract.ok && sh39_ref_add(outputs, "SOURCE_COMPLETENESS_CONTRACT.json", updated) &&
        sh39_ref_add(outputs, "SOURCE_IMPLEMENTATION_INVENTORY.json", inventory) &&
        sh39_ref_add(outputs, "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv", fragment) &&
        sh39_ref_add(outputs, "release/SH21_NATIVE_RELEASE_PLAN.tsv", plan_output) &&
        sh39_ref_add(outputs, "SOURCE_COMPLETENESS_REPORT.json", report);
    sh39_jdestroy(contract); sh39_ref_outputs_destroy(required); sh39_ref_outputs_destroy(groups); sh39_ref_outputs_destroy(plan);
    d_buffer_destroy(names); d_buffer_destroy(version); d_buffer_destroy(updated); d_buffer_destroy(inventory); d_buffer_destroy(fragment);
    d_buffer_destroy(report); d_buffer_destroy(plan_raw); d_buffer_destroy(plan_output); d_buffer_destroy(empty);
    return ok;
}

unsafe i32 sh39_register_command() {
    text root = "."; bool check = false; bool rooted = false; usize index = 2;
    while index < process.argument_count() {
        text argument = process.argument(index);
        if starts_with_ascii(argument, 0, "--root=") && !rooted && text.byte_length(argument) > 7 {
            root = sh39_reference_option(argument, 7); rooted = true;
        } else if argument == "--check" && !check { check = true; }
        else { io.error("usage: openc tool register [--root=ROOT] [--check]\n"); return 64; }
        index = index + 1;
    }
    Sh39ReferenceOutputs outputs = sh39_ref_outputs(); bool ok = sh39_register_generate(root, outputs);
    if ok { ok = sh39_ref_publish(root, outputs, check); }
    sh39_ref_outputs_destroy(outputs);
    if !ok { io.error("register: source registration failed; this is not execution qualification\n"); return 1; }
    io.println("native source registration complete (structural inventory only)"); return 0;
}
