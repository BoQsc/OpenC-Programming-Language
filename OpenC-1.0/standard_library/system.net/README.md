# system.net

Windows x64 bounded TCP server with IOCP completions, not per-client threads or
a blocking socket accept loop. There is no TLS implementation in this module.
See [HTTP protocol, ownership and qualification details](../system.http/README.md).

```c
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
export struct Event { u32 kind; u64 connection; usize available; u32 error; }
export status listen(u16 port, bool loopback_only, usize capacity, usize read_limit, usize write_limit, u32 timeout_ms, out Server server);
export status local_port(ref Server server, out u16 port);
export status poll(ref Server server, u32 wait_ms, out Event event);
export status read(ref Server server, u64 connection, out memory.Bytes bytes);
export status receive_more(ref Server server, u64 connection, bool reset);
export status send(ref Server server, u64 connection, ref const memory.Bytes bytes, bool close_after);
export status cancel(ref Server server, u64 connection);
export void close(own Server server);
```

Treat resource fields as implementation-owned; do not mutate them or borrow
their pointers. `listen` supports 1..4096 slots, 1..64 KiB read/write buffers,
100..300000 ms deadlines and <=128 MiB of fixed userspace slot/buffer storage.
The HTTP wrapper chooses 8 KiB reads and 16 KiB writes. Each slot contains one
128-byte native OVERLAPPED/WSABUF/state record, two fixed buffers and 64 bytes
of accept-address storage. Buffer pages hold at most 64 slots, keeping each
native allocation below 16 MiB even at maximum buffer sizes. A bounded native
pointer table owns the pages; no managed-array marshalling is involved.
All of these live until completion drain finishes.
Single-threaded API ownership is required: serialize calls on a given Server.

Poll events: opened (1, receive already posted), data (2), send completed (3),
closed (4), expired (5). Status 1 means no user event, not failure; other status
values follow the HTTP table. Once a data event arrives the slot is paused.
`read` makes an owned snapshot, released by `memory.bytes_destroy`. Partial
input is retained when `receive_more(..., false)` is called. `reset = true`
discards accumulated input and starts a fresh absolute request deadline.
`send` copies input before returning, supports one pending response, and resumes
partial sends without copying additional unbounded queues. After send-complete
the slot remains paused until the application calls `receive_more` or cancels.
With `close_after`, completion closes/recycles the connection and emits closed.

Connections are generation-tagged tokens, not raw socket handles. A reused
slot never makes an old token valid. Cancellation of an active I/O closes the
socket and recycles only after completion delivery. Cancellation of a paused
slot can immediately repost its accept. `close` consumes the owner, closes all
sockets, drains every pending accept/read/write completion, closes IOCP, balances
WSAStartup/WSACleanup and releases native buffers. Do not cancel by externally
closing the resource's raw handles.

This is a fixed-capacity, single-dispatch-thread foundation. Capacity includes
preposted accepts. The Windows TCP backlog and kernel socket buffering remain
OS resources. Long CPU work, synchronous clients and blocking file operations
belong off the dispatch thread. Future worker/multicore scheduling is not
implied by supporting many concurrent sockets. IOCP keeps the expensive wait
in Windows and avoids scanning every socket on every poll; only a periodic
deadline sweep scans slots.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.net.Server"></a>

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

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.Server.slots"></a>

### `system.net.Server.slots`

```openc
own ptr byte slots;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.buffers"></a>

### `system.net.Server.buffers`

```openc
own ptr byte buffers;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.completion"></a>

### `system.net.Server.completion`

```openc
usize completion;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.listener"></a>

### `system.net.Server.listener`

```openc
usize listener;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.capacity"></a>

### `system.net.Server.capacity`

```openc
usize capacity;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.read_limit"></a>

### `system.net.Server.read_limit`

```openc
usize read_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.write_limit"></a>

### `system.net.Server.write_limit`

```openc
usize write_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.pending"></a>

### `system.net.Server.pending`

```openc
usize pending;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.timeout_ms"></a>

### `system.net.Server.timeout_ms`

```openc
u32 timeout_ms;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.scanned"></a>

### `system.net.Server.scanned`

```openc
u64 scanned;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.sweep_index"></a>

### `system.net.Server.sweep_index`

```openc
usize sweep_index;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.sweep_remaining"></a>

### `system.net.Server.sweep_remaining`

```openc
usize sweep_remaining;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Server.active"></a>

### `system.net.Server.active`

```openc
bool active;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Event"></a>

### `system.net.Event`

```openc
export struct Event {
    u32 kind;
    u64 connection;
    usize available;
    u32 error;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.Event.kind"></a>

### `system.net.Event.kind`

```openc
u32 kind;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Event.connection"></a>

### `system.net.Event.connection`

```openc
u64 connection;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Event.available"></a>

### `system.net.Event.available`

```openc
usize available;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.Event.error"></a>

### `system.net.Event.error`

```openc
u32 error;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.net.cancel"></a>

### `system.net.cancel`

```openc
export status cancel(ref Server server, u64 connection);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.close"></a>

### `system.net.close`

```openc
export void close(own Server server);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.listen"></a>

### `system.net.listen`

```openc
export status listen(u16 port, bool loopback_only, usize capacity, usize read_limit, usize write_limit, u32 timeout_ms, out Server server);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.local-port"></a>

### `system.net.local-port`

```openc
export status local_port(ref Server server, out u16 port);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.receive-more"></a>

### `system.net.receive-more`

```openc
export status receive_more(ref Server server, u64 connection, bool reset);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.read"></a>

### `system.net.read`

```openc
export status read(ref Server server, u64 connection, out memory.Bytes bytes);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.send"></a>

### `system.net.send`

```openc
export status send(ref Server server, u64 connection, ref const memory.Bytes bytes, bool close_after);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.net.poll"></a>

### `system.net.poll`

```openc
export status poll(ref Server server, u32 wait_ms, out Event event);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
