# `system.script` — friendly typed scripting

[Full reference](../../docs/REFERENCE.md) ·
[SH-38 API contracts](../../docs/sh38/README.md) ·
[Practical scripting](../../docs/sh38/SCRIPTING.md)

This is the small source-authored facade implicitly imported for scripting,
evaluation and interactive cells. Core/native projects explicitly import
`system.script` when using its declarations. It is not a second language, a
dynamic type system, an automatic import of every library, or a new interpreter.
Ordinary declarations and explicit imports take precedence over prelude fallback;
existing Core lookup and ambiguity checks still apply. Qualified `script.…`
bindings remain available. Native script compilation uses `openc build --script`.
Import underlying modules explicitly in Core when naming their resource types
or consuming cleanup functions; importing this facade is not a wildcard re-export.

## Text construction and multi-part output

The canonical constructor is `text(...)`, not `join`, `concat` or text `+`:

```c
text name = input("Your name: ");
text greeting = text("Hello, ", name, "!");
println(greeting);
write("greeting.txt", "Hello, ", name, "!\n");
```

The compiler supplies a closed family, not user-definable variadic functions.
`text`, `print` and `println` accept zero through 256 ordered text/primitive
parts. `write` and `append` require a text path and zero through 256 parts:
one through 257 total arguments including the path. Empty parts are valid;
`write(path)` writes empty contents and `append(path)` appends no payload. Arguments
are evaluated once, left to right. There are no inserted separators or spaces;
`println` adds a newline, `print` does not. Constructed UTF-8 is limited to 1 MiB.
Numeric/Boolean conversion is explicit within these operations, not a weakening
of type checking elsewhere. Pointers, resources and arbitrary aggregates do not
acquire implicit string conversions. Floating conversion uses the existing
display formatter; `system.numeric` supplies separate round-trip serialization.

Compiler-supported families are recorded separately from actual source exports:
the declarations below are the real backing functions, not 256 fictional
overloads. The same semantics must be qualified in native, CLI-script and
interactive execution; source inventory alone is not that qualification.

## Public declarations

```c
export void fail(text message);
export void print(text value);
export void println(text value);
export text input(text prompt);
export text read(text path);
export File open(text path);
export File open(text path, text mode);
export void write(text path, text value);
export void write(text path, ref const Bytes value);
export void append(text path, text value);
export text argument(usize index);
export usize argument_count();
export text directory();
export text environment(text name);
export Bytes download(text url);
export void download(text url, text destination);
export void download(text url, text destination, bool replace);
```

## Input and files

`input` writes its prompt before reading one UTF-8 line. Newline terminators are
not returned. Empty input lines are successful empty text; EOF before an answer,
invalid UTF-8, I/O failure and lines above 64 KiB are distinct operational
failures, not silent empty answers. Redirected streams use the public I/O rules.

`read` returns validated UTF-8 file contents, not guessed encodings or a binary
conversion. `write` explicitly replaces the destination contents; its `Bytes`
overload writes exact bytes. `append` adds text at the end and flushes before
returning. These simple file operations do not promise atomic replacement,
concurrent-writer ordering, durability through power loss, or rollback. Use the
checked file/document/download APIs for their distinct publication contracts.

`open(path)` is read-only. Modes are exactly `r`, `w` (create/truncate), and `a`
(create/open then seek to end). It returns an owning `File`, not a nullable or
dummy successful handle. Register `scope file.close(value)` after acquisition.
Do not pass a `File` to a byte-buffer destructor. `open` never launches another
application or a URL. An append seek is not an OS atomic multi-writer append mode.
There is no implicit garbage collector that closes file or byte-buffer owners.

## Arguments and environment

`argument_count` and `argument` use the existing script argument view, excluding
the compiler/script path. Invalid indices retain checked bounds failure.
`directory` returns the process working directory, not the source directory or
the compiler's private native-build staging directory. `environment` returns
the named value; an empty existing value is not a missing variable. There is no
shell expansion, wildcard interpolation or command evaluation.

## Failures and cleanup

Convenience operations return typed values on success or terminate the declared
execution boundary with a useful diagnostic. They do not silently return empty
text, invalid owners or success after an operational error. `fail` is the
explicit script-failure operation, recognized by declaration identity. For
recovery use the checked `status`/`out` APIs in the underlying modules.

The SH-38 compiler integration must qualify cleanup, locations and failure
behavior across modes. The source fallback currently calls `process.exit(70)`;
that fallback by itself does not establish structured scope unwinding or a
recoverable exception mechanism. Do not infer exception handling, session rollback
or undo of previously performed external effects from the facade's signatures.

## Networking boundary

`download(url)` returns an owning `Bytes`, limited to 8 MiB with a 30-second
cooperative deadline. Register `scope memory.bytes_destroy(response)` after
acquisition. `download(url, destination)` streams to a new destination without
overwrite; the three-argument form explicitly selects replacement. Both file
forms allow at most 64 MiB with the same 30-second cooperative deadline.

All three facade forms require HTTPS, retain certificate validation, do not
follow redirects, and require a 2xx response. A failed owned response is released
before script failure. File publication follows `system.http.download`, not the
simple `write` policy. Error mapping distinguishes invalid arguments, transport,
timeout, body limit, cancellation, certificate rejection and non-2xx response.
File-download status `8` reports `download: HTTP response was not 2xx`, not a
transport failure. The checked streaming API does not expose the particular
HTTP response code; the owned-response form can report that code separately.
Use the checked `http.get`/`http.download` plus explicit `Options` for HTTP opt-in,
custom limits, response-code handling or cancellation. These client calls block;
they do not become asynchronous because a script calls them. The deadline is
cooperative, not a hard in-flight interrupt; see the detailed HTTP contract.

## Evidence

The signature/field catalog and authored contracts are generated from actual
exports. They always mark execution evidence separately, never universally true.
`verify_sh38_scripting.py` and the seven-program matrix bind observed behavior
to one executable. All are still subject to the final SH-38 qualification.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.script.fail"></a>

### `system.script.fail`

```openc
export void fail(text message);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.print"></a>

### `system.script.print`

```openc
export void print(text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.println"></a>

### `system.script.println`

```openc
export void println(text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.input"></a>

### `system.script.input`

```openc
export text input(text prompt);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.read"></a>

### `system.script.read`

```openc
export text read(text path);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.open"></a>

### `system.script.open`

```openc
export File open(text path);
export File open(text path, text mode);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.write"></a>

### `system.script.write`

```openc
export void write(text path, text value);
export void write(text path, ref const Bytes value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.append"></a>

### `system.script.append`

```openc
export void append(text path, text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.argument"></a>

### `system.script.argument`

```openc
export text argument(usize index);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.argument-count"></a>

### `system.script.argument-count`

```openc
export usize argument_count();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.directory"></a>

### `system.script.directory`

```openc
export text directory();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.environment"></a>

### `system.script.environment`

```openc
export text environment(text name);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.script.download"></a>

### `system.script.download`

```openc
export Bytes download(text url);
export void download(text url, text destination, bool replace);
export void download(text url, text destination);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
