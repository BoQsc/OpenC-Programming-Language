import system.memory;
import system.text;
import system.process;

struct Sh31Design {
    ptr byte icons;usize ui_font;usize bold_font;usize small_font;
    usize background;usize paper;usize dark;usize edge;usize blue;
    usize project_header;usize gutter;usize search;usize settings;usize details;
    usize output_button;usize repl_button;usize program_button;usize clear_button;usize copy_button;
    usize add_button;usize project_menu;usize tree;usize vertical_split;usize horizontal_split;
    usize sidebar;usize editor_ratio;usize panel;usize dragging;usize hover;
    usize syntax_due;usize syntax_revision;usize caret;usize first_line;usize app_icon;
    Sh28Bytes highlighted;
    ptr byte nodes;usize node_count;usize pending_tree;Sh28Bytes tree_root;
    Sh28Terminal repl_terminal;usize panel_generation;usize pending_close;
    usize image_list;usize tree_action;usize editor_proc;
    usize button_proc;usize static_proc;usize font_size;usize notification;usize status_icon;Sh28Bytes settings_path;
    usize tab_proc;bool program_running;bool return_output;usize search_hint;bool search_hint_visible;usize density;
    bool arranging;usize highlight_begin;usize highlight_end;usize scroll_due;isize terminal_wheel;isize editor_wheel;isize horizontal_wheel;
    Sh28Bytes build_hash;
    usize close_pressed_serial;
    bool run_busy;bool night;
    usize tab_menu_serial;usize tab_file_action;usize drag_offset;
    ptr byte scrollbars;usize scroll_proc;usize scroll_thumb;
    usize tree_proc;usize terminal_proc;bool scroll_sync;bool frame_sync;bool theme_changing;usize size_state;usize redraw_mask;
    usize syntax_checkpoint_byte;usize syntax_checkpoint_units;bool syntax_checkpoint_valid;
    bool syntax_edit;bool syntax_local;bool syntax_full;usize syntax_edit_begin;usize syntax_edit_end;
    ptr byte reference_state;usize theme_check;
    usize reference_process;usize reference_pid;usize reference_window;usize reference_due;usize reference_deadline;bool reference_raise;bool reference_retry;Sh28Bytes reference_query;
    bool session_open;usize session_close;
    ptr byte layout_ops;usize layout_count;bool layout_queue;
    usize reference_sequence;
    usize paint_dc;usize paint_depth;usize paint_started;usize paint_max;usize paint_count;
    bool paint_committing;
    usize scene_host;usize gutter_lines;usize position_dispatch;
}
unsafe void sh31_api_group(ref Sh28Host host,text library,text entries) {
    usize at=0;while at<text.byte_length(entries) {usize index=sh31_octet(entries,at);at=at+2;usize begin=at;while at<text.byte_length(entries) && sh28_byte(entries,at)!=124 {at=at+1;}sh28_host_bind(host,index,library,project_slice(entries,begin,at-begin));at=at+1;}
}
unsafe void sh31_api(ref Sh28Host host) {
    sh28_host_bind(host,225,"msvcrt.dll","memchr");
    sh28_host_bind(host,210,"dwmapi.dll","DwmSetWindowAttribute");
    sh31_api_group(host,"user32.dll","ceBeginDeferWindowPos|cfDeferWindowPos|d0EndDeferWindowPos|d1ShowWindowAsync|");
    sh28_host_bind(host,195,"user32.dll","LoadCursorW");sh28_host_bind(host,196,"user32.dll","SetCursor");
    sh31_api_group(host,"user32.dll","c5BeginPaint|c6EndPaint|c7SetScrollInfo|c8GetScrollBarInfo|c9IsWindowVisible|caTrackMouseEvent|");
    sh31_api_group(host,"gdi32.dll","80CreateSolidBrush|82SetTextColor|83SetBkColor|84SetBkMode|86CreateCompatibleDC|87CreateDIBSection|88DeleteDC|8aRoundRect|8bCreatePen|92CreateBitmap|96GetStockObject|bdCreateCompatibleBitmap|beBitBlt|");
    sh31_api_group(host,"user32.dll","81FillRect|85DrawTextW|8cSetWindowLongPtrW|8eGetWindowLongPtrW|8fGetCursorPos|90WindowFromPoint|93CreateIconIndirect|94DestroyIcon|97SetCapture|98ReleaseCapture|9aGetWindowRect|9bScreenToClient|9cCreatePopupMenu|9dAppendMenuW|9eTrackPopupMenuEx|9fDestroyMenu|a6OpenClipboard|a7GetClipboardData|aaCloseClipboard|abCallWindowProcW|acGetDlgCtrlID|adGetParent|b1GetSystemMetrics|b6CheckMenuItem|baMapWindowPoints|bbRedrawWindow|bcGetDlgItem|bfSystemParametersInfoW|c0GetCapture|c1GetScrollInfo|c2IsClipboardFormatAvailable|");
    sh31_api_group(host,"msimg32.dll","89AlphaBlend|");
    sh31_api_group(host,"comctl32.dll","a3ImageList_Create|a4ImageList_Add|a5ImageList_Destroy|b5ImageList_AddMasked|");
    sh31_api_group(host,"kernel32.dll","a8GlobalLock|a9GlobalUnlock|b2GetPrivateProfileIntW|b3WritePrivateProfileStringW|b4CreateDirectoryW|");
    sh31_api_group(host,"shell32.dll","aeSHBrowseForFolderW|afSHGetPathFromIDListW|");
    sh31_api_group(host,"ole32.dll","b0CoTaskMemFree|");
}
unsafe usize sh31_font(ref Sh28Host host,usize dpi,usize height,bool bold) {
    Sh28Bytes face=sh28_wide("Segoe UI");sh28_workbench_zero(host.args,128);
    memory.store_usize(host.args,4294967296-height*dpi/96);usize weight=400;if bold {weight=600;}
    memory.store_usize(host.args+32,weight);memory.store_usize(host.args+64,1);memory.store_usize(host.args+88,5);memory.store_usize(host.args+104,sh28_address(face.data));
    usize font=sh28_platform_call(memory.load_usize(host.api+60*8),host.args,14);sh28_free(face);return font;
}
unsafe void sh31_rect(ptr byte rectangle,usize left,usize top,usize width,usize height) {
    sh28_u32(rectangle,0,left);sh28_u32(rectangle,4,top);sh28_u32(rectangle,8,left+width);sh28_u32(rectangle,12,top+height);
}
unsafe void sh31_fill(ref Sh28Host host,usize dc,usize brush,usize left,usize top,usize width,usize height) {
    ptr byte rectangle=memory.alloc(16);sh31_rect(rectangle,left,top,width,height);sh28_os(host,129,dc,sh28_address(rectangle),brush,0,0,0);memory.free(rectangle);
}
unsafe void sh31_border(ref Sh28Host host,ref Sh31Design design,usize dc,usize left,usize top,usize width,usize height,usize stroke) {
    if width<stroke*2 || height<stroke*2 {return;}
    sh31_fill(host,dc,design.edge,left,top,width,stroke);sh31_fill(host,dc,design.edge,left,top+height-stroke,width,stroke);
    sh31_fill(host,dc,design.edge,left,top,stroke,height);sh31_fill(host,dc,design.edge,left+width-stroke,top,stroke,height);
}
unsafe void sh31_chrome(ref Sh28Host host,ref Sh28Gui gui,usize dc) {
    if gui.dpi==0 || gui.width==0 {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if design.arranging {return;}
    usize stroke=gui.dpi/96;if stroke==0 {stroke=1;}usize toolbar=sh31_density_value(design,40,56)*gui.dpi/96;usize top=sh31_tab_top(design,gui.dpi);usize source=sh31_source_top(design,gui.dpi);
    usize bottom=sh31_density_value(design,22,26)*gui.dpi/96;usize sidebar=design.sidebar*gui.dpi/96;
    sh31_fill(host,dc,design.edge,0,toolbar-stroke,gui.width,stroke);sh31_fill(host,dc,design.edge,0,top-stroke,gui.width,stroke);
    sh31_fill(host,dc,design.edge,0,gui.height-bottom,gui.width,stroke);
    sh31_border(host,design,dc,0,top,sidebar-6*gui.dpi/96,gui.height-bottom-top,stroke);sh31_fill(host,dc,design.edge,0,source-stroke,sidebar-6*gui.dpi/96,stroke);
    ptr byte bounds=memory.alloc(16);usize index=0;
    while index<3 {
        usize control=gui.editor;if index==1 {control=gui.terminal;}if index==2 {control=design.search;}
        if sh28_os(host,154,control,sh28_address(bounds),0,0,0,0)!=0 {
            sh28_os(host,186,0,gui.window,sh28_address(bounds),2,0,0);usize left=sh28_read32(bounds,0);usize upper=sh28_read32(bounds,4);usize right=sh28_read32(bounds,8);usize lower=sh28_read32(bounds,12);
            usize inset=3*gui.dpi/96;usize header=sh31_density_value(design,30,40)*gui.dpi/96;
            if left>gui.width || upper>gui.height || right<left || lower<upper || upper<stroke || (index==1 && (left<stroke || upper<header)) || (index==2 && (left<inset || upper<inset)) {index=index+1;continue;}
            if index==0 {left=sidebar;upper=upper-stroke;right=right+stroke;lower=lower+stroke;}
            else if index==1 {left=left-stroke;upper=upper-sh31_density_value(design,30,40)*gui.dpi/96;right=right+stroke;lower=gui.height-bottom-6*gui.dpi/96;}
            else {left=left-inset;upper=upper-inset;right=right+inset;lower=lower+inset;}
            if right>left && lower>upper {sh31_border(host,design,dc,left,upper,right-left,lower-upper,stroke);
                if index==1 {sh31_fill(host,dc,design.edge,left,upper+header-stroke,right-left,stroke);}}
        }index=index+1;
    }
    index=0;while index<3 {
        usize action=7;if index==1 {action=0;}if index==2 {action=8;}
        usize control=memory.load_usize(gui.buttons+action*8);
        if sh28_os(host,154,control,sh28_address(bounds),0,0,0,0)!=0 {sh28_os(host,186,0,gui.window,sh28_address(bounds),2,0,0);usize left=sh28_read32(bounds,8)+2*gui.dpi/96;usize upper=sh28_read32(bounds,4);usize lower=sh28_read32(bounds,12);if lower>=upper && upper<=gui.height {usize height=lower-upper;if height>16*gui.dpi/96 {sh31_fill(host,dc,design.edge,left,upper+8*gui.dpi/96,stroke,height-16*gui.dpi/96);}}}
        index=index+1;
    }
    if sh28_os(host,154,design.details,sh28_address(bounds),0,0,0,0)!=0 {sh28_os(host,186,0,gui.window,sh28_address(bounds),2,0,0);usize left=sh28_read32(bounds,0);if left>=6*gui.dpi/96 && left<=gui.width {sh31_fill(host,dc,design.edge,left-6*gui.dpi/96,gui.height-bottom+4*gui.dpi/96,stroke,bottom-8*gui.dpi/96);}}
    memory.free(bounds);
}
unsafe void sh31_label(ref Sh28Host host,usize dc,text caption,usize left,usize top,usize width,usize height,usize color,usize font,usize flags) {
    Sh28Bytes wide=sh28_wide(caption);ptr byte rectangle=memory.alloc(16);sh31_rect(rectangle,left,top,width,height);
    usize previous=sh28_os(host,116,dc,font,0,0,0,0);sh28_os(host,130,dc,sh28_rgb_windows(color),0,0,0,0);sh28_os(host,132,dc,1,0,0,0,0);
    sh28_os(host,133,dc,sh28_address(wide.data),(wide.length-2)/2,sh28_address(rectangle),flags,0);
    if previous!=0 {sh28_os(host,116,dc,previous,0,0,0,0);}memory.free(rectangle);sh28_free(wide);
}
text sh31_action_icon(usize control) {
    if control==107 {return "run";}if control==109 {return "stop";}if control==102 || control==110 {return "save";}
    if control==101 {return "open";}if control==100 {return "new";}if control==106 {return "build";}if control==108 {return "more";}
    if control==105 || control==226 {return "find";}if control==111 || control==115 {return "explorer";}if control==112 {return "copy";}
    if control==113 {return "association";}if control==215 {return "settings";}if control==116 {return "reference";}
    if control==208 {return "close";}if control==214 {return "project";}if control==216 {return "output";}if control==217 {return "repl";}
    if control==218 {return "new";}if control==229 {return "close";}if control==219 {return "clear";}if control==220 {return "copy";}if control==221 {return "add";}if control==222 {return "more";}if control==227 {return "bell";}if control==228 {return "success";}return "";
}
unsafe bool sh31_draw_item(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize address) {
    if gui.design==null || address==0 {return false;}
    ptr byte item=sh28_pointer(address);if sh28_read32(item,4)==207 {return sh31_draw_item_content(host,workbench,gui,address);}
    usize dc=memory.load_usize(item+32);usize width=sh28_read32(item,48)-sh28_read32(item,40);usize height=sh28_read32(item,52)-sh28_read32(item,44);
    if width==0 || height==0 {return true;}
    usize buffer=sh28_os(host,134,dc,0,0,0,0,0);usize bitmap=0;if buffer!=0 {bitmap=sh28_os(host,189,dc,width,height,0,0,0);}
    if bitmap==0 {if buffer!=0 {sh28_os(host,136,buffer,0,0,0,0,0);}return sh31_draw_item_content(host,workbench,gui,address);}
    usize previous=sh28_os(host,116,buffer,bitmap,0,0,0,0);ptr byte copy=memory.alloc(64);sh28_workbench_copy(copy,item,64);memory.store_usize(copy+32,buffer);
    bool drawn=sh31_draw_item_content(host,workbench,gui,sh28_address(copy));memory.free(copy);
    if drawn {sh28_os12(host,190,dc,0,0,width,height,buffer,0,0,13369376,0,0,0);}
    sh28_os(host,116,buffer,previous,0,0,0,0);sh28_os(host,61,bitmap,0,0,0,0,0);sh28_os(host,136,buffer,0,0,0,0,0);return drawn;
}
unsafe bool sh31_draw_item_content(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize address) {
    if gui.design==null || address==0 {return false;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    ptr byte item=sh28_pointer(address);usize control=sh28_read32(item,4);usize dc=memory.load_usize(item+32);
    usize width=sh28_read32(item,48)-sh28_read32(item,40);usize height=sh28_read32(item,52)-sh28_read32(item,44);
    if control==213 {sh31_gutter(host,workbench,gui,dc,width,height);return true;}
    if control>=236 && control<=238 {sh31_fill(host,dc,design.background,0,0,width,height);return true;}
    if control==224 || control==225 {sh31_fill(host,dc,design.background,0,0,width,height);usize split_brush=design.edge;if design.dragging==control-223 || design.hover==memory.load_usize(item+24) {split_brush=design.blue;}usize split_stroke=gui.dpi/96;if split_stroke==0 {split_stroke=1;}if control==224 {sh31_fill(host,dc,split_brush,width-6*gui.dpi/96-split_stroke,0,split_stroke,height);}else {sh31_fill(host,dc,split_brush,0,height/2,width,split_stroke);}return true;}
    if control==207 {return sh31_draw_tab(host,workbench,gui,item);}
    text icon_name=sh31_action_icon(control);if text.byte_length(icon_name)==0 {return false;}
    if control==107 && design.run_busy {icon_name="stop";}
    if control==228 {text notice=sh28_view(workbench.notice);if workbench.building || workbench.evaluating || workbench.program.running {icon_name="build";}else if sh28_prefix(notice,"Build failed") || sh28_prefix(notice,"Run failed") || sh28_prefix(notice,"Open failed") {icon_name="association";}}
    usize state=sh28_read32(item,16);usize brush=design.background;bool active=control==107;
    if control>=216 && control<=217 && control-216==design.panel {active=true;}
    if active {brush=design.paper;}if control==107 {brush=design.blue;}
    usize surface=design.background;if control==208 || control==226 {surface=design.paper;}sh31_fill(host,dc,surface,0,0,width,height);
    if control==227 || control==228 {usize status_size=sh31_density_value(design,14,16)*gui.dpi/96;sh31_icon_draw(host,design,dc,icon_name,(width-status_size)/2,(height-status_size)/2,status_size);return true;}
    if active || (state&17)!=0 || design.hover==memory.load_usize(item+24) {
        usize previous_brush=sh28_os(host,116,dc,brush,0,0,0,0);usize outline_color=sh31_tone(design,13161441);if (state&16)!=0 {outline_color=556765;}usize pen=sh28_os(host,139,0,1,sh28_rgb_windows(outline_color),0,0,0);
        usize previous_pen=sh28_os(host,116,dc,pen,0,0,0,0);usize inset=2*gui.dpi/96;sh28_os12(host,138,dc,inset,3*gui.dpi/96,width-inset,height-3*gui.dpi/96,8*gui.dpi/96,8*gui.dpi/96,0,0,0,0,0);
        sh28_os(host,116,dc,previous_pen,0,0,0,0);sh28_os(host,116,dc,previous_brush,0,0,0,0);sh28_os(host,61,pen,0,0,0,0,0);
    }
    usize size=sh31_density_value(design,16,20)*gui.dpi/96;if control==208 || control==229 {size=sh31_close_icon_size(design)*gui.dpi/96;}usize left=sh31_density_value(design,8,12)*gui.dpi/96;if width<48*gui.dpi/96 && width>size {left=(width-size)/2;}usize text_left=left+size+sh31_density_value(design,7,9)*gui.dpi/96;
    sh31_icon_draw(host,design,dc,icon_name,left,(height-size)/2,size);
    Sh28Bytes caption=sh28_bytes(256);sh28_gui_get_text(host,memory.load_usize(item+24),caption);usize color=sh31_tone(design,1515561);
    if control==107 {color=16777215;}if (state&4)!=0 {color=sh31_tone(design,7831945);}
    usize reserve=5;if control==100 || control==101 || control==102 {reserve=20*gui.dpi/96;}
    if width>text_left+reserve+30*gui.dpi/96 {sh31_label(host,dc,sh28_view(caption),text_left,0,width-text_left-reserve,height,color,design.ui_font,34852);}
    if (control==100 || control==101 || control==102) && width>70*gui.dpi/96 {sh31_icon_draw(host,design,dc,"chevron",width-17*gui.dpi/96,(height-10*gui.dpi/96)/2,10*gui.dpi/96);}
    if control>=216 && control<=217 && active {sh31_fill(host,dc,design.blue,3,height-3,width-6,3);}
    if control>=111 && control<=113 {usize stroke=gui.dpi/96;if stroke==0 {stroke=1;}sh31_fill(host,dc,design.edge,width-stroke,8*gui.dpi/96,stroke,height-16*gui.dpi/96);}
    sh28_free(caption);return true;
}
unsafe bool sh31_init(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {

    sh31_api(host);gui.design=memory.alloc(size_of(Sh31Design));sh28_workbench_zero(gui.design,size_of(Sh31Design));sh34_theme_register(host,gui);
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    design.highlighted=sh28_bytes(1048576);design.tree_root=sh28_bytes(32768);
    design.settings_path=sh28_bytes(32768);design.font_size=14;design.reference_query=sh28_bytes(1024);
    design.build_hash=sh28_bytes(65);DBuffer identity=d_buffer_create(65);
    if module_cache_compiler_file_hash(process.executable_path(),identity) {sh28_put(design.build_hash,d_buffer_text(identity));}
    else {sh28_put(design.build_hash,"unavailable");}d_buffer_destroy(identity);
    design.sidebar=280;design.editor_ratio=72;design.pending_tree=~cast(usize,0);design.caret=~cast(usize,0);
    sh31_settings_load(host,design);

    design.pending_close=~cast(usize,0);design.repl_terminal=sh28_terminal(80,12);
    design.dark=sh28_os(host,128,sh28_rgb_windows(sh28_default_bg()),0,0,0,0,0);
    design.blue=sh28_os(host,128,sh28_rgb_windows(556765),0,0,0,0,0);
    if !sh31_icons_init(host,design) {return false;}

    usize index=0;while index<17 {if index!=3 && index!=4 && index!=14 {usize button=memory.load_usize(gui.buttons+index*8);usize style=sh28_os(host,142,button,4294967280,0,0,0,0);sh28_os(host,140,button,4294967280,(style&~cast(usize,15))|cast(usize,11),0,0,0);}index=index+1;}
    design.project_header=sh28_gui_create(host,"BUTTON","Project",1342242827,gui.window,214);
    design.settings=sh28_gui_create(host,"BUTTON","Settings",1342242827,gui.window,215);
    design.output_button=sh28_gui_create(host,"BUTTON","Console",1342242827,gui.window,216);
    design.repl_button=sh28_gui_create(host,"BUTTON","Interactive Session",1342242827,gui.window,217);
    design.program_button=sh28_gui_create(host,"BUTTON","Reset Session",1342242827,gui.window,218);
    design.session_close=sh28_gui_create(host,"BUTTON","Close Session",1342242827,gui.window,229);
    sh31_subclass(host,gui,design.session_close,1);
    sh28_gui_text(host,memory.load_usize(gui.buttons+64),"Tools");
    sh28_gui_text(host,gui.command_label,"OpenC code:");
    design.clear_button=sh28_gui_create(host,"BUTTON","Clear",1342242827,gui.window,219);
    design.copy_button=sh28_gui_create(host,"BUTTON","Copy",1342242827,gui.window,220);
    design.add_button=sh28_gui_create(host,"BUTTON","New file",1342242827,gui.window,221);
    design.project_menu=sh28_gui_create(host,"BUTTON","Project menu",1342242827,gui.window,222);
    design.search=sh28_gui_create(host,"EDIT","",1350631552,gui.window,211);
    design.search_hint=sh28_gui_create(host,"BUTTON","Find (Ctrl+F)",1342177291,gui.window,226);design.search_hint_visible=true;
    sh31_visible(host,design.search,false);
    Sh28Bytes cue=sh28_wide("Find (Ctrl+F)");sh28_os(host,34,design.search,5377,1,sh28_address(cue.data),0,0);sh28_free(cue);
    design.gutter=sh28_gui_create(host,"STATIC","",1342177293,gui.window,213);
    design.details=sh28_gui_create(host,"STATIC","Ln 1, Col 1  |  UTF-8  |  Windows (x64)",1342193676,gui.window,223);
    design.vertical_split=sh28_gui_create(host,"BUTTON","Resize project pane",1342242827,gui.window,224);design.horizontal_split=sh28_gui_create(host,"BUTTON","Resize output pane",1342242827,gui.window,225);
    design.notification=sh28_gui_create(host,"BUTTON","Notifications",1342242827,gui.window,227);design.status_icon=sh28_gui_create(host,"BUTTON","Status",1342242827,gui.window,228);
    usize close_style=sh28_os(host,142,gui.close_tab,4294967280,0,0,0,0);sh28_os(host,140,gui.close_tab,4294967280,(close_style&~cast(usize,15))|cast(usize,11),0,0,0);sh28_gui_text(host,gui.close_tab,"Close tab");
    sh28_gui_text(host,memory.load_usize(gui.buttons+16),"Save");sh28_gui_text(host,memory.load_usize(gui.buttons+80),"Save As...");
    sh31_subclass(host,gui,gui.editor,0);index=0;while index<17 {if index!=3 && index!=4 && index!=14 {sh31_subclass(host,gui,memory.load_usize(gui.buttons+index*8),1);}index=index+1;}
    sh31_subclass(host,gui,gui.close_tab,1);usize control=214;while control<=228 {if control!=223 && control!=224 && control!=225 {sh31_subclass(host,gui,sh28_os(host,188,gui.window,control,0,0,0,0),1);}control=control+1;}

    sh31_subclass(host,gui,gui.tabs,3);
    sh31_subclass(host,gui,gui.browser,5);sh31_subclass(host,gui,gui.terminal,6);
    sh31_subclass(host,gui,design.vertical_split,2);sh31_subclass(host,gui,design.horizontal_split,2);
    sh28_os12(host,72,gui.close_tab,0,0,0,0,0,19,0,0,0,0,0);sh28_os12(host,72,design.search_hint,0,0,0,0,0,19,0,0,0,0,0);
    index=0;while index<4 {usize label=gui.status_window;if index==1 {label=gui.guide;}if index==2 {label=design.details;}if index==3 {label=gui.command_label;}usize style=sh28_os(host,142,label,4294967280,0,0,0,0);sh28_os(host,140,label,4294967280,style|cast(usize,512),0,0,0);index=index+1;}
    index=0;while index<2 {usize flat_control=gui.terminal;if index==1 {flat_control=design.search;}usize style=sh28_os(host,142,flat_control,4294967280,0,0,0,0);sh28_os(host,140,flat_control,4294967280,style&~cast(usize,8388608),0,0,0);usize extended=sh28_os(host,142,flat_control,4294967276,0,0,0,0);sh28_os(host,140,flat_control,4294967276,extended&~cast(usize,512),0,0,0);sh28_os12(host,72,flat_control,0,0,0,0,0,55,0,0,0,0,0);index=index+1;}
    sh28_os(host,34,gui.editor,1091,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);sh28_os(host,34,gui.editor,1228,8,8,0,0);sh28_os(host,34,gui.editor,1106,0,0,0,0);
    if !sh31_scrollbars_init(host,gui) {return false;}sh31_theme_apply(host,workbench,gui);sh31_app_icon(host,gui);

    return true;
}
unsafe void sh31_free(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.design==null {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh34_free(host,gui);sh31_icons_free(host,design);
    if design.scrollbars!=null {memory.free(design.scrollbars);}if design.scroll_thumb!=0 {sh28_os(host,61,design.scroll_thumb,0,0,0,0,0);}
    if design.ui_font!=0 {sh28_os(host,61,design.ui_font,0,0,0,0,0);}if design.bold_font!=0 {sh28_os(host,61,design.bold_font,0,0,0,0,0);}if design.small_font!=0 {sh28_os(host,61,design.small_font,0,0,0,0,0);}
    sh28_os(host,61,design.background,0,0,0,0,0);sh28_os(host,61,design.paper,0,0,0,0,0);sh28_os(host,61,design.edge,0,0,0,0,0);sh28_os(host,61,design.dark,0,0,0,0,0);sh28_os(host,61,design.blue,0,0,0,0,0);
    if design.app_icon!=0 {sh28_os(host,148,design.app_icon,0,0,0,0,0);}
    sh28_free(design.build_hash);
    sh28_close(host,design.reference_process);sh28_free(design.reference_query);
    sh28_free(design.highlighted);sh28_free(design.tree_root);sh28_free(design.settings_path);sh28_terminal_free(design.repl_terminal);sh31_tree_free(host,design);memory.free(gui.design);gui.design=null;
}
