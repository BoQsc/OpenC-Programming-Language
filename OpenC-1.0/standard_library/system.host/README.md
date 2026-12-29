# system.host

Public Win64 host timing, hardware facts and process resource measurements.
Import `system.host`; no compiler-private aliases are exported.

## API

| Function | Contract |
| --- | --- |
| `monotonic(out Instant)` | QPC ticks and QPF frequency, never wall-clock time. |
| `elapsed_nanoseconds(Instant, Instant, out u64)` | Checked quotient/remainder conversion; rejects reversed clocks, mismatched/zero frequencies, frequencies above 1 GHz, and overflow. Nanoseconds are units, not a resolution claim. |
| `hardware(out Hardware)` | Native architecture, logical processors in the calling processor group, page size and allocation granularity from `GetNativeSystemInfo`. Not CPU model, total RAM or all processor groups. |
| `current_resources(out Resources)` | Current working set/private bytes and OS-reported peak working set/pagefile usage. Pagefile peak is not named or represented as a private-byte peak. |
| `unsafe process_resources(usize native_handle, out Resources)` | Borrow a valid process handle with query/read rights; does not close it. Caller guarantees handle lifetime. Current-process pseudo handle is supported. |
| `measure(text program, const text[] arguments, text directory, u32 timeout_ms, usize output_limit, out Measurement, out memory.Bytes output, out memory.Bytes errors)` | Structured argv, inherited environment, closed stdin, separately captured binary stdout/stderr. Starts and supervises an existing `system.task.Task`. |

`measure` returns a status for launch, timeout, cancellation, output-limit or
sampling failure; child nonzero exit is a successful measurement with a nonzero
`Measurement.exit_code`. Destroy both returned byte buffers on success.
Outputs are not published on failure. Task teardown kills the job and closes
owned handles on every exit. Timeout and output bounds are the task contracts:
1..300000 ms, 1..4194304 bytes **per stream**, 256 MiB task job memory ceiling.
Private-byte peaks are sampled, not an exact lifetime maximum or a resource
guard qualification. The working-set peak comes from the OS counter. No CPU
time, process-tree aggregate usage, or full resource-guard claim is made.

Measurement uses the safe public `task.resource_snapshot` accessor while the
task remains owned; the host module does not read task storage or expose its
native handle. The accessor returns status 2 for an empty task and status 3
for an OS query failure. Closing consumes the task, so snapshot-after-close
is rejected by ownership checking rather than reading released storage.
Callers must not mutate resource implementation fields.

Statuses: 0 success, 2 invalid/bounds/overflow, 3 OS/allocation/sampling failure;
task statuses 4 timeout, 5 output limit, 6 cancellation and 7 closed input can
propagate. Allocation failures follow the existing memory module/runtime policy.

## Integration and tests

The four new APIs are declared in `imports.json`. The parent owns catalog,
VM/native ABI admission, project registration, offline API documentation and
embedded content. Exactly four existing free slots (480..504) suffice; no
512-byte cache enlargement is required. No extra DLL or foreign runtime ships.

Disk-module tests: `tests/sh39/host/public.p` and `clock_math.p`. The old
`96f` seed cannot link QPC/QPF without the new catalog; the parent-provided
`build-output/z28/sh39/initial/openc-admission.exe` builds and runs both tests.
This component evidence is not a complete SH39 or embedded-copy qualification.
