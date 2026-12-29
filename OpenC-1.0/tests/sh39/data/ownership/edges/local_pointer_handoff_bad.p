import system.memory;

resource Packet { own ptr byte backing; }
external(c, "oc_memory_release") void release(own ptr byte value);
void packet_destroy(own Packet value) { release(value.backing); }

status make(out Packet result) {
    memory.Bytes bytes;
    status allocated = memory.allocate(8, out bytes);
    if !allocated.ok { return allocated; }
    ptr byte copied = bytes.data;
    result = Packet{own backing = copied};
    return status{code = 0};
}

i32 main() {
    Packet value;
    status created = make(out value);
    if !created.ok { return 1; }
    scope packet_destroy(value);
    return 0;
}
