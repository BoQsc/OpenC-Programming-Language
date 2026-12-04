import system.memory;
import system.process;
import system.text;
import system.path;

unsafe void sh28_diagnostic_snapshot_clear(ref Sh28Workbench w) {
    memory.free(w.diagnostic_records);w.diagnostic_records=null;w.diagnostic_count=0;
    sh28_clear(w.diagnostic_paths);sh28_clear(w.diagnostic_manifest_bytes);sh28_clear(w.diagnostic_bytes);
}
// Disk-only, bounded reads also reject device/pipe paths without blocking UI.
unsafe bool sh28_diagnostic_read(ref Sh28Host h,text name,ref Sh28Bytes output) {
    return sh28_diagnostic_read_identity(h,name,output,null);
}
unsafe bool sh28_diagnostic_read_identity(ref Sh28Host h,text name,ref Sh28Bytes output,ptr byte identity) {
    sh28_clear(output);Sh28Bytes wide=sh28_wide(name);
    usize handle=sh28_os12(h,11,sh28_address(wide.data),2147483648,7,0,3,128,0,0,0,0,0,0);sh28_free(wide);
    if handle==0 || handle==~cast(usize,0) {return false;}
    bool okay=sh28_os(h,85,handle,0,0,0,0,0)==1;
    if okay && identity!=null {
        okay=sh28_os(h,88,handle,sh28_address(h.scratch),0,0,0,0)!=0;
        if okay {
            write_record_field(identity,0,0,sh28_read32(h.scratch,28));
            write_record_field(identity,0,1,sh28_read32(h.scratch,44));
            write_record_field(identity,0,2,sh28_read32(h.scratch,48));
            write_record_field(identity,0,3,sh28_read32(h.scratch,20));
            write_record_field(identity,0,4,sh28_read32(h.scratch,24));
        }
    }
    if okay {okay=sh28_os(h,84,handle,sh28_address(h.scratch),0,0,0,0)!=0;}
    if okay {okay=memory.load_usize(h.scratch)<=output.capacity;}
    while okay && output.length<output.capacity {
        usize count=output.capacity-output.length;if count>65536 {count=65536;}
        sh28_workbench_zero(h.scratch,8);
        if sh28_os(h,4,handle,sh28_address(output.data+output.length),count,sh28_address(h.scratch),0,0)==0 {okay=false;break;}
        usize got=sh28_read32(h.scratch,0);if got==0 {break;}output.length=output.length+got;
    }
    if okay && output.length==output.capacity {
        sh28_workbench_zero(h.scratch,16);
        okay=sh28_os(h,4,handle,sh28_address(h.scratch+8),1,sh28_address(h.scratch),0,0)!=0;
        if sh28_read32(h.scratch,0)!=0 {okay=false;}
    }
    sh28_close(h,handle);return okay;
}
unsafe void sh28_diagnostic_snapshot_record(ref Sh28Host h,ref Sh28Workbench w,usize index,text name,ref Sh28Bytes raw) {
    if sh28_prefix(name,"@openc/") {sh28_diagnostic_snapshot_record_path(h,w,index,name,raw);return;}
    Sh28Bytes canonical=sh28_absolute_path(h,name);
    if canonical.ok {sh28_diagnostic_snapshot_record_path(h,w,index,sh28_view(canonical),raw);}
    sh28_free(canonical);
}
unsafe void sh28_diagnostic_snapshot_record_path(ref Sh28Host h,ref Sh28Workbench w,usize index,text name,ref Sh28Bytes raw) {
    if text.byte_length(name)>w.diagnostic_paths.capacity-w.diagnostic_paths.length {return;}
    write_record_field(w.diagnostic_records,index,0,w.diagnostic_paths.length);
    write_record_field(w.diagnostic_records,index,1,text.byte_length(name));sh28_put(w.diagnostic_paths,name);
    if sh28_prefix(name,"@openc/") {write_record_field(w.diagnostic_records,index,4,2);return;}
    ptr byte identity=w.diagnostic_records+(w.diagnostic_count+index)*record_stride();
    if sh28_diagnostic_read_identity(h,name,raw,identity) && raw.length<=w.diagnostic_bytes.capacity-w.diagnostic_bytes.length {
        write_record_field(w.diagnostic_records,index,2,w.diagnostic_bytes.length);sh28_put(w.diagnostic_bytes,sh28_view(raw));
        write_record_field(w.diagnostic_records,index,3,raw.length);write_record_field(w.diagnostic_records,index,4,1);
    }
}
unsafe void sh28_diagnostic_snapshot(ref Sh28Host h,ref Sh28Workbench w) {
    sh28_diagnostic_snapshot_clear(w);
    sh28_set(w.diagnostic_source,sh28_view(w.document.path));sh28_set(w.diagnostic_manifest,sh28_view(w.manifest));
    Sh28Bytes raw=sh28_bytes(1048576);
    if w.manifest.length==0 {
        w.diagnostic_count=1;w.diagnostic_records=memory.alloc(2*record_stride());sh28_workbench_zero(w.diagnostic_records,2*record_stride());
        sh28_diagnostic_snapshot_record(h,w,0,sh28_view(w.document.path),raw);sh28_free(raw);return;
    }
    if !sh28_diagnostic_read(h,sh28_view(w.manifest),w.diagnostic_manifest_bytes) {sh28_free(raw);return;}
    usize capacity=w.diagnostic_manifest_bytes.length+1;
    PackedBuffer modules=PackedBuffer{length=0,capacity=capacity};PackedBuffer sources=PackedBuffer{length=0,capacity=capacity};
    ptr byte module_data=memory.alloc(capacity*record_stride());ptr byte source_data=memory.alloc(capacity*record_stride());
    text manifest=sh28_view(w.diagnostic_manifest_bytes);
    bool parsed=project_parse_json(manifest,module_data,modules,source_data,sources);
    if parsed {
        project_sort_modules(manifest,module_data,modules);
        w.diagnostic_count=sources.length;w.diagnostic_records=memory.alloc(2*sources.length*record_stride());sh28_workbench_zero(w.diagnostic_records,2*sources.length*record_stride());
        usize module_index=0;
        while module_index<modules.length {
            usize first=read_record_field(module_data,module_index,2);usize count=read_record_field(module_data,module_index,3);usize at=0;
            while at<count {
                usize source_record=first+at;
                text relative=project_slice(manifest,read_record_field(source_data,source_record,0),read_record_field(source_data,source_record,1));
                // Retain original source records after module sorting. Build
                // the path in owned bytes: runtime path helper caches must
                // never key mutable manifest storage by pointer/length.
                Sh28Bytes source_path=sh28_bytes(32768);
                if sh28_prefix(relative,"@openc/") {sh28_set(source_path,relative);}
                else {
                    bool absolute=text.byte_length(relative)>2 && sh28_byte(relative,1)==58;
                    absolute=absolute || sh28_prefix(relative,"\\\\") || sh28_prefix(relative,"/");
                    if !absolute {sh28_parent_directory(source_path,sh28_view(w.diagnostic_manifest));}
                    sh28_put(source_path,relative);
                }
                sh28_diagnostic_snapshot_record(h,w,source_record,sh28_view(source_path),raw);
                sh28_free(source_path);at=at+1;
            }module_index=module_index+1;
        }
    }
    memory.free(module_data);memory.free(source_data);sh28_free(raw);
}
unsafe bool sh28_diagnostic_index_open(ref Sh28Host h,ref Sh28Workbench w,usize index) {
    if index>=w.diagnostic_count {return false;}
    Sh28Bytes raw=sh28_bytes(1048576);bool same=true;
    if w.diagnostic_manifest.length>0 {
        same=sh28_diagnostic_read(h,sh28_view(w.diagnostic_manifest),raw);
        if same {same=text.equal(sh28_view(raw),sh28_view(w.diagnostic_manifest_bytes));}
    }
    if !same {sh28_free(raw);sh28_status(w,"Project manifest changed since build; rebuild before navigating");return false;}
    usize kind=read_record_field(w.diagnostic_records,index,4);
    text name=text.from_utf8(w.diagnostic_paths.data+read_record_field(w.diagnostic_records,index,0),read_record_field(w.diagnostic_records,index,1));
    if kind==2 {
        sh28_free(raw);text embedded;status loaded=sh28_content_read(name,out embedded);
        if !loaded.ok {sh28_status(w,"Embedded diagnostic source unavailable");return false;}
        bool opened=false;
        if w.gui_tabs!=null {opened=sh28_gui_diagnostic_tab(h,w,*(reinterpret(ptr Sh28Gui,w.gui_tabs)),name,embedded);}
        else {opened=sh28_document_load(w.document,name,embedded);}if opened {w.focus=0;}return opened;
    }
    if kind!=1 {sh28_free(raw);return false;}
    ptr byte identity=memory.alloc(record_stride());
    same=sh28_diagnostic_read_identity(h,name,raw,identity);
    usize field=0;while same && field<5 {
        same=read_record_field(identity,0,field)==read_record_field(w.diagnostic_records,w.diagnostic_count+index,field);field=field+1;
    }memory.free(identity);
    if same {same=text.equal(sh28_view(raw),text.from_utf8(w.diagnostic_bytes.data+read_record_field(w.diagnostic_records,index,2),read_record_field(w.diagnostic_records,index,3)));}
    if !same {sh28_free(raw);sh28_status(w,"Diagnostic source changed since build; rebuild before navigating");return false;}
    // Load the bytes validated on the same handle, avoiding a second open
    // between validation and display (rename/replacement race).
    bool disk_opened=false;
    if w.gui_tabs!=null {disk_opened=sh28_gui_diagnostic_tab(h,w,*(reinterpret(ptr Sh28Gui,w.gui_tabs)),name,sh28_view(raw));}
    else {disk_opened=sh28_document_load(w.document,name,sh28_view(raw));}sh28_free(raw);
    if disk_opened {w.focus=0;sh28_workbench_context(h,w);}return disk_opened;
}
unsafe usize sh28_diagnostic_offset(ref Sh28Host h,ref Sh28Workbench w,usize index,usize offset) {
    if index>=w.diagnostic_count {return offset;}
    text name=text.from_utf8(w.diagnostic_paths.data+read_record_field(w.diagnostic_records,index,0),read_record_field(w.diagnostic_records,index,1));
    Sh28Bytes raw=sh28_bytes(1048576);bool loaded=false;
    if read_record_field(w.diagnostic_records,index,4)==2 {
        text embedded;status got=sh28_content_read(name,out embedded);if got.ok {loaded=sh28_set(raw,embedded);}
    }else if read_record_field(w.diagnostic_records,index,4)==1 {loaded=sh28_set(raw,text.from_utf8(w.diagnostic_bytes.data+read_record_field(w.diagnostic_records,index,2),read_record_field(w.diagnostic_records,index,3)));}
    if !loaded {sh28_free(raw);return ~cast(usize,0);}
    usize first=0;
    if raw.length>=3 && *(raw.data)==cast(byte,239) && *(raw.data+1)==cast(byte,187) && *(raw.data+2)==cast(byte,191) {first=3;}
    if offset>raw.length-first {sh28_free(raw);return ~cast(usize,0);}
    usize at=first;usize result=0;
    while at<first+offset {
        if *(raw.data+at)!=cast(byte,13) || at+1>=raw.length || *(raw.data+at+1)!=cast(byte,10) {result=result+1;}
        at=at+1;
    }
    sh28_free(raw);return result;
}

unsafe Sh28Bytes sh28_absolute_path(ref Sh28Host h, text value) {
    Sh28Bytes result=sh28_bytes(32768);Sh28Bytes wide=sh28_wide(value);
    if !wide.ok {sh28_free(wide);result.ok=false;return result;}
    ptr byte data=memory.alloc(65536);usize units=sh28_os(h,86,sh28_address(wide.data),32768,sh28_address(data),0,0,0);sh28_free(wide);
    if units==0 || units>=32768 {result.ok=false;}else {sh28_from_wide(result,data,units);}memory.free(data);return result;
}
unsafe bool sh28_disk_file(ref Sh28Host h, text value) {
    Sh28Bytes wide=sh28_wide(value);if !wide.ok {sh28_free(wide);return false;}
    usize attributes=sh28_os(h,87,sh28_address(wide.data),0,0,0,0,0);sh28_free(wide);
    return cast(u32,attributes)!=4294967295 && (attributes&16)==0;
}
unsafe void sh28_parent_directory(ref Sh28Bytes result, text value) {
    usize end=text.byte_length(value);
    while end>0 && sh28_byte(value,end-1)!=47 && sh28_byte(value,end-1)!=92 {end=end-1;}
    sh28_clear(result);if end>0 {text.copy_utf8_slice_unchecked(result.data,value,0,end);result.length=end;}
}
unsafe void sh28_workbench_worker_flags(ref Sh28Workbench w, ref Sh28Bytes command) {
    Sh28Bytes flag=sh28_bytes(32780);
    if w.manifest.length>0 {sh28_put(flag,"--project=");sh28_put(flag,sh28_view(w.manifest));sh28_put(command," ");sh28_quote(command,sh28_view(flag));}
    if w.document.path.length>0 {sh28_clear(flag);sh28_put(flag,"--source=");sh28_put(flag,sh28_view(w.document.path));sh28_put(command," ");sh28_quote(command,sh28_view(flag));}
    sh28_free(flag);
}
unsafe bool sh28_workbench_context(ref Sh28Host h, ref Sh28Workbench w) {
    if sh28_prefix(sh28_view(w.document.path),"@openc/") {return false;}
    bool automatic=sh28_workbench_is_scratch(w);
    if w.document.path.length>0 {
        Sh28Bytes absolute=sh28_absolute_path(h,sh28_view(w.document.path));
        if absolute.ok {sh28_set(w.document.path,sh28_view(absolute));if automatic {sh28_set(w.automatic_path,sh28_view(absolute));}}sh28_free(absolute);
    }
    Sh28Bytes candidate=sh28_bytes(32768);Sh28Bytes selected=sh28_bytes(32768);
    if w.document.path.length>0 {
        sh28_parent_directory(candidate,sh28_view(w.document.path));sh28_put(candidate,"openc.project.json");
        if candidate.ok && sh28_disk_file(h,sh28_view(candidate)) {sh28_set(selected,sh28_view(candidate));}
    }
    if selected.length==0 && w.project.length>0 && !sh28_workbench_is_scratch(w) {
        sh28_clear(candidate);sh28_put(candidate,sh28_view(w.project));sh28_put(candidate,"\\openc.project.json");
        Sh28Bytes full=sh28_absolute_path(h,sh28_view(candidate));
        if full.ok && sh28_disk_file(h,sh28_view(full)) {sh28_set(selected,sh28_view(full));}sh28_free(full);
    }
    sh28_set(w.manifest,sh28_view(selected));sh28_free(candidate);sh28_free(selected);
    bool changed=!text.equal(sh28_view(w.session_manifest),sh28_view(w.manifest)) || !text.equal(sh28_view(w.session_source),sh28_view(w.document.path));
    if !changed || !w.evaluator.running {return false;}
    if !w.context_retiring {
        sh28_log(w,"\r\n[REPL context changed; previous bindings cleared, history retained]\r\n");
        if w.evaluating {
            sh28_child_cancel(h,w.evaluator);sh28_child_close(h,w.evaluator);w.evaluating=false;sh28_clear(w.session_frame);
        }else {
            // Idle workers finish normally; their user cleanup never blocks
            // this UI. A 250 ms deadline in tick handles a stuck destructor.
            Sh28Bytes quit=sh28_bytes(21);sh28_put(quit,"SH28");sh28_u32(quit.data,4,1);sh28_u32(quit.data,8,1);sh28_u32(quit.data,12,5);quit.length=16;sh28_put(quit,":quit");
            sh28_child_input(w.evaluator,sh28_view(quit));sh28_free(quit);
            w.context_retiring=true;w.context_stop=sh28_os(h,27,0,0,0,0,0,0);w.evaluating=true;
        }
        sh28_status(w,"REPL context changed; previous bindings cleared");
    }
    return true;
}
unsafe bool sh28_diagnostic_open(ref Sh28Host h, ref Sh28Workbench w, text file_name) {
    Sh28Bytes resolved=sh28_bytes(32768);
    bool absolute=text.byte_length(file_name)>2 && sh28_byte(file_name,1)==58;
    absolute=absolute || sh28_prefix(file_name,"\\\\") || sh28_prefix(file_name,"/");
    if !absolute {
        if w.diagnostic_manifest.length>0 {sh28_parent_directory(resolved,sh28_view(w.diagnostic_manifest));}
        else if w.diagnostic_source.length>0 {sh28_parent_directory(resolved,sh28_view(w.diagnostic_source));}
    }
    sh28_put(resolved,file_name);Sh28Bytes full=sh28_absolute_path(h,sh28_view(resolved));sh28_free(resolved);
    if !full.ok {sh28_free(full);return false;}
    if w.diagnostic_build {
        usize index=0;
        while index<w.diagnostic_count {
            text recorded=text.from_utf8(w.diagnostic_paths.data+read_record_field(w.diagnostic_records,index,0),read_record_field(w.diagnostic_records,index,1));
            if text.equal(recorded,sh28_view(full)) {sh28_free(full);return sh28_diagnostic_index_open(h,w,index);}
            index=index+1;
        }
        sh28_free(full);return false;
    }
    bool opened=text.equal(sh28_view(full),sh28_view(w.document.path));
    if !opened && (w.gui_tabs!=null || !sh28_dirty(w.document)) && sh28_disk_file(h,sh28_view(full)) {opened=sh28_workbench_open(h,w,sh28_view(full));}
    sh28_free(full);return opened;
}
