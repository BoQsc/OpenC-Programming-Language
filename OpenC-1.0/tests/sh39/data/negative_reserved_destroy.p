import system.data;

i32 main() {
    data.I64Set set;
    status created = data.i64_set(2, out set);
    if !created.ok { return 1; }
    scope data.i64_set_destroy(set);
    data.i64_set_destroy(set);
    return 0;
}
