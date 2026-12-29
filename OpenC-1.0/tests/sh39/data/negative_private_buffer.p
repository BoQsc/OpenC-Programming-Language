import system.data;

i32 main() {
    data.I64List list;
    status created = data.i64_list(2, out list);
    if !created.ok { return 1; }
    scope data.i64_list_destroy(list);
    ptr byte escaped = data.collection_buffer(list.handle);
    if escaped == null { return 2; }
    return 0;
}
