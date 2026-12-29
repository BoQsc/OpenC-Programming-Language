import system.file;
import system.memory;
import system.path;
import system.process;
import system.text;

// A generation owns manifest/source backing and parse caches. The session owns
// the five global semantic tables. Old and candidate generations may coexist.
// Source 0 is the converted script entry; every imported file remains a distinct
// Core source record. No source text, namespace, or export is rewritten.
struct Sh28EvalModules {
    DBuffer manifest;
    ptr byte owned_sources;
    ptr byte parsed;
    ptr byte source_modules;
    ptr byte edges;
    usize source_count;
    usize node_count;
    usize source_bytes;
}

unsafe void sh28_eval_modules_zero(ptr byte data, usize count) {
    usize at = 0; while at < count { *(data + at) = cast(byte, 0); at = at + 1; }
}
unsafe void sh28_eval_modules_error(ref Sh28Session session, text rule, text detail) {
    session.diagnostic.length = 0;
    d_put(session.diagnostic, "error["); d_put(session.diagnostic, rule);
    d_put(session.diagnostic, "]: "); d_put(session.diagnostic, detail);
    session.ready = false;
}
unsafe void sh28_eval_modules_syntax_error(ref Sh28Session session, text source_path, text source) {
    sh28_eval_modules_error(session, "SH28-MODULE-SYNTAX", source_path);
    // Retained parsing does not expose diagnostics. Replay the same shared
    // lexer/parser only on failure, while bounded by discover's byte limit.
    usize length = text.byte_length(source);
    PackedBuffer tokens = PackedBuffer{ length = 0, capacity = length + 2 };
    PackedBuffer diagnostics = PackedBuffer{ length = 0, capacity = length * 4 + 8 };
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride());
    ptr byte diagnostic_data = memory.alloc(diagnostics.capacity * record_stride());
    lex_source(source, token_data, tokens, diagnostic_data, diagnostics);
    PackedBuffer syntax = PackedBuffer{ length = 0, capacity = tokens.length * 6 + 8 };
    ptr byte syntax_data = memory.alloc(syntax.capacity * record_stride());
    parse_source_syntax(source, token_data, tokens, syntax_data, syntax, diagnostic_data, diagnostics);
    assign_diagnostic_positions(source, diagnostic_data, diagnostics);
    if diagnostics.length != 0 {
        d_put(session.diagnostic, " rule=");
        d_put(session.diagnostic, diagnostic_rule(read_record_field(diagnostic_data, 0, 0)));
        d_put(session.diagnostic, " byte="); d_put_usize(session.diagnostic, read_record_field(diagnostic_data, 0, 1));
        d_put(session.diagnostic, " length="); d_put_usize(session.diagnostic, read_record_field(diagnostic_data, 0, 2));
        d_put(session.diagnostic, " line="); d_put_usize(session.diagnostic, read_record_field(diagnostic_data, 0, 3));
        d_put(session.diagnostic, " column="); d_put_usize(session.diagnostic, read_record_field(diagnostic_data, 0, 4));
    }
    memory.free(syntax_data); memory.free(token_data); memory.free(diagnostic_data);
}
unsafe void sh28_eval_modules_release_body(ref Sh28EvalModules state) {
    usize at = 0;
    while at < 128 {
        if state.parsed != null { resolution_release_cached_parsed_source(state.parsed, at); }
        if state.owned_sources != null { memory.free(resolution_pointer_decode(read_usize(state.owned_sources, at * 8))); }
        at = at + 1;
    }
    memory.free(state.edges); memory.free(state.source_modules);
    memory.free(state.parsed); memory.free(state.owned_sources);
    d_buffer_destroy(state.manifest);
}
unsafe void sh28_eval_modules_release(ptr byte owner) {
    if owner == null { return; }
    sh28_eval_modules_release_body(*reinterpret(ptr Sh28EvalModules, owner));
    memory.free(owner);
}
unsafe usize sh28_eval_modules_sources(ref Sh28Session session) {
    if session.modules_state == null { return 1; }
    return (*reinterpret(ptr Sh28EvalModules, session.modules_state)).source_count;
}
unsafe usize sh28_eval_modules_nodes(ref Sh28Session session) {
    if session.modules_state == null { return 0; }
    return (*reinterpret(ptr Sh28EvalModules, session.modules_state)).node_count;
}
unsafe bool sh28_eval_modules_same_path(text left, text right) {
    if text.byte_length(left) != text.byte_length(right) { return false; }
    usize at = 0;
    while at < text.byte_length(left) {
        usize a = cast(usize, byte_at_or_zero(left, at));
        usize b = cast(usize, byte_at_or_zero(right, at));
        if a == 92 { a = 47; } if b == 92 { b = 47; }
        if a >= 65 && a <= 90 { a = a + 32; }
        if b >= 65 && b <= 90 { b = b + 32; }
        if a != b { return false; }
        at = at + 1;
    }
    return true;
}
unsafe void sh28_eval_modules_json_path(ref DBuffer output, text value) {
    DBuffer normalized = d_buffer_create(text.byte_length(value) + 1);
    usize at = 0;
    while at < text.byte_length(value) {
        u8 ch = byte_at_or_zero(value, at); if ch == 92 { ch = 47; }
        d_put_byte(normalized, ch); at = at + 1;
    }
    cli_json_text(output, d_buffer_text(normalized));
    d_buffer_destroy(normalized);
}

unsafe bool sh28_eval_modules_manifest(ref Sh28Session session, ref Sh28EvalModules state) {
    text original = "{\"modules\":{}}";
    if text.byte_length(session.module_project_path) != 0 {
        text loaded;
        status read = file.read_text_cached(session.module_project_path, out loaded);
        if !read.ok {
            sh28_eval_modules_error(session, "SH28-MODULE-PROJECT", session.module_project_path); return false;
        }
        original = loaded;
    }
    if text.byte_length(original) > 65536 {
        sh28_eval_modules_error(session, "SH28-MODULE-LIMIT", "manifest exceeds 64 KiB"); return false;
    }
    usize capacity = text.byte_length(original) + 1;
    PackedBuffer modules = PackedBuffer{ length = 0, capacity = capacity };
    PackedBuffer sources = PackedBuffer{ length = 0, capacity = capacity };
    ptr byte module_data = memory.alloc(capacity * record_stride());
    ptr byte source_data = memory.alloc(capacity * record_stride());
    bool parsed = project_parse_json(original, module_data, modules, source_data, sources);
    if !parsed || modules.length > 63 || sources.length > 127 {
        memory.free(module_data); memory.free(source_data);
        sh28_eval_modules_error(session, "SH28-MODULE-PROJECT", "invalid or over-limit module manifest"); return false;
    }
    text root = process.current_directory();
    if text.byte_length(session.module_source_path) != 0 { root = path.directory(session.module_source_path); }
    if text.byte_length(session.module_project_path) != 0 { root = path.directory(session.module_project_path); }
    text root_name = "sh28.session";
    usize root_module = modules.length;
    usize matching_entries = 0;
    usize module = 0;
    while module < modules.length {
        text name = project_slice(original, read_record_field(module_data, module, 0), read_record_field(module_data, module, 1));
        usize previous = 0;
        while previous < module {
            if project_module_is(original, module_data, previous, name) { parsed = false; }
            previous = previous + 1;
        }
        usize first = read_record_field(module_data, module, 2);
        usize count = read_record_field(module_data, module, 3);
        usize at = 0;
        while at < count {
            text source_path = project_source_record_path(original, root, source_data, first + at);
            if text.byte_length(session.module_source_path) != 0 && sh28_eval_modules_same_path(source_path, session.module_source_path) {
                root_module = module; root_name = name; matching_entries = matching_entries + 1;
            }
            at = at + 1;
        }
        module = module + 1;
    }
    if !parsed || matching_entries > 1 {
        memory.free(module_data); memory.free(source_data);
        sh28_eval_modules_error(session, "SH28-MODULE-PROJECT", "duplicate module or ambiguous script entry"); return false;
    }
    // Keep modules last: discovery appends canonical embedded modules by
    // replacing the final two closing braces, without moving existing spans.
    d_put(state.manifest, "{\"profile\":");
    cli_json_text(state.manifest, sh28_project_profile(original));
    d_put(state.manifest, ",\"modules\":{"); cli_json_text(state.manifest, root_name); d_put(state.manifest, ":[");
    text entry = session.module_source_path;
    if text.byte_length(entry) == 0 { entry = "__sh28_session__.p"; }
    sh28_eval_modules_json_path(state.manifest, entry);
    // Emit root siblings after the synthetic entry, then other modules in the
    // original manifest order. Never sort or merge source text.
    usize pass = 0;
    while pass <= modules.length {
        usize selected = root_module;
        if pass != 0 { selected = pass - 1; }
        bool emit = selected < modules.length && (pass == 0 || selected != root_module);
        if emit {
            if pass != 0 {
                d_put(state.manifest, ",");
                cli_json_text(state.manifest, project_slice(original, read_record_field(module_data, selected, 0), read_record_field(module_data, selected, 1)));
                d_put(state.manifest, ":[");
            }
            usize first_source = read_record_field(module_data, selected, 2);
            usize source_count = read_record_field(module_data, selected, 3);
            usize index = 0; bool separator = pass == 0;
            while index < source_count {
                text logical = project_source_record_path(original, root, source_data, first_source + index);
                bool entry_source = text.byte_length(session.module_source_path) != 0 && sh28_eval_modules_same_path(logical, session.module_source_path);
                if !entry_source {
                    if separator { d_put(state.manifest, ","); }
                    sh28_eval_modules_json_path(state.manifest, logical); separator = true;
                }
                index = index + 1;
            }
        }
        if pass == 0 || emit { d_put(state.manifest, "]"); }
        pass = pass + 1;
    }
    d_put(state.manifest, "}}");
    memory.free(module_data); memory.free(source_data);
    return state.manifest.ok;
}

// Match canonical project name diagnostics: identify the original unit.
unsafe void sh28_eval_modules_source_issue(ref Sh28Session session,ref Sh28EvalModules state,
    ptr byte source_data,usize source_record,text rule) {
    usize length=read_record_field(source_data,source_record,4);
    if source_record==0 { length=session.cell_source.length; }
    d_put(session.diagnostic,"\nerror[");d_put(session.diagnostic,rule);d_put(session.diagnostic,"] source=");
    d_put_usize(session.diagnostic,source_record);
    d_put(session.diagnostic," byte=0 length=");d_put_usize(session.diagnostic,length);
    d_put(session.diagnostic," line=1 column=1 path=");
    d_put(session.diagnostic,project_source_record_path(d_buffer_text(state.manifest),"",source_data,source_record));
}

unsafe bool sh28_eval_modules_discover(ref Sh28Session session, ref Sh28EvalModules state,
    ptr byte module_data, ref PackedBuffer modules, ptr byte source_data, ref PackedBuffer sources,
    ref ResolutionParsedSource root_parsed) {
    // Lengths are separate from the canonical retained-parse cache records.
    ptr byte lengths = memory.alloc(128 * 8);
    usize source_record = 0;
    usize user_nodes = 0;
    usize sdk_nodes = 0;
    bool valid = true;
    while source_record < sources.length && valid {
        usize module_index = 0;
        while module_index < modules.length && !(source_record >= read_record_field(module_data, module_index, 2) &&
            source_record < read_record_field(module_data, module_index, 2) + read_record_field(module_data, module_index, 3)) { module_index = module_index + 1; }
        if module_index >= modules.length { valid = false; break; }
        write_usize(state.source_modules, source_record * 8, module_index);
        text source = d_buffer_text(session.source);
        if source_record != 0 {
            text loaded;
            status read = project_read_source_record(d_buffer_text(state.manifest), "", source_data, source_record, out loaded);
            if read.ok { source = loaded; }
            else {
                sh28_eval_modules_error(session, "OPENC-PROJECT-SOURCE-READ-001",
                    project_source_record_path(d_buffer_text(state.manifest), "", source_data, source_record));
                valid = false; break;
            }
        }
        usize length = text.byte_length(source);
        usize source_limit = 65536; if source_record == 0 { source_limit = 131584; }
        if length > source_limit {
            sh28_eval_modules_error(session, "SH28-MODULE-LIMIT", "source exceeds parser byte budget (root 131584, imported 65536)"); valid = false; break;
        }
        if state.source_bytes > 1048576 - length {
            sh28_eval_modules_error(session, "SH28-MODULE-LIMIT", "aggregate source exceeds 1 MiB"); valid = false; break;
        }
        ptr byte owned = memory.alloc(length + 1);
        text.copy_utf8_unchecked(owned, source); *(owned + length) = cast(byte, 0);
        write_usize(state.owned_sources, source_record * 8, resolution_pointer_encode(owned));
        write_usize(lengths, source_record * 8, length);
        write_record_field(source_data, source_record, 3, resolution_pointer_encode(owned));
        write_record_field(source_data, source_record, 4, length);
        state.source_bytes = state.source_bytes + length;
        ResolutionParsedSource parsed = resolution_cached_parsed_source(null, 0);
        if source_record == 0 && root_parsed.reusable {
            parsed = root_parsed;
            root_parsed.reusable = false; root_parsed.token_data = null; root_parsed.syntax_data = null;
        } else { parsed = resolution_parse_source_retained(d_buffer_text(state.manifest), "", source_data, source_record); }
        if !parsed.reusable {
            resolution_release_parsed_source(parsed);
            sh28_eval_modules_syntax_error(session,
                project_source_record_path(d_buffer_text(state.manifest), "", source_data, source_record), source);
            valid = false; break;
        }
        resolution_cache_parsed_source(state.parsed, source_record, parsed);
        text module_name = project_slice(d_buffer_text(state.manifest), read_record_field(module_data, module_index, 0), read_record_field(module_data, module_index, 1));
        bool sdk_source = false;
        usize sdk_source_index = 0;
        while sdk_source_index < sh28_content_module_source_count(module_name) && !sdk_source {
            text expected;
            status loaded = sh28_content_read(sh28_content_module_source_path(module_name, sdk_source_index), out expected);
            if loaded.ok { sdk_source = expected == source; }
            sdk_source_index = sdk_source_index + 1;
        }
        if sdk_source {
            if parsed.syntax.length > 65536 || sdk_nodes > 65536 - parsed.syntax.length {
                sh28_eval_modules_error(session, "SH28-MODULE-LIMIT", "embedded SDK exceeds 65536 AST nodes"); valid = false; break;
            }
            sdk_nodes = sdk_nodes + parsed.syntax.length;
        } else {
            if parsed.syntax.length > 16384 || user_nodes > 16384 - parsed.syntax.length {
                sh28_eval_modules_error(session, "SH28-MODULE-LIMIT", "aggregate project exceeds 16384 AST nodes of user source"); valid = false; break;
            }
            user_nodes = user_nodes + parsed.syntax.length;
        }
        state.node_count = state.node_count + parsed.syntax.length;
        PackedBuffer imports = PackedBuffer{ length = 0, capacity = parsed.tokens.length + 1 };
        ptr byte import_data = memory.alloc(imports.capacity * record_stride());
        project_record_imports(source, parsed.token_data, parsed.tokens, module_index, 0, source_record, import_data, imports);
        usize import_index = 0;
        while import_index < imports.length && valid {
            text name = project_import_text(source, import_data, import_index);
            usize previous_import = 0;
            while previous_import < import_index {
                text previous_name = project_import_text(source, import_data, previous_import);
                if name != previous_name && project_same_short(name, previous_name) {
                    sh28_eval_modules_error(session, "SH28-MODULE-CHECK", "ambiguous module qualifier");
                    sh28_eval_modules_source_issue(session,state,source_data,source_record,"OPENC-MODULE-QUALIFIER-AMBIGUOUS-001"); valid = false;
                }
                previous_import = previous_import + 1;
            }
            i32 found = project_find_module(d_buffer_text(state.manifest), module_data, modules, name);
            if found < 0 {
                text logical = sh28_content_module_path(name);
                if text.byte_length(logical) != 0 {
                    usize embedded_count = sh28_content_module_source_count(name);
                    if modules.length == 64 || embedded_count == 0 || sources.length > 128 - embedded_count {
                        sh28_eval_modules_error(session, "SH28-MODULE-LIMIT", "project exceeds 64 modules or 128 sources"); valid = false; break;
                    }
                    state.manifest.length = state.manifest.length - 2;
                    d_put(state.manifest, ","); cli_json_text(state.manifest, name); d_put(state.manifest, ":[");
                    usize embedded = 0;
                    while embedded < embedded_count {
                        if embedded != 0 { d_put(state.manifest, ","); }
                        cli_json_text(state.manifest, sh28_content_module_source_path(name, embedded));
                        embedded = embedded + 1;
                    }
                    d_put(state.manifest, "]}}");
                    if !state.manifest.ok || !project_parse_json(d_buffer_text(state.manifest), module_data, modules, source_data, sources) {
                        valid = false; break;
                    }
                    usize restore = 0;
                    while restore <= source_record {
                        write_record_field(source_data, restore, 3, read_usize(state.owned_sources, restore * 8));
                        write_record_field(source_data, restore, 4, read_usize(lengths, restore * 8));
                        restore = restore + 1;
                    }
                    found = project_find_module(d_buffer_text(state.manifest), module_data, modules, name);
                } else if !project_builtin_module(name) {
                    sh28_eval_modules_error(session, "OPENC-MODULE-IMPORT-MISSING-001", name); valid = false;
                }
            }
            if found >= 0 { *(state.edges + module_index * 64 + cast(usize, found)) = cast(byte, 1); }
            import_index = import_index + 1;
        }
        memory.free(import_data);
        source_record = source_record + 1;
    }
    memory.free(lengths);
    state.source_count = source_record;
    if !valid { return false; }
    usize via = 0;
    while via < modules.length {
        usize from = 0;
        while from < modules.length {
            usize to = 0;
            while to < modules.length {
                if *(state.edges + from * 64 + via) != cast(byte, 0) && *(state.edges + via * 64 + to) != cast(byte, 0) {
                    *(state.edges + from * 64 + to) = cast(byte, 1);
                }
                to = to + 1;
            }
            from = from + 1;
        }
        via = via + 1;
    }
    bool cycle=false;
    usize check = 0;
    while check < state.source_count {
        usize owner=read_usize(state.source_modules,check*8);
        if *(state.edges + owner * 64 + owner) != cast(byte, 0) {
            if !cycle { sh28_eval_modules_error(session, "SH28-MODULE-CHECK", "cyclic module imports"); }
            sh28_eval_modules_source_issue(session,state,source_data,check,"OPENC-MODULE-CYCLE-001");cycle=true;
        }
        check = check + 1;
    }
    return !cycle;
}

unsafe bool sh28_eval_modules_qualifiers(ref Sh28Session session, ref Sh28EvalModules state,
    ptr byte source_data) {
    PackedBuffer imports = PackedBuffer{ length = 0, capacity = state.node_count + 1 };
    ptr byte import_data = memory.alloc(imports.capacity * record_stride());
    usize source_record = 0;
    bool valid = true;
    while source_record < state.source_count && valid {
        text source = text.from_utf8(resolution_pointer_decode(read_record_field(source_data, source_record, 3)),
            read_record_field(source_data, source_record, 4));
        ResolutionParsedSource parsed = resolution_cached_parsed_source(state.parsed, source_record);
        usize module_index = read_usize(state.source_modules, source_record * 8);
        usize before = imports.length;
        project_record_imports(source, parsed.token_data, parsed.tokens, module_index, 0, source_record, import_data, imports);
        usize current = before;
        while current < imports.length && valid {
            text name = project_import_text(source, import_data, current);
            usize previous = 0;
            while previous < before {
                if read_record_field(import_data, previous, 0) == module_index {
                    usize previous_source_record = read_record_field(import_data, previous, 2);
                    text previous_source = text.from_utf8(resolution_pointer_decode(read_record_field(source_data, previous_source_record, 3)),
                        read_record_field(source_data, previous_source_record, 4));
                    text previous_name = project_import_text(previous_source, import_data, previous);
                    if name != previous_name && project_same_short(name, previous_name) {
                        sh28_eval_modules_error(session, "SH28-MODULE-CHECK", "ambiguous module qualifier");
                    sh28_eval_modules_source_issue(session,state,source_data,source_record,"OPENC-MODULE-QUALIFIER-AMBIGUOUS-001"); valid = false;
                    }
                }
                previous = previous + 1;
            }
            current = current + 1;
        }
        source_record = source_record + 1;
    }
    memory.free(import_data);
    return valid;
}

unsafe bool sh28_eval_modules_prepare(ref Sh28Session session, ref IrContext base) {
    ResolutionParsedSource root_parsed = resolution_cached_parsed_source(null, 0);
    return sh28_eval_modules_prepare_parsed(session, base, root_parsed);
}

unsafe bool sh28_eval_modules_prepare_parsed(ref Sh28Session session, ref IrContext base, ref ResolutionParsedSource root_parsed) {
    Sh28EvalModules state = Sh28EvalModules{
        manifest = d_buffer_create(262144), owned_sources = memory.alloc(128 * 8),
        parsed = memory.alloc(128 * record_stride()), source_modules = memory.alloc(128 * 8),
        edges = memory.alloc(64 * 64), source_count = 0, node_count = 0, source_bytes = 0
    };
    if state.manifest.data == null || state.owned_sources == null || state.parsed == null ||
        state.source_modules == null || state.edges == null {
        // The parse/source arrays are not initialized yet, so release only
        // their backing stores on this path.
        memory.free(state.edges); memory.free(state.source_modules);
        memory.free(state.parsed); memory.free(state.owned_sources); d_buffer_destroy(state.manifest);
        sh28_eval_modules_error(session, "SH28-MEMORY", "module graph allocation failed"); return false;
    }
    sh28_eval_modules_zero(state.owned_sources, 1024);
    sh28_eval_modules_zero(state.parsed, 128 * record_stride());
    sh28_eval_modules_zero(state.edges, 4096);
    ptr byte module_data = memory.alloc(64 * record_stride());
    // Parser write bounds are implied by a manifest emitted by this helper.
    ptr byte source_data = memory.alloc(128 * record_stride());
    if module_data == null || source_data == null {
        memory.free(module_data); memory.free(source_data); sh28_eval_modules_release_body(state);
        sh28_eval_modules_error(session, "SH28-MEMORY", "module tables allocation failed"); return false;
    }
    PackedBuffer modules = PackedBuffer{ length = 0, capacity = 64 };
    PackedBuffer sources = PackedBuffer{ length = 0, capacity = 128 };
    bool ready = sh28_eval_modules_manifest(session, state);
    if ready { ready = project_parse_json(d_buffer_text(state.manifest), module_data, modules, source_data, sources); }
    if ready { ready = sh28_eval_modules_discover(session, state, module_data, modules, source_data, sources, root_parsed); }
    if ready { ready = sh28_eval_modules_qualifiers(session, state, source_data); }
    if !ready {
        memory.free(module_data); memory.free(source_data); sh28_eval_modules_release_body(state); return false;
    }
    usize capacity = state.node_count * 4 + 128;
    usize symbol_capacity = state.node_count + 128;
    ptr byte type_data = memory.alloc(capacity * record_stride());
    ptr byte symbol_data = memory.alloc(symbol_capacity * record_stride());
    ptr byte detail_data = memory.alloc(symbol_capacity * record_stride());
    if type_data == null || symbol_data == null || detail_data == null {
        memory.free(type_data); memory.free(symbol_data); memory.free(detail_data);
        memory.free(module_data); memory.free(source_data); sh28_eval_modules_release_body(state);
        sh28_eval_modules_error(session, "SH28-MEMORY", "semantic tables allocation failed"); return false;
    }
    PackedBuffer types = PackedBuffer{ length = 0, capacity = capacity };
    PackedBuffer symbols = PackedBuffer{ length = 0, capacity = symbol_capacity };
    semantic_initialize_types(type_data, types);
    usize phase = 0;
    while phase < 2 {
        usize source_record = 0;
        while source_record < sources.length {
            ResolutionParsedSource parsed = resolution_cached_parsed_source(state.parsed, source_record);
            text source = text.from_utf8(resolution_pointer_decode(read_record_field(source_data, source_record, 3)), read_record_field(source_data, source_record, 4));
            usize module_index = read_usize(state.source_modules, source_record * 8);
            if phase == 0 {
                semantic_predeclare_parsed_source(d_buffer_text(state.manifest), "", module_data, modules, source_data,
                    module_index, source_record, type_data, types, source, parsed.token_data, parsed.tokens, parsed.syntax_data, parsed.syntax);
            } else {
                resolution_collect_parsed_source_symbols(d_buffer_text(state.manifest), "", module_data, modules, source_data,
                    module_index, source_record, type_data, types, symbol_data, detail_data, symbols,
                    source, parsed.token_data, parsed.tokens, parsed.syntax_data, parsed.syntax);
            }
            source_record = source_record + 1;
        }
        phase = phase + 1;
    }
    ptr byte owner = memory.alloc(size_of(Sh28EvalModules));
    if owner == null {
        memory.free(type_data); memory.free(symbol_data); memory.free(detail_data);
        memory.free(module_data); memory.free(source_data); sh28_eval_modules_release_body(state);
        sh28_eval_modules_error(session, "SH28-MEMORY", "module owner allocation failed"); return false;
    }
    // Keep ownership explicit; do not aggregate-copy a ref-backed state or
    // register cleanup against a temporary owner value.
    *reinterpret(ptr Sh28EvalModules, owner) = Sh28EvalModules{
        manifest = DBuffer{ data = state.manifest.data, length = state.manifest.length,
            capacity = state.manifest.capacity, ok = state.manifest.ok },
        owned_sources = state.owned_sources, parsed = state.parsed,
        source_modules = state.source_modules, edges = state.edges,
        source_count = state.source_count, node_count = state.node_count,
        source_bytes = state.source_bytes
    };
    memory.free(base.module_data); memory.free(base.source_data);
    memory.free(base.type_data); memory.free(base.symbol_data); memory.free(base.detail_data);
    base.project_source = d_buffer_text(state.manifest); base.project_root = "";
    base.module_data = module_data; base.modules = modules; base.source_data = source_data;
    base.type_data = type_data; base.types = types; base.symbol_data = symbol_data;
    base.detail_data = detail_data; base.symbols = symbols;
    session.modules_state = owner;
    return true;
}

unsafe bool sh37_canonical_hosted_source(ref IrContext base, usize source_record) {
    usize module_index = semantic_source_module(base.module_data, base.modules, source_record);
    text module_name = project_slice(base.project_source, read_record_field(base.module_data, module_index, 0), read_record_field(base.module_data, module_index, 1));
    usize index = 0;
    text actual_path = project_source_record_path(base.project_source, base.project_root, base.source_data, source_record);
    while index < sh28_content_module_source_count(module_name) {
        if actual_path == sh28_content_module_source_path(module_name, index) { return true; }
        index = index + 1;
    }
    return false;
}

unsafe bool sh37_canonical_hosted_graph(ref IrContext base, ref Sh28EvalModules state) {
    if sh28_project_profile(base.project_source) != "standard" { return false; }
    usize module_index = 0; bool found = false;
    while module_index < base.modules.length {
        text name = project_slice(base.project_source, read_record_field(base.module_data, module_index, 0), read_record_field(base.module_data, module_index, 1));
        usize expected = sh28_content_module_source_count(name);
        if expected != 0 {
            if read_record_field(base.module_data, module_index, 3) != expected { return false; }
            usize source_record = read_record_field(base.module_data, module_index, 2);
            usize offset = 0;
            while offset < expected {
                if source_record + offset >= state.source_count || !sh37_canonical_hosted_source(base, source_record + offset) { return false; }
                offset = offset + 1;
            }
            found = true;
        }
        module_index = module_index + 1;
    }
    return found;
}

unsafe bool sh28_eval_modules_validate_body(ref Sh28Session session, ref IrContext base,
    ref Sh28EvalModules state, bool skip_root) {
    BuildTimings timings = build_timings_empty();
    DBuffer unused_output = d_buffer_create(64);
    bool valid = true;
    bool saved_suppression = base.suppress_acceptance_diagnostics;
    base.suppress_acceptance_diagnostics = true;
    bool canonical = sh37_canonical_hosted_graph(base, state);
    if !canonical { session.canonical_hosted_validated = false; }
    usize source_record = 0;
    if skip_root { source_record = 1; }
    while source_record < state.source_count && valid {
        if canonical && session.canonical_hosted_validated && source_record != 0 && sh37_canonical_hosted_source(base, source_record) {
            source_record = source_record + 1;
            continue;
        }
        usize module_index = read_usize(state.source_modules, source_record * 8);
        valid = c_emit_source_record_mode(base, unused_output, module_index, source_record,
            0, timings, true, null, state.parsed, false);
        if timings.validation_acceptance_errors != 0 { valid = false; }
        PackedBuffer errors = PackedBuffer{ length = 0, capacity = state.node_count * 4 + 128 };
        ptr byte error_data = memory.alloc(errors.capacity * record_stride());
        // Preserve shared flow diagnostics even if ordinary acceptance failed.
        if error_data == null {
            sh28_eval_modules_error(session, "SH28-MEMORY", "import flow arena allocation failed");
            d_buffer_destroy(unused_output); base.suppress_acceptance_diagnostics = saved_suppression; return false;
        }
        flow_validate_source(base.project_source, base.project_root, base.module_data, base.modules, base.source_data,
            module_index, source_record, base.type_data, base.symbol_data, base.detail_data,
            base.symbols, true, true, state.parsed, error_data, errors, timings, 0);
        if errors.length != 0 { valid = false; }
        if !valid {
            sh28_eval_modules_error(session, "SH28-MODULE-CHECK",
                project_source_record_path(base.project_source, base.project_root, base.source_data, source_record));
            if base.acceptance_diagnostic_sink != null {
                sh28_eval_acceptance_records(session,base,*reinterpret(ptr DBuffer,base.acceptance_diagnostic_sink));
            }
            if errors.length != 0 { sh28_eval_flow_diagnostics(session, base, error_data, errors); }

        }
        memory.free(error_data);
        source_record = source_record + 1;
    }
    if valid { c_close_lowering_types(base); }
    if valid && canonical { session.canonical_hosted_validated = true; }
    base.suppress_acceptance_diagnostics = saved_suppression;
    d_buffer_destroy(unused_output);
    return valid;
}

unsafe bool sh28_eval_modules_validate(ref Sh28Session session, ref IrContext base) {
    if session.modules_state == null { return true; }
    return sh28_eval_modules_validate_body(session, base, *reinterpret(ptr Sh28EvalModules, session.modules_state), false);
}

// Root compilation performs its own acceptance/flow/name checks with cell
// mappings. Compose those checks with this imported-source gate to avoid
// checking source 0 twice or replacing its detailed SH28-CHECK diagnostic.
unsafe bool sh28_eval_modules_validate_imports(ref Sh28Session session, ref IrContext base) {
    if session.modules_state == null { return true; }
    return sh28_eval_modules_validate_body(session, base, *reinterpret(ptr Sh28EvalModules, session.modules_state), true);
}

unsafe IrContext sh28_eval_modules_context_body(ref Sh28Session session, ref IrContext base,
    usize source_record, ref Sh28EvalModules state) {
    if source_record >= state.source_count {
        sh28_eval_modules_error(session, "SH28-MODULE-CONTEXT", "invalid source record");
        return c_parallel_base(base);
    }
    usize module_index = read_usize(state.source_modules, source_record * 8);
    BuildTimings timings = build_timings_empty();
    IrContext context = c_prepare_source_context(base, module_index, source_record, timings, state.parsed, true);
    if context.syntax_data == null {
        sh28_eval_modules_error(session, "SH28-MODULE-CONTEXT",
            project_source_record_path(base.project_source, base.project_root, base.source_data, source_record));
    }
    return context;
}

unsafe IrContext sh28_eval_modules_context(ref Sh28Session session, ref IrContext base, usize source_record) {
    if session.modules_state == null {
        sh28_eval_modules_error(session, "SH28-MODULE-CONTEXT", "module graph is not prepared");
        return c_parallel_base(base);
    }
    return sh28_eval_modules_context_body(session, base, source_record,
        *reinterpret(ptr Sh28EvalModules, session.modules_state));
}
