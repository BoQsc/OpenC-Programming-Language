# system.task — supervised live processes

Windows x64, scalar Kernel32 externals and owned native buffers. This is a regular public resource library, not a scripting-only bridge. It invokes executable images directly, never CMD or PowerShell. No runtime/helper executable is shipped.

## Public API

```c
resource Task { own ptr byte state; }
struct State {
    bool running;
    bool finished;
    bool input_ready;
    bool stdout_closed;
    bool stderr_closed;
    i32 exit_code;
}
status start(text program, const text[] arguments, text directory, const text[] variables,
    u32 timeout_ms, usize output_limit, usize memory_limit, out Task result);
status poll(ref Task value, u32 wait_ms, out State result);
status read_chunk(ref Task value, bool diagnostic, ref Bytes buffer, out usize received);
status write_chunk(ref Task value, ref const Bytes buffer, usize count);
status end_input(ref Task value);
status cancel(ref Task value);
void close(own Task value);
```

Register `scope task.close(child)` immediately after successful start. Task internals are private to the implementation: do not modify or dereference `state`. All status/out operations publish outputs only on success. A task is single-caller and must not be used concurrently; process launches must be serialized with other inheritable-handle creation/launch operations in the hosting process. The library does not claim an OS security sandbox.

## Launch contract

- Program must be nonempty; program, directory, arguments and environment entries reject embedded NUL.
- At most 64 arguments, excluding argv[0]. Windows CRT-compatible quoting is applied once; shell metacharacters remain literal. An explicit application path is passed to CreateProcessW. Use an absolute executable path when search-path resolution is unwanted.
- Empty directory inherits the caller's current directory. Otherwise the supplied directory is passed unchanged to Windows.
- An empty environment slice inherits the parent environment. A nonempty slice is a complete replacement block of `NAME=value` entries, sorted using case-insensitive ordinal Windows name comparison. Duplicate names, missing `=`, and empty names are rejected; empty values are supported. This version has no separate "completely empty replacement environment" mode.
- The UTF-16 command line and environment block are each bounded to 65,534 bytes, including required terminators.
- Child starts suspended and hidden (`CREATE_NO_WINDOW`), is assigned to its job before execution, and resumes only after job limits are installed.
- `timeout_ms`: 1–300,000; `output_limit`: 1–67,108,864 per stream; `memory_limit`: 8–256 MiB aggregate job private memory, including descendants.
- stdout and stderr use separate 16 KiB-requested OS pipe buffers. Windows may round actual pipe capacity. stdin uses one owned 16 KiB pending-write buffer and an overlapped named pipe. Owner storage is 16,640 bytes plus bounded launch scratch, not proportional to total output.

## Scheduling and backpressure

`read_chunk` reads only bytes currently available; it never waits for child output. Buffer capacity must be 1–65,536 bytes. `diagnostic=false` selects stdout, `true` stderr. A successful zero count means no bytes right now or EOF; use `State.stdout_closed` / `stderr_closed` to distinguish them. Closed is reported only after the buffered stream is exhausted. No UTF-8 decoding is implied: chunks can split scalars or contain arbitrary binary bytes.

`write_chunk` accepts up to 16,384 bytes. Status 0 means the entire chunk was copied into task-owned storage and submitted, not necessarily consumed by the child. The caller may immediately mutate/release the source buffer. Status 1 means an earlier write is pending: no new bytes were accepted, so drain streams, poll and retry the same chunk. There is at most one pending write. No synchronous WriteFile call on a potentially full child-stdin pipe is used.

`end_input` is idempotent and schedules EOF after the accepted pending chunk completes. New writes then return 7. It does not discard the accepted chunk. Polling/draining must continue until completion. Calling end_input is necessary for children which wait for stdin EOF before exiting.

`poll` services writes, root exit, stream EOF, deadline and observed output bounds. It accepts 0–1,000 ms and may return early; the current cooperative scheduler waits at most 5 ms on the child process before rechecking. A host should drain both streams and service all tasks fairly. Ignoring one stream intentionally applies backpressure to the child, not unbounded parent buffering. Output limits count bytes already returned plus bytes currently observed in that stream's OS pipe; exceeding either total terminates the job and latches status 5.

Timeout is an elapsed lifetime from successful launch, including draining. Enforcement is cooperative at library calls, not a background watchdog: a host which stops servicing tasks must provide its own supervisor. `close` always terminates live children. `State.running` refers to the root process; `finished` requires root exit and both streams drained/closed. The exit code is meaningful only after `running=false`. On root exit, descendants are terminated so inherited pipe handles cannot keep the task open indefinitely.

## Failure and cleanup

| Code | Meaning |
|---|---|
| 0 | Success; requested out fields valid |
| 1 | stdin busy; no new chunk accepted |
| 2 | Invalid argument/limit |
| 3 | OS, allocation, launch or I/O failure |
| 4 | Lifetime deadline exceeded |
| 5 | stdout or stderr total limit exceeded |
| 6 | Cancelled |
| 7 | stdin closed/no longer writable |

Fatal 3/4/5/6 outcomes latch; later operational calls return that reason and do not publish outputs. `cancel` is idempotent and always succeeds for a valid owner, retaining an earlier fatal reason if present. Nonzero child exit is not a library failure; inspect the exit code. Job memory exhaustion normally appears as an abnormal/nonzero child exit, not a fabricated specific allocation error.

`close` terminates the whole job, cancels and drains an outstanding stdin OVERLAPPED operation before freeing its buffer, waits up to five seconds for OS root-process teardown, closes all handles (including partial-launch handles), and releases owner storage. It does not wait for child cooperation. The pipe-cancellation completion drain is mandatory for buffer safety; CancelIoEx alone is not treated as proof that the buffer is no longer in use. No borrowed chunk survives because read buffers belong to the caller. Cleanup must not be skipped on failure, loop exit or scope return.

## Evidence

`compiler/selfhost/verify_sh38_tasks.py` tests the same compiler in native and CLI-script modes. Reports bind compiler SHA-256, owned source hashes, case identities and coverage. `--disk-libraries` is explicit diagnostic integration; default qualification requires embedded sources. `--check-only` never claims runtime PASS. The maintained `SH38_TASK_PIPELINE` program connects actual live producer stdout to consumer stdin and forwards separate live stderr without whole-output capture. Its handshake fixture cannot finish unless consumer input arrives while producer remains alive.

Handle-growth checks initialize Windows process-creation caching with independent failed and successful raw CreateProcessW calls before measuring the task library. The successful control runs the same-compiler helper directly, without calling system.task; all control handles are closed. A same-compiler control measured ten cold-start handles in raw failed Windows creation itself; successful creation activates additional fixed Windows caches. Task counters stayed flat from iteration 16 through 128 failed launches and from 16 through 96 return/pending-write cleanups. The resource limits still cover the whole cold process. Measured task repeats (128 failed launches, 96 return/pending-write cleanups, 64 loop-scope cleanups) and the permitted two-handle growth are unchanged; genuine loop-scope and allocation failures remain failures.

The exact import names/arities are in `imports.json`. The SH-38 compiler integrates this dispatch in native and script modes; the library never replaces missing imports with mock behavior. Exact-binary qualification remains required.

## Win32 basis

- [Overlapped named pipes](https://learn.microsoft.com/en-us/windows/win32/api/namedpipeapi/nf-namedpipeapi-createnamedpipew) avoid blocking writes under backpressure.
- [ConnectNamedPipe](https://learn.microsoft.com/en-us/windows/win32/api/namedpipeapi/nf-namedpipeapi-connectnamedpipe) documents the already-connected race (`ERROR_PIPE_CONNECTED`).
- [CancelIoEx](https://learn.microsoft.com/en-us/windows/win32/api/ioapiset/nf-ioapiset-cancelioex) requires completion before reusing/freeing OVERLAPPED storage.
- [Redirected process streams](https://learn.microsoft.com/en-us/windows/win32/procthread/creating-a-child-process-with-redirected-input-and-output) require correct inheritable child ends and noninheritable parent ends.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.task.Task"></a>

### `system.task.Task`

```openc
export resource Task { own ptr byte state; }
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.Task.state"></a>

### `system.task.Task.state`

```openc
own ptr byte state;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.State"></a>

### `system.task.State`

```openc
export struct State {
    bool running;
    bool finished;
    bool input_ready;
    bool stdout_closed;
    bool stderr_closed;
    i32 exit_code;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.State.running"></a>

### `system.task.State.running`

```openc
bool running;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.State.finished"></a>

### `system.task.State.finished`

```openc
bool finished;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.State.input_ready"></a>

### `system.task.State.input_ready`

```openc
bool input_ready;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.State.stdout_closed"></a>

### `system.task.State.stdout_closed`

```openc
bool stdout_closed;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.State.stderr_closed"></a>

### `system.task.State.stderr_closed`

```openc
bool stderr_closed;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.State.exit_code"></a>

### `system.task.State.exit_code`

```openc
i32 exit_code;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.task.start"></a>

### `system.task.start`

```openc
export status start(text program, const text[] arguments, text directory, const text[] variables,
    u32 timeout_ms, usize output_limit, usize memory_limit, out Task result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.poll"></a>

### `system.task.poll`

```openc
export status poll(ref Task value, u32 wait_ms, out State result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.read-chunk"></a>

### `system.task.read-chunk`

```openc
export status read_chunk(ref Task value, bool diagnostic, ref memory.Bytes buffer, out usize received);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.write-chunk"></a>

### `system.task.write-chunk`

```openc
export status write_chunk(ref Task value, ref const memory.Bytes buffer, usize count);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.end-input"></a>

### `system.task.end-input`

```openc
export status end_input(ref Task value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.cancel"></a>

### `system.task.cancel`

```openc
export status cancel(ref Task value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.task.close"></a>

### `system.task.close`

```openc
export void close(own Task value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
