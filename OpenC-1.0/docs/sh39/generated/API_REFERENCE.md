# SH-39 public API additions

[Full Reference](../../REFERENCE.md) first.

Source declarations and explicitly reviewed contracts/fixture identities; not execution qualification. Retained SH-37/38 contracts are not silently extended to these additions.

## `system.archive.Writer`

```openc
export resource Writer {
    own ptr byte data;
    own ptr byte central;
    usize capacity;
    usize length;
    usize central_length;
    usize entries;
    usize entry_limit;
    text previous;
    bool finished;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.Writer)

## `system.archive.Archive`

```openc
export resource Archive {
    own ptr byte data;
    usize length;
    usize central_offset;
    usize entries;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.Archive)

## `system.archive.Entry`

```openc
export struct Entry { text name; usize size; u32 crc32; usize data_offset; }
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.Entry)

## `system.archive.crc32`

```openc
export status crc32(ref const memory.Bytes bytes, out u32 result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.crc32)

## `system.archive.safe-name`

```openc
export bool safe_name(text name);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.safe-name)

## `system.archive.create`

```openc
export status create(usize byte_limit, usize entry_limit, out Writer result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.create)

## `system.archive.add`

```openc
export status add(ref Writer writer, text name, ref const memory.Bytes bytes);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.add)

## `system.archive.finish`

```openc
export status finish(ref Writer writer, out memory.Bytes result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.finish)

## `system.archive.destroy-writer`

```openc
export void destroy_writer(own Writer writer);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.destroy-writer)

## `system.archive.close`

```openc
export void close(own Archive archive);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.close)

## `system.archive.open-bytes`

```openc
export status open_bytes(ref const memory.Bytes bytes, out Archive result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.open-bytes)

## `system.archive.open`

```openc
export status open(text path, out Archive result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.open)

## `system.archive.entry`

```openc
export status entry(ref const Archive archive, usize index, out Entry result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.entry)

## `system.archive.extract`

```openc
export status extract(ref const Archive archive, usize index, out memory.Bytes result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.archive.extract)

## `system.data.I64List`

```openc
export resource I64List {
    memory.Bytes handle;
    usize count;
    usize capacity;
    usize limit;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.I64List)

## `system.data.i64-list`

```openc
export status i64_list(usize limit, out I64List result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list)

## `system.data.i64-list-destroy`

```openc
export void i64_list_destroy(own I64List value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-destroy)

## `system.data.i64-list-count`

```openc
export usize i64_list_count(ref const I64List value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-count)

## `system.data.i64-list-capacity`

```openc
export usize i64_list_capacity(ref const I64List value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-capacity)

## `system.data.i64-list-reserve`

```openc
export status i64_list_reserve(ref I64List value, usize capacity);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-reserve)

## `system.data.i64-list-append`

```openc
export status i64_list_append(ref I64List value, i64 item);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-append)

## `system.data.i64-list-at`

```openc
export status i64_list_at(ref const I64List value, usize index, out i64 result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-at)

## `system.data.i64-list-set`

```openc
export status i64_list_set(ref I64List value, usize index, i64 item);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-set)

## `system.data.i64-list-pop`

```openc
export status i64_list_pop(ref I64List value, out i64 result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-pop)

## `system.data.i64-list-clear`

```openc
export void i64_list_clear(ref I64List value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-clear)

## `system.data.i64-list-sort`

```openc
export void i64_list_sort(ref I64List value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-list-sort)

## `system.data.I64Map`

```openc
export resource I64Map {
    memory.Bytes handle;
    usize count;
    usize capacity;
    usize limit;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.I64Map)

## `system.data.i64-map`

```openc
export status i64_map(usize limit, out I64Map result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map)

## `system.data.i64-map-destroy`

```openc
export void i64_map_destroy(own I64Map value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map-destroy)

## `system.data.i64-map-count`

```openc
export usize i64_map_count(ref const I64Map value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map-count)

## `system.data.i64-map-put`

```openc
export status i64_map_put(ref I64Map value, i64 key, i64 item);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map-put)

## `system.data.i64-map-get`

```openc
export status i64_map_get(ref const I64Map value, i64 key, out i64 result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map-get)

## `system.data.i64-map-remove`

```openc
export status i64_map_remove(ref I64Map value, i64 key);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map-remove)

## `system.data.i64-map-clear`

```openc
export void i64_map_clear(ref I64Map value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-map-clear)

## `system.data.I64Set`

```openc
export resource I64Set { I64Map entries; }
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.I64Set)

## `system.data.i64-set`

```openc
export status i64_set(usize limit, out I64Set result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set)

## `system.data.i64-set-destroy`

```openc
export void i64_set_destroy(own I64Set value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set-destroy)

## `system.data.i64-set-add`

```openc
export status i64_set_add(ref I64Set value, i64 item);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set-add)

## `system.data.i64-set-remove`

```openc
export status i64_set_remove(ref I64Set value, i64 item);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set-remove)

## `system.data.i64-set-count`

```openc
export usize i64_set_count(ref const I64Set value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set-count)

## `system.data.i64-set-contains`

```openc
export bool i64_set_contains(ref const I64Set value, i64 item);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set-contains)

## `system.data.i64-set-clear`

```openc
export void i64_set_clear(ref I64Set value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.i64-set-clear)

## `system.data.JsonEvent`

```openc
export struct JsonEvent {
    usize kind;
    text value;
    bool boolean;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.JsonEvent)

## `system.data.JsonStreamReader`

```openc
export resource JsonStreamReader {
    memory.Bytes buffer;
    usize token_limit;
    usize depth_limit;
    usize depth;
    usize used;
    usize total;
    usize byte_limit;
    usize mode;
    usize digits;
    u32 unit;
    u32 high;
    bool key;
    bool root;
    bool failed;
    bool finished;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.JsonStreamReader)

## `system.data.json-stream-reader`

```openc
export status json_stream_reader(usize byte_limit, usize token_limit, usize depth_limit, out JsonStreamReader result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-reader)

## `system.data.json-stream-reader-destroy`

```openc
export void json_stream_reader_destroy(own JsonStreamReader value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-reader-destroy)

## `system.data.json-stream-consumed`

```openc
export usize json_stream_consumed(ref const JsonStreamReader value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-consumed)

## `system.data.json-stream-ended`

```openc
export bool json_stream_ended(ref const JsonStreamReader value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-ended)

## `system.data.json-stream-next`

```openc
export status json_stream_next(ref JsonStreamReader reader, ref const memory.Bytes chunk, usize start, bool final,
    out usize consumed, out JsonEvent result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-next)

## `system.data.JsonStreamWriter`

```openc
export resource JsonStreamWriter {
    memory.Bytes buffer;
    usize capacity;
    usize used;
    usize total;
    usize byte_limit;
    usize depth;
    usize depth_limit;
    bool root;
    bool finished;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.JsonStreamWriter)

## `system.data.json-stream-writer`

```openc
export status json_stream_writer(usize byte_limit, usize buffer_bytes, usize depth_limit, out JsonStreamWriter result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-writer)

## `system.data.json-stream-writer-destroy`

```openc
export void json_stream_writer_destroy(own JsonStreamWriter value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-writer-destroy)

## `system.data.json-stream-buffered`

```openc
export usize json_stream_buffered(ref const JsonStreamWriter value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-buffered)

## `system.data.json-stream-written`

```openc
export usize json_stream_written(ref const JsonStreamWriter value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-written)

## `system.data.json-stream-write`

```openc
export status json_stream_write(ref JsonStreamWriter writer, JsonEvent event);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-write)

## `system.data.json-stream-drain`

```openc
export status json_stream_drain(ref JsonStreamWriter writer, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-drain)

## `system.data.json-stream-drain-bytes`

```openc
export status json_stream_drain_bytes(ref JsonStreamWriter writer, out memory.Bytes result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-drain-bytes)

## `system.data.json-stream-finish`

```openc
export status json_stream_finish(ref JsonStreamWriter writer);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.data.json-stream-finish)

## `system.file.read-chunk`

```openc
export status read_chunk(ref File file, ref memory.Bytes buffer, out usize received);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.read-chunk)

## `system.file.write-chunk`

```openc
export status write_chunk(ref File file, ref const memory.Bytes buffer, usize count);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.write-chunk)

## `system.file.seek`

```openc
export status seek(ref File file, i64 offset, u32 origin, out u64 position);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.seek)

## `system.file.Lines`

```openc
export resource Lines {
    own ptr byte data;
    usize handle;
    usize capacity;
    usize line_limit;
    usize cursor;
    usize available;
    bool eof;
    bool failed;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.Lines)

## `system.file.open-lines`

```openc
export status open_lines(text path, usize chunk_bytes, usize line_limit, out Lines result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.open-lines)

## `system.file.close-lines`

```openc
export void close_lines(own Lines lines);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.close-lines)

## `system.file.next-line`

```openc
export status next_line(ref Lines lines, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.next-line)

## `system.file.create-directories`

```openc
export status create_directories(text root, text relative);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.create-directories)

## `system.file.temporary-directory`

```openc
export status temporary_directory(text parent, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.temporary-directory)

## `system.file.remove-tree`

```openc
export status remove_tree(text root, text relative, usize max_depth, usize entry_limit);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.remove-tree)

## `system.file.Walk`

```openc
export resource Walk {
    own ptr byte data;
    text root;
    text directory;
    text pending;
    usize depth;
    usize max_depth;
    usize visited;
    usize entry_limit;
    i32 terminal;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.Walk)

## `system.file.WalkEntry`

```openc
export struct WalkEntry {
    text relative_path;
    DirectoryEntry entry;
    usize depth;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.WalkEntry)

## `system.file.open-walk`

```openc
export status open_walk(text root, usize max_depth, usize entry_limit, out Walk result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.open-walk)

## `system.file.close-walk`

```openc
export void close_walk(own Walk walk);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.close-walk)

## `system.file.next-walk`

```openc
export status next_walk(ref Walk walk, out WalkEntry result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.next-walk)

## `system.file.glob-match`

```openc
export status glob_match(text pattern, text value, out bool matched);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.glob-match)

## `system.file.next-glob`

```openc
export status next_glob(ref Walk walk, text pattern, out WalkEntry result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.file.next-glob)

## `system.host.Instant`

```openc
export struct Instant { u64 ticks; u64 frequency; }
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.Instant)

## `system.host.Hardware`

```openc
export struct Hardware { u32 architecture; u32 logical_processors; u32 page_bytes; u32 allocation_granularity; }
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.Hardware)

## `system.host.Resources`

```openc
export struct Resources { u64 working_set_bytes; u64 peak_working_set_bytes; u64 private_bytes; u64 peak_pagefile_bytes; }
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.Resources)

## `system.host.Measurement`

```openc
export struct Measurement { i32 exit_code; u64 elapsed_nanoseconds; u64 sampled_peak_private_bytes; u64 peak_working_set_bytes; }
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.Measurement)

## `system.host.monotonic`

```openc
export status monotonic(out Instant result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.monotonic)

## `system.host.elapsed-nanoseconds`

```openc
export status elapsed_nanoseconds(Instant start, Instant end, out u64 result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.elapsed-nanoseconds)

## `system.host.hardware`

```openc
export status hardware(out Hardware result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.hardware)

## `system.host.process-resources`

```openc
export unsafe status process_resources(usize native_handle, out Resources result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.process-resources)

## `system.host.current-resources`

```openc
export status current_resources(out Resources result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.current-resources)

## `system.host.measure`

```openc
export status measure(text program, const text[] arguments, text directory, u32 timeout_ms, usize output_limit,
    out Measurement result, out memory.Bytes output, out memory.Bytes errors);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.host.measure)

## `system.path.PathParts`

```openc
export struct PathParts {
    text directory;
    text filename;
    text stem;
    text extension;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.path.PathParts)

## `system.path.native`

```openc
export status native(text value, out memory.Bytes result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.path.native)

## `system.path.parts`

```openc
export status parts(text value, out PathParts result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.path.parts)

## `system.task.ResourceSnapshot`

```openc
export struct ResourceSnapshot {
    u64 working_set_bytes;
    u64 peak_working_set_bytes;
    u64 private_bytes;
    u64 peak_pagefile_bytes;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.task.ResourceSnapshot)

## `system.task.resource-snapshot`

```openc
export status resource_snapshot(ref const Task value, out ResourceSnapshot result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.task.resource-snapshot)

## `system.text.starts-with`

```openc
export bool starts_with(text value, text prefix);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.text.starts-with)

## `system.text.ends-with`

```openc
export bool ends_with(text value, text suffix);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.text.ends-with)

## `system.text.slice-bytes`

```openc
export status slice_bytes(text value, usize start, usize end, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.text.slice-bytes)

## `system.text.strip-prefix`

```openc
export status strip_prefix(text value, text prefix, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.text.strip-prefix)

## `system.text.strip-suffix`

```openc
export status strip_suffix(text value, text suffix, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.text.strip-suffix)

## `system.text.replace-all`

```openc
export status replace_all(text value, text needle, text replacement, usize byte_limit, out text result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.text.replace-all)

## `system.utility.Sha256`

```openc
export resource Sha256 {
    memory.Bytes buffer;
    u64 total;
    u64 limit;
    usize used;
    bool finished;
}
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.utility.Sha256)

## `system.utility.sha256-begin`

```openc
export status sha256_begin(u64 byte_limit, out Sha256 result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.utility.sha256-begin)

## `system.utility.sha256-destroy`

```openc
export void sha256_destroy(own Sha256 value);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.utility.sha256-destroy)

## `system.utility.sha256-update`

```openc
export status sha256_update(ref Sha256 hash, ref const memory.Bytes chunk, usize start, usize count);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.utility.sha256-update)

## `system.utility.sha256-finish`

```openc
export status sha256_finish(ref Sha256 hash, out memory.Bytes result);
```

[Reviewed lifetime, limits, failure and safety contract](../../../docs/sh39/library_contracts.md#system.utility.sha256-finish)
