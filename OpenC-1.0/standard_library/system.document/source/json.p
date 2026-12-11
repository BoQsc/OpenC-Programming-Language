import system.data;
import system.text;

export status json_snapshot(ref const Document value, usize byte_limit, usize node_limit, usize depth_limit, out data.JsonDocument result) {
    if value.length > byte_limit || byte_limit > 1048576 || node_limit == 0 || node_limit > 4096 || depth_limit > 64 { return status{code = 2}; }
    text content; status captured = snapshot(value, out content); if !captured.ok { return captured; }
    return data.json_parse(content, byte_limit, node_limit, depth_limit, out result);
}

export status json_apply(ref Document value, u64 expected, ref const data.JsonDocument json, usize byte_limit) {
    status checked = ready(value, expected); if !checked.ok { return checked; }
    text content; status serialized = data.json_serialize(json, byte_limit, out content); if !serialized.ok { return serialized; }
    return edit(value, expected, 0, value.length, content);
}
