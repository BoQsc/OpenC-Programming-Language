# system.http

Windows x64 HTTP/HTTPS GET client, atomic streaming downloader, and bounded
HTTP/1.1 server. Implementation is OpenC source. WinHTTP, Winsock, Mswsock and
Kernel32 are Windows components; no companion DLL, Node/Python runtime, command
shell, OpenSSL runtime or external certificate bundle is shipped.

These are SH-38 development APIs, not a claim that the final compiler matrix
has passed. The compiler must approve and dispatch the exact scalar externals
in [imports.json](imports.json). All ABI buffers are owned native `Bytes` or
explicitly sized native storage, never foreign pointers into managed arrays.

Approved calls share the compiler's exact DLL/name/arity inventory in
`sh38_system.p`. DLLs load only through `LoadLibraryExW` with the System32 flag.
Before a pointer is published, the owning module is pinned using
`GetModuleHandleExW(PIN | FROM_ADDRESS)` and the original load reference is
balanced. Handles therefore never outlive their DLL code. Cached aligned API
pointers are published atomically; hot calls do not load, look up or unload a
DLL. Cold resolution preserves the caller's last-error value; invocation
preserves the operation's resulting error. Existing Kernel32 IAT calls remain
direct. Private cache storage uses the 512-byte runtime data section, leaving
the existing runtime offsets below 128 unchanged. Both direct PE and restricted
COFF links enforce the same data-relocation bounds; legacy 128-byte objects
retain their own narrower bound.

## Client

```c
export struct Options {
    u32 timeout_ms;
    usize byte_limit;
    usize cancel_event;
    bool allow_http;
}
export Options defaults();
export status get(text url, Options options, out u32 response_code, out memory.Bytes response);
export status download(text url, text destination, bool replace, Options options, out usize count);
```

Defaults are 30 seconds, 8 MiB, no cancellation event, HTTPS only. Timeout range
is 1..300000 ms; byte limit is 1..8 MiB for an owned `get` response and 1..64 MiB
for a streaming download. The contiguous response bound is identical in native
and script modes and fits the evaluator's per-allocation ceiling. URLs are
limited to 16384 UTF-8 bytes.
Response headers are explicitly bounded at 64 KiB by WinHTTP.
Only HTTP and HTTPS are supported. HTTP requires `allow_http = true` explicitly.
User/password URLs, fragments, controls, whitespace and backslashes are rejected.
URL splitting and UTF-16 host/path conversion use documented WinHTTP APIs.

`get` returns the HTTP status separately from transport status. Thus a received
404 or 302 is a successful transport result. The owned response must be released
with `scope memory.bytes_destroy(response)` after success. No outputs are
published on failure. The byte limit applies to delivered response-body bytes;
the client reads at most one extra byte to detect overflow.

TLS 1.2 is explicitly selected. Windows chain and hostname certificate
validation remain enabled. There is no bypass option and no custom trust store.
Automatic redirects, authentication and cookies are disabled. Redirects are
not followed, including same-origin redirects. This avoids silent credential,
scheme and destination changes. The implementation uses direct connections,
not automatic proxy discovery or interactive proxy authentication. Compression
is not automatically enabled or decoded. There is no retry/resume policy.

`download` accepts only 2xx responses. It writes through a 32 KiB chunk buffer
to a uniquely CREATE_NEW-created sibling temporary file, flushes, closes, then
renames within the same directory using `MoveFileExW` and write-through. The
destination is never opened for writing. `replace = false` preserves an
existing file; `true` explicitly allows atomic replacement. Handled operational
failure deletes the temporary file and preserves the destination. Process
termination, machine failure and allocator fatal errors are not transactional
rollback guarantees. A crash can leave a clearly named `.openc-*` temporary.
This is atomic name publication, not a promise of power-loss durability across
all filesystems. Device paths, alternate streams, wildcards and empty paths are
not a supported destination interface. The API does not sandbox filesystem
access or restrict HTTP destinations; caller policy must do that for untrusted
input, including SSRF prevention.

### Deadlines and cancellation: deliberately precise

### Cancellation signals

```c
export resource CancelSignal { usize handle; }
export status open_cancel_signal(text name, out CancelSignal result);
export usize cancel_signal_handle(ref const CancelSignal value);
export void cancel_signal_destroy(own CancelSignal value);
```

`open_cancel_signal` opens an **existing named Windows event** with only
`SYNCHRONIZE` access and a noninheritable handle. It never creates an event,
requests modification rights, signals it, or resets its state. Register
`scope http.cancel_signal_destroy(signal)` immediately after success. No owning
output is published on failure. Resource fields are implementation state; do
not mutate `handle`, copy an owner, or close the borrowed raw handle yourself.

Names must be nonempty valid UTF-8 without NUL, at most 768 UTF-8 bytes and
255 UTF-16 code units including any namespace prefix, excluding the terminator.
Code 2 means invalid name/encoding/length; code 3 means the OS could not open it,
including a missing event or denied access. Allocation exhaustion retains the
ordinary checked provider behavior. `Local\\...` refers to the current Windows
session; `Global\\...` access remains subject to Windows namespace/security rules.
The API does not change ACLs, authenticate the event's creator, or make an
untrusted event name safe. Controllers should choose an appropriate namespace
and unpredictable name and keep their own event reference alive.

The controller must create a **manual-reset** event before the OpenC operation
and use its separate modification-capable reference to signal cancellation.
Opening an existing event cannot change or verify its reset mode; auto-reset
events are outside this cancellation contract. An already signalled manual-reset
event stays signalled. Destroying `CancelSignal` releases only the locally
acquired reference, not the controller's reference or the shared event state.

Assign `options.cancel_event = http.cancel_signal_handle(signal)` and keep
`signal` alive for the entire synchronous `get`/`download` call. `Options` borrows
the handle; copying options does not acquire another reference. Do not close the
owner concurrently or retain the borrowed number after destruction. This typed
boundary adds no background task, cancellation thread, or stronger interrupt
guarantee than the cooperative client checks below.

### Cooperative client checks

This first client uses synchronous WinHTTP. Before each send, receive and read,
it checks a monotonic total elapsed-time budget and a borrowed manual-reset
Windows event (`cancel_event`, or zero for none). Each blocking WinHTTP phase
is configured for at most the lesser of the remaining budget and 1000 ms, with
one address connection attempt. Progress does not reset the total budget.
Cancellation is also checked after an OS failure, so an already signalled
event is reported as cancellation rather than a coincident receive timeout.
The caller owns the event and keeps it alive for the entire call.

This is **cooperative cancellation, not a hard in-flight interrupt**. WinHTTP
resolve/connect/send/receive timers are separate and Windows scheduling can
overrun them. A send may involve more than one such phase. A phase can time out
before the overall budget has elapsed. No exact wall-clock interrupt bound is
claimed. Hard cancellation while inside WinHTTP requires a separately approved
callback/worker ownership mechanism; the library does not pretend that polling
between synchronous calls supplies that mechanism. Client calls block their
calling thread. Do not execute downloads on the server's event dispatch thread.

### Status values

| Code | Meaning |
| --- | --- |
| 0 | Completed successfully |
| 1 | Server poll has no user event yet |
| 2 | Invalid argument, URL, event or token/state |
| 3 | OS, transport, file or event-port operation failed |
| 4 | Deadline or WinHTTP phase timeout |
| 5 | Body, header, response or capacity limit |
| 6 | Cancellation event signalled |
| 7 | TLS certificate/security validation failed |
| 8 | Download response was not 2xx |
| 9 | Unsupported or malformed request |

## HTTP/1.1 server

```c
export struct Request {
    u64 connection;
    text method;
    text target;
    bool keep_alive;
}
export resource Event {
    own ptr byte backing;
    u32 kind;
    Request request;
    u32 error;
}
export status listen(u16 port, bool loopback_only, usize connections, u32 timeout_ms, out net.Server server);
export status poll(ref net.Server server, u32 wait_ms, out Event event);
export status respond(ref net.Server server, Request request, u32 code, text content_type, ref const memory.Bytes body, bool close_after);
export void event_destroy(own Event event);
```

`listen` uses IPv4, port zero for an OS-selected ephemeral port, and exclusive
binding. The sample binds loopback only; exposing a listener externally must be
an explicit `loopback_only = false` choice. `net.local_port` discovers the actual
port. `scope net.close(server)` is required after successful acquisition.

The server uses IOCP, overlapped `AcceptEx`, `WSARecv` and `WSASend`. It is not a
blocking accept loop, socket-per-thread design, or HTTP client masquerading as
a server. The calling thread dispatches completions; no public callbacks or
new async syntax are required. No thread is blocked waiting on a client read or
write. `poll` optionally waits on the completion port, for at most 1000 ms.
One completion is processed per call; code 1 means continue polling, including
after internal accept/send progress. Applications may use zero wait to
integrate with another event loop.

Events are request-ready (2), closed (4), deadline/cancellation (5), rejected
request (6). Every successful event owns its request backing and requires
`scope http.event_destroy(event)`. `method`/`target` and copied `Request` values
borrow that storage and must not outlive the event. They are safe across other
polls while the event remains alive. Do not retain events indefinitely: their
allocations count against the application's own memory budget. After `respond`
returns, bytes have been copied to fixed connection-owned output storage; the
application may immediately destroy its input body and request event.

Each connection has one outstanding I/O operation, one 8 KiB request buffer and
one 16 KiB response buffer. There is no unbounded application request/output
queue. Pending accepts share the same fixed slot budget as active connections.
At capacity, no more accepts are posted; the OS backlog is separately bounded
by Windows. Winsock buffers are requested at 8 KiB in each direction. A slow
reader retains only its own output buffer and operation; partial sends resume
on completion. No second response may be queued until the first is sent. Tokens
contain slot generations; stale tokens are rejected after recycling. Failed
or disconnected clients do not grow the slot table.

Absolute request deadlines do not reset when a slow client sends another byte.
Response deadlines start when sending begins. Expiry scanning occurs every
100 ms and drains an entire sweep across calls, rather than cancelling only
one client every 100 ms. `net.cancel` closes a selected connection and waits for
the corresponding completion before slot reuse. `close` closes the listener
and all sockets, drains all outstanding completions, then frees buffers and
the completion port. It never frees OVERLAPPED storage while the kernel still
owns an operation. Shutdown draining may wait for Windows cancellation delivery;
there is no unsafe forced-free deadline.

### Deliberately bounded protocol scope

Supported: HTTP/1.1 GET/HEAD, origin-form request targets, one nonempty Host,
keep-alive or explicit close, one request at a time, fixed-length responses,
status codes 200..599, explicit Content-Type, 8 KiB/64 header fields. Response
bodies must fit the configured response buffer including headers. HEAD does
not transmit a body. 204/304 do not transmit bodies.

Rejected by closing the connection and emitting event 6: folded/malformed
headers, duplicate Host/Content-Length, nonzero request bodies, transfer
encoding, Expect, unsupported methods/versions, missing Host, invalid ASCII,
and coalesced pipelined requests. Requests must wait for the preceding response.
No request-body, chunked-response, pipelining, TLS-server, HTTP/2, WebSocket,
authentication, routing framework, or production reverse-proxy security claim
is made. Deployments requiring those features must not infer them from the
HTTP/1.1 label. The public lower-level `system.net` interface supports other
bounded event-driven protocols without changing language syntax.

## Verification

```powershell
python compiler/selfhost/verify_sh38_network.py --compiler PATH_TO_EXE --output build-output/sh38/network-functional --functional-only
python compiler/selfhost/verify_sh38_network.py --compiler PATH_TO_SAME_EXE --output build-output/sh38/network-load --load-only
```

The first command checks native and CLI-script client/server behavior using an
independent Python HTTP server, an untrusted loopback TLS certificate and the
Windows/.NET trusted-HTTPS oracle with default certificate validation. Python's
TLS server supplies the independent untrusted-certificate negative oracle.
The checked-in private key is deliberately
public test material, never production identity, and is never installed into
Windows trust. The trusted positive HTTPS test requires network access and
fails rather than silently skipping when unavailable. No certificate bypass
is used. The second command opens 2000 simultaneous connections and sustains
requests on every connection for at least 30 seconds. It records per-connection
counts, throughput, latency, process private/working set and handles. Thresholds
are p95 <= 1000 ms, p99 <= 1000 ms, >=10 requests per connection, <=256 MiB private
and working set, and no retained handle growth beyond 32. These are development
acceptance thresholds, not published measurements until an actual run passes.

The exact compiler SHA and 12 MiB binary ceiling are checked. Hidden child
processes and owned Windows jobs are used; no desktop windows or keyboard input
are involved. Functional-only and load-only reports identify their subset;
neither alone claims complete SH-38 qualification.

`tests/verify_system_abi.py --executable PATH_TO_SAME_EXE --output OUTPUT` adds
native/script DLL-lifetime and last-error probes, type-checked negative native
ABI cases, and actual cached-API execution through the restricted COFF link.
It also tests process exit with DLL worker threads and authenticated out-of-bound
runtime data relocations. No floating-point or managed-array ABI is claimed.

Before a complete/load evaluation, the verifier reads the committed
`proposals/0002-friendly-scripting/fixtures/network-load-profile.json` template.
It freezes `OUTPUT/network-host-profile.json` before any OpenC execution,
recording the real host, immutable budget values, exact template SHA and driver
SHA. Its freeze monotonic timestamp precedes the recorded first-compiler-start
timestamp. Reports bind the runtime profile and original template separately.
The source template uses portable Windows x64 minimum hardware requirements,
not a committed desktop CPU identity; a Windows CI runner can produce its own
host profile without altering any connection, traffic, latency or memory
budget. A proposed `NOT_FROZEN` template or mismatched driver fails. The
networking-owned `tests/network-load-profile.json` mirrors those contract
inputs; neither the template nor a frozen host description is load evidence.

## Primary API references

- [WinHTTP option flags](https://learn.microsoft.com/en-us/windows/win32/winhttp/option-flags)
- [WinHTTP timeouts](https://learn.microsoft.com/en-us/windows/win32/api/winhttp/nf-winhttp-winhttpsettimeouts)
- [AcceptEx](https://learn.microsoft.com/en-us/windows/win32/api/mswsock/nf-mswsock-acceptex)
- [Overlapped WSARecv](https://learn.microsoft.com/en-us/windows/win32/api/winsock2/nf-winsock2-wsarecv)
- [Overlapped I/O and socket cancellation](https://learn.microsoft.com/en-us/windows/win32/winsock/overlapped-i-o-and-event-objects-2)

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.http.Options"></a>

### `system.http.Options`

```openc
export struct Options {
    u32 timeout_ms;
    usize byte_limit;
    usize cancel_event;
    bool allow_http;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.Options.timeout_ms"></a>

### `system.http.Options.timeout_ms`

```openc
u32 timeout_ms;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Options.byte_limit"></a>

### `system.http.Options.byte_limit`

```openc
usize byte_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Options.cancel_event"></a>

### `system.http.Options.cancel_event`

```openc
usize cancel_event;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Options.allow_http"></a>

### `system.http.Options.allow_http`

```openc
bool allow_http;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.CancelSignal"></a>

### `system.http.CancelSignal`

```openc
export resource CancelSignal {
    usize handle;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.CancelSignal.handle"></a>

### `system.http.CancelSignal.handle`

```openc
usize handle;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.defaults"></a>

### `system.http.defaults`

```openc
export Options defaults();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.open-cancel-signal"></a>

### `system.http.open-cancel-signal`

```openc
export status open_cancel_signal(text name, out CancelSignal result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.cancel-signal-handle"></a>

### `system.http.cancel-signal-handle`

```openc
export usize cancel_signal_handle(ref const CancelSignal value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.cancel-signal-destroy"></a>

### `system.http.cancel-signal-destroy`

```openc
export void cancel_signal_destroy(own CancelSignal value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.get"></a>

### `system.http.get`

```openc
export status get(text url, Options options, out u32 response_code, out memory.Bytes response);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.download"></a>

### `system.http.download`

```openc
export status download(text url, text destination, bool replace, Options options, out usize count);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.Request"></a>

### `system.http.Request`

```openc
export struct Request {
    u64 connection;
    text method;
    text target;
    bool keep_alive;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.Request.connection"></a>

### `system.http.Request.connection`

```openc
u64 connection;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Request.method"></a>

### `system.http.Request.method`

```openc
text method;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Request.target"></a>

### `system.http.Request.target`

```openc
text target;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Request.keep_alive"></a>

### `system.http.Request.keep_alive`

```openc
bool keep_alive;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Event"></a>

### `system.http.Event`

```openc
export resource Event {
    own ptr byte backing;
    u32 kind;
    Request request;
    u32 error;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.Event.backing"></a>

### `system.http.Event.backing`

```openc
own ptr byte backing;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Event.kind"></a>

### `system.http.Event.kind`

```openc
u32 kind;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Event.request"></a>

### `system.http.Event.request`

```openc
Request request;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.Event.error"></a>

### `system.http.Event.error`

```openc
u32 error;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.http.event-destroy"></a>

### `system.http.event-destroy`

```openc
export void event_destroy(own Event event);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.listen"></a>

### `system.http.listen`

```openc
export status listen(u16 port, bool loopback_only, usize connections, u32 timeout_ms, out net.Server server);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.poll"></a>

### `system.http.poll`

```openc
export status poll(ref net.Server server, u32 wait_ms, out Event event);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.http.respond"></a>

### `system.http.respond`

```openc
export status respond(ref net.Server server, Request request, u32 code, text content_type, ref const memory.Bytes body, bool close_after);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
