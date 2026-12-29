# Retained SH38 network controller

## Integration

`unsafe bool sh39_network_gate(text compiler, text root, text output,
text gate_name, ref DBuffer report)` accepts `sh38-network`.

Register these seven source units (no qualification-core edits here):

- `sh39_network_gates.p`
- `sh39_network_platform.p`
- `sh39_network_tls.p`
- `sh39_network_profile.p`
- `sh39_network_load.p`
- `sh39_network_functional.p`
- `sh39_network_server.p`

The parent dispatches internal `tool network-actor load PORT PROFILE OUTPUT`
to `unsafe i32 sh39_network_actor()`. The supplied compiler is also the load
actor executable; this is embedded OpenC code, not an extracted helper payload.
All private state is plain structs, JsonState, DBuffer and raw platform calls.
Existing library helper signatures are unchanged. Existing parent
`sh39_source_inventory`/`sh39_frozen_matches` provide complete checkout freezing.

## Preserved contract

The pinned `tests/sh39/network-gates/inventory.json` preserves 23 client and
13 server observations in both native and script modes, plus the native load:
**73 observations**. Missing checks, source drift, unobserved exits, failed
supervision, incomplete protocol responses and missing actor dispatch fail.
Build/check observations and complete failed reports are retained.

The native HTTP oracle produces the original UTF-8/binary payload, redirect,
404/empty response, two-second waiting response and patterned 1 MiB stream.
The TLS oracle serves the exact retained PEM certificate/key identity through
native Schannel. Full handshake processing is required so certificate rejection
cannot be substituted by a disconnected TCP socket. Both certificate cases
require a real emitted certificate flight and SDK status 7.

Client assertions retain exact binary output, byte caps, forbidden URLs,
HTTP opt-in, no automatic redirects, atomic publication, existing-file
preservation, explicit replacement, streamed-file byte pattern, temporary-file
absence, timeout, cancellation before request and cancellation after the actual
waiting request. Trusted HTTPS is compared to Windows WinINet status, separately
labelled from the SDK's WinHTTP transport; no shell or environment wrapper runs.
The provider baseline disables UI, cookies and automatic authentication; private
key acquisition is silent. It does not consume browser/user authentication state.

Server assertions retain persistent GET/HEAD/404 traffic, split headers, all
seven malformed requests, a strict sub-four-second slow-header close,
cancellation, slow-reader backpressure/recovery and actual successful shutdown.
Children are created suspended and assigned bounded Jobs before execution.
Separate streams, actual exits, process/Job-private peaks, working-set peaks and
handle observations are recorded; no CPU-time/full-resource certification is
implied by these counters.

The load driver opens 2,000 simultaneous nonblocking sockets, maintains active
traffic for at least 30 seconds, requires at least 20,000 completed requests and
10 per connection, checks every complete HTTP status/header/body, and performs
32 disconnects, malformed input, cancellation and four non-reading clients
concurrently with traffic. Limits are not weakened: p95/p99 <= 1,000 ms,
server private/Job-private/working set <= 256 MiB, and ending handles <= start+32.
Every QPC latency sample is retained as u32 little-endian microseconds rounded
upward; exact selection computes median/p95/p99/max. Four million samples is a
hard failure bound, never a truncation/sampling permission. Even-count medians
retain the average of both middle values.

## Frozen profile and independent comparison

Before any target compiler execution, the controller observes hardware through
GetNativeSystemInfo, GlobalMemoryStatusEx, RtlGetVersion and registry identity
values. It binds the unchanged base profile/driver hashes and all committed
budgets/scenarios. The production profile includes a complete native checkout
inventory, its SHA-256, monotonic timestamp and UTC timestamp. The load actor
rejects an absent/stale complete freeze; the controller checks it again after
execution. Hardware identity is labelled with its actual API sources, not CIM.

The retained Python network file contains the independently frozen comparison
driver **and** unconverted first-party orchestration. It is not blanket-exempted
as an oracle. Its hash is retained as an optional independent cross-check
binding; it is never invoked by these native controllers and cannot supply
their results. No historical load report can grant PASS.

## Platform dependencies and cleanup

No FFI catalog/cache slots are added. The existing private platform bridge
resolves kernel32, ws2_32, advapi32, ntdll, crypt32, secur32, ncrypt and wininet
system DLL calls. These are explicit Windows platform providers, not foreign
scripting runtimes.

On this Windows 10 host, Schannel rejects the no-persist test key with
SEC_E_NO_CREDENTIALS, a documented OS limitation. The controller therefore
imports a unique temporary CNG key, never installs a trusted certificate,
requires an owned private-key handle, deletes it with NCryptDeleteKey, and
requires successful cleanup before PASS. DLLs remain loaded for handle
lifetimes. The PKCS12 JSON is only an authored transport encoding of the
original public test certificate/key, not a new identity or runtime generator.
See [Microsoft's Schannel ephemeral-key guidance](https://learn.microsoft.com/en-us/dotnet/core/extensions/sslstream-troubleshooting).

## Executed evidence

Artifacts are in `build-output/sh39-library-gates/`. These are real executions,
not same-binary/final-matrix qualification claims:

- All seven units build with old pool2 in the native component.
- `network-platform-run.out`: `network-platform-ok` (raw loopback, pre-resume Job,
  actual child exit and separate streams).
- `network-provider-2.out`: credentials, valid hardware/profile, percentile
  selection and successful repeated cleanup. The earlier profile-1 diagnostic
  exposed and led to fixing a freed text-view bug; it is not freshness evidence.
- `network-provider-bound.out`: complete checkout freeze/profile hash roundtrip,
  credential/percentile tests and key cleanup pass.
- `network-native-2/client/functional-component.json`: **PASS 36/36** native
  functional observations against freshly compiled disk SDK programs.
- `network-native-2/load/component-report.json`: **PASS**, 2,000 connections,
  1,440,815 requests in 30,016 ms, minimum 593 requests/connection, p99 73.649 ms;
  all five driver scenarios, bounded memory/handles and clean shutdown pass.
  Server peaks: 57,249,792 private, 32,002,048 working set, 63,864,832 Job-private.
- `network-1/report.json`: integrated embedded-SDK attempt fails 0/73 on
  `openc-automation.exe`, at SDK `system.http/source/server.p:114`
  OPENC-OWN-EXIT-001. This is not waived by the disk component passes.

Both-mode integrated execution and same-supplied-image actor dispatch still
need a producer with the SDK/checker blocker corrected. Parent owns that rebuild,
full qualification source freeze and all-matrix availability, not this component.

## Fresh ports4 complete attempt

`ports4-network-1/report.json` executes the complete 73-observation inventory
against `openc-ports4.exe`, SHA-256
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`,
15,371,776 bytes. The whole gate is **FAIL 72/73**. All 72 native/script
functional observations complete, but these are not promoted to gate availability.
The same supplied image rejects `tool network-actor load PORT PROFILE OUTPUT`
as an unknown command (actual exit 64); no traffic/latency samples or completed
load scenarios are produced. Native actor dispatch is required in the next image,
not an external actor wrapper. The temporary TLS key is deleted and the guarded
server exits cleanly with actual exit 0. No Python cross-check is invoked.

The full source freeze also fails: immediately after this run, eight unowned
paths differ from the frozen hashes: `sh39_assets.p`,
`sh39_compiler_cache_gate_filehash.p`, `sh39_migration_gates_isolation.p`
(under `compiler/selfhost/source/`), `docs/reference/API_CATALOG.md`,
`docs/reference/sh29_commands.json`, `docs/sh39/compiler-cache.md`,
`docs/sh39/workflow.md` and `icons/reference-v1/prompts.json`. Owned fixture and
controller inputs are not edited during execution. Neither source drift nor
the absent load actor is waived by the earlier disk diagnostics. A fresh complete
73/73 run with unchanged sources is still required.
