import system.data;

i32 main() {
    data.I64Map map;
    status created = data.i64_map(2, out map);
    if !created.ok { return 1; }
    data.i64_map_destroy(map);
    data.i64_map_destroy(map);
    return 0;
}
