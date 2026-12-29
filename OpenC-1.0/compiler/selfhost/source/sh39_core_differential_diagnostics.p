import system.text;

bool cd_diagnostic_integer(text value) {
    if value == "" { return false; }
    usize result = 0; usize offset = 0;
    while offset < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, offset);
        if character < 48 || character > 57 || result > (~cast(usize, 0) - cast(usize, character - 48)) / 10 { return false; }
        result = result * 10 + cast(usize, character - 48); offset = offset + 1;
    }
    return true;
}

unsafe text cd_diagnostic_phase(ref Sh39CD context, text rule, bool parser) {
    ptr Sh39CDNode rules = cd_get(context.catalog, "rules"); ptr Sh39CDNode entry = null; if rules != null { entry = (*rules).child; }
    while entry != null { if cd_s(entry, "rule") == rule { return cd_s(entry, "phase"); } entry = (*entry).next; }
    if starts_with_ascii(rule, 0, "OPENC-LEX-") { return "lexical"; }
    if starts_with_ascii(rule, 0, "OPENC-SYNTAX-") { return "syntax"; }
    if starts_with_ascii(rule, 0, "OPENC-SOURCE-") { return "source"; }
    if starts_with_ascii(rule, 0, "OPENC-MODULE-") { return "name"; }
    if parser { return "syntax"; } return "unknown";
}

unsafe text cd_diagnostic_phase_number(text value) {
    text[6] phases = {"name", "type", "flow", "ownership", "borrow", "unsafe"};
    usize index = 0;
    while index < 6 { if text.byte_length(value) == 1 && byte_at_or_zero(value, 0) == 49 + index { return phases[index]; } index = index + 1; }
    return "unknown";
}

unsafe bool cd_diagnostic_numbers(ref Sh39CD context, ptr Sh39CDNode target, ptr Sh39CDNode words, usize first, text names) {
    ptr Sh39CDNode keys = cd_words(context, names); usize index = 0;
    while index < cd_len(keys) {
        text value = cd_text(cd_at(words, first + index));
        if !cd_diagnostic_integer(value) { return false; }
        cd_set(context, target, cd_text(cd_at(keys, index)), cd_new(context, 2, cd_slice(context, value, 0, text.byte_length(value))));
        index = index + 1;
    }
    return context.ok;
}

unsafe ptr Sh39CDNode cd_native_diagnostics(ref Sh39CD context, text stdout, text stderr) {
    ptr Sh39CDNode observations = cd_arr(context);
    ptr Sh39CDNode lines = cd_split(context, cd_join(context, stdout, stderr), 10);
    ptr Sh39CDNode output_lines = cd_split(context, stdout, 10);
    bool parser = cd_trim(context, cd_text(cd_at(output_lines, 0))) == "OPENC-PARSE-OBSERVATION 1";
    ptr Sh39CDNode line = null; if lines != null { line = (*lines).child; }
    while line != null && context.ok {
        ptr Sh39CDNode words = cd_words(context, (*line).value); usize count = cd_len(words);
        text kind = cd_text(cd_at(words, 0)); ptr Sh39CDNode observation = cd_obj(context); bool valid = false;
        if kind == "ACCEPTANCE_DETAIL" && count == 6 {
            cd_puts(context, observation, "kind", "acceptance"); cd_puts(context, observation, "category", cd_text(cd_at(words, 1)));
            cd_puts(context, observation, "reason", cd_text(cd_at(words, 2)));
            valid = cd_diagnostic_numbers(context, observation, words, 3, "source byte length");
        } else if kind == "ACCEPTANCE_ERROR" && count == 4 {
            cd_puts(context, observation, "kind", "acceptance-count"); cd_puts(context, observation, "category", cd_text(cd_at(words, 1)));
            valid = cd_diagnostic_numbers(context, observation, words, 2, "source count");
        } else if kind == "ERROR" && count >= 2 {
            text rule = cd_text(cd_at(words, 1));
            if parser && count == 6 && starts_with_ascii(rule, 0, "OPENC-") {
                cd_puts(context, observation, "rule", rule); cd_puts(context, observation, "phase", cd_diagnostic_phase(context, rule, true));
                cd_puts(context, observation, "phase_basis", "same-binary-parser-observation");
                valid = cd_diagnostic_numbers(context, observation, words, 2, "byte length line column");
            } else if count >= 8 && starts_with_ascii(rule, 0, "OPENC-") {
                cd_puts(context, observation, "rule", rule); cd_puts(context, observation, "phase", cd_diagnostic_phase(context, rule, false));
                valid = cd_diagnostic_numbers(context, observation, words, 2, "module source byte length line column");
            } else if count >= 8 && starts_with_ascii(cd_text(cd_at(words, 3)), 0, "OPENC-") {
                cd_puts(context, observation, "rule", cd_text(cd_at(words, 3))); cd_puts(context, observation, "phase", cd_text(cd_at(words, 2)));
                valid = cd_diagnostic_numbers(context, observation, words, 4, "module source byte length");
            }
        }
        if valid { cd_add(context, observations, observation); } line = (*line).next;
    }
    return observations;
}

unsafe ptr Sh39CDNode cd_diagnostic_counts(ref Sh39CD context, ptr Sh39CDNode records, bool detail) {
    ptr Sh39CDNode counts = cd_obj(context); ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        text kind = "acceptance-count"; if detail { kind = "acceptance"; }
        if cd_s(record, "kind") == kind && (!detail || cd_get(record, "byte") != null) {
            text category = cd_s(record, "category");
            if category == "flow" && cd_s(record, "reason") == "OPENC-STMT-UNREACHABLE-001" { category = "functions"; }
            usize before = 0; ptr Sh39CDNode prior = cd_get(counts, category); if prior != null { before = cd_uint(prior); }
            usize amount = 1; if !detail { amount = cd_uint(cd_get(record, "count")); }
            if amount > ~cast(usize, 0) - before { context.ok = false; return counts; }
            cd_putn(context, counts, category, before + amount);
        }
        record = (*record).next;
    }
    return counts;
}

unsafe ptr Sh39CDNode cd_diagnostic_spans(ref Sh39CD context, ptr Sh39CDNode records) {
    ptr Sh39CDNode spans = cd_arr(context); ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        if cd_get(record, "byte") != null && !cd_truth(cd_get(record, "generated")) {
            ptr Sh39CDNode span = cd_obj(context); text names = "source_key byte length line column category reason";
            if cd_get(record, "rule") != null { names = "source_key byte length line column rule phase"; }
            ptr Sh39CDNode keys = cd_words(context, names); ptr Sh39CDNode key = (*keys).child;
            while key != null { cd_set(context, span, (*key).value, cd_get(record, (*key).value)); key = (*key).next; }
            cd_add(context, spans, span);
        }
        record = (*record).next;
    }
    return spans;
}

unsafe bool cd_diagnostic_complete(ptr Sh39CDNode spans) {
    if spans == null || (*spans).child == null { return false; }
    ptr Sh39CDNode span = (*spans).child;
    while span != null {
        ptr Sh39CDNode value = (*span).child;
        while value != null { if (*value).kind == 0 || (*value).value == "unknown" || ((*value).kind == 3 && (*value).value == "") { return false; } value = (*value).next; }
        span = (*span).next;
    }
    return true;
}

unsafe void cd_parser_phase_evidence(ref Sh39CD context, ptr Sh39CDNode records, ptr Sh39CDNode parsers) {
    text[6] keys = {"rule", "source_key", "byte", "length", "line", "column"};
    ptr Sh39CDNode record = null; if records != null { record = (*records).child; }
    while record != null {
        if cd_s(record, "phase") == "unknown" {
            ptr Sh39CDNode candidate = null; if parsers != null { candidate = (*parsers).child; }
            while candidate != null {
                bool matches = cd_s(candidate, "phase_basis") == "same-binary-parser-observation"; usize index = 0;
                while index < 6 { matches = cd_get(record, keys[index]) != null && cd_equal(cd_get(record, keys[index]), cd_get(candidate, keys[index])) && matches; index = index + 1; }
                if matches { cd_puts(context, record, "phase", cd_s(candidate, "phase")); cd_puts(context, record, "phase_basis", cd_s(candidate, "phase_basis")); break; }
                candidate = (*candidate).next;
            }
        }
        record = (*record).next;
    }
}
