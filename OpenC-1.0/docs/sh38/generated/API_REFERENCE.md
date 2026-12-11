# SH-38 public API reference

[Full reference](../../REFERENCE.md) first · [Practical scripting](../SCRIPTING.md) · [Contract authoring](../library_contracts.json)

Generated from actual exported declarations and reviewed README bindings. This is declaration/field coverage, not a blanket claim of execution, ABI support, or final qualification. Private provider externals are not public functions. Compiler convenience families are recorded separately.

## Frontend text constructor and closed families

`text(parts...)` is a public language constructor, including ordinary Core; it is not a guessed source function. Parts are ordered typed text/primitive values, evaluated once left-to-right, without inserted separators. These families do not imply general variadics, dynamic coercion or implicit GC.

| Frontend call | Arguments | Backing source declaration |
| --- | --- | --- |
| `text(parts...)` | 0..256 total, 0..256 parts; at most 1 MiB UTF-8 | Language constructor, not a source export |
| `print(parts...)` | 0..256 total, 0..256 parts; at most 1 MiB UTF-8 | `system.script.print` adapter |
| `println(parts...)` | 0..256 total, 0..256 parts; at most 1 MiB UTF-8 | `system.script.println` adapter |
| `write(path, parts...)` | 1..257 total, 0..256 parts; at most 1 MiB UTF-8 | `system.script.write` adapter |
| `append(path, parts...)` | 1..257 total, 0..256 parts; at most 1 MiB UTF-8 | `system.script.append` adapter |

For `write`/`append` the path counts toward the total. The ordinary `write(path, ref const Bytes)` overload remains separate. [Full frontend/ownership contract](../../../standard_library/system.script/README.md).

## system.binary

[Detailed lifetime, limits and failure contract](../../../standard_library/system.binary/README.md).

### `system.binary.Header`

```openc
export struct Header {
    u32 format;
    u16 machine;
    usize sections;
    u32 timestamp;
    u16 characteristics;
    u32 entry_rva;
    u64 image_base;
    usize section_table;
    usize header_bytes;
    u32 export_rva;
    u32 export_bytes;
    u32 import_rva;
    u32 import_bytes;
    usize import_libraries;
    usize exports;
}
```

[Source](../../../standard_library/system.binary/source/binary.p#L5) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.Section`

```openc
export struct Section {
    text name;
    u32 virtual_address;
    u32 virtual_bytes;
    usize file_offset;
    usize file_bytes;
    u32 characteristics;
}
```

[Source](../../../standard_library/system.binary/source/binary.p#L23) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.Import`

```openc
export struct Import {
    text library;
    text name;
    bool by_ordinal;
    u16 ordinal;
}
```

[Source](../../../standard_library/system.binary/source/binary.p#L32) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.Export`

```openc
export struct Export {
    text name;
    u32 ordinal;
    u32 address;
    bool present;
    text forwarder;
}
```

[Source](../../../standard_library/system.binary/source/binary.p#L39) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.Image`

```openc
export resource Image {
    own ptr byte data;
    usize length;
    Header header;
}
```

[Source](../../../standard_library/system.binary/source/binary.p#L47) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.read_u8`

```openc
export status read_u8(ref const memory.Bytes bytes, usize offset, out u8 result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L69) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.read_u16`

```openc
export status read_u16(ref const memory.Bytes bytes, usize offset, bool big_endian, out u16 result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L73) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.read_u32`

```openc
export status read_u32(ref const memory.Bytes bytes, usize offset, bool big_endian, out u32 result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L77) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.read_u64`

```openc
export status read_u64(ref const memory.Bytes bytes, usize offset, bool big_endian, out u64 result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L81) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.copy`

```openc
export status copy(ref const memory.Bytes bytes, usize offset, usize count, out memory.Bytes result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L86) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.inspect`

```openc
export status inspect(ref const memory.Bytes bytes, out Image result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L300) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.load`

```openc
export status load(text path, out Image result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L318) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.close`

```openc
export void close(own Image image);
```

[Source](../../../standard_library/system.binary/source/binary.p#L344) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.header`

```openc
export Header header(ref const Image image);
```

[Source](../../../standard_library/system.binary/source/binary.p#L345) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.rva_offset`

```openc
export status rva_offset(ref const Image image, u32 address, usize count, out usize offset);
```

[Source](../../../standard_library/system.binary/source/binary.p#L347) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.section`

```openc
export status section(ref const Image image, usize index, out Section result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L352) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.import_library`

```openc
export status import_library(ref const Image image, usize index, out text result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L367) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.import_symbol`

```openc
export status import_symbol(ref const Image image, usize library_index, usize index, out Import result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L375) · [Detailed contract](../../../standard_library/system.binary/README.md)

### `system.binary.export_symbol`

```openc
export status export_symbol(ref const Image image, usize index, out Export result);
```

[Source](../../../standard_library/system.binary/source/binary.p#L396) · [Detailed contract](../../../standard_library/system.binary/README.md)

## system.data

[Detailed lifetime, limits and failure contract](../../../standard_library/system.data/README.md).

### `system.data.TextBuilder`

```openc
export resource TextBuilder {
    memory.Bytes buffer;
    usize used;
}
```

[Source](../../../standard_library/system.data/source/data.p#L4) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.TextList`

```openc
export resource TextList {
    memory.Bytes buffer;
    usize count;
    usize used;
    usize item_limit;
    usize byte_limit;
}
```

[Source](../../../standard_library/system.data/source/data.p#L9) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.JsonDocument`

```openc
export resource JsonDocument {
    memory.Bytes buffer;
    usize value_limit;
    usize used;
    usize count;
    usize node_limit;
    usize depth_limit;
    u64 revision;
}
```

[Source](../../../standard_library/system.data/source/data.p#L17) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.JsonNode`

```openc
export struct JsonNode {
    ptr const byte owner;
    u64 revision;
    usize index;
}
```

[Source](../../../standard_library/system.data/source/data.p#L27) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.builder`

```openc
export status builder(usize byte_limit, out TextBuilder result);
```

[Source](../../../standard_library/system.data/source/data.p#L94) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.builder_destroy`

```openc
export void builder_destroy(own TextBuilder value);
```

[Source](../../../standard_library/system.data/source/data.p#L103) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.append`

```openc
export status append(ref TextBuilder target, text value);
```

[Source](../../../standard_library/system.data/source/data.p#L107) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.finish`

```openc
export status finish(ref const TextBuilder value, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L116) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.text_list`

```openc
export status text_list(usize item_limit, usize byte_limit, out TextList result);
```

[Source](../../../standard_library/system.data/source/data.p#L120) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.list_destroy`

```openc
export void list_destroy(own TextList value);
```

[Source](../../../standard_library/system.data/source/data.p#L129) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.list_append`

```openc
export status list_append(ref TextList target, text value);
```

[Source](../../../standard_library/system.data/source/data.p#L133) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.list_count`

```openc
export usize list_count(ref const TextList value);
```

[Source](../../../standard_library/system.data/source/data.p#L145) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.list_at`

```openc
export status list_at(ref const TextList value, usize index, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L147) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.list_finish`

```openc
export status list_finish(ref const TextList value, text separator, usize byte_limit, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L154) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.list_split`

```openc
export status list_split(text source, text delimiter, usize item_limit, usize byte_limit, out TextList result);
```

[Source](../../../standard_library/system.data/source/data.p#L190) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_destroy`

```openc
export void json_destroy(own JsonDocument document);
```

[Source](../../../standard_library/system.data/source/data.p#L500) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_parse`

```openc
export status json_parse(text source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result);
```

[Source](../../../standard_library/system.data/source/data.p#L527) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_parse_bytes`

```openc
export status json_parse_bytes(ref const memory.Bytes source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result);
```

[Source](../../../standard_library/system.data/source/data.p#L536) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_root`

```openc
export JsonNode json_root(ref const JsonDocument document);
```

[Source](../../../standard_library/system.data/source/data.p#L581) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_revision`

```openc
export u64 json_revision(ref const JsonDocument document);
```

[Source](../../../standard_library/system.data/source/data.p#L582) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_kind`

```openc
export status json_kind(ref const JsonDocument document, JsonNode node, out usize result);
```

[Source](../../../standard_library/system.data/source/data.p#L584) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_count`

```openc
export status json_count(ref const JsonDocument document, JsonNode node, out usize result);
```

[Source](../../../standard_library/system.data/source/data.p#L591) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_at`

```openc
export status json_at(ref const JsonDocument document, JsonNode node, usize index, out JsonNode result);
```

[Source](../../../standard_library/system.data/source/data.p#L600) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_key`

```openc
export status json_key(ref const JsonDocument document, JsonNode node, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L613) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_member`

```openc
export status json_member(ref const JsonDocument document, JsonNode node, text key, out JsonNode result);
```

[Source](../../../standard_library/system.data/source/data.p#L634) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_string`

```openc
export status json_string(ref const JsonDocument document, JsonNode node, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L650) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_number`

```openc
export status json_number(ref const JsonDocument document, JsonNode node, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L657) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_boolean`

```openc
export status json_boolean(ref const JsonDocument document, JsonNode node, out bool result);
```

[Source](../../../standard_library/system.data/source/data.p#L664) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_set_string`

```openc
export status json_set_string(ref JsonDocument document, JsonNode node, text value);
```

[Source](../../../standard_library/system.data/source/data.p#L709) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_set_number`

```openc
export status json_set_number(ref JsonDocument document, JsonNode node, text lexeme);
```

[Source](../../../standard_library/system.data/source/data.p#L710) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_set_boolean`

```openc
export status json_set_boolean(ref JsonDocument document, JsonNode node, bool value);
```

[Source](../../../standard_library/system.data/source/data.p#L711) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_set_null`

```openc
export status json_set_null(ref JsonDocument document, JsonNode node);
```

[Source](../../../standard_library/system.data/source/data.p#L712) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_array_append_string`

```openc
export status json_array_append_string(ref JsonDocument document, JsonNode node, text value);
```

[Source](../../../standard_library/system.data/source/data.p#L771) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_array_append_number`

```openc
export status json_array_append_number(ref JsonDocument document, JsonNode node, text lexeme);
```

[Source](../../../standard_library/system.data/source/data.p#L772) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_array_append_boolean`

```openc
export status json_array_append_boolean(ref JsonDocument document, JsonNode node, bool value);
```

[Source](../../../standard_library/system.data/source/data.p#L773) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_array_append_null`

```openc
export status json_array_append_null(ref JsonDocument document, JsonNode node);
```

[Source](../../../standard_library/system.data/source/data.p#L774) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_object_add_string`

```openc
export status json_object_add_string(ref JsonDocument document, JsonNode node, text key, text value);
```

[Source](../../../standard_library/system.data/source/data.p#L775) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_object_add_number`

```openc
export status json_object_add_number(ref JsonDocument document, JsonNode node, text key, text lexeme);
```

[Source](../../../standard_library/system.data/source/data.p#L776) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_object_add_boolean`

```openc
export status json_object_add_boolean(ref JsonDocument document, JsonNode node, text key, bool value);
```

[Source](../../../standard_library/system.data/source/data.p#L777) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_object_add_null`

```openc
export status json_object_add_null(ref JsonDocument document, JsonNode node, text key);
```

[Source](../../../standard_library/system.data/source/data.p#L778) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.json_serialize`

```openc
export status json_serialize(ref const JsonDocument document, usize byte_limit, out text result);
```

[Source](../../../standard_library/system.data/source/data.p#L855) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.Duration`

```openc
export struct Duration {
    u64 nanoseconds;
}
```

[Source](../../../standard_library/system.data/source/data.p#L865) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.duration_milliseconds`

```openc
export status duration_milliseconds(u64 value, out Duration result);
```

[Source](../../../standard_library/system.data/source/data.p#L869) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.duration_seconds`

```openc
export status duration_seconds(u64 value, out Duration result);
```

[Source](../../../standard_library/system.data/source/data.p#L875) · [Detailed contract](../../../standard_library/system.data/README.md)

### `system.data.duration_add`

```openc
export status duration_add(Duration left, Duration right, out Duration result);
```

[Source](../../../standard_library/system.data/source/data.p#L881) · [Detailed contract](../../../standard_library/system.data/README.md)

## system.document

[Detailed lifetime, limits and failure contract](../../../standard_library/system.document/README.md).

### `system.document.Document`

```openc
export resource Document {
    own ptr byte data;
    usize capacity;
    usize length;
    usize baseline_length;
    usize history_length;
    u64 revision;
    bool transaction;
    bool pending;
    bool undo_ready;
    bool redo_ready;
    usize change_before;
    usize change_after;
    u32 change_kind;
}
```

[Source](../../../standard_library/system.document/source/document.p#L5) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.Change`

```openc
export struct Change {
    u64 revision;
    usize before_bytes;
    usize after_bytes;
    u32 kind;
}
```

[Source](../../../standard_library/system.document/source/document.p#L21) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.create`

```openc
export status create(text initial, usize capacity, out Document result);
```

[Source](../../../standard_library/system.document/source/document.p#L53) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.close`

```openc
export void close(own Document value);
```

[Source](../../../standard_library/system.document/source/document.p#L65) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.revision`

```openc
export u64 revision(ref const Document value);
```

[Source](../../../standard_library/system.document/source/document.p#L67) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.snapshot`

```openc
export status snapshot(ref const Document value, out text result);
```

[Source](../../../standard_library/system.document/source/document.p#L69) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.begin`

```openc
export status begin(ref Document value, u64 expected);
```

[Source](../../../standard_library/system.document/source/document.p#L78) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.edit`

```openc
export status edit(ref Document value, u64 expected, usize first, usize end, text replacement);
```

[Source](../../../standard_library/system.document/source/document.p#L86) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.commit`

```openc
export status commit(ref Document value, u64 expected);
```

[Source](../../../standard_library/system.document/source/document.p#L110) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.cancel`

```openc
export status cancel(ref Document value, u64 expected);
```

[Source](../../../standard_library/system.document/source/document.p#L123) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.undo`

```openc
export status undo(ref Document value, u64 expected);
```

[Source](../../../standard_library/system.document/source/document.p#L149) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.redo`

```openc
export status redo(ref Document value, u64 expected);
```

[Source](../../../standard_library/system.document/source/document.p#L150) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.observe`

```openc
export status observe(ref const Document value, u64 since, out Change result);
```

[Source](../../../standard_library/system.document/source/document.p#L152) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.save`

```openc
export status save(ref const Document value, u64 expected, text path, bool replace);
```

[Source](../../../standard_library/system.document/source/document.p#L166) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.load`

```openc
export status load(text path, usize capacity, out Document result);
```

[Source](../../../standard_library/system.document/source/document.p#L179) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.FileWatch`

```openc
export resource FileWatch {
    own ptr byte data;
    text path;
    usize capacity;
    usize length;
    u64 revision;
    bool present;
    bool cancelled;
}
```

[Source](../../../standard_library/system.document/source/watch.p#L5) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.FileChange`

```openc
export struct FileChange {
    u64 revision;
    u32 kind;
    usize before_bytes;
    usize after_bytes;
}
```

[Source](../../../standard_library/system.document/source/watch.p#L15) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.watch`

```openc
export status watch(text path, usize capacity, out FileWatch result);
```

[Source](../../../standard_library/system.document/source/watch.p#L80) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.watch_close`

```openc
export void watch_close(own FileWatch value);
```

[Source](../../../standard_library/system.document/source/watch.p#L94) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.watch_revision`

```openc
export u64 watch_revision(ref const FileWatch value);
```

[Source](../../../standard_library/system.document/source/watch.p#L95) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.watch_cancel`

```openc
export status watch_cancel(ref FileWatch value);
```

[Source](../../../standard_library/system.document/source/watch.p#L97) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.watch_snapshot`

```openc
export status watch_snapshot(ref const FileWatch value, out text result);
```

[Source](../../../standard_library/system.document/source/watch.p#L102) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.watch_poll`

```openc
export status watch_poll(ref FileWatch value, out FileChange result);
```

[Source](../../../standard_library/system.document/source/watch.p#L112) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.save_checked`

```openc
export status save_checked(ref const Document value, u64 expected, ref FileWatch observed, u64 expected_file);
```

[Source](../../../standard_library/system.document/source/watch.p#L135) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.json_snapshot`

```openc
export status json_snapshot(ref const Document value, usize byte_limit, usize node_limit, usize depth_limit, out data.JsonDocument result);
```

[Source](../../../standard_library/system.document/source/json.p#L4) · [Detailed contract](../../../standard_library/system.document/README.md)

### `system.document.json_apply`

```openc
export status json_apply(ref Document value, u64 expected, ref const data.JsonDocument json, usize byte_limit);
```

[Source](../../../standard_library/system.document/source/json.p#L10) · [Detailed contract](../../../standard_library/system.document/README.md)

## system.http

[Detailed lifetime, limits and failure contract](../../../standard_library/system.http/README.md).

### `system.http.Options`

```openc
export struct Options {
    u32 timeout_ms;
    usize byte_limit;
    usize cancel_event;
    bool allow_http;
}
```

[Source](../../../standard_library/system.http/source/http.p#L5) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.CancelSignal`

```openc
export resource CancelSignal {
    usize handle;
}
```

[Source](../../../standard_library/system.http/source/http.p#L12) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.defaults`

```openc
export Options defaults();
```

[Source](../../../standard_library/system.http/source/http.p#L45) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.open_cancel_signal`

```openc
export status open_cancel_signal(text name, out CancelSignal result);
```

[Source](../../../standard_library/system.http/source/http.p#L47) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.cancel_signal_handle`

```openc
export usize cancel_signal_handle(ref const CancelSignal value);
```

[Source](../../../standard_library/system.http/source/http.p#L66) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.cancel_signal_destroy`

```openc
export void cancel_signal_destroy(own CancelSignal value);
```

[Source](../../../standard_library/system.http/source/http.p#L68) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.get`

```openc
export status get(text url, Options options, out u32 response_code, out memory.Bytes response);
```

[Source](../../../standard_library/system.http/source/http.p#L172) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.download`

```openc
export status download(text url, text destination, bool replace, Options options, out usize count);
```

[Source](../../../standard_library/system.http/source/http.p#L221) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.Request`

```openc
export struct Request {
    u64 connection;
    text method;
    text target;
    bool keep_alive;
}
```

[Source](../../../standard_library/system.http/source/server.p#L5) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.Event`

```openc
export resource Event {
    own ptr byte backing;
    u32 kind;
    Request request;
    u32 error;
}
```

[Source](../../../standard_library/system.http/source/server.p#L12) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.event_destroy`

```openc
export void event_destroy(own Event event);
```

[Source](../../../standard_library/system.http/source/server.p#L21) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.listen`

```openc
export status listen(u16 port, bool loopback_only, usize connections, u32 timeout_ms, out net.Server server);
```

[Source](../../../standard_library/system.http/source/server.p#L23) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.poll`

```openc
export status poll(ref net.Server server, u32 wait_ms, out Event event);
```

[Source](../../../standard_library/system.http/source/server.p#L105) · [Detailed contract](../../../standard_library/system.http/README.md)

### `system.http.respond`

```openc
export status respond(ref net.Server server, Request request, u32 code, text content_type, ref const memory.Bytes body, bool close_after);
```

[Source](../../../standard_library/system.http/source/server.p#L135) · [Detailed contract](../../../standard_library/system.http/README.md)

## system.net

[Detailed lifetime, limits and failure contract](../../../standard_library/system.net/README.md).

### `system.net.Server`

```openc
export resource Server {
    own ptr byte slots;
    own ptr byte buffers;
    usize completion;
    usize listener;
    usize capacity;
    usize read_limit;
    usize write_limit;
    usize pending;
    u32 timeout_ms;
    u64 scanned;
    usize sweep_index;
    usize sweep_remaining;
    bool active;
}
```

[Source](../../../standard_library/system.net/source/net.p#L3) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.Event`

```openc
export struct Event {
    u32 kind;
    u64 connection;
    usize available;
    u32 error;
}
```

[Source](../../../standard_library/system.net/source/net.p#L19) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.cancel`

```openc
export status cancel(ref Server server, u64 connection);
```

[Source](../../../standard_library/system.net/source/net.p#L103) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.close`

```openc
export void close(own Server server);
```

[Source](../../../standard_library/system.net/source/net.p#L114) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.listen`

```openc
export status listen(u16 port, bool loopback_only, usize capacity, usize read_limit, usize write_limit, u32 timeout_ms, out Server server);
```

[Source](../../../standard_library/system.net/source/net.p#L137) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.local_port`

```openc
export status local_port(ref Server server, out u16 port);
```

[Source](../../../standard_library/system.net/source/net.p#L174) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.receive_more`

```openc
export status receive_more(ref Server server, u64 connection, bool reset);
```

[Source](../../../standard_library/system.net/source/net.p#L183) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.read`

```openc
export status read(ref Server server, u64 connection, out memory.Bytes bytes);
```

[Source](../../../standard_library/system.net/source/net.p#L190) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.send`

```openc
export status send(ref Server server, u64 connection, ref const memory.Bytes bytes, bool close_after);
```

[Source](../../../standard_library/system.net/source/net.p#L200) · [Detailed contract](../../../standard_library/system.net/README.md)

### `system.net.poll`

```openc
export status poll(ref Server server, u32 wait_ms, out Event event);
```

[Source](../../../standard_library/system.net/source/net.p#L211) · [Detailed contract](../../../standard_library/system.net/README.md)

## system.numeric

[Detailed lifetime, limits and failure contract](../../../standard_library/system.numeric/README.md).

### `system.numeric.parse_f64`

```openc
export status parse_f64(text value, out f64 result);
```

[Source](../../../standard_library/system.numeric/source/numeric.p#L208) · [Detailed contract](../../../standard_library/system.numeric/README.md)

### `system.numeric.format_f64`

```openc
export status format_f64(f64 value, out text result);
```

[Source](../../../standard_library/system.numeric/source/numeric.p#L309) · [Detailed contract](../../../standard_library/system.numeric/README.md)

## system.script

[Detailed lifetime, limits and failure contract](../../../standard_library/system.script/README.md).

### `system.script.fail`

```openc
export void fail(text message);
```

[Source](../../../standard_library/system.script/source/script.p#L10) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.print`

```openc
export void print(text value);
```

[Source](../../../standard_library/system.script/source/script.p#L15) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.println`

```openc
export void println(text value);
```

[Source](../../../standard_library/system.script/source/script.p#L16) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.input`

```openc
export text input(text prompt);
```

[Source](../../../standard_library/system.script/source/script.p#L18) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.read`

```openc
export text read(text path);
```

[Source](../../../standard_library/system.script/source/script.p#L29) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.open-9b4b592ac88a`

```openc
export File open(text path);
```

[Source](../../../standard_library/system.script/source/script.p#L37) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.open-7ef13df4f8fb`

```openc
export File open(text path, text mode);
```

[Source](../../../standard_library/system.script/source/script.p#L45) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.write-10acfd7bd938`

```openc
export void write(text path, text value);
```

[Source](../../../standard_library/system.script/source/script.p#L70) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.write-80da0da43ab6`

```openc
export void write(text path, ref const Bytes value);
```

[Source](../../../standard_library/system.script/source/script.p#L75) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.append`

```openc
export void append(text path, text value);
```

[Source](../../../standard_library/system.script/source/script.p#L82) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.argument`

```openc
export text argument(usize index);
```

[Source](../../../standard_library/system.script/source/script.p#L91) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.argument_count`

```openc
export usize argument_count();
```

[Source](../../../standard_library/system.script/source/script.p#L92) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.directory`

```openc
export text directory();
```

[Source](../../../standard_library/system.script/source/script.p#L93) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.environment`

```openc
export text environment(text name);
```

[Source](../../../standard_library/system.script/source/script.p#L95) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.download-319e69e2ae8e`

```openc
export Bytes download(text url);
```

[Source](../../../standard_library/system.script/source/script.p#L119) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.download-dcb870dbc252`

```openc
export void download(text url, text destination, bool replace);
```

[Source](../../../standard_library/system.script/source/script.p#L133) · [Detailed contract](../../../standard_library/system.script/README.md)

### `system.script.download-91d5b2809fe3`

```openc
export void download(text url, text destination);
```

[Source](../../../standard_library/system.script/source/script.p#L140) · [Detailed contract](../../../standard_library/system.script/README.md)

## system.task

[Detailed lifetime, limits and failure contract](../../../standard_library/system.task/README.md).

### `system.task.Task`

```openc
export resource Task { own ptr byte state; }
```

[Source](../../../standard_library/system.task/source/task.p#L4) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.State`

```openc
export struct State {
    bool running;
    bool finished;
    bool input_ready;
    bool stdout_closed;
    bool stderr_closed;
    i32 exit_code;
}
```

[Source](../../../standard_library/system.task/source/task.p#L6) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.start`

```openc
export status start(text program, const text[] arguments, text directory, const text[] variables,
    u32 timeout_ms, usize output_limit, usize memory_limit, out Task result);
```

[Source](../../../standard_library/system.task/source/task.p#L234) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.poll`

```openc
export status poll(ref Task value, u32 wait_ms, out State result);
```

[Source](../../../standard_library/system.task/source/task.p#L299) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.read_chunk`

```openc
export status read_chunk(ref Task value, bool diagnostic, ref memory.Bytes buffer, out usize received);
```

[Source](../../../standard_library/system.task/source/task.p#L321) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.write_chunk`

```openc
export status write_chunk(ref Task value, ref const memory.Bytes buffer, usize count);
```

[Source](../../../standard_library/system.task/source/task.p#L342) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.end_input`

```openc
export status end_input(ref Task value);
```

[Source](../../../standard_library/system.task/source/task.p#L365) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.cancel`

```openc
export status cancel(ref Task value);
```

[Source](../../../standard_library/system.task/source/task.p#L375) · [Detailed contract](../../../standard_library/system.task/README.md)

### `system.task.close`

```openc
export void close(own Task value);
```

[Source](../../../standard_library/system.task/source/task.p#L381) · [Detailed contract](../../../standard_library/system.task/README.md)

## system.utility

[Detailed lifetime, limits and failure contract](../../../standard_library/system.utility/README.md).

### `system.utility.Instant`

```openc
export struct Instant { u64 milliseconds; }
```

[Source](../../../standard_library/system.utility/source/utility.p#L4) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.Deadline`

```openc
export struct Deadline { u64 monotonic_milliseconds; }
```

[Source](../../../standard_library/system.utility/source/utility.p#L5) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.WallTime`

```openc
export struct WallTime { i64 unix_milliseconds; }
```

[Source](../../../standard_library/system.utility/source/utility.p#L6) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.byte_limit`

```openc
export usize byte_limit();
```

[Source](../../../standard_library/system.utility/source/utility.p#L13) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.deadline_limit_ms`

```openc
export u64 deadline_limit_ms();
```

[Source](../../../standard_library/system.utility/source/utility.p#L14) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.sleep_limit_ms`

```openc
export u64 sleep_limit_ms();
```

[Source](../../../standard_library/system.utility/source/utility.p#L15) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.monotonic`

```openc
export Instant monotonic();
```

[Source](../../../standard_library/system.utility/source/utility.p#L21) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.elapsed`

```openc
export status elapsed(Instant start, out u64 milliseconds);
```

[Source](../../../standard_library/system.utility/source/utility.p#L23) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.deadline`

```openc
export status deadline(u64 milliseconds, out Deadline result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L28) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.remaining`

```openc
export u64 remaining(Deadline value);
```

[Source](../../../standard_library/system.utility/source/utility.p#L36) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.expired`

```openc
export bool expired(Deadline value);
```

[Source](../../../standard_library/system.utility/source/utility.p#L41) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.wall_time`

```openc
export status wall_time(out WallTime result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L43) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.sleep`

```openc
export status sleep(u64 milliseconds);
```

[Source](../../../standard_library/system.utility/source/utility.p#L52) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.random_bytes`

```openc
export status random_bytes(usize count, out memory.Bytes result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L57) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.hex_encode`

```openc
export status hex_encode(ref const memory.Bytes value, out text result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L74) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.hex_decode`

```openc
export status hex_decode(text value, out memory.Bytes result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L84) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.base64_encode`

```openc
export status base64_encode(ref const memory.Bytes value, out text result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L108) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.base64_decode`

```openc
export status base64_decode(text value, out memory.Bytes result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L125) · [Detailed contract](../../../standard_library/system.utility/README.md)

### `system.utility.sha256`

```openc
export status sha256(ref const memory.Bytes value, out memory.Bytes result);
```

[Source](../../../standard_library/system.utility/source/utility.p#L167) · [Detailed contract](../../../standard_library/system.utility/README.md)
