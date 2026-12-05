"""Build real Win32/TUI hosts and exercise owned pipes/ConPTY/cancellation.

Requires the SH28 platform Stage2+ compiler. The harness excludes compiler and
embedded templates; it is not the shipped binary or a substitute size gate.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import subprocess
import shutil
import sys
from datetime import datetime, timezone
from verify_sh28_workbench import ROOT, SOURCE, run

FIXTURE = r'''import system.io;
import system.process;
import system.text;
import system.memory;
import system.file;
// Minimal buffer support for the platform's plain read_line helper only.
struct DBuffer { ptr byte data; usize length; usize capacity; bool ok; }
unsafe DBuffer d_buffer_create(usize capacity) { return DBuffer{data=memory.alloc(capacity), length=0, capacity=capacity, ok=true}; }
unsafe void d_buffer_destroy(ref DBuffer b) { memory.free(b.data); }
unsafe void d_put_byte(ref DBuffer b, u8 v) { if b.length < b.capacity { *(b.data+b.length)=cast(byte,v); b.length=b.length+1; } else { b.ok=false; } }
unsafe void d_put(ref DBuffer buffer,text value) {usize index=0;while index<text.byte_length(value) {d_put_byte(buffer,text.byte_at_unchecked(value,index));index=index+1;}}
unsafe text d_buffer_text(ref DBuffer b) { return text.from_utf8(b.data,b.length); }
text cli_version() { return "component-test"; }
unsafe bool module_cache_compiler_file_hash(text path,ref DBuffer output) { return false; }
u8 byte_at_or_zero(text value, usize at) {if at>=text.byte_length(value) {return 0;}return text.byte_at_unchecked(value,at);}
unsafe usize read_usize(ptr byte p,usize offset) { return memory.load_usize(p+offset); }
unsafe void write_usize(ptr byte p,usize offset,usize value) { memory.store_usize(p+offset,value); }
// Reuse the product JSON parser and module sorter, with their packed ABI.
struct PackedBuffer {usize length;usize capacity;}
usize record_stride() {return 40;}
unsafe usize read_record_field(ptr byte data,usize record,usize field) {return memory.load_usize(data+record*40+field*8);}
unsafe void write_record_field(ptr byte data,usize record,usize field,usize value) {memory.store_usize(data+record*40+field*8,value);}
bool starts_with_ascii(text source,usize start,text expected) {
    usize n=text.byte_length(expected);if start>text.byte_length(source) || n>text.byte_length(source)-start {return false;}
    usize i=0;while i<n {if byte_at_or_zero(source,start+i)!=byte_at_or_zero(expected,i) {return false;}i=i+1;}return true;
}
bool span_equals_ascii(text source,usize start,usize length,text expected) {return length==text.byte_length(expected) && starts_with_ascii(source,start,expected);}
bool is_hex_digit(u8 value) {return (value>=48 && value<=57) || (value>=65 && value<=70) || (value>=97 && value<=102);}
unsafe status sh28_content_read(text name,out text source) {text result="i32 embedded=1;\n";if name!="@openc/test.p" {return status{code=1};}source=result;return status{code=0};}
// This isolated host harness deliberately has no embedded-template provider.
unsafe i32 sh28_template_create(text destination,text kind) { return 1; }
// It also has no compiler parser. Run-mode classification is exercised by
// verify_sh28_easy_run.py against the actual shipping compiler, not this host.
unsafe bool sh28_source_has_entry(text source) { return true; }
// This isolated host fixture never changes Windows associations or opens
// Explorer. verify_sh28_windows_integration.py exercises the real helpers
// through the complete shipping binary, including registry cleanup.
unsafe bool sh28_shell_reveal(text path) { return false; }
unsafe bool sh28_shell_view_select(text path) { return false; }
unsafe bool sh28_shell_register(text executable) { return false; }
unsafe bool sh28_shell_enable(text executable) { return false; }
unsafe bool sh28_shell_is_default(text executable) { return false; }
unsafe bool sh28_shell_is_enabled() { return false; }
unsafe bool sh28_shell_disable(text executable) { return false; }
unsafe bool sh28_shell_defaults() { return false; }
// The component host also excludes the SH-29 reference provider. Reference
// navigation, export, F1 and copied-alone behavior are qualified against the
// complete compiler by verify_sh29_reference.py / verify_sh29_gui.py.
unsafe void sh29_terminal(ref Sh28Workbench w,text query,bool search) { }
unsafe bool sh29_launch(ref Sh28Host h,text verb,text argument) { return false; }
unsafe bool sh29_open_example(ref Sh28Host h,text id,bool print_location) { return false; }
unsafe void sh29_gui_action(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,usize action) { }
unsafe bool sh29_gui_key(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,usize target,usize message,usize key) { return false; }
unsafe void sh32_theme(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) { }
unsafe void sh32_layout(ref Sh28Host host,ref Sh28Gui gui) { }
unsafe void sh32_chrome(ref Sh28Host host,ref Sh28Gui gui,usize dc) { }
unsafe bool sh32_reference_open(ref Sh28Host h,ref Sh28Gui g,text query) {return false;}
unsafe void sh32_reference_tick(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g) { }
unsafe Sh31Message sh32_message(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Gui g,usize window,usize message,usize first,usize second) {return Sh31Message{handled=false,value=0};}
unsafe void sh29_tui_render(ref Sh28Host h,ref Sh28Workbench w,ref Sh28Tui t) { }
unsafe usize sh29_line_count(text value) { return 0; }
unsafe text sh29_line(text value,usize number) { return ""; }
unsafe text sh29_field(text value,usize number) { return ""; }
unsafe usize sh29_topic(text name) { return 4096; }
unsafe text sh29_link_on_line(text line) { return ""; }
unsafe i32 sh28_test_repl_codepage(text executable) {
    Sh28Host h=sh28_host();usize input_cp=sh28_os(h,55,0,0,0,0,0,0);usize output_cp=sh28_os(h,56,0,0,0,0,0,0);
    // This wrapper runs in its own verifier-created ConPTY. Use legacy code
    // pages so Unicode success cannot depend on an already-UTF-8 console.
    sh28_host_bind(h,88,"kernel32.dll","SetConsoleCP");sh28_host_bind(h,89,"kernel32.dll","SetConsoleOutputCP");
    sh28_os(h,88,437,0,0,0,0,0);sh28_os(h,89,850,0,0,0,0,0);
    if sh28_os(h,55,0,0,0,0,0,0)!=437 || sh28_os(h,56,0,0,0,0,0,0)!=850 {sh28_host_free(h);return 42;}
    Sh28Bytes command=sh28_bytes(32768);sh28_quote(command,executable);sh28_put(command," repl");Sh28Bytes wide=sh28_wide(sh28_view(command));sh28_free(command);
    ptr byte setup=memory.alloc(160);sh28_workbench_zero(setup,160);sh28_u32(setup,0,104);sh28_u32(setup,60,256);
    memory.store_usize(setup+80,sh28_os(h,1,4294967286,0,0,0,0,0));memory.store_usize(setup+88,sh28_os(h,1,4294967285,0,0,0,0,0));memory.store_usize(setup+96,sh28_os(h,1,4294967284,0,0,0,0,0));
    usize made=sh28_os12(h,13,0,sh28_address(wide.data),0,0,1,0,0,0,sh28_address(setup),sh28_address(setup+112),0,0);sh28_free(wide);
    if made==0 {memory.free(setup);sh28_host_free(h);return 40;}
    usize child=memory.load_usize(setup+112);sh28_close(h,memory.load_usize(setup+120));sh28_os(h,81,child,4294967295,0,0,0,0);
    sh28_os(h,25,child,sh28_address(setup+144),0,0,0,0);usize code=sh28_read32(setup,144);sh28_close(h,child);memory.free(setup);
    bool same=437==sh28_os(h,55,0,0,0,0,0,0) && 850==sh28_os(h,56,0,0,0,0,0,0);
    sh28_os(h,88,input_cp,0,0,0,0,0);sh28_os(h,89,output_cp,0,0,0,0,0);
    sh28_host_free(h);if !same {io.print("\r\nCP_CHANGED\r\n");return 41;}io.print("\r\nCP_UNCHANGED input=437 output=850\r\n");return cast(i32,code);
}
unsafe bool sh28_test_text_chunks() {
    Sh28Bytes input=sh28_bytes(256);Sh28Bytes expected=sh28_bytes(256);bool passed=true;
    sh28_put(input,"\r\r\r\r\r\r\r\r");sh36_normalize_edit(input);if input.length!=0 {passed=false;}
    usize padding=0;while padding<40 {sh28_clear(input);sh28_clear(expected);usize index=0;while index<padding {sh28_put(input,"x");sh28_put(expected,"x");index=index+1;}sh28_put(input,"a\r\né🙂\r\nend\r");sh28_put(expected,"a\né🙂\nend");sh36_normalize_edit(input);if !text.equal(sh28_view(input),sh28_view(expected)) {passed=false;}
        if sh36_matching_prefix(input.data,expected.data,input.length)!=input.length || sh36_matching_suffix(input.data,input.length,expected.data,expected.length,input.length)!=input.length {passed=false;}*(expected.data+padding)=cast(byte,98);if sh36_matching_prefix(input.data,expected.data,input.length)!=padding || sh36_matching_suffix(input.data,input.length,expected.data,expected.length,input.length)!=input.length-padding-1 {passed=false;}padding=padding+1;
    }if sh36_matching_prefix(input.data,expected.data,0)!=0 || sh36_matching_suffix(input.data,0,expected.data,0,0)!=0 {passed=false;}sh28_free(input);sh28_free(expected);return passed;
}
unsafe i32 main() {
    if !sh28_test_text_chunks() {return 90;}
    text role = ""; if process.argument_count()>0 { role=process.argument(0); }
    bool require_async = role=="--async-probe";
    if role=="--repl-codepage-probe" && process.argument_count()==2 {return sh28_test_repl_codepage(process.argument(1));}
    if role=="gui" { return sh28_gui_command(); }
    if role=="tui" { return sh28_tui_command(); }
    if role=="--echo-worker" {
        text line; status got=sh28_platform_read_line(out line);
        if !got.ok { return 8; } io.println(line); sh28_platform_release_text(line); return 0;
    }
    if role=="--interactive-worker" {
        io.print("\u{1b}[31mready>\u{1b}[0m");
        // Use the documented Unicode console API, as a native Windows app
        // does; no compiler-private byte-read behavior is used as an oracle.
        Sh28Host input_host=sh28_host();Sh28Bytes line=sh28_bytes(16384);ptr byte wide_input=memory.alloc(8192);
        usize input_handle=sh28_os(input_host,1,4294967286,0,0,0,0,0);
        if sh28_os(input_host,83,input_handle,sh28_address(wide_input),4096,sh28_address(input_host.scratch),0,0)==0 { return 9; }
        sh28_from_wide(line,wide_input,sh28_read32(input_host.scratch,0));memory.free(wide_input);
        io.print("ECHO:");io.print(sh28_view(line));sh28_free(line);sh28_host_free(input_host);return 0;
    }
    if role=="--busy-worker" { while true {} }
    if role=="--exit259" { return 259; }
    if role=="--spam-worker" { while true { io.print("bounded output flood\r\n"); } }
    Sh28Host h=sh28_host(); Sh28Child child=sh28_child(); Sh28Bytes command=sh28_bytes(32768);
    sh28_quote(command,process.executable_path()); sh28_put(command," --echo-worker");
    if !sh28_child_start(h,child,sh28_view(command),false,80,24) { return 10; }
    sh28_child_input(child,"pipe 世界\n"); sh28_child_eof(h,child);
    Sh28Bytes captured=sh28_bytes(65536); usize start=sh28_os(h,27,0,0,0,0,0,0);
    while child.running && sh28_os(h,27,0,0,0,0,0,0)-start<5000 {
        sh28_child_tick(h,child); sh28_put(captured,sh28_view(child.read)); sh28_os(h,9,2,0,0,0,0,0);
    }
    sh28_child_tick(h,child); sh28_put(captured,sh28_view(child.read));
    if child.running || child.exit_code!=0 || !sh28_prefix(sh28_view(captured),"pipe 世界") { io.error(sh28_view(captured)); return 11; }
    io.println("pipe probe passed");
    sh28_clear(command); sh28_quote(command,process.executable_path()); sh28_put(command," --interactive-worker");
    if !sh28_child_start(h,child,sh28_view(command),true,80,24) { return 12; }
    if require_async && child.control_thread==0 { return 20; }
    usize resize_start=sh28_os(h,27,0,0,0,0,0,0);
    sh28_child_resize(h,child,90,25);
    if require_async && sh28_os(h,27,0,0,0,0,0,0)-resize_start>50 { return 21; }
    io.println("ConPTY started");
    sh28_child_input(child,"terminal 世界\r"); Sh28Terminal grid=sh28_terminal(80,24);
    start=sh28_os(h,27,0,0,0,0,0,0);
    while child.running && sh28_os(h,27,0,0,0,0,0,0)-start<5000 {
        sh28_child_tick(h,child); sh28_terminal_feed(grid,sh28_view(child.read)); sh28_os(h,9,2,0,0,0,0,0);
    }
    sh28_child_tick(h,child); sh28_terminal_feed(grid,sh28_view(child.read)); sh28_terminal_text(grid,captured);
    if child.running || child.exit_code!=0 {
        io.error(sh28_view(captured)); sh28_clear(captured); sh28_put(captured,"\nexit="); sh28_number(captured,child.exit_code);
        sh28_put(captured," input_at="); sh28_number(captured,child.input_at); sh28_put(captured," pending="); sh28_number(captured,child.pending.length);
        sh28_put(captured," running="); if child.running { sh28_put(captured,"true"); } io.error(sh28_view(captured)); return 13;
    }
    bool found=false; usize row=0; while row<24 {
        usize col=0; while col+19<80 {
            if memory.load_usize(sh28_cell(grid,col,row))==69 && memory.load_usize(sh28_cell(grid,col+4,row))==58 &&
                memory.load_usize(sh28_cell(grid,col+14,row))==19990 { found=true; } col=col+1;
        } row=row+1;
    }
    if !found { io.error(sh28_view(captured)); return 14; }
    io.println("ConPTY input/output passed");
    sh28_child_resize(h,child,100,30);
    sh28_clear(command); sh28_quote(command,process.executable_path()); sh28_put(command," --busy-worker");
    if !sh28_child_start(h,child,sh28_view(command),false,80,24) { return 15; }
    Sh28Bytes queued=sh28_bytes(262144);while queued.length<queued.capacity {sh28_octet(queued,97);}
    if !sh28_child_input(child,sh28_view(queued)) || sh28_child_input(child,"overflow") {return 22;}
    usize ticks=0;while ticks<32 {
        usize tick_start=sh28_os(h,27,0,0,0,0,0,0);sh28_child_tick(h,child);
        if sh28_os(h,27,0,0,0,0,0,0)-tick_start>50 {return 23;}ticks=ticks+1;
    }
    if child.input_at>=child.pending.length {return 24;}sh28_free(queued);
    start=sh28_os(h,27,0,0,0,0,0,0); sh28_child_cancel(h,child);
    while child.running && sh28_os(h,27,0,0,0,0,0,0)-start<1000 { sh28_child_tick(h,child); sh28_os(h,9,2,0,0,0,0,0); }
    if child.running || child.exit_code!=130 { return 16; }
    sh28_clear(command);sh28_quote(command,process.executable_path());sh28_put(command," --spam-worker");
    if !sh28_child_start(h,child,sh28_view(command),true,100,30) {return 25;}
    start=sh28_os(h,27,0,0,0,0,0,0);usize total_output=0;
    while sh28_os(h,27,0,0,0,0,0,0)-start<150 {
        sh28_child_tick(h,child);total_output=total_output+child.read.length;sh28_terminal_feed(grid,sh28_view(child.read));sh28_os(h,9,2,0,0,0,0,0);
    }
    usize control_start=sh28_os(h,27,0,0,0,0,0,0);sh28_child_resize(h,child,120,40);
    if require_async && sh28_os(h,27,0,0,0,0,0,0)-control_start>50 {return 26;}
    sh28_child_cancel(h,child);start=sh28_os(h,27,0,0,0,0,0,0);
    while child.running && sh28_os(h,27,0,0,0,0,0,0)-start<1000 {sh28_child_tick(h,child);sh28_terminal_feed(grid,sh28_view(child.read));sh28_os(h,9,2,0,0,0,0,0);}
    if child.running || total_output==0 || grid.history_count>512 {return 27;}
    sh28_clear(command);sh28_quote(command,process.executable_path());sh28_put(command," --exit259");
    if !sh28_child_start(h,child,sh28_view(command),false,80,24) {return 28;}
    start=sh28_os(h,27,0,0,0,0,0,0);while child.running && sh28_os(h,27,0,0,0,0,0,0)-start<1000 {sh28_child_tick(h,child);sh28_os(h,9,2,0,0,0,0,0);}
    if child.running || child.exit_code!=259 {return 29;}
    Sh28Workbench model=sh28_workbench();
    Sh28Bytes model_path=sh28_absolute_path(h,"unit-source.p");sh28_document_load(model.document,sh28_view(model_path),"i32 main() {\n    return true;\n}\n");
    file.write_text(sh28_view(model_path),"i32 main() {\n    return true;\n}\n");
    sh28_diagnostic_snapshot(h,model);sh28_free(model_path);model.diagnostic_build=true;
    sh28_diagnostics_append(model,"ACCEPTANCE_DETAIL functions return_type 0 18 12\n");
    sh28_diagnostic_next(h,model);if model.document.cursor!=18 || model.document.anchor!=30 { return 17; }
    sh28_set(model.diagnostic_manifest,"some-project.json");model.diagnostic_at=0;model.document.cursor=3;model.document.anchor=3;
    sh28_diagnostic_next(h,model);if model.document.cursor!=3 || !sh28_prefix(sh28_view(model.notice),"Project manifest changed") {return 30;}
    Sh28Bytes named_source=sh28_absolute_path(h,"other-diagnostic-source-世界 with space.p");
    if !sh28_diagnostic_read(h,sh28_view(model.diagnostic_source),captured) {return 35;}
    sh28_clear(model.diagnostic_manifest);sh28_document_load(model.document,"short-decoy.p","tiny\n");model.diagnostic_at=0;
    sh28_diagnostic_next(h,model);
    if model.document.cursor!=18 || model.document.anchor!=30 || !text.equal(sh28_view(model.document.path),sh28_view(model.diagnostic_source)) {io.error(sh28_view(model.notice));return 36;}
    sh28_document_load(model.document,"shorter-decoy.p","tiny\n");
    sh28_diagnostic_next(h,model);
    if model.document.cursor!=18 || model.document.anchor!=30 {io.error(sh28_view(model.notice));return 37;}
    model.diagnostic_build=false;
    status source_written=file.write_text(sh28_view(named_source),"first\nsecond\n");if !source_written.ok {return 31;}
    sh28_clear(model.diagnostic_manifest);sh28_clear(model.diagnostics);sh28_put(model.diagnostics,"\"");sh28_put(model.diagnostics,sh28_view(named_source));sh28_put(model.diagnostics,"\":2:3: diagnostic\n");model.diagnostic_at=0;
    sh28_diagnostic_next(h,model);if model.document.cursor!=8 || !text.equal(sh28_view(model.document.path),sh28_view(named_source)) {return 32;}
    Sh28Bytes project_path=sh28_absolute_path(h,"openc.project.json");sh28_set(model.diagnostic_manifest,sh28_view(project_path));sh28_free(project_path);
    sh28_clear(model.diagnostics);sh28_put(model.diagnostics,"other-diagnostic-source-世界 with space.p(2,3): diagnostic\n");model.diagnostic_at=0;
    sh28_document_load(model.document,"relative-decoy.p","tiny\n");sh28_diagnostic_next(h,model);
    if model.document.cursor!=8 || !text.equal(sh28_view(model.document.path),sh28_view(named_source)) {return 39;}
    sh28_insert(model.document,"dirty");usize dirty_cursor=model.document.cursor;sh28_diagnostic_next(h,model);
    if model.document.cursor!=dirty_cursor || !sh28_prefix(sh28_view(model.notice),"Rebuild after editing") {return 43;}
    sh28_undo(model.document,false);sh28_goto(model.document,2,3);sh28_clear(model.diagnostic_manifest);
    sh28_clear(model.diagnostics);sh28_put(model.diagnostics,"nonexistent-source.p:1:1: diagnostic\n");model.diagnostic_at=0;
    sh28_diagnostic_next(h,model);if model.document.cursor!=8 {return 33;}sh28_free(named_source);
    sh28_clear(model.diagnostics);sh28_log_text(model,"first\nsecond\n");if memory.load_usize(sh28_cell(model.terminal,0,1))!=115 {return 34;}
    Sh28Bytes frame=sh28_bytes(64);sh28_put(frame,"SH28");sh28_u32(frame.data,4,1);sh28_u32(frame.data,8,6);sh28_u32(frame.data,12,4);frame.length=16;sh28_put(frame,"oops");
    model.diagnostic_build=true;usize old_diagnostics=model.diagnostics.length;
    sh28_u32(frame.data,12,0);frame.length=16;sh28_workbench_session_feed(model,sh28_view(frame));
    if !model.diagnostic_build || model.diagnostics.length!=old_diagnostics {return 38;}
    sh28_u32(frame.data,12,4);frame.length=20;
    model.evaluating=true;sh28_workbench_session_feed(model,text.from_utf8(frame.data,7));sh28_workbench_session_feed(model,text.from_utf8(frame.data+7,13));
    if !model.evaluating || model.diagnostics.length!=4 || model.diagnostic_build { return 18; }
    sh28_u32(frame.data,8,5);sh28_u32(frame.data,16,0);frame.length=20;sh28_workbench_session_feed(model,sh28_view(frame));
    if model.evaluating { return 19; }
    model.context_retiring=true;model.diagnostic_build=true;sh28_status(model,"Compiler diagnostic selected");
    usize retained=model.diagnostics.length;
    sh28_u32(frame.data,8,6);sh28_u32(frame.data,12,4);sh28_put(model.query,"oops");sh28_workbench_copy(frame.data+16,model.query.data,4);frame.length=20;
    sh28_workbench_session_feed(model,sh28_view(frame));
    sh28_u32(frame.data,8,5);sh28_u32(frame.data,16,0);sh28_workbench_session_feed(model,sh28_view(frame));
    if !model.diagnostic_build || model.diagnostics.length!=retained || !sh28_prefix(sh28_view(model.notice),"Compiler diagnostic selected") {return 51;}
    model.context_retiring=false;sh28_free(frame);
    Sh28Bytes map_manifest=sh28_absolute_path(h,"map-project.json");Sh28Bytes map_entry=sh28_absolute_path(h,"map-entry.p");Sh28Bytes map_dep=sh28_absolute_path(h,"map-dep-世界.p");
    text map_json="{\"modules\":{\"z.main\":[\"map-entry.p\"],\"a.dep\":[\"map-dep-世界.p\"],\"v.embedded\":[\"@openc/test.p\"]}}";
    status map_written=file.write_text(sh28_view(map_manifest),map_json);status entry_written=file.write_text(sh28_view(map_entry),"tiny\n");
    status dep_written=file.write_text(sh28_view(map_dep),"\u{feff}first\r\nsecond\r\n");if !map_written.ok || !entry_written.ok || !dep_written.ok {return 44;}
    sh28_set(model.manifest,sh28_view(map_manifest));sh28_document_load(model.document,sh28_view(map_entry),"tiny\n");
    sh28_diagnostic_snapshot(h,model);model.diagnostic_build=true;
    sh28_clear(model.diagnostics);sh28_put(model.diagnostics,"ACCEPTANCE_DETAIL functions return_type 1 7 6\n");model.diagnostic_at=0;
    sh28_diagnostic_next(h,model);
    if model.document.cursor!=6 || model.document.anchor!=12 || !text.equal(sh28_view(model.document.path),sh28_view(map_dep)) {io.error(sh28_view(model.notice));return 45;}
    status changed_manifest=file.write_text(sh28_view(map_manifest),"{\"modules\":{}}");if !changed_manifest.ok {return 46;}
    sh28_diagnostic_next(h,model);if !sh28_prefix(sh28_view(model.notice),"Project manifest changed") || model.document.cursor!=6 {return 47;}
    file.write_text(sh28_view(map_manifest),map_json);file.write_text(sh28_view(map_dep),"changed\n");
    sh28_diagnostic_next(h,model);if !sh28_prefix(sh28_view(model.notice),"Diagnostic source changed") || model.document.cursor!=6 {return 48;}
    sh28_clear(model.diagnostics);sh28_put(model.diagnostics,"ACCEPTANCE_DETAIL functions return_type 2 4 8\n");model.diagnostic_at=0;
    sh28_diagnostic_next(h,model);
    if model.document.cursor!=4 || model.document.anchor!=12 || !text.equal(sh28_view(model.document.path),"@openc/test.p") {return 49;}
    if sh28_workbench_save(model,"@openc/test.p") || sh28_diagnostic_index_open(h,model,99) {return 50;}
    sh28_free(map_manifest);sh28_free(map_entry);sh28_free(map_dep);sh28_workbench_free(h,model);
    sh28_terminal_free(grid); sh28_free(captured); sh28_free(command); sh28_child_free(h,child); sh28_host_free(h);
    io.println("SH28 owned pipes, Unicode ConPTY and cancellation passed"); return 0;
}
'''

def build(compiler: Path, output: Path | None = None) -> Path:
    dest=output.resolve() if output else ROOT/"build-output/z28/ui"/("hosts-"+datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%f"))
    dest.mkdir(parents=True,exist_ok=False)
    fixture=dest/"main.p"
    fixture.write_text(FIXTURE,encoding="utf-8")
    # Compile the actual COM and absolute-path support used at GUI startup.
    # Keep the association
    # and Explorer actions stubbed above so this component host cannot mutate
    # the user's Shell state; the full-binary integration gate tests those.
    shell_source=(SOURCE/"sh28_shell.p").read_text(encoding="utf-8")
    boundary="unsafe bool sh28_shell_file("
    assert shell_source.count(boundary)==1, "Shell support boundary changed"
    shell_support=dest/"shell-com-support.p"
    shell_support.write_text(shell_source.split(boundary,1)[0],encoding="utf-8")
    names=["sh28_workbench_buffer.p","sh28_editor.p","sh28_terminal.p",
           "sh28_workbench_host.p","sh28_workbench_process.p","sh28_workbench.p",
           "sh28_workbench_session.p","sh28_workbench_context.p","sh28_terminal_tui.p","sh28_terminal_control.p","sh28_gui.p",
           "sh28_gui_instance.p","sh28_gui_tabs.p",
           "sh31_icon_data.p","sh31_icons.p","sh31_design.p","sh31_layout.p","sh31_editor.p",
           "sh31_panels.p","sh31_project.p","sh31_settings.p","sh31_events.p","sh31_window.p","sh31_tabs.p","sh31_scrollbars.p","sh33_console.p","sh34_presentation.p","sh36_scene.p",
           "sh28_gui_terminal.p","sh28_gui_window.p","sh28_platform.p","project.p","project_part2.p"]
    project={"name":"sh28-hosts", "version":"1.0.0", "edition":"OpenC 1.0",
             "profile":"standard", "target":"windows-x86_64",
             "modules":{"openc.selfhost.main":[str(SOURCE/n) for n in names]+[str(shell_support),str(fixture)]},
             "standard_library_directory":str(ROOT/"standard_library"),
             "runtime_directory":str(ROOT/"runtime"),"output_directory":str(dest),"windows_manifest":"openc.windows.manifest"}
    shutil.copyfile(ROOT/"compiler/selfhost/openc.windows.manifest",dest/"openc.windows.manifest")
    manifest=dest/"openc.project.json"
    manifest.write_text(json.dumps(project),encoding="utf-8")
    exe=dest/"workbench.exe"
    result=run([compiler.resolve(),"build",f"--project={manifest}",f"--output={exe}"])
    (dest/"build.stdout").write_text(result.stdout,encoding="utf-8")
    return exe

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler",type=Path,required=True)
    parser.add_argument("--build-only",action="store_true")
    parser.add_argument("--require-async",action="store_true")
    parser.add_argument("--output",type=Path)
    args=parser.parse_args()
    exe=build(args.compiler,args.output)
    print(f"Host harness: {exe} ({exe.stat().st_size} bytes)",flush=True)
    if not args.build_only:
        print(run([exe]+(["--async-probe"] if args.require_async else []),cwd=exe.parent,timeout=20).stdout.strip())
        redirected=subprocess.run([exe,"tui"],stdin=subprocess.DEVNULL,capture_output=True,timeout=5)
        assert redirected.returncode==2 and b"\x1b" not in redirected.stdout
        print("Redirected TUI rejection passed (no screen escapes)")
    return 0

if __name__=="__main__":
    sys.exit(main())
