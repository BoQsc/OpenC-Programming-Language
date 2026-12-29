import system.file;
import system.memory;
import system.process;
import system.text;

unsafe DBuffer sh39_module_graph_normalized(ref DBuffer source) {
    DBuffer result = d_buffer_create(source.length + 1); usize cursor = 0;
    while cursor < source.length {
        u8 token = cast(u8, *(source.data + cursor));
        if token != 13 || cursor + 1 == source.length || *(source.data + cursor + 1) != cast(byte, 10) { d_put_byte(result, token); }
        cursor = cursor + 1;
    }
    return result;
}

unsafe bool sh39_module_graph_observe(ref DBuffer command, text directory, usize timeout, ref Sh39Capture result) {
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), directory, "", timeout, result);
    return ran && sh39_library_capture_ok(result, 268435456, 8388608) && result.exit_observed &&
        result.private_limit == 268435456 && result.job_private_limit == 268435456 && result.working_set_limit == 67108864 && !result.root_only_process_limit;
}

unsafe void sh39_module_graph_observation(ref DBuffer report, ref Sh39Capture captured) {
    DBuffer stdout = sh39_module_graph_normalized(captured.output);
    d_put(report, "{\"exit\":"); sh39_workflow_put_i32(report, captured.exit_code);
    d_put(report, ",\"stdout\":"); sh39_host_json(report, d_buffer_text(stdout));
    d_put(report, ",\"stderr\":"); sh39_host_json(report, d_buffer_text(captured.errors));
    d_put(report, ",\"measurement\":"); sh39_capture_report(report, captured); d_put_byte(report, 125); d_buffer_destroy(stdout);
}

unsafe bool sh39_module_graph_files(text directory, text files) {
    JsonState state = JsonState{cursor=0,failed=false};
    if !project_json_take(files, state, 123) { return false; }
    bool okay = true;
    while !state.failed {
        project_json_skip_space(files, state); if byte_at_or_zero(files,state.cursor) == 125 { break; }
        usize start=state.cursor; project_json_string(files,state);
        text key = sh39_library_decode(sh39_library_slice(files,start,state.cursor-start));
        if !project_json_take(files,state,58) { return false; }
        project_json_skip_space(files,state); start=state.cursor; project_json_string(files,state);
        text contents = sh39_library_decode(sh39_library_slice(files,start,state.cursor-start));
        okay = !state.failed && sh39_relative_safe(key) && sh39_write_new(sh39_library_join(directory,key), contents) && okay;
        project_json_skip_space(files,state); if byte_at_or_zero(files,state.cursor) == 125 { break; }
        if !project_json_take(files,state,44) { return false; }
    }
    return project_json_take(files,state,125) && !state.failed && okay;
}

unsafe bool sh39_module_graph_manifest(text directory, Sh39ModuleGraphCase row, bool native) {
    DBuffer project=d_buffer_create(32768); ptr byte owner=reinterpret(ptr byte,&project); scope d_buffer_destroy_owner(owner);
    d_put(project,"{\"name\":"); sh39_host_json(project,row.name);
    if row.kind == 1 {
        if row.name == "profile-critical" || row.name == "profile-critical-nested-standard" { d_put(project,",\"profile\":\"critical\""); }
        if row.name == "profile-standard" { d_put(project,",\"profile\":\"standard\""); }
        if row.name == "profile-default-nested-critical" { d_put(project,",\"metadata\":{\"profile\":\"critical\"}"); }
        if row.name == "profile-critical-nested-standard" { d_put(project,",\"metadata\":{\"profile\":\"standard\"}"); }
        if row.name == "profile-default-quoted-critical" { d_put(project,",\"notes\":\"quoted \\\"profile\\\":\\\"critical\\\" is not policy\""); }
    }
    d_put(project,",\"modules\":{\"app\":[");
    if native { d_put(project,"\"oracle.p\""); } else { d_put(project,"\"entry.p\""); } d_put_byte(project,93);
    if row.modules != "" { d_put_byte(project,44); d_put(project,row.modules); }
    text[8] names={"file","memory","path","process","text","io","foundation","window"}; usize index=0;
    if row.kind == 3 || (row.kind == 2 && native) {
        usize end=6; if row.kind == 2 { end=8; }
        while index < end {
            // A user override replaces the built-in mapping, exactly once.
            if !(row.name == "execution-explicit-hosted-function-override" && names[index] == "text") {
                text prefix="system."; if index >= 6 { prefix="windows."; }
                d_put_byte(project,44); sh39_host_json(project,text.concat(prefix,names[index])); d_put(project,":[");
                if row.kind == 2 {
                    DBuffer path=d_buffer_create(256); d_put(path,"@openc/standard_library/"); d_put(path,prefix); d_put(path,names[index]); d_put(path,"/source/"); d_put(path,names[index]); d_put(path,".p"); sh39_host_json(project,d_buffer_text(path)); d_buffer_destroy(path);
                }
                d_put_byte(project,93);
            }
            index=index+1;
        }
    }
    d_put(project,"}"); if row.name == "profile-critical-after-modules" { d_put(project,",\"profile\":\"critical\""); } d_put_byte(project,125);
    text filename="openc.project.json"; if native { filename="native.project.json"; }
    return project.ok && sh39_write_new(sh39_library_join(directory,filename),d_buffer_text(project));
}

unsafe bool sh39_module_graph_case(text compiler,text root,text output,Sh39ModuleGraphCase row,ref DBuffer rows,ref usize count,ref usize passed) {
    text directory=sh39_library_join(output,row.name);
    bool prepared=sh39_library_mkdir(directory) && sh39_module_graph_files(directory,row.files) &&
        sh39_write_new(sh39_library_join(directory,"entry.p"),row.source) && sh39_module_graph_manifest(directory,row,false);
    text vm_directory=root; text native_directory=root;
    if row.kind == 2 {
        vm_directory=sh39_library_join(directory,"vm-effects"); native_directory=sh39_library_join(directory,"native-effects");
        prepared=sh39_library_mkdir(vm_directory) && sh39_library_mkdir(native_directory) && prepared;
    } else if row.kind < 2 { vm_directory=directory; }
    DBuffer command=d_buffer_create(65536); sh39_host_quote(command,compiler); d_put(command," script"); sh39_library_arg(command,sh39_library_join(directory,"entry.p"));
    Sh39Capture vm=sh39_capture_create(4194304); ptr byte vm_owner=reinterpret(ptr byte,&vm); scope sh39_capture_destroy_owner(vm_owner);
    usize timeout=30000; if row.kind == 3 { timeout=60000; }
    bool observed=prepared && sh39_module_graph_observe(command,vm_directory,timeout,vm); d_buffer_destroy(command);
    DBuffer stdout=sh39_module_graph_normalized(vm.output);
    bool okay=observed;
    if row.kind == 0 { okay=okay && vm.exit_code == 1 && stdout.length == 0 && native_contains(d_buffer_text(vm.errors),row.rule); }
    if row.kind == 1 {
        okay=okay && d_buffer_text(stdout) == row.expected;
        if row.critical { okay=okay && vm.exit_code == 1 && native_contains(d_buffer_text(vm.errors),row.rule) && !native_contains(d_buffer_text(vm.errors),"warning["); }
        else { okay=okay && vm.exit_code == 0 && !native_contains(d_buffer_text(vm.errors),"error[") && native_contains(d_buffer_text(vm.errors),"warning[OPENC-STMT-UNREACHABLE-001]"); }
    }
    if row.kind >= 2 { okay=okay && vm.exit_code == 0 && d_buffer_text(stdout) == row.expected && vm.errors.length == 0; }
    if count != 0 { d_put_byte(rows,44); } d_put(rows,"{\"name\":"); sh39_host_json(rows,row.name);
    d_put(rows,",\"vm\":"); sh39_module_graph_observation(rows,vm);
    d_put(rows,",\"native_oracle\":"); native_put_bool(rows,row.oracle);
    bool effect_ok=true;
    if row.oracle {
        DBuffer native=d_buffer_create(32768);
        if row.kind == 3 { d_put(native,"import system.io; import system.text;\n"); }
        usize split=0;
        if starts_with_ascii(row.source,0,"import ") { split=native_find(row.source,"\n"); if split < text.byte_length(row.source) { split=split+1; } else { split=0; } }
        d_put(native,sh39_library_slice(row.source,0,split)); d_put(native,"unsafe i32 main(){\n"); d_put(native,sh39_library_slice(row.source,split,text.byte_length(row.source)-split)); d_put(native,"return 0;}\n");
        bool native_prepared=prepared && native.ok && sh39_write_new(sh39_library_join(directory,"oracle.p"),d_buffer_text(native)) && sh39_module_graph_manifest(directory,row,true); d_buffer_destroy(native);
        command=d_buffer_create(65536); sh39_host_quote(command,compiler); d_put(command," build"); sh39_library_arg(command,text.concat("--project=",sh39_library_join(directory,"native.project.json"))); sh39_library_arg(command,text.concat("--output=",sh39_library_join(directory,"oracle.exe"))); d_put(command," --no-cache");
        Sh39Capture build=sh39_capture_create(4194304); ptr byte build_owner=reinterpret(ptr byte,&build); scope sh39_capture_destroy_owner(build_owner);
        bool built=native_prepared && sh39_module_graph_observe(command,root,180000,build) && build.exit_code == 0;
        d_put(rows,",\"build\":"); sh39_module_graph_observation(rows,build); d_buffer_destroy(command);
        command=d_buffer_create(32768); sh39_host_quote(command,sh39_library_join(directory,"oracle.exe"));
        Sh39Capture run=sh39_capture_create(4194304); ptr byte run_owner=reinterpret(ptr byte,&run); scope sh39_capture_destroy_owner(run_owner);
        bool ran=built && sh39_module_graph_observe(command,native_directory,30000,run); DBuffer native_stdout=sh39_module_graph_normalized(run.output);
        okay=okay && ran && run.exit_code == 0 && d_buffer_text(native_stdout) == row.expected;
        // Historical execution oracle checked stdout/exit. Public graph parity
        // additionally requires the native diagnostic stream to be empty.
        if row.kind == 2 { okay=okay && run.errors.length == 0; }
        d_put(rows,",\"native\":"); sh39_module_graph_observation(rows,run);
        d_buffer_destroy(native_stdout); d_buffer_destroy(command);
        if row.kind == 2 {
            d_put(rows,",\"effects\":{\"vm\":"); bool vm_effect=sh39_hosted_effects(vm_directory,row.effects,rows);
            d_put(rows,",\"native\":"); bool native_effect=sh39_hosted_effects(native_directory,row.effects,rows); d_put_byte(rows,125);
            effect_ok=vm_effect && native_effect; okay=okay && effect_ok;
            d_put(rows,",\"file_effects_match\":"); native_put_bool(rows,effect_ok);
        }
    } else { d_put(rows,",\"native\":null"); }
    if row.kind == 1 { d_put(rows,",\"expected_profile\":"); if row.critical { sh39_host_json(rows,"critical"); } else { sh39_host_json(rows,"standard"); } }
    d_put(rows,",\"expected_stdout\":"); sh39_host_json(rows,row.expected); d_put(rows,",\"expected_rule\":"); sh39_host_json(rows,row.rule);
    d_put(rows,",\"passed\":"); native_put_bool(rows,okay); d_put_byte(rows,125);
    d_buffer_destroy(stdout); count=count+1; if okay { passed=passed+1; }
    return okay && rows.ok;
}
