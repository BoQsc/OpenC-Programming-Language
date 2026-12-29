import system.file;
import system.memory;
import system.process;
import system.text;

// Appends one report object. output must not already exist. Only the supplied
// compiler builds/runs programs; source-context introspection is embedded.
unsafe bool sh39_module_graph_gate(text compiler,text root,text output,ref DBuffer report) {
    compiler=sh39_workflow_absolute(compiler); root=sh39_workflow_absolute(root); output=sh39_workflow_absolute(output);
    DBuffer digest=d_buffer_create(65); DBuffer image=sh39_library_read(compiler,33554432); usize bytes=image.length;
    bool admitted=compiler != "" && root != "" && output != "" && image.ok && bytes != 0 && cli_workflow_sha256(compiler,digest) && digest.length == 64 && sh39_library_mkdir(output);
    d_buffer_destroy(image);
    DBuffer authority=d_buffer_create(65); text retained=sh39_library_join(root,"compiler/selfhost/verify_sh28_eval_modules.py");
    bool source_bound=cli_workflow_sha256(retained,authority) && authority.length == 64;
    DBuffer rows=d_buffer_create(33554432); ptr byte rows_owner=reinterpret(ptr byte,&rows); scope d_buffer_destroy_owner(rows_owner);
    Sh39ReferenceJson inputs = sh39_module_fixture_inputs(root); admitted = admitted && inputs.ok;
    usize count=0; usize passed=0;
    bool integrated=admitted && source_bound; bool profiles=integrated; bool graphs=integrated; bool execution=integrated; bool canonical=integrated;
    text canonical_directory=sh39_library_join(output,"canonical-hosted");
    bool canonical_prepared=admitted && sh39_library_mkdir(canonical_directory); canonical=canonical && canonical_prepared;
    usize index=0;
    if admitted && source_bound {
        while index < 27 {
            Sh39ModuleGraphCase row=sh39_module_graph_fixture(inputs, index); bool okay=false; if !inputs.ok { break; }
            if index < 18 { okay=sh39_module_graph_case(compiler,root,output,row,rows,count,passed); }
            else if canonical_prepared { okay=sh39_module_graph_canonical(compiler,canonical_directory,row,index,rows,count,passed); }
            if index < 6 { integrated=okay && integrated; }
            else if index < 12 { profiles=okay && profiles; }
            else if index < 14 { graphs=okay && graphs; }
            else if index < 18 { execution=okay && execution; }
            else { canonical=okay && canonical; }
            index=index+1;
        }
    }
    usize component_before=count;
    bool components=admitted && source_bound && sh39_module_graph_gate_components(root,output,rows,count,passed);
    bool component_inventory=count-component_before == 18;
    // Both dependencies remain full gates. A component pass cannot replace
    // these same-compiler public surface checks.
    DBuffer windows=d_buffer_create(16777216); ptr byte windows_owner=reinterpret(ptr byte,&windows); scope d_buffer_destroy_owner(windows_owner);
    DBuffer hosted=d_buffer_create(33554432); ptr byte hosted_owner=reinterpret(ptr byte,&hosted); scope d_buffer_destroy_owner(hosted_owner);
    bool windows_ok=false; bool hosted_ok=false;
    if admitted { windows_ok=sh39_hosted_gate_windows(compiler,root,sh39_library_join(output,"public-windows"),windows); }
    if admitted { hosted_ok=sh39_hosted_gate(compiler,root,sh39_library_join(output,"public-hosted"),hosted); }
    bool fixture_unchanged = inputs.ok && sh39_semantic_bound(sh39_reference_path(root, "tests/sh39/module-gates/cases.author.json"), sh39_module_fixture_digest(), 65536);
    bool immutable=fixture_unchanged && sh39_hash_matches(compiler,d_buffer_text(digest)) && sh39_hash_matches(retained,d_buffer_text(authority));
    bool complete=admitted && source_bound && integrated && profiles && graphs && execution && canonical && components && component_inventory && windows_ok && hosted_ok && immutable && count == 45 && passed == 45 && bytes <= 12582912;
    d_put(report,"{\"schema\":\"openc.sh28.module_graph.public_windows.v2\",\"gate\":\"module-graph-windows\",\"controller\":\"OpenC-SH39\",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"reused_legacy_report\":false,\"partial\":false,\"same_binary\":"); native_put_bool(report,immutable);
    d_put(report,",\"compiler\":{\"path\":"); sh39_host_json(report,compiler); d_put(report,",\"sha256\":"); sh39_host_json(report,d_buffer_text(digest)); d_put(report,",\"bytes\":"); d_put_usize(report,bytes); d_put_byte(report,125);
    d_put(report,",\"evaluator\":{\"path\":"); sh39_host_json(report,compiler); d_put(report,",\"sha256\":"); sh39_host_json(report,d_buffer_text(digest)); d_put_byte(report,125);
    d_put(report,",\"authority_sha256\":"); sh39_host_json(report,d_buffer_text(authority));
    d_put(report,",\"compiler_size_goal_bytes\":12582912,\"compiler_size_goal_met\":"); native_put_bool(report,bytes != 0 && bytes <= 12582912);
    d_put(report,",\"compiler_redesign_warning_bytes\":20971520,\"compiler_redesign_warning\":"); native_put_bool(report,bytes >= 20971520);
    d_put(report,",\"integrated_graph_verified\":"); native_put_bool(report,integrated);
    d_put(report,",\"profile_preservation_verified\":"); native_put_bool(report,profiles);
    d_put(report,",\"public_export_graph_parity_verified\":"); native_put_bool(report,graphs);
    d_put(report,",\"cross_source_execution_verified\":"); native_put_bool(report,execution);
    d_put(report,",\"canonical_hosted_modules_verified\":"); native_put_bool(report,canonical);
    d_put(report,",\"complete_hosted_api_coverage\":"); native_put_bool(report,hosted_ok);
    d_put(report,",\"complete_windows_api_coverage\":"); native_put_bool(report,windows_ok);
    d_put(report,",\"source_context_ownership_verified\":"); native_put_bool(report,execution && components && windows_ok);
    d_put(report,",\"source_context_ownership_scope\":\"repeated source contexts and retained parse backing inspected in embedded controller; actual supplied-compiler user aggregate scope cleanup and retained Windows resources\",\"component_probe\":{\"execution\":\"embedded\",\"separate_executable\":false,\"required_cases\":18,\"inventory_complete\":"); native_put_bool(report,component_inventory); d_put(report,",\"passed\":"); native_put_bool(report,components); d_put_byte(report,125);
    d_put(report,",\"message_box_private_desktop\":"); native_put_bool(report,windows_ok);
    d_put(report,",\"local_passed\":"); d_put_usize(report,passed); d_put(report,",\"local_total\":"); d_put_usize(report,count); d_put(report,",\"required_local_total\":45,\"tests\":["); d_put(report,d_buffer_text(rows)); d_put_byte(report,93);
    d_put(report,",\"public_windows\":"); if windows.ok && sh39_json_valid(d_buffer_text(windows)) { d_put(report,d_buffer_text(windows)); } else { d_put(report,"null"); }
    d_put(report,",\"public_hosted\":"); if hosted.ok && sh39_json_valid(d_buffer_text(hosted)) { d_put(report,d_buffer_text(hosted)); } else { d_put(report,"null"); }
    d_put(report,",\"coverage_gaps\":["); bool gap=false;
    if !admitted || !source_bound { sh39_host_json(report,"admission-or-authority-binding"); gap=true; }
    text observations=d_buffer_text(rows); JsonState scan=JsonState{cursor=0,failed=false};
    // Wrap the row sequence for the shared strict JSON array iterator.
    DBuffer array=d_buffer_create(rows.length+3); d_put_byte(array,91); d_put(array,observations); d_put_byte(array,93);
    while !scan.failed { text row=sh39_library_next(d_buffer_text(array),scan); if row == "" { break; } if sh39_library_raw(row,"passed") != "true" { if gap { d_put_byte(report,44); } sh39_host_json(report,sh39_library_field(row,"name")); gap=true; } }
    if !windows_ok { if gap { d_put_byte(report,44); } sh39_host_json(report,"public-windows"); gap=true; }
    if !hosted_ok { if gap { d_put_byte(report,44); } sh39_host_json(report,"public-hosted"); gap=true; }
    if !component_inventory { if gap { d_put_byte(report,44); } sh39_host_json(report,"component-inventory"); gap=true; }
    if !immutable { if gap { d_put_byte(report,44); } sh39_host_json(report,"same-binary-or-authority-mutated"); gap=true; }
    if bytes == 0 || bytes > 12582912 { if gap { d_put_byte(report,44); } sh39_host_json(report,"compiler-size-goal"); }
    d_put(report,"],\"status\":"); sh39_put_status(report,complete); d_put(report,"}\n");
    d_buffer_destroy(array); d_buffer_destroy(authority); d_buffer_destroy(digest); sh39_jdestroy(inputs);
    bool written=admitted && report.ok && sh39_write_new(sh39_library_join(output,"report.json"),d_buffer_text(report));
    return complete && written;
}
