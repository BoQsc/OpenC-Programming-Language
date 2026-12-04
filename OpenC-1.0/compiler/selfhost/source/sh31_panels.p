import system.memory;
import system.text;

unsafe ptr Sh28Terminal sh31_terminal_pointer(ref Sh28Terminal terminal) {return &terminal;}
unsafe void sh31_panel_page(ref Sh28Workbench workbench,ref Sh28Gui gui,bool up) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.panel==0 {sh28_terminal_page(design.output_terminal,up);}else if design.panel==1 {sh28_terminal_page(design.repl_terminal,up);}else {sh28_terminal_page(workbench.terminal,up);}
}
unsafe void sh31_panel_wheel(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize key) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);isize delta=sh31_wheel_delta(key);if delta==0 {return;}
    usize lines=sh31_wheel_setting(host,104);if lines==0 {return;}
    ptr Sh28Terminal terminal=sh31_terminal_pointer(design.output_terminal);if design.panel==1 {terminal=sh31_terminal_pointer(design.repl_terminal);}if design.panel==2 {terminal=sh31_terminal_pointer(workbench.terminal);}
    if lines==4294967295 {lines=(*terminal).rows;if lines>1 {lines=lines-1;}}if lines>100 {lines=100;}
    isize accumulated=design.terminal_wheel+delta*cast(isize,lines);isize rows=accumulated/120;design.terminal_wheel=accumulated%120;if rows==0 {return;}
    usize viewport=(*terminal).viewport;if rows>0 {viewport=viewport+cast(usize,rows);if viewport>(*terminal).history_count {viewport=(*terminal).history_count;}}
    else {usize distance=cast(usize,-rows);if distance>viewport {viewport=0;}else {viewport=viewport-distance;}}
    if viewport!=(*terminal).viewport {(*terminal).viewport=viewport;(*terminal).generation=(*terminal).generation+1;}
}

unsafe bool sh31_capture_log(ref Sh28Workbench workbench,text value,bool plain) {
    if workbench.gui_tabs==null {return false;}ref Sh28Gui gui=*reinterpret(ptr Sh28Gui,workbench.gui_tabs);if gui.design==null {return false;}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ptr Sh28Terminal target=sh31_terminal_pointer(design.output_terminal);if workbench.log_repl {target=sh31_terminal_pointer(design.repl_terminal);}
    if plain {usize at=0;while at<text.byte_length(value) {u8 character=sh28_byte(value,at);if character==10 {sh28_terminal_byte(*target,13);}sh28_terminal_byte(*target,character);at=at+1;}(*target).generation=(*target).generation+1;}
    else {sh28_terminal_feed(*target,value);}return workbench.log_repl;
}
unsafe void sh31_panel_select(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize panel) {
    if gui.design==null {return;}ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if panel>2 {return;}
    usize previous=design.panel;if panel!=previous {
        design.panel=panel;design.terminal_wheel=0;design.panel_generation=~cast(usize,0);if panel==1 || previous==1 {gui.width=0;sh31_layout(host,workbench,gui);}
        usize old_button=design.output_button;if previous==1 {old_button=design.repl_button;}if previous==2 {old_button=design.program_button;}
        usize next_button=design.output_button;if panel==1 {next_button=design.repl_button;}if panel==2 {next_button=design.program_button;}
        sh28_os(host,73,old_button,0,0,0,0,0);sh28_os(host,73,next_button,0,0,0,0,0);
        usize readonly=1;if panel==2 {readonly=0;}sh28_os(host,34,gui.terminal,207,readonly,0,0,0);
    }if panel==1 {sh28_os(host,43,gui.command,0,0,0,0,0);}
}
unsafe void sh31_panel_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design state=*reinterpret(ptr Sh31Design,gui.design);bool running=workbench.program.running && !workbench.building && workbench.program.pty!=0;
    if running && !state.program_running {sh31_panel_select(host,workbench,gui,2);state.return_output=true;}
    if !running && state.program_running && state.return_output && state.panel==2 {sh31_panel_select(host,workbench,gui,0);}
    state.program_running=running;
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ptr Sh28Terminal terminal=sh31_terminal_pointer(design.output_terminal);if design.panel==1 {terminal=sh31_terminal_pointer(design.repl_terminal);}if design.panel==2 {terminal=sh31_terminal_pointer(workbench.terminal);}
    if design.panel_generation!=(*terminal).generation {if design.panel==0 && gui.showing_diagnostics {sh28_gui_show_diagnostics(host,workbench,gui);}else {sh28_gui_terminal_render_grid(host,*terminal,gui);}design.panel_generation=(*terminal).generation;}
}
unsafe void sh31_panel_clear(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    if gui.design!=null {ref Sh31Design state=*reinterpret(ptr Sh31Design,gui.design);if state.panel==0 {gui.showing_diagnostics=false;}}
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);ptr Sh28Terminal terminal=sh31_terminal_pointer(design.output_terminal);if design.panel==1 {terminal=sh31_terminal_pointer(design.repl_terminal);}if design.panel==2 {terminal=sh31_terminal_pointer(workbench.terminal);}
    sh28_terminal_feed(*terminal,"\u{1b}[0m\u{1b}[2J\u{1b}[H");(*terminal).history_count=0;(*terminal).history_head=0;(*terminal).viewport=0;design.panel_generation=~cast(usize,0);sh28_status(workbench,"Selected output cleared");
}
