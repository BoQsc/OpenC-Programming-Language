import system.memory;
import system.text;
unsafe text sh31_tooltip_text(ref Sh28Gui gui,usize control) {
    if !gui.reference && control==107 && gui.design!=null && (*reinterpret(ptr Sh31Design,gui.design)).run_busy {return "Stop the active program, build or evaluator (F8).";}
    if !gui.reference && control==113 && gui.association_enabled {return "Disable OpenC's automatic .p opening registration and restore the previous association when available.";}
    text catalog="100|Create an untitled file tab (Ctrl+N). Use the arrow for blank scripts and starter code.\n101|Open a source file (Ctrl+O). Use the arrow to open a project folder.\n102|Save the current file (Ctrl+S). Use the arrow for Save As (Ctrl+Shift+S).\n103|Undo the last source edit (Ctrl+Z).\n104|Redo a source edit (Ctrl+Y).\n105|Find text in the current source (Ctrl+F or F3). Escape or an outside click dismisses Find without clearing the query.\n106|Save and compile the current source without running it (F7).\n107|Save, compile and run the current source (F5 or Ctrl+Enter in the editor).\n108|Tools: open Interactive Session, evaluate a selection, reset or close the session. F6 or Ctrl+R opens the session.\n109|Stop the active program, build or evaluator (F8).\n110|Save the current source under a different name or location (Ctrl+Shift+S).\n111|Show this source file selected in Explorer (Ctrl+Shift+E). New files are saved under their untitled name first.\n112|Copy the current file's full path (Ctrl+Shift+C). New files are saved under their untitled name first.\n113|Register OpenC as the .p file editor for this Windows user.\n115|Show this file selected in Explorer. New documents are saved under their untitled name first.\n116|Open the full offline reference, practical guide and examples (F1).\n207|Switch source files (Ctrl+Tab or Ctrl+Shift+Tab). Right-click a tab for Show in Explorer and Copy Path.\n208|Close the active file tab (Ctrl+W). Unsaved changes require confirmation.\n211|Type search text, then press Enter. Escape or an outside click dismisses Find without clearing the query.\n214|Project menu: open a folder, refresh files, go to the parent folder or create a file.\n215|Settings: Night mode, editor font, UI density, reset pane sizes and copy build information.\n216|Show Console: compiler messages and program output. Type here only while a program is running.\n217|Show Interactive Session and enter OpenC code (Ctrl+R or F6). Values persist until Reset; program input belongs in Console.\n218|Reset Interactive Session variables and declarations without changing Console or source.\n219|Clear the visible Console or Interactive Session transcript. This does not reset session variables.\n220|Copy the visible Console or Interactive Session transcript to the clipboard.\n221|Create another untitled file tab (Ctrl+N).\n222|Project menu: open a folder, refresh files, go to the parent folder or create a file.\n224|Drag left or right to resize Project. Arrow keys resize when the divider is focused.\n225|Drag up or down to resize the editor/output split. Arrow keys resize when the divider is focused.\n226|Find text in the current source (Ctrl+F or F3). Escape or an outside click dismisses Find without clearing the query.\n227|Show details for the current editor operation.\n228|Show details for the current editor operation.\n229|Close Interactive Session and return to Console. Session variables are retained until Reset.\n230|Scroll the source horizontally. Drag the thumb, click the track or arrows, or use arrow, Page Up/Down, Home and End keys.\n231|Scroll the source vertically. Drag the thumb, click the track or arrows, or use arrow, Page Up/Down, Home and End keys.\n232|Scroll output horizontally. Drag the thumb or use the arrow and page keys.\n233|Scroll output vertically. Drag the thumb or use the arrow and page keys.\n234|Scroll Project horizontally. Drag the thumb or use the arrow and page keys.\n235|Scroll Project vertically. Drag the thumb or use the arrow and page keys.\n";
    if gui.reference {catalog="100|Open the full reference index (F1).\n101|Go back to the previous reference page (Alt+Left).\n102|Go forward in reference history (Alt+Right).\n105|Search the offline reference or open a topic ID (Enter). Ctrl+F or Ctrl+L focuses search.\n107|Open an editable copy of the selected example. Select an example topic first; opening it never runs the code.\n207|Focus the current read-only reference page.\n208|Return to the full reference index (F1).\n214|Focus the topics list. Use arrow keys to browse topics.\n222|Reference options: shared Night mode and reset pane sizes.\n224|Resize topics horizontally. Drag, or focus and use Left/Right.\n225|Resize related links vertically. Drag, or focus and use Up/Down.\n230|Scroll the reference page horizontally.\n231|Scroll the reference page vertically.\n232|Scroll related links horizontally.\n233|Scroll related links vertically.\n234|Scroll topics horizontally.\n235|Scroll topics vertically.\n";}
    usize at=0;while at<text.byte_length(catalog) {usize identity=(cast(usize,sh28_byte(catalog,at))-48)*100+(sh28_byte(catalog,at+1)-48)*10+(sh28_byte(catalog,at+2)-48);usize begin=at+4;at=begin;while at<text.byte_length(catalog) && sh28_byte(catalog,at)!=10 {at=at+1;}if identity==control {return project_slice(catalog,begin,at-begin);}at=at+1;}
    return "";
}
unsafe void sh31_tooltip_info(ref Sh28Gui gui,usize window,ptr byte info,ptr byte caption) {
    sh28_workbench_zero(info,64);sh28_u32(info,0,64);sh28_u32(info,4,17);memory.store_usize(info+8,gui.window);memory.store_usize(info+16,window);memory.store_usize(info+48,sh28_address(caption));
}
unsafe bool sh31_tooltips_init(ref Sh28Host host,ref Sh28Gui gui) {
    sh28_host_bind(host,96,"comctl32.dll","InitCommonControlsEx");sh28_host_bind(host,188,"user32.dll","GetDlgItem");
    ptr byte info=memory.alloc(72);scope memory.free(info);sh28_workbench_zero(info,72);sh28_u32(info,0,8);sh28_u32(info,4,4);
    if sh28_os(host,96,sh28_address(info),0,0,0,0,0)==0 {return false;}
    Sh28Bytes kind=sh28_wide("tooltips_class32");gui.tooltips=sh28_os12(host,30,134217736,sh28_address(kind.data),0,2147483651,0,0,0,0,gui.window,0,0,0);sh28_free(kind);if gui.tooltips==0 {return false;}
    gui.tooltip_texts=memory.alloc(136*size_of(Sh28Bytes));sh28_workbench_zero(gui.tooltip_texts,136*size_of(Sh28Bytes));
    sh28_os(host,34,gui.tooltips,1027,3,500,0,0);sh28_os(host,34,gui.tooltips,1027,1,100,0,0);sh28_os(host,34,gui.tooltips,1027,2,12000,0,0);
    usize control=100;while control<=235 {
        usize window=sh28_os(host,188,gui.window,control,0,0,0,0);text caption=sh31_tooltip_text(gui,control);
        if window!=0 && text.byte_length(caption)>0 {if !sh31_tooltip_set(host,gui,control,caption,true) {return false;}}
        control=control+1;
    }gui.tooltip_flags=~cast(usize,0);sh31_tooltips_tick(host,gui);return true;
}
unsafe bool sh31_tooltip_set(ref Sh28Host host,ref Sh28Gui gui,usize control,text caption,bool adding) {
    if gui.tooltips==0 || gui.tooltip_texts==null {return false;}usize window=sh28_os(host,188,gui.window,control,0,0,0,0);if window==0 {return false;}
    ref Sh28Bytes stored=*reinterpret(ptr Sh28Bytes,gui.tooltip_texts+(control-100)*size_of(Sh28Bytes));Sh28Bytes replacement=sh28_wide(caption);if !replacement.ok {sh28_free(replacement);return false;}
    ptr byte info=memory.alloc(64);sh31_tooltip_info(gui,window,info,replacement.data);usize message=1081;if adding {message=1074;}usize result=sh28_os(host,34,gui.tooltips,message,0,sh28_address(info),0,0);memory.free(info);
    if adding && result==0 {sh28_free(replacement);return false;}if stored.data!=null {sh28_free(stored);}stored=replacement;return true;
}
unsafe void sh31_tooltips_tick(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.tooltips==0 {return;}
    if gui.dpi!=0 && gui.dpi!=gui.tooltip_dpi {gui.tooltip_dpi=gui.dpi;sh28_os(host,34,gui.tooltips,1048,0,480*gui.dpi/96,0,0);}
    if gui.reference {return;}usize flags=0;if gui.design!=null && (*reinterpret(ptr Sh31Design,gui.design)).run_busy {flags=1;}if gui.association_enabled {flags=flags+2;}
    usize changed=flags^gui.tooltip_flags;if (changed&1)!=0 {sh31_tooltip_set(host,gui,107,sh31_tooltip_text(gui,107),false);}if (changed&2)!=0 {sh31_tooltip_set(host,gui,113,sh31_tooltip_text(gui,113),false);}gui.tooltip_flags=flags;
}
unsafe void sh31_tooltips_tab(ref Sh28Host host,ref Sh28Gui gui,usize point) {
    usize mode=0;if sh31_tab_close_hit(host,gui,point)<gui.tab_count {mode=1;}if mode==gui.tooltip_tab_mode {return;}gui.tooltip_tab_mode=mode;
    text caption=sh31_tooltip_text(gui,207);if mode==1 {caption="Close this tab. Unsaved changes require confirmation.";}sh31_tooltip_set(host,gui,207,caption,false);
}
unsafe void sh31_tooltips_free(ref Sh28Host host,ref Sh28Gui gui) {
    if gui.tooltips!=0 {sh28_os(host,41,gui.tooltips,0,0,0,0,0);gui.tooltips=0;}
    if gui.tooltip_texts!=null {usize index=0;while index<136 {ref Sh28Bytes stored=*reinterpret(ptr Sh28Bytes,gui.tooltip_texts+index*size_of(Sh28Bytes));if stored.data!=null {sh28_free(stored);}index=index+1;}memory.free(gui.tooltip_texts);gui.tooltip_texts=null;}
}
unsafe void sh31_tooltips_event(ref Sh28Host host,ref Sh28Gui gui,usize message) {
    if gui.tooltips!=0 && (message==5 || message==16 || (message>=256 && message<=260) || (message>=513 && message<=526) || message==161) {sh28_os(host,34,gui.tooltips,1052,0,0,0,0);}
}

struct Sh31Message {bool handled;usize value;}
unsafe usize sh31_tab_close_hit(ref Sh28Host host,ref Sh28Gui gui,usize point) {
    usize index=sh31_tab_hit(host,gui,point);if index>=gui.tab_count {return index;}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ptr byte rectangle=memory.alloc(16);scope memory.free(rectangle);sh28_workbench_zero(rectangle,16);sh28_os(host,34,gui.tabs,4874,index,sh28_address(rectangle),0,0);
    usize right=sh28_read32(rectangle,8);usize close=sh31_close_width(design)*gui.dpi/96;if right>=close && (point&65535)>=right-close {return index;}return ~cast(usize,0);
}
unsafe Sh31Message sh31_message(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize window,usize message,usize first,usize second) {
    if gui.reference && gui.design!=null {return sh32_message(host,workbench,gui,window,message,first,second);}
    if gui.design==null {return Sh31Message{handled=false,value=0};}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);
    if window==gui.window && message==32797 {sh34_theme_receive(host,workbench,gui,first);return Sh31Message{handled=true,value=0};}
    if window!=gui.window {
        usize control=sh28_os(host,172,window,0,0,0,0,0);usize original=design.button_proc;
        bool surface=window==gui.editor || window==gui.terminal || window==gui.browser;
        usize redraw_bit=1;if window==gui.terminal {redraw_bit=2;}if window==gui.browser {redraw_bit=4;}if surface && message==11 && first==0 && (sh28_os(host,142,window,4294967280,0,0,0,0)&268435456)!=0 {design.redraw_mask=design.redraw_mask|redraw_bit;}
        if surface && design.night && !design.arranging && !design.theme_changing && design.paint_depth==0 && !gui.geometry_pending && (message==15 || message==133 || message==791 || message==792) {sh31_scrollbars_tick(host,gui);}
        if control>=230 && control<=235 {return sh31_scroll_message(host,workbench,gui,control-230,message,first,second);}
        if message==20 && window==gui.tabs && design.night {sh28_os(host,39,window,sh28_address(host.scratch),0,0,0,0);sh28_os(host,129,first,sh28_address(host.scratch),design.background,0,0,0);return Sh31Message{handled=true,value=1};}
        if message==20 && !surface && window!=gui.tabs {return Sh31Message{handled=true,value=1};}
        if window==gui.editor {
            original=design.editor_proc;
            if message==123 {sh31_editor_menu(host,workbench,gui,second);return Sh31Message{handled=true,value=0};}
            if message==517 {sh31_editor_menu(host,workbench,gui,sh31_context_point(host,gui.editor,second));return Sh31Message{handled=true,value=0};}
            if message==277 || message==276 || message==522 || message==526 || message==161 {design.scroll_due=sh28_os(host,27,0,0,0,0,0,0)+150;}
            if (message==522 || message==526) && (first&12)==0 && sh31_editor_wheel(host,gui,message,first) {return Sh31Message{handled=true,value=0};}
            if message==770 {sh31_paste(host,workbench,gui);return Sh31Message{handled=true,value=0};}
            if message==772 {sh28_gui_action(host,workbench,gui,3);return Sh31Message{handled=true,value=0};}
        }else if window==gui.browser {original=design.tree_proc;}
        else if window==gui.terminal {original=design.terminal_proc;}
        else if window==gui.tabs {
            original=design.tab_proc;
            if design.night && (message==15 || message==791 || message==792) {sh31_tabs_paint(host,workbench,gui,message,first);return Sh31Message{handled=true,value=0};}
            if message==512 {sh31_tooltips_tab(host,gui,second);}
            if message==516 {return Sh31Message{handled=true,value=0};}
            if message==517 {usize index=sh31_tab_hit(host,gui,second);sh31_tab_menu(host,workbench,gui,index,sh31_context_point(host,gui.tabs,second));return Sh31Message{handled=true,value=0};}
            if message==123 {sh31_tab_menu(host,workbench,gui,gui.tab_active,second);return Sh31Message{handled=true,value=0};}
            if message==513 || message==515 {
                usize index=sh31_tab_close_hit(host,gui,second);
                if index<gui.tab_count {design.close_pressed_serial=(*sh28_gui_tab_at(gui,index)).serial;sh28_os(host,151,gui.tabs,0,0,0,0,0);return Sh31Message{handled=true,value=0};}
            }
            if message==514 && design.close_pressed_serial!=0 {
                usize serial=design.close_pressed_serial;design.close_pressed_serial=0;usize index=sh31_tab_close_hit(host,gui,second);
                bool captured=sh28_os(host,192,0,0,0,0,0,0)==gui.tabs;
                if captured {sh28_os(host,152,0,0,0,0,0,0);}
                if captured && index<gui.tab_count && (*sh28_gui_tab_at(gui,index)).serial==serial {design.pending_close=index;}
                return Sh31Message{handled=true,value=0};
            }
            if message==533 {design.close_pressed_serial=0;}
            if message==31 && design.close_pressed_serial!=0 {
                design.close_pressed_serial=0;if sh28_os(host,192,0,0,0,0,0,0)==gui.tabs {sh28_os(host,152,0,0,0,0,0,0);}return Sh31Message{handled=true,value=0};
            }
        }else if control==224 || control==225 {
            original=design.static_proc;
            if message==32 {sh31_split_cursor(host,control-223);return Sh31Message{handled=true,value=1};}
            if message==513 {design.dragging=control-223;design.drag_offset=second&65535;sh28_os(host,151,gui.window,0,0,0,0,0);sh31_split_cursor(host,design.dragging);return Sh31Message{handled=true,value=0};}
        }else if control==208 && (message==517 || message==123) {
            usize point=second;if message==517 {point=sh31_context_point(host,window,second);}sh31_tab_menu(host,workbench,gui,gui.tab_active,point);return Sh31Message{handled=true,value=0};
        }else if message==513 && (control==100 || control==101 || control==102) {
            sh28_os(host,39,window,sh28_address(host.scratch),0,0,0,0);usize width=sh28_read32(host.scratch,8);
            if width>20*gui.dpi/96 && (second&65535)>width-20*gui.dpi/96 {sh31_popup(host,workbench,gui,window,control);return Sh31Message{handled=true,value=0};}
        }
        usize result=sh28_os(host,171,original,window,message,first,second,0);
        if window==gui.editor && message==515 {sh31_select_identifier(host,gui,second);}
        if surface && message==11 && first!=0 {design.redraw_mask=design.redraw_mask&~redraw_bit;}
        if window==gui.editor && (message==12 || message==48) {sh31_editor_base(host,gui);}
        if surface && message==794 {if window==gui.editor {sh28_os(host,34,window,1091,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);sh31_editor_base(host,gui);}if window==gui.terminal {sh28_os(host,34,window,1091,0,sh28_rgb_windows(sh28_default_bg()),0,0);}if window==gui.browser {sh28_os(host,34,window,4381,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);sh28_os(host,34,window,4382,0,sh28_rgb_windows(sh31_tone(design,1515561)),0,0);}}
        if surface && !design.arranging && !design.theme_changing && design.paint_depth==0 && !gui.geometry_pending && (message==5 || message==71 || message==126 || message==11 || message==12 || message==48 || message==182 || message==1246 || message==276 || message==277 || message==522 || message==526 || message==794) {sh31_scrollbars_tick(host,gui);}
        if window==gui.editor && (message==277 || message==276 || message==522 || message==526 || message==256 || message==258) {sh28_os(host,73,design.gutter,0,0,0,0,0);}
        return Sh31Message{handled=true,value=result};
    }
    if message==43 {bool drawn=sh31_draw_item(host,workbench,gui,second);return Sh31Message{handled=drawn,value=1};}
    if message==5 {design.size_state=first;if first!=1 {sh31_layout(host,workbench,gui);}return Sh31Message{handled=true,value=0};}
    if (message==24 && first!=0 && !gui.startup_presented) || message==794 || message==798 || message==26 {sh31_frame_theme(host,gui);sh31_scrollbars_tick(host,gui);}
    if message==20 {
        sh28_os(host,39,gui.window,sh28_address(host.scratch),0,0,0,0);sh28_os(host,129,first,sh28_address(host.scratch),design.background,0,0,0);sh31_chrome(host,gui,first);return Sh31Message{handled=true,value=1};
    }
    if message>=306 && message<=312 {
        usize brush=design.background;usize color=sh31_tone(design,16185339);if second==gui.editor || second==gui.browser || second==design.search || second==gui.command {brush=design.paper;color=sh31_tone(design,16777215);}
        usize foreground=sh31_tone(design,1515561);if second==gui.terminal {brush=design.dark;color=sh28_default_bg();foreground=sh28_default_fg();}
        sh28_os(host,130,first,sh28_rgb_windows(foreground),0,0,0,0);sh28_os(host,131,first,sh28_rgb_windows(color),0,0,0,0);return Sh31Message{handled=true,value=brush};
    }
    if message==273 && (first>>16)==0 && (first&65535)>=214 && (first&65535)<=229 {bool acted=sh31_action(host,workbench,gui,first&65535);return Sh31Message{handled=acted,value=0};}
    if message==273 && (first>>16)==512 && (first&65535)==211 {sh31_find_close(host,gui);return Sh31Message{handled=true,value=0};}
    if message==273 && (first>>16)==0 && (first&65535)>=7001 && (first&65535)<=7011 {sh31_editor_command(host,workbench,gui,first&65535);return Sh31Message{handled=true,value=0};}
    if message==273 && (first>>16)==0 && (first&65535)>=7400 && (first&65535)<=7403 {sh33_tools_command(host,workbench,gui,first&65535);return Sh31Message{handled=true,value=0};}
    if message==273 && (first>>16)==0 && (first&65535)==107 {usize action=7;if sh31_busy(workbench) {action=9;}sh28_gui_action(host,workbench,gui,action);return Sh31Message{handled=true,value=0};}
    if message==273 && (first>>16)==0 && (first&65535)>=7201 && (first&65535)<=7202 {design.tab_file_action=(first&65535)-7200;return Sh31Message{handled=true,value=0};}
    if message==32 && design.dragging!=0 {sh31_split_cursor(host,design.dragging);return Sh31Message{handled=true,value=1};}
    if message==78 && second!=0 {
        ptr byte notice=sh28_pointer(second);usize source=memory.load_usize(notice);usize code=sh28_read32(notice,16);
        if source==gui.browser && design.night && code==4294967284 {usize stage=sh28_read32(notice,24);if stage==1 {return Sh31Message{handled=true,value=32};}if stage==65537 {usize state=sh28_read32(notice,64);usize background=1382690;if (state&1)!=0 || memory.load_usize(notice+56)==sh28_os(host,34,gui.browser,4362,9,0,0,0) {background=2909800;}sh28_u32(notice,80,sh28_rgb_windows(14936304));sh28_u32(notice,84,sh28_rgb_windows(background));sh28_u32(notice,64,state&~cast(usize,17));return Sh31Message{handled=true,value=2};}}
        if source==gui.browser && (code==4294966845 || code==4294966842) {design.pending_tree=memory.load_usize(notice+136);design.tree_action=sh28_read32(notice,24);return Sh31Message{handled=true,value=0};}
    }
    if message==512 && design.dragging!=0 {
        if design.dragging==1 {usize side=second&65535;if side>=32768 {side=0;}side=side+8*gui.dpi/96;if side>=design.drag_offset {side=side-design.drag_offset;}else {side=0;}usize minimum=150*gui.dpi/96;usize maximum=600*gui.dpi/96;if maximum>gui.width/2 {maximum=gui.width/2;}if side<minimum {side=minimum;}if side>maximum {side=maximum;}design.sidebar=side*96/gui.dpi;}
        else {usize vertical=(second>>16)&65535;usize top=sh31_source_top(design,gui.dpi);usize available=gui.height-top-sh31_density_value(design,22,26)*gui.dpi/96;usize ratio=20;if vertical>top {ratio=(vertical-top)*100/available;}if ratio<20 {ratio=20;}if ratio>85 {ratio=85;}design.editor_ratio=ratio;}
        gui.width=0;sh31_layout(host,workbench,gui);return Sh31Message{handled=true,value=0};
    }
    if message==514 && design.dragging!=0 {design.dragging=0;sh28_os(host,152,0,0,0,0,0,0);sh31_settings_save(host,design);return Sh31Message{handled=true,value=0};}
    if (message==533 || message==31) && design.dragging!=0 {design.dragging=0;sh31_settings_save(host,design);if sh28_os(host,192,0,0,0,0,0,0)==gui.window {sh28_os(host,152,0,0,0,0,0,0);}return Sh31Message{handled=true,value=0};}
    if message==36 && second!=0 {
        ptr byte limits=sh28_pointer(second);usize dpi=gui.dpi;if dpi==0 {dpi=96;}usize width=640*dpi/96;usize height=480*dpi/96;usize screen_width=sh28_os(host,177,0,0,0,0,0,0);usize screen_height=sh28_os(host,177,1,0,0,0,0,0);
        if screen_width>64 && width>screen_width-32 {width=screen_width-32;}if screen_height>120 && height>screen_height-80 {height=screen_height-80;}sh28_u32(limits,24,width);sh28_u32(limits,28,height);return Sh31Message{handled=true,value=0};
    }
    return Sh31Message{handled=false,value=0};
}
