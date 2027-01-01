import system.memory;
import system.text;

unsafe usize sh39_chunks_uint(text object, text key, ref bool valid) {
    usize number; status parsed = sh39_release_uint(sh39_library_raw(object, key), out number);
    if !parsed.ok { valid = false; return 0; } return number;
}

unsafe bool sh39_chunks_sum(usize total, usize first, usize second) {
    return first <= ~cast(usize, 0) - second && total == first + second;
}

unsafe bool sh39_chunks_accounting(text timing, bool chunked, text selection) {
    if !sh39_release_object(timing, "", 0) { return false; } bool valid = true;
    usize files = sh39_chunks_uint(timing, "source_files", valid); usize bytes = sh39_chunks_uint(timing, "source_bytes", valid); usize selected = 0;
    if selection == "auto" { selected = 1; if files >= 4 && files <= 256 && bytes >= 196608 && bytes <= 3145728 { selected = 4; } else if files >= 2 && bytes >= 196608 && bytes <= 4194304 { selected = 2; } }
    else { usize parsed; status count = sh39_release_uint(selection, out parsed); if !count.ok { return false; } selected = parsed; if selected != 1 && selected != 2 && selected != 4 { return false; } }
    usize chunks = 0; if chunked && files >= selected && selected != 1 { chunks = selected; }
    usize flow = 0; if chunks != 0 && bytes >= 196608 { flow = 2; if chunks == 4 && files >= 32 && files <= 256 && bytes >= 1048576 { flow = 4; } }
    text profile = sh39_library_raw(timing, "native_parallel_profile"); text critical = sh39_library_raw(profile, "critical_chunk"); text queries = sh39_library_raw(timing, "type_query_profile"); text declarations = sh39_library_raw(timing, "declaration_profile");
    if !sh39_release_object(profile, "", 0) || !sh39_release_object(critical, "", 0) || !sh39_release_object(queries, "", 0) || !sh39_release_object(declarations, "", 0) { return false; }
    usize workers = sh39_chunks_uint(profile, "workers_wall_ms", valid); usize merge = sh39_chunks_uint(profile, "merge_wall_ms", valid); usize wall = sh39_chunks_uint(critical, "wall_ms", valid);
    usize first = sh39_chunks_uint(critical, "first_source", valid); usize end = sh39_chunks_uint(critical, "end_source_exclusive", valid);
    usize[4] walls = {0, 0, 0, 0}; text wall_array = sh39_library_raw(profile, "chunk_walls_ms"); JsonState wall_state = JsonState{cursor = 0, failed = false}; usize index = 0;
    if sh39_release_array_count(wall_array) != 4 { return false; }
    while index < 4 { usize number; status parsed = sh39_release_uint(sh39_library_next(wall_array, wall_state), out number); if !parsed.ok { valid = false; } else { walls[index] = number; } index = index + 1; }
    text part_keys = "lex_parse_ms\0index_ms\0acceptance_ms\0expression_ms\0assignment_ms\0calls_ms\0ir_lower_ms\0native_emit_ms\0"; usize[8] parts = {0, 0, 0, 0, 0, 0, 0, 0};
    text[7] critical_keys = {"type_queries", "type_cache_hits", "type_uncached", "type_failures", "assignment_type_queries", "assignment_type_cache_hits", "assignment_type_uncached"}; usize[7] critical_counts = {0, 0, 0, 0, 0, 0, 0};
    text query_keys = "validation_queries\0validation_cache_hits\0validation_uncached\0validation_failures\0assignment_queries\0assignment_cache_hits\0assignment_uncached\0validation_distinct_uncached\0validation_repeated_uncached\0assignment_distinct_uncached\0assignment_repeated_uncached\0"; usize[11] counts = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    text[7] declaration_keys = {"parse_retained_ms", "source_reread_ms", "predeclare_ms", "source_read_ms", "lex_ms", "parse_ms", "compact_ms"}; usize[7] declaration_counts = {0, 0, 0, 0, 0, 0, 0};
    index = 0; while index < 8 { parts[index] = sh39_chunks_uint(critical, sh39_ci_table_value(part_keys, index), valid); index = index + 1; }
    index = 0; while index < 7 { critical_counts[index] = sh39_chunks_uint(critical, critical_keys[index], valid); declaration_counts[index] = sh39_chunks_uint(declarations, declaration_keys[index], valid); index = index + 1; }
    index = 0; while index < 11 { counts[index] = sh39_chunks_uint(queries, sh39_ci_table_value(query_keys, index), valid); index = index + 1; }
    text kinds = sh39_library_raw(queries, "validation_uncached_by_kind"); if !sh39_release_object(kinds, "\nname\nliteral\nunary\nbinary\nassignment\ncall\nother\n", 7) { return false; }
    text[7] kind_keys = {"name", "literal", "unary", "binary", "assignment", "call", "other"}; usize kind_total = 0; index = 0;
    while index < 7 { usize number = sh39_chunks_uint(kinds, kind_keys[index], valid); if number > ~cast(usize, 0) - kind_total { valid = false; } else { kind_total = kind_total + number; } index = index + 1; }
    if kind_total != counts[2] || sh39_library_raw(declarations, "enabled") != sh39_library_raw(queries, "enabled") { return false; }
    text enabled = sh39_library_raw(queries, "enabled");
    if enabled == "true" {
        usize declaration_workers = 1; if chunks == 4 && files >= 4 && files <= 16 && bytes <= 1048576 { declaration_workers = 4; }
        usize declaration_total = 0; index = 3;
        while index < 7 { if declaration_counts[index] > ~cast(usize, 0) - declaration_total { valid = false; } else { declaration_total = declaration_total + declaration_counts[index]; } index = index + 1; }
        if declaration_counts[0] > ~cast(usize, 0) / declaration_workers || declaration_total > declaration_counts[0] * declaration_workers { valid = false; }
        valid = valid && sh39_chunks_sum(counts[0], counts[1], counts[2]) && counts[3] <= counts[2] && sh39_chunks_sum(critical_counts[0], critical_counts[1], critical_counts[2]) && critical_counts[3] <= critical_counts[2] && critical_counts[0] <= counts[0] &&
            sh39_chunks_sum(critical_counts[4], critical_counts[5], critical_counts[6]) && sh39_chunks_sum(counts[4], counts[5], counts[6]) && critical_counts[4] <= critical_counts[0] && counts[4] <= counts[0] && critical_counts[4] <= counts[4] &&
            sh39_chunks_sum(counts[2], counts[7], counts[8]) && sh39_chunks_sum(counts[6], counts[9], counts[10]) && counts[9] <= counts[7] && counts[10] <= counts[8] && (chunks == 0 || critical_counts[0] != 0);
    } else {
        if enabled != "false" { return false; } index = 0;
        while index < 11 { if counts[index] != 0 { valid = false; } index = index + 1; }
        index = 0; while index < 7 { if declaration_counts[index] != 0 || critical_counts[index] != 0 { valid = false; } index = index + 1; }
    }
    usize maximum = 0; index = 0; while index < 4 { if walls[index] > maximum { maximum = walls[index]; } if index >= chunks && walls[index] != 0 { valid = false; } index = index + 1; }
    text launched = sh39_library_raw(profile, "launch_completed");
    if chunks != 0 {
        bool zero = bytes < 196608 && workers == 0 && wall == 0 && first == 0 && end == 0;
        index = 0; while index < 8 { zero = zero && parts[index] == 0; index = index + 1; } index = 0; while index < 7 { zero = zero && critical_counts[index] == 0; index = index + 1; }
        bool profile_valid = first < end && end <= files && wall != 0 && wall <= workers && parts[4] <= parts[3] && parts[3] <= parts[2] && parts[2] <= wall && parts[5] <= parts[2];
        index = 0; while index < 8 { profile_valid = profile_valid && parts[index] <= wall; index = index + 1; }
        valid = valid && maximum == wall && (launched == "true" || launched == "false") && (zero || profile_valid);
    } else {
        valid = valid && launched == "false" && workers == 0 && merge == 0 && maximum == 0 && wall == 0 && first == 0 && end == 0;
        index = 0; while index < 8 { valid = valid && parts[index] == 0; index = index + 1; } index = 0; while index < 7 { valid = valid && critical_counts[index] == 0; index = index + 1; }
    }
    text policy = "explicit_or_default"; if chunked && selection == "auto" { policy = "auto"; }
    text phase = "wall_elapsed_with_acceptance_in_validation"; text acceptance = "wall_elapsed"; text flow_basis = "wall_elapsed";
    if chunks != 0 { phase = "wall_elapsed_with_acceptance_in_lowering"; acceptance = "summed_worker_elapsed"; } if flow != 0 { flow_basis = "summed_worker_elapsed"; }
    return valid && !wall_state.failed && sh39_library_field(timing, "status") == "PASS" && sh39_chunks_uint(timing, "parallel_source_chunks", valid) == chunks && sh39_chunks_uint(timing, "parallel_flow_workers", valid) == flow && valid &&
        sh39_library_raw(timing, "flow_threads_launched") == sh39_platform_bool(flow != 0) && sh39_library_field(timing, "source_chunks_policy") == policy && sh39_library_field(timing, "phase_accounting") == phase &&
        sh39_library_field(sh39_library_raw(timing, "validation_profile"), "acceptance_time_basis") == acceptance && sh39_library_field(sh39_library_raw(timing, "validation_profile"), "flow_group_time_basis") == flow_basis;
}
