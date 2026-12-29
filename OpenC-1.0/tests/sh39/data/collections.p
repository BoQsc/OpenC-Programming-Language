import system.data;
import system.io;

i32 main() {
    data.I64List list;
    status created = data.i64_list(10000, out list);
    if !created.ok { return 1; }
    scope data.i64_list_destroy(list);
    usize index = 10000;
    while index > 0 {
        index = index - 1;
        status added = data.i64_list_append(list, cast(i64, index) - 5000);
        if !added.ok { return 2; }
    }
    if data.i64_list_count(list) != 10000 || data.i64_list_capacity(list) != 10000 { return 3; }
    status full = data.i64_list_append(list, 0);
    if full.ok || full.code != 2 { return 4; }
    status excess = data.i64_list_reserve(list, 10001);
    if excess.ok || excess.code != 2 { return 5; }
    data.i64_list_sort(list);
    index = 0;
    while index < 10000 {
        i64 item;
        status selected = data.i64_list_at(list, index, out item);
        if !selected.ok { return 6; }
        if item != cast(i64, index) - 5000 { return 7; }
        index = index + 1;
    }
    i64 absent;
    status invalid = data.i64_list_at(list, 10000, out absent);
    if invalid.ok || invalid.code != 6 { return 8; }
    data.i64_list_clear(list);
    status empty = data.i64_list_pop(list, out absent);
    if empty.ok || empty.code != 1 { return 9; }
    status minimum = data.i64_list_append(list, -9223372036854775807 - 1);
    if !minimum.ok { return 10; }
    status maximum = data.i64_list_append(list, 9223372036854775807);
    if !maximum.ok { return 11; }
    data.i64_list_sort(list);
    i64 top;
    status popped = data.i64_list_pop(list, out top);
    if !popped.ok { return 12; }
    if top != 9223372036854775807 { return 13; }
    status replaced = data.i64_list_set(list, 0, 42);
    if !replaced.ok { return 14; }
    data.I64Map map;
    status mapped = data.i64_map(8192, out map);
    if !mapped.ok { return 15; }
    scope data.i64_map_destroy(map);
    index = 0;
    while index < 8192 {
        status inserted = data.i64_map_put(map, cast(i64, index) - 4096, cast(i64, index * 3));
        if !inserted.ok { return 16; }
        index = index + 1;
    }
    status overflow = data.i64_map_put(map, 99999, 1);
    if overflow.ok || overflow.code != 2 { return 17; }
    status updated = data.i64_map_put(map, 0, -42);
    if !updated.ok || data.i64_map_count(map) != 8192 { return 18; }
    index = 0;
    while index < 8192 {
        i64 item;
        status found = data.i64_map_get(map, cast(i64, index) - 4096, out item);
        if !found.ok { return 19; }
        i64 expected = cast(i64, index * 3);
        if index == 4096 { expected = -42; }
        if item != expected { return 20; }
        status removed = data.i64_map_remove(map, cast(i64, index) - 4096);
        if !removed.ok { return 21; }
        index = index + 1;
    }
    if data.i64_map_count(map) != 0 { return 22; }
    status missing = data.i64_map_get(map, 0, out absent);
    if missing.ok || missing.code != 1 { return 23; }
    index = 0;
    while index < 20000 {
        status inserted = data.i64_map_put(map, cast(i64, index), 7);
        if !inserted.ok { return 24; }
        status removed = data.i64_map_remove(map, cast(i64, index));
        if !removed.ok { return 25; }
        index = index + 1;
    }
    data.I64Set set;
    status set_created = data.i64_set(2, out set);
    if !set_created.ok { return 26; }
    scope data.i64_set_destroy(set);
    status first = data.i64_set_add(set, -1);
    if !first.ok { return 27; }
    status duplicate = data.i64_set_add(set, -1);
    if !duplicate.ok || data.i64_set_count(set) != 1 { return 28; }
    status second = data.i64_set_add(set, 0);
    if !second.ok { return 29; }
    status third = data.i64_set_add(set, 1);
    if third.ok || third.code != 2 { return 30; }
    if !data.i64_set_contains(set, -1) || data.i64_set_contains(set, 1) { return 31; }
    status deleted = data.i64_set_remove(set, -1);
    if !deleted.ok || data.i64_set_contains(set, -1) { return 32; }
    data.i64_set_clear(set);
    data.i64_map_clear(map);
    status minimum_key = data.i64_map_put(map, -9223372036854775807 - 1, 123);
    if !minimum_key.ok { return 36; }
    status maximum_key = data.i64_map_put(map, 9223372036854775807, 456);
    if !maximum_key.ok { return 37; }
    i64 extreme;
    status extreme_found = data.i64_map_get(map, -9223372036854775807 - 1, out extreme);
    if !extreme_found.ok { return 38; }
    if extreme != 123 { return 39; }
    status other_extreme = data.i64_map_get(map, 9223372036854775807, out extreme);
    if !other_extreme.ok { return 40; }
    if extreme != 456 { return 41; }
    data.I64List zero;
    status zero_created = data.i64_list(0, out zero);
    if !zero_created.ok { return 33; }
    scope data.i64_list_destroy(zero);
    data.i64_list_sort(zero);
    status zero_added = data.i64_list_append(zero, 1);
    if zero_added.ok || zero_added.code != 2 { return 34; }
    data.I64Map excessive;
    status denied = data.i64_map(131073, out excessive);
    if denied.ok { data.i64_map_destroy(excessive); return 35; }
    data.I64List too_many;
    status too_many_created = data.i64_list(1048577, out too_many);
    if too_many_created.ok { data.i64_list_destroy(too_many); return 42; }
    io.println("collections: 10000 sorted; 8192 mapped; 20000 churn; bounds preserved");
    return 0;
}
