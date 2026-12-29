import system.memory;

resource Packet { own memory.Bytes backing; }

status make(out Packet result) {
    memory.Bytes bytes;
    status allocated = memory.allocate(8, out bytes);
    if !allocated.ok { return allocated; }
    result = Packet{own backing = bytes};
    return status{code = 0};
}

void packet_destroy(own Packet value) { memory.bytes_destroy(value.backing); }

i32 main() {
    Packet value;
    status created = make(out value);
    if !created.ok { return 1; }
    scope packet_destroy(value);
    return 0;
}
