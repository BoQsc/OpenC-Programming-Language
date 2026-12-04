import system.text;

export struct Counts {
    usize lines;
    usize scalars;
    usize bytes;
}

export status analyze(text content, out Counts result) {
    usize scalars = text.length(content);
    usize lines = 0;
    usize index = 0;
    u32 last = 0;
    while index < scalars {
        u32 current;
        status found = text.scalar_at(content, index, out current);
        if !found.ok { return found; }
        if current == 10 { lines = lines + 1; }
        last = current;
        index = index + 1;
    }
    // A final line need not have a terminating LF. CRLF has one LF too.
    if scalars > 0 && last != 10 { lines = lines + 1; }
    result = Counts{lines = lines, scalars = scalars, bytes = text.byte_length(content)};
    return status{code = 0};
}
