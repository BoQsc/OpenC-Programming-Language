import system.memory;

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

export struct Event {
    u32 kind;
    u64 connection;
    usize available;
    u32 error;
}

external(c, "oc_memory_allocate") own ptr byte allocate_native(usize count, usize alignment);
external(c, "oc_memory_release") void release_native(own ptr byte data);
external(c, "WSAStartup") unsafe i32 startup(u32 version, ptr byte data);
external(c, "WSACleanup") unsafe i32 cleanup();
external(c, "WSASocketW") unsafe usize socket_create(i32 family, i32 kind, i32 protocol, ptr byte information, u32 group, u32 flags);
external(c, "bind") unsafe i32 socket_bind(usize socket, ptr const byte address, i32 length);
external(c, "listen") unsafe i32 socket_listen(usize socket, i32 backlog);
external(c, "setsockopt") unsafe i32 socket_option(usize socket, i32 level, i32 option, ptr const byte data, i32 length);
external(c, "getsockname") unsafe i32 socket_name(usize socket, ptr byte address, ptr i32 length);
external(c, "closesocket") unsafe i32 socket_close(usize socket);
external(c, "WSAGetLastError") unsafe i32 socket_error();
external(c, "AcceptEx") unsafe i32 socket_accept(usize listener, usize child, ptr byte addresses, u32 initial, u32 local_length, u32 remote_length, ptr u32 received, ptr byte overlapped);
external(c, "WSARecv") unsafe i32 socket_receive(usize socket, ptr byte buffers, u32 count, ptr u32 received, ptr u32 flags, ptr byte overlapped, usize callback);
external(c, "WSASend") unsafe i32 socket_send(usize socket, ptr byte buffers, u32 count, ptr u32 sent, u32 flags, ptr byte overlapped, usize callback);
external(c, "CreateIoCompletionPort") unsafe usize completion_create(usize file, usize port, usize key, u32 concurrency);
external(c, "GetQueuedCompletionStatus") unsafe i32 completion_next(usize port, ptr u32 transferred, ptr usize key, ptr usize overlapped, u32 timeout);
external(c, "CloseHandle") unsafe i32 handle_close(usize handle);
external(c, "GetTickCount64") unsafe u64 ticks();
external(c, "GetLastError") unsafe u32 last_error();

unsafe ptr byte slot_at(ref const Server server, usize index) { return server.slots + index * 128; }
unsafe usize pointer_bits(ptr byte value) { return *reinterpret(ptr usize, &value); }
unsafe ptr byte pointer_from_bits(usize value) { ptr byte result = null; *reinterpret(ptr usize, &result) = value; return result; }
unsafe ptr byte buffer_at(ref const Server server, usize index) {
    ptr byte page = pointer_from_bits(memory.load_usize(server.buffers + (index / 64) * 8));
    return page + (index % 64) * (server.read_limit + server.write_limit + 64);
}
unsafe usize slot_state(ptr const byte slot) { return memory.load_usize(slot + 40); }
unsafe u64 slot_token(ptr const byte slot, usize index) { return cast(u64, memory.load_usize(slot + 72)) * 4096 + cast(u64, index); }
unsafe void zero_overlap(ptr byte slot) {
    memory.store_usize(slot, 0); memory.store_usize(slot + 8, 0);
    memory.store_usize(slot + 16, 0); memory.store_usize(slot + 24, 0);
}
unsafe status find_slot(ref Server server, u64 token, out usize index) {
    usize selected = cast(usize, token % 4096);
    if !server.active || selected >= server.capacity { return status{code = 2}; }
    ptr byte slot = slot_at(server, selected);
    usize state = slot_state(slot);
    if state < 2 || state > 4 || slot_token(slot, selected) != token { return status{code = 2}; }
    index = selected; return status{code = 0};
}
unsafe status post_accept(ref Server server, usize index) {
    ptr byte slot = slot_at(server, index);
    usize child = socket_create(2, 1, 6, null, 0, 1);
    if child == ~cast(usize, 0) { memory.store_usize(slot + 40, 0); return status{code = 3}; }
    memory.store_usize(slot + 32, child); memory.store_usize(slot + 40, 1);
    memory.store_usize(slot + 48, 0); memory.store_usize(slot + 56, 0); memory.store_usize(slot + 64, 0);
    usize generation = memory.load_usize(slot + 72);
    if generation >= 4503599627370495 { socket_close(child); memory.store_usize(slot + 40, 0); return status{code = 5}; }
    memory.store_usize(slot + 72, generation + 1); zero_overlap(slot);
    u32 received = 0;
    i32 posted = socket_accept(server.listener, child, buffer_at(server, index) + server.read_limit + server.write_limit, 0, 32, 32, &received, slot);
    if posted == 0 && socket_error() != 997 {
        socket_close(child); memory.store_usize(slot + 40, 0); return status{code = 3};
    }
    server.pending = server.pending + 1; return status{code = 0};
}
unsafe status post_receive(ref Server server, usize index) {
    ptr byte slot = slot_at(server, index); usize used = memory.load_usize(slot + 48);
    if used >= server.read_limit { return status{code = 5}; }
    zero_overlap(slot); memory.store_usize(slot + 88, server.read_limit - used);
    memory.store_usize(slot + 96, pointer_bits(buffer_at(server, index) + used));
    memory.store_usize(slot + 104, 0); memory.store_usize(slot + 40, 2);
    i32 posted = socket_receive(memory.load_usize(slot + 32), slot + 88, 1, reinterpret(ptr u32, slot + 108), reinterpret(ptr u32, slot + 104), slot, 0);
    if posted != 0 && socket_error() != 997 { memory.store_usize(slot + 40, 3); return status{code = 3}; }
    server.pending = server.pending + 1; return status{code = 0};
}
unsafe status post_send(ref Server server, usize index) {
    ptr byte slot = slot_at(server, index); usize sent = memory.load_usize(slot + 56); usize count = memory.load_usize(slot + 64);
    zero_overlap(slot); memory.store_usize(slot + 88, count - sent);
    memory.store_usize(slot + 96, pointer_bits(buffer_at(server, index) + server.read_limit + sent));
    memory.store_usize(slot + 40, 4);
    i32 posted = socket_send(memory.load_usize(slot + 32), slot + 88, 1, reinterpret(ptr u32, slot + 108), 0, slot, 0);
    if posted != 0 && socket_error() != 997 { memory.store_usize(slot + 40, 3); return status{code = 3}; }
    server.pending = server.pending + 1; return status{code = 0};
}

export status cancel(ref Server server, u64 connection) {
    unsafe {
        usize index; status found = find_slot(server, connection, out index); if !found.ok { return found; }
        ptr byte slot = slot_at(server, index); usize state = slot_state(slot);
        socket_close(memory.load_usize(slot + 32)); memory.store_usize(slot + 32, 0);
        memory.store_usize(slot + 40, 5);
        if state == 3 { return post_accept(server, index); }
        return status{code = 0};
    }
}

export void close(own Server server) {
    unsafe {
        if server.active {
            server.active = false; socket_close(server.listener);
            usize index = 0;
            while index < server.capacity {
                ptr byte slot = slot_at(server, index); usize state = slot_state(slot);
                if state >= 1 && state <= 4 { socket_close(memory.load_usize(slot + 32)); }
                index = index + 1;
            }
            while server.pending > 0 {
                u32 transferred = 0; usize key = 0; usize overlapped = 0;
                completion_next(server.completion, &transferred, &key, &overlapped, 1000);
                if overlapped != 0 { server.pending = server.pending - 1; }
            }
            handle_close(server.completion); cleanup();
        }
        usize page = 0;
        while page < (server.capacity + 63) / 64 { release_native(pointer_from_bits(memory.load_usize(server.buffers + page * 8))); page = page + 1; }
        release_native(server.buffers); release_native(server.slots);
    }
}

export status listen(u16 port, bool loopback_only, usize capacity, usize read_limit, usize write_limit, u32 timeout_ms, out Server server) {
    if capacity == 0 || capacity > 4096 || read_limit < 1024 || read_limit > 65536 || write_limit < 1024 || write_limit > 65536 ||
        timeout_ms < 100 || timeout_ms > 300000 || capacity * (read_limit + write_limit + 192) > 134217728 { return status{code = 2}; }
    memory.Bytes scratch; status allocated = memory.allocate(512, out scratch); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(scratch); memory.clear(scratch);
    unsafe {
        if startup(514, scratch.data) != 0 { return status{code = 3}; }
        memory.clear(scratch);
        usize listener = socket_create(2, 1, 6, null, 0, 1);
        if listener == ~cast(usize, 0) { cleanup(); return status{code = 3}; }
        memory.store_usize(scratch.data, 2); *(scratch.data + 2) = cast(byte, port / 256); *(scratch.data + 3) = cast(byte, port % 256);
        if loopback_only { *(scratch.data + 4) = cast(byte, 127); *(scratch.data + 7) = cast(byte, 1); }
        u32 exclusive = 1;
        if socket_option(listener, 65535, -5, reinterpret(ptr const byte, &exclusive), 4) != 0 ||
            socket_bind(listener, scratch.data, 16) != 0 || socket_listen(listener, 2147483647) != 0 {
            socket_close(listener); cleanup(); return status{code = 3};
        }
        usize completion = completion_create(~cast(usize, 0), 0, 0, 1);
        if completion == 0 { socket_close(listener); cleanup(); return status{code = 3}; }
        if completion_create(listener, completion, 0, 1) == 0 { handle_close(completion); socket_close(listener); cleanup(); return status{code = 3}; }
        ptr byte slots = allocate_native(capacity * 128, 8);
        usize cursor = 0; while cursor < capacity * 128 { *(slots + cursor) = cast(byte, 0); cursor = cursor + 1; }
        usize pages = (capacity + 63) / 64; ptr byte buffers = allocate_native(pages * 8, 8);
        usize page = 0;
        while page < pages {
            usize count = capacity - page * 64; if count > 64 { count = 64; }
            ptr byte page_memory = allocate_native(count * (read_limit + write_limit + 64), 8);
            memory.store_usize(buffers + page * 8, pointer_bits(page_memory)); page = page + 1;
        }
        Server result = Server{own slots = slots, own buffers = buffers, completion = completion, listener = listener,
            capacity = capacity, read_limit = read_limit, write_limit = write_limit, pending = 0, timeout_ms = timeout_ms, scanned = ticks(), sweep_index = 0, sweep_remaining = 0, active = true};
        usize index = 0;
        while index < capacity { status posted = post_accept(result, index); if !posted.ok { close(result); return posted; } index = index + 1; }
        server = result; return status{code = 0};
    }
}

export status local_port(ref Server server, out u16 port) {
    if !server.active { return status{code = 2}; }
    memory.Bytes address; status allocated = memory.allocate(16, out address); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(address);
    unsafe { i32 length = 16; if socket_name(server.listener, address.data, &length) != 0 { return status{code = 3}; }
        port = cast(u16, cast(u32, *(address.data + 2)) * 256 + cast(u32, *(address.data + 3))); }
    return status{code = 0};
}

export status receive_more(ref Server server, u64 connection, bool reset) {
    unsafe { usize index; status found = find_slot(server, connection, out index); if !found.ok { return found; }
        ptr byte slot = slot_at(server, index); if slot_state(slot) != 3 { return status{code = 2}; }
        if reset { memory.store_usize(slot + 48, 0); memory.store_usize(slot + 80, cast(usize, ticks() + server.timeout_ms)); }
        return post_receive(server, index); }
}

export status read(ref Server server, u64 connection, out memory.Bytes bytes) {
    unsafe { usize index; status found = find_slot(server, connection, out index); if !found.ok { return found; }
        ptr byte slot = slot_at(server, index); if slot_state(slot) != 3 { return status{code = 2}; }
        usize count = memory.load_usize(slot + 48);
        memory.Bytes result; status allocated = memory.allocate(count, out result); if !allocated.ok { return allocated; }
        usize cursor = 0; ptr byte source = buffer_at(server, index);
        while cursor < count { *(result.data + cursor) = *(source + cursor); cursor = cursor + 1; }
        bytes = result; return status{code = 0}; }
}

export status send(ref Server server, u64 connection, ref const memory.Bytes bytes, bool close_after) {
    if bytes.length == 0 || bytes.length > server.write_limit { return status{code = 5}; }
    unsafe { usize index; status found = find_slot(server, connection, out index); if !found.ok { return found; }
        ptr byte slot = slot_at(server, index); if slot_state(slot) != 3 { return status{code = 2}; }
        ptr byte destination = buffer_at(server, index) + server.read_limit; usize cursor = 0;
        while cursor < bytes.length { *(destination + cursor) = *(bytes.data + cursor); cursor = cursor + 1; }
        memory.store_usize(slot + 56, 0); memory.store_usize(slot + 64, bytes.length);
        memory.store_usize(slot + 112, 0); if close_after { memory.store_usize(slot + 112, 1); }
        memory.store_usize(slot + 80, cast(usize, ticks() + server.timeout_ms)); return post_send(server, index); }
}

export status poll(ref Server server, u32 wait_ms, out Event event) {
    if !server.active || wait_ms > 1000 { return status{code = 2}; }
    unsafe {
        u64 now = ticks();
        if now - server.scanned >= 100 && server.sweep_remaining == 0 { server.scanned = now; server.sweep_index = 0; server.sweep_remaining = server.capacity; }
        if server.sweep_remaining > 0 {
            while server.sweep_remaining > 0 {
                usize sweep_index = server.sweep_index; server.sweep_index = server.sweep_index + 1; server.sweep_remaining = server.sweep_remaining - 1;
                ptr byte expired = slot_at(server, sweep_index); usize state = slot_state(expired);
                if state >= 2 && state <= 4 && now >= cast(u64, memory.load_usize(expired + 80)) {
                    u64 expired_token = slot_token(expired, sweep_index); status cancelled = cancel(server, expired_token);
                    if !cancelled.ok { return cancelled; }
                    event = Event{kind = 5, connection = expired_token, available = 0, error = 0}; return status{code = 0};
                }
            }
        }
        u32 transferred = 0; usize key = 0; usize overlapped = 0;
        i32 completed = completion_next(server.completion, &transferred, &key, &overlapped, wait_ms);
        u32 completion_error = 0; if completed == 0 { completion_error = last_error(); }
        if overlapped == 0 { if completed == 0 && completion_error == 258 { return status{code = 1}; } return status{code = 3}; }
        usize base = pointer_bits(server.slots);
        if overlapped < base { return status{code = 3}; }
        usize offset = overlapped - base;
        if offset % 128 != 0 || offset / 128 >= server.capacity || server.pending == 0 { return status{code = 3}; }
        usize completed_index = offset / 128; ptr byte slot = slot_at(server, completed_index); usize completed_state = slot_state(slot); u64 token = slot_token(slot, completed_index);
        server.pending = server.pending - 1;
        if completed_state == 5 { status posted = post_accept(server, completed_index); if !posted.ok { return posted; } return status{code = 1}; }
        if completed == 0 || (completed_state == 2 && transferred == 0) {
            socket_close(memory.load_usize(slot + 32)); status posted = post_accept(server, completed_index); if !posted.ok { return posted; }
            event = Event{kind = 4, connection = token, available = 0, error = completion_error}; return status{code = 0};
        }
        if completed_state == 1 {
            usize child = memory.load_usize(slot + 32); usize listener = server.listener;
            if socket_option(child, 65535, 28683, reinterpret(ptr const byte, &listener), 8) != 0 || completion_create(child, server.completion, completed_index + 1, 1) == 0 {
                socket_close(child); status posted = post_accept(server, completed_index); if !posted.ok { return posted; } return status{code = 1};
            }
            u32 enabled = 1; socket_option(child, 6, 1, reinterpret(ptr const byte, &enabled), 4);
            u32 socket_buffer = 8192; socket_option(child, 65535, 4097, reinterpret(ptr const byte, &socket_buffer), 4);
            socket_option(child, 65535, 4098, reinterpret(ptr const byte, &socket_buffer), 4);
            memory.store_usize(slot + 80, cast(usize, ticks() + server.timeout_ms));
            status received = post_receive(server, completed_index); if !received.ok { memory.store_usize(slot + 40, 3); status cancelled = cancel(server, token); return received; }
            event = Event{kind = 1, connection = token, available = 0, error = 0}; return status{code = 0};
        }
        if completed_state == 2 {
            usize used = memory.load_usize(slot + 48) + cast(usize, transferred);
            if used > server.read_limit { return status{code = 3}; }
            memory.store_usize(slot + 48, used); memory.store_usize(slot + 40, 3);
            event = Event{kind = 2, connection = token, available = used, error = 0}; return status{code = 0};
        }
        if completed_state == 4 {
            usize sent = memory.load_usize(slot + 56) + cast(usize, transferred); usize count = memory.load_usize(slot + 64);
            if transferred == 0 || sent > count { memory.store_usize(slot + 40, 3); status cancelled = cancel(server, token); return status{code = 1}; }
            memory.store_usize(slot + 56, sent);
            if sent < count { status posted = post_send(server, completed_index); if !posted.ok { memory.store_usize(slot + 40, 3); status cancelled = cancel(server, token); } return status{code = 1}; }
            memory.store_usize(slot + 40, 3);
            if memory.load_usize(slot + 112) != 0 {
                socket_close(memory.load_usize(slot + 32)); status accepted = post_accept(server, completed_index); if !accepted.ok { return accepted; }
                event = Event{kind = 4, connection = token, available = sent, error = 0}; return status{code = 0};
            }
            event = Event{kind = 3, connection = token, available = sent, error = 0}; return status{code = 0};
        }
        return status{code = 3};
    }
}
