import system.io;
unsafe i32 main() {
Sh28Session session = sh28_session_create(); if !session.valid { return 1; }
usize baseline_count = session.allocation_count; usize baseline_bytes = session.allocation_bytes;
usize iteration = 0;
while iteration < 12000 {
ptr byte allocation = sh28_allocate(session, 64); if allocation == null { return 2; }
if !sh28_release_allocation(session, resolution_pointer_encode(allocation)) { return 3; }
if session.allocation_count != baseline_count || session.allocation_bytes != baseline_bytes { return 4; }
iteration = iteration + 1;
}
ptr byte aligned_base = sh28_allocate(session, 128); if aligned_base == null { return 5; }
usize address = resolution_pointer_encode(aligned_base);
usize aligned = address + ((cast(usize, 64) - (address & cast(usize, 63))) & cast(usize, 63));
write_usize(session.allocation_views, (session.allocation_count - 1) * size_of(usize), aligned);
ptr byte tail = sh28_allocate(session, 8); if tail == null { return 6; }
if !sh28_release_allocation(session, aligned) || !sh28_release_allocation(session, resolution_pointer_encode(tail)) { return 7; }
ptr byte large = sh28_allocate(session, 16777216); if large == null { return 8; }
usize remaining = 33554432 - session.allocation_bytes;
ptr byte rest = sh28_allocate(session, remaining); if rest == null { return 9; }
ptr byte denied_byte = sh28_allocate(session, 1); if denied_byte != null || session.valid { return 10; }
if !sh28_release_allocation(session, resolution_pointer_encode(large)) || !sh28_release_allocation(session, resolution_pointer_encode(rest)) { return 11; }
session.valid = true;
ptr byte excessive = sh28_allocate(session, 16777217); if excessive != null || session.valid { return 12; } session.valid = true;
while session.allocation_count < 8192 { if sh28_allocate(session, 0) == null { return 13; } }
ptr byte denied_slot = sh28_allocate(session, 0); if denied_slot != null || session.valid { return 14; }
while session.allocation_count > baseline_count {
usize owned = read_usize(session.allocation_views, baseline_count * size_of(usize));
if !sh28_release_allocation(session, owned) { return 15; }
}
session.valid = true;
if session.allocation_bytes != baseline_bytes || session.allocation_count != baseline_count { return 16; }
sh28_session_destroy(session);
io.println("12000 releases; aligned compaction; 16MiB/32MiB/8192 caps preserved"); return 0;
}
