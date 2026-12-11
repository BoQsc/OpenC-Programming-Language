# SH-38 atomic downloader

Build with this directory's `openc.project.json`. Usage:

```text
program.exe https://example.com/data.json data.json
program.exe http://127.0.0.1:8080/data.json data.json --allow-http
program.exe https://example.com/data.json data.json --cancel-event Local\OpenCDownload
```

Uses the public `http.download` API with default 30-second cooperative deadline
and 8 MiB body limit. TLS certificate validation stays enabled. HTTP requires
explicit opt-in; redirects are not followed. Existing destinations are not
replaced. Data streams through a 32 KiB buffer to a sibling temporary and is
published only after successful 2xx completion, flush, close and rename.
Handled errors preserve the existing destination and remove the temporary.

Exit 0 means success; nonzero exit is the documented HTTP status category,
not an HTTP response code. There is no companion networking binary/runtime.
See [contracts, limits and honest cancellation semantics](../../standard_library/system.http/README.md).

## Named cancellation

Usage is `program.exe URL DESTINATION [--allow-http] [--cancel-event NAME]`.
Options may appear in either order; duplicate/unknown options and a missing or
empty event name are usage errors (exit 2). Existing valid invocations are
unchanged. No event is opened unless the option is explicitly supplied.

A controller must create the named **manual-reset Windows event before launch**,
keep its own reference alive, and signal it through that controller reference.
The program uses the public `http.CancelSignal` owner to open the existing event
with `SYNCHRONIZE` only; no FFI or compiler-private bridge appears in this sample.
It neither creates a missing event nor resets/signals an existing event. Missing
or inaccessible events exit 3 before networking; invalid/oversized names exit 2.
Names follow the public HTTP contract's UTF-8, NUL and UTF-16 bounds.

The acquired local handle is borrowed by `Options` only while its scoped owner
remains alive through the download. The controller's reference and signalled
state survive cleanup. An already signalled event cancels before any request;
later signalling is observed between synchronous WinHTTP phases. Cancellation
exits 6 with `Download failed (status 6)`, preserves an existing destination,
and removes the owned staging file on handled cancellation. It is not a hard
interrupt of an in-flight Windows call and does not roll back a process crash.

Windows ACLs/session namespaces govern sharing. The sample does not authenticate
the creator or accept responsibility for untrusted event names. Prefer a unique
`Local\...` name created by the supervising controller; auto-reset events are not
supported by this cancellation contract.

The maintained program verifier creates/signals actual named events externally.
It checks pre-cancellation without network traffic and cancellation only after
real partial staging writes, for both new and pre-existing destinations, with
exact exit/diagnostic output, preserved event state and temporary cleanup in
native-script and CLI-script modes.
