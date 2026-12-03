import system.memory;
import system.text;

external(c, "oc_path_join") status runtime_join(text left, text right, out memory.Bytes bytes);
external(c, "oc_path_is_absolute") bool runtime_is_absolute(text path);

export status join(text left, text right, out memory.Bytes bytes) {
    return runtime_join(left, right, out bytes);
}

export bool is_absolute(text value) {
    return runtime_is_absolute(value);
}

// Lexical Windows normalization keeps relative paths relative and never reads
// the filesystem. UTF-8 bytes within each component are copied unchanged.
export text normalize(text value) {
    usize length = text.byte_length(value);
    memory.Bytes output;
    status allocated = memory.allocate(length + 3, out output);
    if !allocated.ok { return ""; }
    scope memory.bytes_destroy(output);
    usize input = 0; usize written = 0; usize prefix = 0;
    usize depth = 0; usize protected_depth = 0; bool rooted = false;
    unsafe {
        if length >= 2 && text.byte_at_unchecked(value,1) == cast(byte,58) {
            *output.data = cast(byte,text.byte_at_unchecked(value,0)); *(output.data+1) = cast(byte,58);
            written = 2; input = 2; prefix = 2;
        }
        if input < length && (text.byte_at_unchecked(value,input) == cast(byte,47) || text.byte_at_unchecked(value,input) == cast(byte,92)) {
            rooted = true;
            *(output.data+written) = cast(byte,47); written = written + 1; input = input + 1;
            if prefix == 0 && input < length && (text.byte_at_unchecked(value,input) == cast(byte,47) || text.byte_at_unchecked(value,input) == cast(byte,92)) {
                *(output.data+written) = cast(byte,47); written = written + 1; protected_depth = 2;
            }
            prefix = written;
        }
        while input < length {
            while input < length && (text.byte_at_unchecked(value,input) == cast(byte,47) || text.byte_at_unchecked(value,input) == cast(byte,92)) { input = input + 1; }
            usize start = input;
            while input < length && text.byte_at_unchecked(value,input) != cast(byte,47) && text.byte_at_unchecked(value,input) != cast(byte,92) { input = input + 1; }
            usize count = input - start;
            if count == 0 { continue; }
            bool dot = count == 1 && text.byte_at_unchecked(value,start) == cast(byte,46);
            if dot { continue; }
            bool parent = count == 2 && text.byte_at_unchecked(value,start) == cast(byte,46) && text.byte_at_unchecked(value,start+1) == cast(byte,46);
            if parent {
                if depth > protected_depth {
                    usize previous = written;
                    while previous > prefix && *(output.data+previous-1) != cast(byte,47) { previous = previous - 1; }
                    bool previous_parent = written - previous == 2 && *(output.data+previous) == cast(byte,46) && *(output.data+previous+1) == cast(byte,46);
                    if !previous_parent {
                        written = previous;
                        if written > prefix { written = written - 1; }
                        depth = depth - 1;
                        continue;
                    }
                }
                if rooted { continue; }
            }
            if written > prefix { *(output.data+written) = cast(byte,47); written = written + 1; }
            usize at = start;
            while at < input { *(output.data+written) = cast(byte,text.byte_at_unchecked(value,at)); written = written + 1; at = at + 1; }
            depth = depth + 1;
        }
        if written == 0 || (!rooted && written == prefix) { *(output.data+written) = cast(byte,46); written = written + 1; }
    }
    output.length = written;
    text normalized;
    status decoded = text.decode_utf8(output, out normalized);
    if !decoded.ok { return ""; }
    return normalized;
}
