import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize sh38_cache_probe_symbol(ref IrContext context, text name) {
    usize symbol = 0;
    while symbol < context.symbols.length {
        if read_record_field(context.symbol_data, symbol, 0) == resolution_symbol_function() &&
            read_record_field(context.symbol_data, symbol, 1) == 0 && d_symbol_name_is(context, symbol, name) { return symbol; }
        symbol = symbol + 1;
    }
    return context.symbols.length;
}

unsafe i32 sh38_cache_probe() {
    Sh28Session session = sh28_session_create();
    if !session.valid { return 1; }
    text first = "i32 add(i32 value) { return value + 1; } i32 fresh(i32 value) { return value + 3; } i32 total = 7; total = add(total); io.print(total);";
    if !sh28_session_compile(session, first, false) { io.error(sh28_session_diagnostic(session)); return 2; }
    usize selected = sh38_cache_probe_symbol(session.context, "add");
    if selected >= session.context.symbols.length { return 3; }
    sh38_vm_cache_reset(session);
    usize count = session.context.symbols.length + 1;
    ptr byte saved = memory.alloc(count * size_of(usize));
    if saved == null { return 4; }
    usize index = 0;
    while index < count {
        write_usize(saved, index * size_of(usize), read_usize(session.context.local_values, index * size_of(usize)));
        write_usize(session.context.local_values, index * size_of(usize), 1000000 + index);
        index = index + 1;
    }
    IrContext function = sh28_context_clone(session.context);
    if !sh38_vm_cache_get(session, session.context, selected, function) { return 5; }
    bool intact = true;
    index = 0;
    while index < count {
        if read_usize(session.context.local_values, index * size_of(usize)) != 1000000 + index { intact = false; }
        write_usize(session.context.local_values, index * size_of(usize), read_usize(saved, index * size_of(usize)));
        index = index + 1;
    }
    memory.free(saved);
    if !intact { return 6; }
    if function.local_values != null { return 7; }
    IrContext again = sh28_context_clone(session.context);
    if !sh38_vm_cache_get(session, session.context, selected, again) ||
        again.instruction_data != function.instruction_data || again.operand_data != function.operand_data { return 8; }
    ref Sh38VmCache cache = *reinterpret(ptr Sh38VmCache, session.function_cache);
    if cache.bytes > 16777216 || cache.hits == 0 || cache.function_lowers != 1 { return 9; }
    io.println("producer-map-and-reuse-ok");
    usize unused = sh38_cache_probe_symbol(session.context, "fresh");
    if unused >= session.context.symbols.length || read_usize(cache.functions, unused * size_of(usize)) != 0 { return 10; }
    usize actual_bytes = cache.bytes;
    cache.bytes = 16777215;
    IrContext absent = sh28_context_clone(session.context);
    bool admitted = sh38_vm_cache_get(session, session.context, unused, absent);
    cache.bytes = actual_bytes;
    if admitted || !session.valid || read_usize(cache.functions, unused * size_of(usize)) != 0 { return 11; }
    if !sh38_vm_cache_get(session, session.context, selected, again) || again.instruction_data != function.instruction_data { return 12; }
    io.println("hard-cap-and-no-eviction-ok");
    if !sh28_session_execute(session) || sh28_session_output(session) != "8" { return 13; }
    ptr byte previous_cache = session.function_cache;
    ptr byte previous_symbols = session.context.symbol_data;
    IrContext previous = sh28_context_clone(session.context);
    if sh28_session_compile(session, "total = no_such_function();", false) || !session.valid ||
        session.function_cache != previous_cache || session.context.symbol_data != previous_symbols { return 14; }
    if !sh38_vm_cache_get(session, session.context, selected, again) || again.instruction_data != function.instruction_data { return 15; }
    io.println("failed-cell-rollback-ok");
    if !sh28_session_compile(session, "total = add(total); io.print(total);", false) { io.error(sh28_session_diagnostic(session)); return 16; }
    if session.function_cache == previous_cache || !sh38_vm_cache_matches(session.function_cache, session.context) { return 17; }
    ptr byte current_cache = session.function_cache;
    IrContext stale = sh28_context_clone(previous);
    if sh38_vm_cache_get(session, stale, selected, again) || session.function_cache != current_cache || !session.valid { return 18; }
    if !sh28_session_execute(session) || sh28_session_output(session) != "9" { return 19; }
    io.println("generation-invalidation-and-persistence-ok");
    text recursive = "i32 sum(i32 count) { if count == 0 { return 0; } return count + sum(count - 1); } io.print(sum(32)); io.print(total);";
    if !sh28_session_compile(session, recursive, false) || !sh28_session_execute(session) || sh28_session_output(session) != "5289" { return 20; }
    ref Sh38VmCache recursive_cache = *reinterpret(ptr Sh38VmCache, session.function_cache);
    if recursive_cache.bytes > 16777216 || recursive_cache.hits < 32 { return 21; }
    io.println("recursive-fresh-frames-ok");
    sh28_session_destroy(session);
    if session.function_cache != null { return 22; }
    Sh28Session cleanup_session = sh28_session_create();
    cleanup_session.argument_first = 0;
    text retained = "import system.file; import system.process; import system.text; resource Marker { usize identifier; } void close_marker(own Marker marker) { if marker.identifier != 9 { return; } text before; status read = file.read_text(process.argument(0), out before); if !read.ok { return; } status written = file.write_text(process.argument(0), text.concat(before, \"x\")); } Marker held = Marker{identifier = 9}; scope close_marker(held);";
    if !cleanup_session.valid || !sh28_session_compile(cleanup_session, retained, false) || !sh28_session_execute(cleanup_session) { return 23; }
    if cleanup_session.cleanup_count != 1 { return 24; }
    if !sh28_session_compile(cleanup_session, "i32 unrelated = 4;", false) || !sh28_session_execute(cleanup_session) { return 25; }
    if sh28_session_compile(cleanup_session, "no_such_cleanup_dependency();", false) || !cleanup_session.valid || cleanup_session.cleanup_count != 1 { return 26; }
    text before_close;
    status observed = file.read_text(process.argument(0), out before_close);
    if !observed.ok { return 27; }
    if before_close != "" { return 27; }
    sh28_session_destroy(cleanup_session);
    text after_close;
    status closed = file.read_text(process.argument(0), out after_close);
    if !closed.ok { return 28; }
    if after_close != "x" || cleanup_session.function_cache != null { return 28; }
    io.println("cache-release-ok");
    return 0;
}

unsafe i32 main() {
    i32 code = sh38_cache_probe();
    if code != 0 { io.error("cache-probe-failure="); io.error(text(code)); io.error("\n"); }
    return code;
}
