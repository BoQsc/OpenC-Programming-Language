import system.file;
import system.memory;
import system.text;

unsafe bool sh39_module_graph_canonical(text compiler,text directory,Sh39ModuleGraphCase row,usize index,ref DBuffer rows,ref usize count,ref usize passed) {
    // This directory intentionally has no project manifest or overrides.
    bool prepared=sh39_library_attributes(sh39_library_join(directory,"openc.project.json")) == 4294967295;
    DBuffer source=d_buffer_create(65536); usize window=0;
    if index == 23 {
        text filename=sh39_library_join(directory,"roundtrip.txt");
        d_put(source,"status written=file.write_text("); sh39_host_json(source,filename); d_put(source,",\"canonical 🙂\");\ntext value; status loaded=file.read_text("); sh39_host_json(source,filename);
        d_put(source,",out value); if loaded.ok {io.println(value);} written.ok && loaded.ok");
    } else if index == 26 {
        window=sh39_hosted_windows_hidden("Imported VM Україна 世界 🙂"); prepared=window != 0 && prepared;
        d_put(source,"import windows.foundation; import windows.window;\nwindow.Window value=window.Window{value="); d_put_usize(source,window);
        d_put(source,"}; foundation.OwnedText title;\nstatus got=window.title(value,out title); if got.ok {unsafe {io.println(foundation.view(title));} foundation.text_destroy(title);} got.ok");
    } else { d_put(source,row.source); }
    DBuffer command=d_buffer_create(131072); sh39_host_quote(command,compiler); d_put(command," eval"); sh39_library_arg(command,d_buffer_text(source));
    Sh39Capture result=sh39_capture_create(4194304); ptr byte result_owner=reinterpret(ptr byte,&result); scope sh39_capture_destroy_owner(result_owner);
    bool ran=prepared && source.ok && sh39_module_graph_observe(command,directory,60000,result);
    bool released=true; if window != 0 { released=sh39_hosted_windows_destroy(window); }
    DBuffer stdout=sh39_module_graph_normalized(result.output);
    bool okay=ran && released && result.exit_code == 0 && d_buffer_text(stdout) == row.expected && result.errors.length == 0;
    bool file_match=true;
    if index == 23 { DBuffer actual=sh39_library_read(sh39_library_join(directory,"roundtrip.txt"),256); file_match=actual.ok && d_buffer_text(actual) == "canonical 🙂"; okay=file_match && okay; d_buffer_destroy(actual); }
    if count != 0 { d_put_byte(rows,44); } d_put(rows,"{\"name\":"); sh39_host_json(rows,row.name);
    d_put(rows,",\"scope\":\"canonical six Hosted modules; no project overrides; representative public API behavior\",\"vm\":"); sh39_module_graph_observation(rows,result);
    d_put(rows,",\"expected_stdout\":"); sh39_host_json(rows,row.expected);
    if index == 23 { d_put(rows,",\"file_bytes_match\":"); native_put_bool(rows,file_match); }
    if index == 26 { d_put(rows,",\"parent_window_invisible\":"); native_put_bool(rows,window != 0); d_put(rows,",\"parent_window_destroyed\":"); native_put_bool(rows,released); }
    d_put(rows,",\"passed\":"); native_put_bool(rows,okay); d_put_byte(rows,125);
    count=count+1; if okay { passed=passed+1; }
    d_buffer_destroy(stdout); d_buffer_destroy(command); d_buffer_destroy(source); return okay && rows.ok;
}
