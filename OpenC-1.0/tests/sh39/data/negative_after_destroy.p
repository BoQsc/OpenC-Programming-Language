import system.data;

i32 main() {
    data.I64List list;
    status created = data.i64_list(2, out list);
    if !created.ok { return 1; }
    data.i64_list_destroy(list);
    status added = data.i64_list_append(list, 1);
    if !added.ok { return 2; }
    return 0;
}
