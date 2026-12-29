import system.memory;
import system.text;

bool sh33_console_live(ref Sh28Workbench workbench,ref Sh31Design design) {
    return design.panel==0 && workbench.program.running && !workbench.building && workbench.program.pty!=0;
}
unsafe void sh33_session_close(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh31_panel_select(host,workbench,gui,0);design.session_open=false;gui.width=0;sh31_layout(host,workbench,gui);sh28_os(host,43,gui.editor,0,0,0,0,0);
}
unsafe void sh33_session_reset(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    sh31_panel_select(host,workbench,gui,1);workbench.log_repl=true;
    if workbench.evaluating || workbench.context_retiring {sh28_child_cancel(host,workbench.evaluator);sh28_child_close(host,workbench.evaluator);workbench.evaluating=false;workbench.context_retiring=false;sh28_clear(workbench.session_frame);sh28_status(workbench,"Interactive Session reset");}
    else if workbench.evaluator.running {sh28_workbench_evaluate(host,workbench,":reset");}
    else {sh28_status(workbench,"Interactive Session is empty");}
    sh28_log(workbench,"\r\n[Interactive Session reset; Console and source unchanged]\r\n");workbench.log_repl=false;
}
unsafe void sh33_evaluate_selection(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    sh28_gui_sync_editor(host,workbench,gui);ptr byte range=memory.alloc(8);sh28_os(host,34,gui.editor,1076,0,sh28_address(range),0,0);
    usize first=sh28_gui_byte_at_unit(workbench.document,sh28_read32(range,0));usize last=sh28_gui_byte_at_unit(workbench.document,sh28_read32(range,4));memory.free(range);
    if last<=first {sh28_status(workbench,"Select code to evaluate in Interactive Session");return;}
    sh31_panel_select(host,workbench,gui,1);workbench.log_repl=true;text cell=project_slice(sh28_view(workbench.document.body),first,last-first);
    sh28_log(workbench,"\r\n> ");sh28_log_text(workbench,cell);sh28_log(workbench,"\r\n");sh28_workbench_evaluate(host,workbench,cell);workbench.log_repl=false;
}
unsafe void sh33_tools_command(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui,usize command) {
    if command==7400 {sh31_panel_select(host,workbench,gui,1);}
    if command==7401 {sh33_evaluate_selection(host,workbench,gui);}
    if command==7402 {sh33_session_reset(host,workbench,gui);}
    if command==7403 {sh33_session_close(host,workbench,gui);}
}
unsafe void sh33_tools_menu(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    usize menu=sh28_os(host,156,0,0,0,0,0,0);if menu==0 {return;}ptr byte range=memory.alloc(8);sh28_os(host,34,gui.editor,1076,0,sh28_address(range),0,0);
    bool selected=sh28_read32(range,0)!=sh28_read32(range,4);memory.free(range);
    sh31_menu_item(host,menu,7400,"Interactive Session\tCtrl+R / F6");sh31_editor_menu_item(host,menu,7401,"Evaluate selection in Interactive Session",selected);
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);sh31_editor_menu_item(host,menu,7402,"Reset Interactive Session",design.session_open || workbench.evaluator.running);sh31_editor_menu_item(host,menu,7403,"Close Interactive Session",design.session_open);
    ptr byte bounds=memory.alloc(16);sh28_os(host,154,memory.load_usize(gui.buttons+64),sh28_address(bounds),0,0,0,0);usize command=sh28_os(host,158,menu,258,sh28_read32(bounds,0),sh28_read32(bounds,12),gui.window,0);memory.free(bounds);sh28_os(host,159,menu,0,0,0,0,0);sh33_tools_command(host,workbench,gui,command);
}
