import system.memory;
import system.io;
import system.path;
import system.text;

text sh39_discovery_policy() {
    return "{\"schema\":\"openc.sh39.canonical_discovery.v1\",\"excluded_output_roots\":[\"build-output\"],\"test_output_namespaces\":[{\"root\":\"tests/sh39/core-gates\",\"immediate_child_patterns\":[\"observed-*\",\"ports[0-9]+-*\",\".local-*\"]},{\"root\":\"tests/sh39/platform-gates\",\"immediate_child_patterns\":[\"observed-*\",\"ports[0-9]+-*\"]}],\"policy_applies_to\":\"filesystem_auto_discovery_only\",\"explicit_contract_and_project_members\":\"retained_and_required_even_inside_an_output_namespace\",\"other_maintained_test_roots\":\"not_excluded\"}";
}

unsafe bool sh39_discovery_excluded(text relative, bool directory) {
    if relative == "build-output" || starts_with_ascii(relative, 0, "build-output/") { return true; }
    text prefix = "tests/sh39/core-gates/"; bool core = starts_with_ascii(relative, 0, prefix);
    if !core { prefix = "tests/sh39/platform-gates/"; if !starts_with_ascii(relative, 0, prefix) { return false; } }
    usize start = text.byte_length(prefix); usize end = start;
    while end < text.byte_length(relative) && byte_at_or_zero(relative, end) != 47 { end = end + 1; }
    if end == text.byte_length(relative) && !directory { return false; }
    if starts_with_ascii(relative, start, "observed-") && end > start + 9 { return true; }
    if core && starts_with_ascii(relative, start, ".local-") && end > start + 7 { return true; }
    if !starts_with_ascii(relative, start, "ports") { return false; }
    usize cursor = start + 5; usize digits = cursor;
    while cursor < end && is_digit(byte_at_or_zero(relative, cursor)) { cursor = cursor + 1; }
    return cursor > digits && cursor + 1 < end && byte_at_or_zero(relative, cursor) == 45;
}

unsafe bool sh39_discovery_owned_output(text relative) { return sh39_discovery_excluded(relative, false); }

unsafe bool sh39_discovery_project_member(text prefix, text member, ref DBuffer normalized) {
    normalized.length = 0;
    if !sh39_relative_path(prefix) || member == "" || text.byte_length(member) > 4096 || byte_at_or_zero(member, 0) == 47 ||
        cli_contains_byte(member, 0) || cli_contains_byte(member, 58) || cli_contains_byte(member, 92) { return false; }
    DBuffer joined = d_buffer_create(text.byte_length(prefix) + text.byte_length(member) + 2);
    d_put(joined, prefix); d_put_byte(joined, 47); d_put(joined, member); usize cursor = 0; bool valid = joined.ok;
    while valid && cursor < joined.length {
        usize start = cursor; while cursor < joined.length && *(joined.data + cursor) != cast(byte, 47) { cursor = cursor + 1; }
        text part = text.from_utf8(joined.data + start, cursor - start); cursor = cursor + 1;
        if part == "" { valid = false; }
        else if part == ".." {
            if normalized.length == 0 { valid = false; }
            else {
                while normalized.length != 0 && *(normalized.data + normalized.length - 1) != cast(byte, 47) { normalized.length = normalized.length - 1; }
                if normalized.length != 0 { normalized.length = normalized.length - 1; }
            }
        } else if part != "." {
            if normalized.length != 0 { d_put_byte(normalized, 47); } d_put(normalized, part); valid = normalized.ok;
        }
    }
    valid = valid && normalized.ok && sh39_relative_path(d_buffer_text(normalized)); d_buffer_destroy(joined); return valid;
}

unsafe bool sh39_discovery_walk(text root, text relative, usize depth, ref Sh39DirectoryApi api, ref DBuffer names) {
    if depth > 64 { return false; }
    text directory = root; if relative != "" { directory = sh39_reference_path(root, relative); }
    ptr byte pattern = sh28_platform_utf16(sh39_reference_path(directory, "*")); if pattern == null { return false; }
    scope memory.free(pattern);
    ptr byte data = memory.alloc(592); ptr byte arguments = memory.alloc(16);
    scope memory.free(data); scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(pattern)); write_usize(arguments, 8, sh28_platform_word(data));
    usize handle = sh28_platform_call(api.first, arguments, 2); if handle == ~cast(usize, 0) { return false; }
    bool ok = true; bool more = true;
    while ok && more {
        DBuffer name = d_buffer_create(1041); ok = sh39_wide_name(data, name); text basename = d_buffer_text(name);
        if ok && basename != "." && basename != ".." {
            text child = basename; if relative != "" { child = sh39_reference_path(relative, basename); }
            usize attributes = memory.load_usize(data) & 4294967295; bool directory_entry = (attributes & 16) != 0;
            if !sh39_freeze_excluded(child, basename, directory_entry) && !sh39_discovery_excluded(child, directory_entry) {
                ok = sh39_relative_path(child) && (attributes & 1024) == 0;
                if ok {
                    if directory_entry { ok = sh39_discovery_walk(root, child, depth + 1, api, names); }
                    else { d_put(names, child); d_put(names, "\n"); ok = names.ok; }
                }
            }
        }
        d_buffer_destroy(name); write_usize(arguments, 0, handle); write_usize(arguments, 8, sh28_platform_word(data));
        more = sh28_platform_call(api.next, arguments, 2) != 0;
        if !more && sh28_platform_call(api.error, null, 0) != 18 { ok = false; }
    }
    write_usize(arguments, 0, handle); if sh28_platform_call(api.close, arguments, 1) == 0 { ok = false; } return ok;
}

unsafe bool sh39_discovery_explicit(text root, ref Sh39ReferenceGateNames names) {
    DBuffer raw = sh39_gate_read(sh39_reference_path(root, "SOURCE_COMPLETENESS_CONTRACT.json"), 4194304);
    Sh39ReferenceJson contract = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    usize groups = sh39_jfield(contract, 0, "groups"); usize index = 0;
    bool ok = contract.ok && sh39_jkind(contract, groups, 1);
    while ok && index < sh39_jcount(contract, groups) {
        usize key = sh39_jat(contract, groups, index); usize members = key + 1; usize member_index = 0;
        while ok && member_index < sh39_jcount(contract, members) {
            text relative = sh39_jstr(contract, sh39_jat(contract, members, member_index));
            ok = sh39_relative_path(relative) && sh39_gate_name_add(names, relative); member_index = member_index + 1;
        }
        index = index + 1;
    }
    usize required = sh39_jfield(contract, 0, "required_non_source"); index = 0;
    while ok && index < sh39_jcount(contract, required) {
        text relative = sh39_jstr(contract, sh39_jat(contract, required, index));
        ok = sh39_relative_path(relative) && sh39_gate_name_add(names, relative); index = index + 1;
    }
    ok = ok && contract.ok; sh39_jdestroy(contract);
    index = 0;
    while ok && index < 2 {
        text filename = "compiler/selfhost/openc.project.json"; text prefix = "compiler/selfhost";
        if index == 1 { filename = "standard_library/openc.project.json"; prefix = "standard_library"; }
        raw = sh39_gate_read(sh39_reference_path(root, filename), 262144); Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
        usize modules = sh39_jfield(project, 0, "modules"); usize module_index = 0; ok = project.ok && sh39_jkind(project, modules, 1);
        while ok && module_index < sh39_jcount(project, modules) {
            usize key = sh39_jat(project, modules, module_index); usize members = key + 1; usize member_index = 0;
            while ok && member_index < sh39_jcount(project, members) {
                text member = sh39_jstr(project, sh39_jat(project, members, member_index));
                DBuffer normalized = d_buffer_create(4097);
                ok = sh39_discovery_project_member(prefix, member, normalized) && sh39_gate_name_add(names, d_buffer_text(normalized));
                d_buffer_destroy(normalized); member_index = member_index + 1;
            }
            module_index = module_index + 1;
        }
        ok = ok && project.ok; sh39_jdestroy(project); index = index + 1;
    }
    return ok;
}

unsafe bool sh39_discovery_inventory(text root, ref DBuffer output) {
    text project = sh39_workflow_absolute(root); if project == "" { return false; } scope sh28_platform_release_text(project);
    text repository = sh39_workflow_absolute(path.directory(project)); if repository == "" { return false; } scope sh28_platform_release_text(repository);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    bool ok = sh39_directory_api(api); if !ok { return false; } scope sh28_platform_library_close(api.library);
    DBuffer discovered = d_buffer_create(4194304); DBuffer ci = d_buffer_create(262144); bool ci_present = false;
    Sh39ReferenceGateNames names = Sh39ReferenceGateNames{bytes = d_buffer_create(1048576), data = memory.alloc(16384 * record_stride()), records = PackedBuffer{length = 0, capacity = 16384}};
    bool walked = sh39_discovery_walk(project, "", 0, api, discovered);
    bool declared = walked && sh39_discovery_explicit(project, names);
    bool ci_bound = declared && sh39_repository_ci_inputs(repository, api, ci, ci_present); ok = walked && declared && ci_bound;
    if !ok {
        io.error("error[OPENC-DISCOVERY-INPUTS]: walking="); if walked { io.error("true"); } else { io.error("false"); }
        io.error(" explicit-members="); if declared { io.error("true"); } else { io.error("false"); }
        io.error(" adjacent-ci="); if ci_bound { io.error("true"); } else { io.error("false"); } io.error("\n");
    }
    NativeCursor cursor = NativeCursor{value = 0};
    while ok && cursor.value < discovered.length {
        TextSpan line = native_next_line(d_buffer_text(discovered), cursor);
        text relative = text.from_utf8(discovered.data + line.start, line.length); ok = sh39_gate_name_add(names, relative);
        if !ok { io.error("error[OPENC-DISCOVERY-LIMIT]: canonical input inventory capacity exceeded at "); io.error(relative); io.error("\n"); }
    }
    project_sort_modules(d_buffer_text(names.bytes), names.data, names.records); discovered.length = 0; usize index = 0;
    while ok && index < names.records.length { d_put(discovered, sh39_gate_name(names, index)); d_put(discovered, "\n"); index = index + 1; }
    d_put(output, "{\"schema\":\"openc.sh39.canonical_readonly_inputs.v1\",\"policy\":"); d_put(output, sh39_discovery_policy());
    d_put(output, ",\"input_roots\":{\"project\":"); cli_json_text(output, project);
    d_put(output, ",\"repository-ci\":"); if ci_present { cli_json_text(output, repository); } else { d_put(output, "null"); }
    d_put(output, "},\"inputs\":["); usize count = 0;
    ok = ok && discovered.ok && sh39_inventory_emit(project, "project", d_buffer_text(discovered), count, output) && count > 0;
    if ok && ci_present { ok = sh39_inventory_emit(repository, "repository-ci", d_buffer_text(ci), count, output); }
    d_put(output, "]}"); sh39_gate_names_destroy(names); d_buffer_destroy(discovered); d_buffer_destroy(ci); return ok && output.ok;
}

unsafe bool sh39_discovery_contract(text output) {
    text[14] paths = {"build-output", "build-output/a.p", "tests/sh39/core-gates/ports4-run", "tests/sh39/core-gates/ports4-run/main.p", "tests/sh39/core-gates/observed-a/main.p", "tests/sh39/core-gates/.local-x/a.p", "tests/sh39/platform-gates/ports12-run/a.p", "tests/sh39/platform-gates/.local-x/a.p", "tests/sh39/core-gates/ports-run/a.p", "tests/sh39/core-gates/ports4/a.p", "tests/sh39/other/ports4-run/a.p", "tests/sh39/core-gates/maintained/a.p", "tests/sh39/core-gates/ports4-run.p", "tests/sh39/platform-gates/observed-run/a.p"};
    bool[14] expected = {true, true, true, true, true, true, true, false, false, false, false, false, false, true}; usize index = 0;
    while index < 14 { if sh39_discovery_excluded(paths[index], index == 0 || index == 2) != expected[index] { return false; } index = index + 1; }
    text[8] members = {"source/main.p", "../../standard_library/system.text/source/text.p", "../selfhost/source/main.p", "../../../outside.p", "/absolute.p", "C:/outside.p", "source//main.p", "../../"};
    text[8] resolved = {"compiler/selfhost/source/main.p", "standard_library/system.text/source/text.p", "compiler/selfhost/source/main.p", "", "", "", "", ""};
    DBuffer normalized = d_buffer_create(4097); bool valid = true; index = 0;
    while valid && index < 8 {
        bool accepted = sh39_discovery_project_member("compiler/selfhost", members[index], normalized);
        valid = accepted == (index < 3) && (!accepted || d_buffer_text(normalized) == resolved[index]); index = index + 1;
    }
    d_buffer_destroy(normalized); if !valid { return false; }
    text directory = sh39_reference_path(output, "discovery-unit");
    text explicit_path = "tests/sh39/core-gates/ports4-unit/explicit.p"; text ignored_path = "tests/sh39/core-gates/ports4-unit/ignored.p";
    text maintained_path = "tests/sh39/maintained.p";
    bool ready = sh39_gate_write(sh39_reference_path(directory, "SOURCE_COMPLETENESS_CONTRACT.json"), "{\"groups\":{\"unit\":[\"tests/sh39/core-gates/ports4-unit/explicit.p\"]},\"required_non_source\":[]}") &&
        sh39_gate_write(sh39_reference_path(directory, "compiler/selfhost/openc.project.json"), "{\"modules\":{\"app\":[\"source/main.p\",\"../../standard_library/shared.p\"]}}") &&
        sh39_gate_write(sh39_reference_path(directory, "compiler/selfhost/source/main.p"), "i32 main() { return 0; }\n") &&
        sh39_gate_write(sh39_reference_path(directory, "standard_library/openc.project.json"), "{\"modules\":{\"shared\":[\"shared.p\"]}}") &&
        sh39_gate_write(sh39_reference_path(directory, "standard_library/shared.p"), "export i32 value() { return 0; }\n") &&
        sh39_gate_write(sh39_reference_path(directory, explicit_path), "explicit retained source\n") && sh39_gate_write(sh39_reference_path(directory, ignored_path), "generated output\n") &&
        sh39_gate_write(sh39_reference_path(directory, maintained_path), "maintained source\n");
    DBuffer before = d_buffer_create(131072); DBuffer after = d_buffer_create(131072);
    valid = ready && sh39_discovery_inventory(directory, before) && native_contains(d_buffer_text(before), explicit_path) &&
        !native_contains(d_buffer_text(before), ignored_path) && native_contains(d_buffer_text(before), maintained_path);
    valid = valid && sh39_gate_write(sh39_reference_path(directory, ignored_path), "changed generated output\n") && sh39_discovery_inventory(directory, after) && sh39_gate_bytes_equal(before, after);
    after.length = 0; valid = valid && sh39_gate_write(sh39_reference_path(directory, maintained_path), "changed maintained source\n") && sh39_discovery_inventory(directory, after) && !sh39_gate_bytes_equal(before, after);
    valid = valid && sh39_gate_write(sh39_reference_path(directory, maintained_path), "maintained source\n") && sh39_gate_write(sh39_reference_path(directory, explicit_path), "changed explicit source\n");
    after.length = 0; valid = valid && sh39_discovery_inventory(directory, after) && !sh39_gate_bytes_equal(before, after);
    d_buffer_destroy(before); d_buffer_destroy(after); return valid;
}
