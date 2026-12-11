# Security and failure boundaries

User scripts run with the user's OS permissions. A separate worker, operation
queue, timeout or supervised process is not a security sandbox. Compiling a
script does not make untrusted input safe to execute.

Validate source and required capabilities before any user operation. Reject
unknown/private/unsupported names with useful spans. Do not expose private host
aliases by spelling or allow facade imports to bypass Core typing and ownership.

Convenience failure runs required no-fail cleanup and terminates the declared
boundary. It does not catch arbitrary host faults, guarantee rollback of prior
effects, or turn failing flush/commit into a successful close. Checked APIs
retain transactional status/out publication for programs that recover.

All data/operation limits must be finite and public: source, parts, UTF-8/UTF-16,
line lengths, allocation, JSON depth/numbers, document history, binary counts,
process streams, pending I/O, connection buffers and HTTP headers/bodies.
Range multiplication/addition and partial reads require checked arithmetic.

HTTPS validates certificates and hostnames. Redirect limits and cross-origin
credential policy are explicit. Do not log secrets by default, execute downloaded
content, follow arbitrary schemes, or silently disable validation in tests.
Atomic download publication needs a temporary file in the destination directory,
explicit overwrite policy and cleanup on timeout/cancellation/failure. Ordinary
file write/append is not promised to be crash-transactional.

Async ownership lasts through one terminal completion, including cancellation.
Backpressure caps queued bytes/work; slow clients must not retain unbounded
buffers. Shutdown rejects new work and joins/drains/cancels pending work before
releasing buffers/handles. No operation may complete twice or reuse stale tokens.

Document stale revisions and external conflicts are errors, not silent last-writer
wins. No automatic replay of process/download/write effects on file-change events.
PE/COFF inspection is inert parsing, never LoadLibrary or arbitrary instruction
execution. Supervised process arguments are structured, not shell interpolation.

Tests use owned temporary paths, loopback listeners and hidden owned processes;
they do not edit global proxy settings, certificate stores, firewall policy or
other application windows. Certificate failure tests use isolated fixtures and
do not disable production verification. Privileged network-denial/release gates
remain separate from functional SH-38 qualification.
