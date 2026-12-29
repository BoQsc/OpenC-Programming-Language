import system.memory;
import system.text;

// Only documents are per-tab. The bounded build/terminal/REPL controller is
// shared by the window, so opening a file cannot duplicate compiler workers.
struct Sh28GuiTab {
    Sh28Document document; Sh28Bytes automatic_path; Sh28Bytes project; Sh28Bytes label;Sh28Bytes untitled_name;
    Sh28GuiFileId identity; usize serial;
    usize selection_start; usize selection_end; usize first_line; usize horizontal; usize horizontal_width;usize visible_line;
    bool editor_valid;
}
unsafe ptr Sh28GuiTab sh28_gui_tab_at(ref Sh28Gui g,usize index) {
    return reinterpret(ptr Sh28GuiTab,g.tab_data+index*size_of(Sh28GuiTab));
}
unsafe Sh28Bytes sh28_gui_project_directory(ref Sh28Host h,text path) {
    Sh28Bytes result=sh28_bytes(32768);sh28_parent_directory(result,path);
    Sh28Bytes search=sh28_bytes(32768);sh28_set(search,sh28_view(result));
    Sh28Bytes candidate=sh28_bytes(32768);Sh28Bytes parent=sh28_bytes(32768);usize depth=0;
    while search.length>0 && depth<128 {
        while search.length>3 && (sh28_byte(sh28_view(search),search.length-1)==47 || sh28_byte(sh28_view(search),search.length-1)==92) {search.length=search.length-1;}
        sh28_clear(candidate);sh28_put(candidate,sh28_view(search));sh28_put(candidate,"\\openc.project.json");
        if candidate.ok && sh28_disk_file(h,sh28_view(candidate)) {sh28_set(result,sh28_view(search));break;}
        sh28_parent_directory(parent,sh28_view(search));if parent.length==0 || parent.length>=search.length {break;}
        sh28_set(search,sh28_view(parent));depth=depth+1;
    }
    sh28_free(search);sh28_free(candidate);sh28_free(parent);return result;
}
unsafe void sh28_gui_tab_store(ref Sh28Workbench w,ref Sh28Gui g) {
    if g.tab_count==0 {return;}
    ref Sh28GuiTab tab=*sh28_gui_tab_at(g,g.tab_active);
    tab.document=w.document;tab.automatic_path=w.automatic_path;tab.project=w.project;tab.editor_valid=g.editor_valid;
}
unsafe usize sh28_gui_byte_at_unit(ref Sh28Document doc,usize wanted) {
    usize at=0;usize units=0;
    while at<doc.body.length && units<wanted {
        u8 ch=cast(u8,*(doc.body.data+at));
        if ch>=240 {units=units+2;}else {units=units+1;}at=sh28_next(sh28_view(doc.body),at);
    }return at;
}
unsafe bool sh28_gui_tab_capture(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    sh28_gui_sync_editor(h,w,g);
    if !g.editor_valid {sh28_status(w,"Source exceeds 1 MiB; shorten it before changing tabs");return false;}
    sh28_gui_tab_store(w,g);ref Sh28GuiTab tab=*sh28_gui_tab_at(g,g.tab_active);
    ptr byte selection=memory.alloc(8);sh28_workbench_zero(selection,8);
    sh28_os(h,34,g.editor,176,sh28_address(selection),sh28_address(selection+4),0,0);
    tab.selection_start=sh28_read32(selection,0);tab.selection_end=sh28_read32(selection,4);memory.free(selection);
    ptr byte scroll=memory.alloc(8);sh28_workbench_zero(scroll,8);sh28_os(h,34,g.editor,1245,0,sh28_address(scroll),0,0);tab.first_line=sh28_read32(scroll,4);tab.horizontal=sh28_read32(scroll,0);memory.free(scroll);
    tab.horizontal_width=sh28_gui_character_width(h,g);
    tab.visible_line=sh28_os(h,34,g.editor,206,0,0,0,0);
    w.document.cursor=sh28_gui_byte_at_unit(w.document,tab.selection_end);w.document.anchor=sh28_gui_byte_at_unit(w.document,tab.selection_start);
    tab.document=w.document;return true;
}
unsafe usize sh28_gui_character_width(ref Sh28Host h,ref Sh28Gui g) {
    usize dc=sh28_os(h,114,g.editor,0,0,0,0,0);if dc==0 {return 1;}
    usize previous=0;if g.font!=0 {previous=sh28_os(h,116,dc,g.font,0,0,0,0);}
    ptr byte metrics=memory.alloc(64);sh28_workbench_zero(metrics,64);usize width=1;
    if sh28_os(h,117,dc,sh28_address(metrics),0,0,0,0)!=0 {usize actual=sh28_read32(metrics,20);if actual>0 && actual<4096 {width=actual;}}
    memory.free(metrics);if previous!=0 && previous!=~cast(usize,0) {sh28_os(h,116,dc,previous,0,0,0,0);}
    sh28_os(h,115,g.editor,dc,0,0,0,0);return width;
}
unsafe void sh28_gui_tab_label(ref Sh28GuiTab tab,ref Sh28Bytes value) {
    sh28_clear(value);text path=sh28_view(tab.document.path);usize first=0;usize at=0;
    while at<text.byte_length(path) {if sh28_byte(path,at)==47 || sh28_byte(path,at)==92 {first=at+1;}at=at+1;}
    if text.byte_length(path)==0 {sh28_put(value,sh28_view(tab.untitled_name));}
    else {sh28_put(value,project_slice(path,first,text.byte_length(path)-first));}
    if !tab.editor_valid || sh28_dirty(tab.document) {sh28_put(value," *");}
}
unsafe bool sh28_gui_tab_item(ref Sh28Host h,ref Sh28Gui g,usize index,bool insert,text label) {
    Sh28Bytes wide=sh28_wide(label);ptr byte item=memory.alloc(40);sh28_workbench_zero(item,40);
    sh28_u32(item,0,1);memory.store_usize(item+16,sh28_address(wide.data));
    usize message=4925;if insert {message=4926;}
    usize result=sh28_os(h,34,g.tabs,message,index,sh28_address(item),0,0);memory.free(item);sh28_free(wide);
    if insert {return cast(u32,result)!=4294967295;}return result!=0;
}
unsafe void sh28_gui_tabs_refresh(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    if g.reference || g.tab_count==0 {return;}sh28_gui_tab_store(w,g);
    Sh28Bytes label=sh28_bytes(2048);usize index=0;
    while index<g.tab_count {
        ref Sh28GuiTab tab=*sh28_gui_tab_at(g,index);sh28_gui_tab_label(tab,label);
        if !text.equal(sh28_view(label),sh28_view(tab.label)) {
            if sh28_gui_tab_item(h,g,index,false,sh28_view(label)) {sh28_set(tab.label,sh28_view(label));}
        }index=index+1;
    }sh28_free(label);
}
unsafe void sh28_gui_tab_restore(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    ref Sh28GuiTab tab=*sh28_gui_tab_at(g,g.tab_active);
    w.document=tab.document;w.automatic_path=tab.automatic_path;w.project=tab.project;g.editor_valid=tab.editor_valid;
    sh28_gui_show_editor(h,w,g);
    sh28_os(h,43,g.editor,0,0,0,0,0);
    sh28_os(h,34,g.editor,177,tab.selection_start,tab.selection_end,0,0);
    usize width=sh28_gui_character_width(h,g);usize old_width=tab.horizontal_width;if old_width==0 {old_width=width;}
    usize wanted=(tab.horizontal/old_width)*width+(tab.horizontal%old_width)*width/old_width;
    ptr byte scroll=memory.alloc(8);sh28_u32(scroll,0,wanted);sh28_u32(scroll,4,tab.first_line*width/old_width);sh28_os(h,34,g.editor,1246,0,sh28_address(scroll),0,0);memory.free(scroll);
    usize visible=sh28_os(h,34,g.editor,206,0,0,0,0);if visible!=tab.visible_line {sh28_os(h,34,g.editor,182,0,sh28_gui_scroll_delta(tab.visible_line,visible),0,0);}
    sh28_os(h,34,g.tabs,4876,g.tab_active,0,0,0);
    Sh28Bytes directory=sh28_bytes(32768);sh28_set(directory,sh28_view(w.project));
    if directory.length>0 {sh28_browser(h,w,sh28_view(directory));sh28_gui_browser_fill(h,w,g);}else {sh28_workbench_context(h,w);}
    sh28_free(directory);g.pending_tab=~cast(usize,0);g.reveal_pending=false;
    w.revision=w.revision+1;w.focus=0;
}
usize sh28_gui_scroll_delta(usize wanted,usize current) {
    if wanted>=current {return wanted-current;}return ~(current-wanted)+1;
}
unsafe bool sh28_gui_tab_select(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,usize index) {
    if index>=g.tab_count {return false;}
    if index==g.tab_active {sh28_os(h,34,g.tabs,4876,index,0,0,0);return true;}
    if !sh28_gui_tab_capture(h,w,g) {sh28_os(h,34,g.tabs,4876,g.tab_active,0,0,0);return false;}
    g.tab_active=index;sh28_gui_tab_restore(h,w,g);return true;
}
unsafe usize sh28_gui_tab_find(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,text path) {
    sh28_gui_tab_store(w,g);Sh28GuiFileId identity=sh28_gui_file_id(h,path);usize index=0;
    while index<g.tab_count {
        ref Sh28GuiTab tab=*sh28_gui_tab_at(g,index);
        if tab.document.path.length>0 && (sh28_gui_same_path(h,sh28_view(tab.document.path),path) || sh28_gui_same_id(identity,tab.identity)) {return index;}
        index=index+1;
    }return ~cast(usize,0);
}
unsafe Sh28GuiTab sh28_gui_tab_record(ref Sh28Host h,Sh28Document document,Sh28Bytes automatic,Sh28Bytes project,usize serial) {
    Sh28Bytes name=sh28_bytes(128);if document.path.length==0 {sh28_untitled_name(h,name,serial);}
    return Sh28GuiTab{document=document,automatic_path=automatic,project=project,label=sh28_bytes(2048),untitled_name=name,
        identity=sh28_gui_file_id(h,sh28_view(document.path)),serial=serial,selection_start=0,selection_end=0,first_line=0,horizontal=0,horizontal_width=1,visible_line=0,editor_valid=true};
}
unsafe void sh28_gui_tab_free(ref Sh28GuiTab tab) {
    sh28_document_free(tab.document);sh28_free(tab.automatic_path);sh28_free(tab.project);sh28_free(tab.label);sh28_free(tab.untitled_name);
}
// Takes ownership of document even on failure. Active model ownership moves
// into its slot before the new slot becomes active; no text/history is cloned.
unsafe bool sh28_gui_tab_add(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,Sh28Document document,text directory) {
    if g.tab_count>=32 || !sh28_gui_tab_capture(h,w,g) {
        sh28_document_free(document);if g.tab_count>=32 {sh28_status(w,"32 tabs are open; close a tab before opening another file");}return false;
    }
    Sh28Bytes project=sh28_bytes(32768);sh28_set(project,directory);g.tab_serial=g.tab_serial+1;
    ref Sh28GuiTab tab=*sh28_gui_tab_at(g,g.tab_count);tab=sh28_gui_tab_record(h,document,sh28_bytes(32768),project,g.tab_serial);
    sh28_gui_tab_label(tab,tab.label);
    if !sh28_gui_tab_item(h,g,g.tab_count,true,sh28_view(tab.label)) {sh28_gui_tab_free(tab);sh28_status(w,"Could not create a tab; existing files are kept");return false;}
    g.tab_active=g.tab_count;g.tab_count=g.tab_count+1;sh28_gui_tab_restore(h,w,g);sh28_status(w,"Opened in a tab");return true;
}
unsafe bool sh28_gui_tab_open(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,text path) {
    Sh28Bytes full=sh28_bytes(32768);
    if sh28_prefix(path,"@openc/") {sh28_set(full,path);}else {sh28_free(full);full=sh28_absolute_path(h,path);}
    if !full.ok || full.length==0 {sh28_free(full);sh28_status(w,"Cannot resolve file path");return false;}
    usize existing=sh28_gui_tab_find(h,w,g,sh28_view(full));
    if existing<g.tab_count {sh28_free(full);return sh28_gui_tab_select(h,w,g,existing);}
    if !sh28_gui_tab_capture(h,w,g) {sh28_free(full);return false;}
    Sh28Document document=sh28_document();
    if !sh28_open_bounded(h,document,sh28_view(full)) {
        sh28_document_free(document);sh28_free(full);sh28_status(w,"Open failed, invalid UTF-8, or file exceeds 1 MiB; existing tabs are kept");return false;
    }
    Sh28Bytes directory=sh28_gui_project_directory(h,sh28_view(full));
    if sh28_prefix(sh28_view(full),"@openc/") {sh28_set(directory,sh28_view(w.project));}
    bool opened=sh28_gui_tab_add(h,w,g,document,sh28_view(directory));sh28_free(directory);sh28_free(full);return opened;
}
unsafe void sh28_gui_tab_new(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    sh28_gui_tab_add(h,w,g,sh28_document(),sh28_view(w.project));
}
unsafe bool sh28_gui_tab_can_save(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,text destination) {
    Sh28Bytes full=sh28_absolute_path(h,destination);bool allowed=false;
    if full.ok {usize found=sh28_gui_tab_find(h,w,g,sh28_view(full));allowed=found>=g.tab_count || found==g.tab_active;}
    sh28_free(full);if !allowed {sh28_status(w,"That file is open in another tab; select it or choose a different Save As name");}return allowed;
}
unsafe void sh28_gui_tab_saved(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    sh28_gui_tab_store(w,g);ref Sh28GuiTab tab=*sh28_gui_tab_at(g,g.tab_active);tab.identity=sh28_gui_file_id(h,sh28_view(w.document.path));
    Sh28Bytes directory=sh28_gui_project_directory(h,sh28_view(w.document.path));
    if directory.length>0 && !sh28_gui_same_path(h,sh28_view(w.project),sh28_view(directory)) {sh28_browser(h,w,sh28_view(directory));sh28_gui_browser_fill(h,w,g);}
    sh28_free(directory);
    sh28_gui_tabs_refresh(h,w,g);
}
unsafe bool sh28_gui_tab_confirm(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    sh28_gui_sync_editor(h,w,g);if g.editor_valid && !sh28_dirty(w.document) {return true;}
    Sh28Bytes question=sh28_bytes(32832);sh28_put(question,"Save changes to ");
    if w.document.path.length>0 {sh28_put(question,sh28_view(w.document.path));}else {sh28_put(question,"this untitled tab");}
    sh28_put(question," before closing?\nYes: Save. No: Discard. Cancel: Keep the tab open.");
    usize answer=sh28_gui_confirm(h,g,sh28_view(question),35);sh28_free(question);
    if answer==7 {return true;}if answer!=6 || !g.editor_valid {return false;}
    if w.document.path.length>0 && !sh28_prefix(sh28_view(w.document.path),"@openc/") {return sh28_workbench_save(w,sh28_view(w.document.path));}
    Sh28Bytes name=sh28_bytes(32768);bool saved=sh28_gui_file_dialog(h,g,true,name);
    if saved {saved=sh28_workbench_save(w,sh28_view(name));}sh28_free(name);return saved;
}
unsafe void sh28_gui_tab_close(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    sh28_gui_tab_close_at(h,w,g,g.tab_active);
}
unsafe void sh28_gui_tab_close_at(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,usize closing) {
    if closing>=g.tab_count {return;}usize original=g.tab_active;bool restore_editor=closing==original;
    if closing!=original {
        if !sh28_gui_tab_capture(h,w,g) {return;}ref Sh28GuiTab target=*sh28_gui_tab_at(g,closing);
        if !target.editor_valid || sh28_dirty(target.document) {if !sh28_gui_tab_select(h,w,g,closing) {return;}restore_editor=true;}
    }
    if restore_editor {
        bool confirmed=sh28_gui_tab_confirm(h,w,g);sh28_gui_tab_store(w,g);
        if !confirmed {if closing!=original {g.tab_active=original;sh28_gui_tab_restore(h,w,g);}return;}
    }
    if g.tab_count==1 {
        sh28_new(w.document);sh28_clear(w.automatic_path);g.tab_serial=g.tab_serial+1;
        ref Sh28GuiTab tab=*sh28_gui_tab_at(g,0);tab.serial=g.tab_serial;tab.identity.valid=false;
        sh28_untitled_name(h,tab.untitled_name,tab.serial);
        tab.selection_start=0;tab.selection_end=0;tab.first_line=0;tab.horizontal=0;
        sh28_gui_show_editor(h,w,g);sh28_workbench_context(h,w);sh28_gui_tabs_refresh(h,w,g);sh28_status(w,"New untitled tab");return;
    }
    Sh28GuiTab removed=*sh28_gui_tab_at(g,closing);
    usize next=original;if original==closing {next=closing+1;if next>=g.tab_count {next=closing-1;}}
    ref Sh28GuiTab chosen=*sh28_gui_tab_at(g,next);
    w.document=chosen.document;w.automatic_path=chosen.automatic_path;w.project=chosen.project;
    sh28_os(h,34,g.tabs,4872,closing,0,0,0);
    if closing+1<g.tab_count {sh28_memmove(g.tab_data+closing*size_of(Sh28GuiTab),g.tab_data+(closing+1)*size_of(Sh28GuiTab),(g.tab_count-closing-1)*size_of(Sh28GuiTab),false);}
    g.tab_count=g.tab_count-1;g.tab_active=next;if next>closing {g.tab_active=next-1;}
    g.pending_tab=~cast(usize,0);sh28_gui_tab_free(removed);if restore_editor {sh28_gui_tab_restore(h,w,g);}else {sh28_os(h,34,g.tabs,4876,g.tab_active,0,0,0);}sh28_gui_tabs_refresh(h,w,g);sh28_status(w,"Tab closed");
}
unsafe bool sh28_gui_tabs_confirm_all(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    if g.open_requests.length>0 {sh28_status(w,"Opening requested files; close again after they are loaded");return false;}
    sh28_gui_sync_editor(h,w,g);
    if !g.editor_valid {
        if !sh28_gui_tab_confirm(h,w,g) {return false;}
        // Only an explicit Discard can reach here for an oversized native
        // buffer. Make it representable before visiting the other dirty tabs.
        sh28_new(w.document);sh28_clear(w.automatic_path);sh28_gui_show_editor(h,w,g);
    }
    if !sh28_gui_tab_capture(h,w,g) {return false;}g.closing=true;usize original=g.tab_active;usize index=0;
    while index<g.tab_count {
        ref Sh28GuiTab tab=*sh28_gui_tab_at(g,index);
        if !tab.editor_valid || sh28_dirty(tab.document) {
            sh28_gui_tab_select(h,w,g,index);
            if !sh28_gui_tab_confirm(h,w,g) {g.closing=false;return false;}
        }index=index+1;
    }
    sh28_gui_tab_select(h,w,g,original);return true;
}
unsafe bool sh28_gui_diagnostic_tab(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,text name,text body) {
    usize found=sh28_gui_tab_find(h,w,g,name);
    if found<g.tab_count {
        ref Sh28GuiTab tab=*sh28_gui_tab_at(g,found);
        if !text.equal(sh28_view(tab.document.body),body) && (!tab.editor_valid || sh28_dirty(tab.document)) {sh28_status(w,"Diagnostic source has unsaved edits; rebuild before navigating");return false;}
        if !sh28_gui_tab_select(h,w,g,found) {return false;}
        if !text.equal(sh28_view(w.document.body),body) {sh28_document_load(w.document,name,body);}return true;
    }
    Sh28Document doc=sh28_document();if !sh28_document_load(doc,name,body) {sh28_document_free(doc);return false;}
    Sh28Bytes directory=sh28_gui_project_directory(h,name);
    if sh28_prefix(name,"@openc/") {sh28_set(directory,sh28_view(w.project));}
    bool opened=sh28_gui_tab_add(h,w,g,doc,sh28_view(directory));sh28_free(directory);return opened;
}
unsafe bool sh28_gui_tabs_init(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    g.tab_data=memory.alloc(32*size_of(Sh28GuiTab));g.tab_active=0;g.tab_count=1;g.tab_serial=1;
    ref Sh28GuiTab tab=*sh28_gui_tab_at(g,0);tab=sh28_gui_tab_record(h,w.document,w.automatic_path,w.project,1);
    sh28_gui_tab_label(tab,tab.label);return sh28_gui_tab_item(h,g,0,true,sh28_view(tab.label));
}
unsafe void sh28_gui_tabs_tick(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) {
    if g.pending_close {g.pending_close=false;sh28_gui_tab_close(h,w,g);}
    usize selected_native=sh28_os(h,34,g.tabs,4875,0,0,0,0);
    if selected_native<g.tab_count && selected_native!=g.tab_active {g.pending_tab=selected_native;}
    if g.pending_tab<g.tab_count {usize selected=g.pending_tab;g.pending_tab=~cast(usize,0);sh28_gui_tab_select(h,w,g,selected);}
    usize count=0;
    while g.open_requests.length>=4 && count<4 && !w.quit {
        usize length=sh28_read32(g.open_requests.data,0);
        if length>32768 || length>g.open_requests.length-4 {sh28_clear(g.open_requests);break;}
        Sh28Bytes path=sh28_bytes(32768);sh28_put(path,text.from_utf8(g.open_requests.data+4,length));
        usize remaining=g.open_requests.length-length-4;sh28_memmove(g.open_requests.data,g.open_requests.data+length+4,remaining,false);g.open_requests.length=remaining;
        bool opened=path.length==0;if !opened {opened=sh28_gui_tab_open(h,w,g,sh28_view(path));}sh28_free(path);
        if opened {sh28_os(h,40,g.window,4,0,0,0,0);sh28_os(h,112,g.window,0,0,0,0,0);sh28_os(h,43,g.editor,0,0,0,0,0);}
        count=count+1;
    }
    sh28_gui_tabs_refresh(h,w,g);
}
unsafe void sh28_gui_tabs_free(ref Sh28Workbench w,ref Sh28Gui g) {
    sh28_gui_tab_store(w,g);usize index=0;
    while index<g.tab_count {
        ref Sh28GuiTab tab=*sh28_gui_tab_at(g,index);
        if index!=g.tab_active {sh28_gui_tab_free(tab);}else {sh28_free(tab.label);sh28_free(tab.untitled_name);}index=index+1;
    }memory.free(g.tab_data);sh28_free(g.open_requests);
}
