# SH-38 bounded HTTP service

Public `system.http` and `system.net` example; all application code is OpenC.
Build with its `openc.project.json` and run `program.exe [PORT [CONNECTIONS
[TIMEOUT_MS]]]`. Defaults: ephemeral loopback port, 2048 connection slots,
10-second request/send deadlines. The first stdout line is `PORT=<actual>`.

- `/health`: `OpenC SH-38` plus newline, status 200.
- `/large`: 16000 ASCII A bytes, for bounded-output/backpressure tests.
- `/cancel`: explicitly cancel this connection, for lifecycle tests.
- `/stop`: send response, wait for that response's close completion, then drain
  and release the entire server. This is a local test endpoint, not a deployment
  authorization model.
- Other targets: status 404.

GET and HEAD are accepted. Request bodies, pipelining, TLS-server, HTTP/2 and
WebSockets are not supported. The example deliberately binds loopback only.
Calls are serialized on one dispatch thread; no callback syntax is needed.
Every HTTP event owns its request text backing and is released at iteration
exit. Output bodies may be freed immediately after successful respond because
send buffers are copied into bounded connection-owned storage.

The networking verifier separately tests native and script modes, then performs
2000-connection sustained native load with process-memory/latency/handle guards.
See [the full networking contract](../../standard_library/system.http/README.md).
