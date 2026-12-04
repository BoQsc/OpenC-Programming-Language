# Windows API contracts

This is the explanatory companion to the [Windows module index](WINDOWS_MODULES.md)
and [generated declaration inventory](../docs/reference/API_CATALOG.md). It covers
**142 exported declarations in 21 Windows modules and all 50 aggregate fields**:
12 friendly modules, 2 COM/WinRT modules and 7 raw metadata-query modules.
The inventory's **191 declarations / 54 fields** also includes the six Hosted
`system.*` modules; those are outside this page. Private `external(...)` bridge
declarations are not additional public functions.

Each declaration and field has an explicit stable anchor. Function IDs replace
source underscores with hyphens, for example `windows.file.open-read`;
type/field IDs preserve source case and spelling, for example
`windows.process.Process.process_handle`. Signatures and layouts below are
copied from the actual source declarations. Descriptions explain their contracts
and implementation limits; no runtime qualification or newly executed example
is asserted by this reference.

<a id="target-modes-registration"></a>
## Target, modes and registration

- **Native target:** the released Windows x86-64 Hosted compiler emits first-party
  x64/PE32+ code. This is not a promise of C source compatibility, other targets,
  every Win32 entry point, or all authored Native profiles.
- **Project resolution:** map logical names to the listed `.p` sources in
  `openc.project.json`. Include their imports as required; the
  [library project](openc.project.json), [twelve-module fixture](../tests/sh18_windows_modules/openc.project.json)
  and [COM/WinRT fixture](../tests/sh23_com_winrt/openc.project.json) are concrete
  references. A catalogue entry is not automatic installation-directory search.
- **Embedded sources:** the SH28/v1.1.0 library bundle contains only six Hosted
  `system.*` modules plus `windows.foundation` and `windows.window`.
  [Generation](../compiler/selfhost/sh28_generate_content.py) and the
  [module-path resolver](../compiler/selfhost/source/sh28_content_index.p) define
  this list. SH29 offline documentation embedding is separate from embedding
  additional compilable library modules. Explicit definitions take precedence.
- **Evaluator modes:** [friendly VM dispatch](../compiler/selfhost/source/sh28_eval_windows.p)
  explicitly handles foundation/window bridge aliases. Other native provider
  aliases are not automatically Win32 DLL export names. Generic
  [scalar FFI](../compiler/selfhost/source/sh28_eval_ffi.p) is not a replacement
  for aggregate/status/resource adapters. Pure constructors and raw queries do
  not need foreign calls, but still need their source and supported Core types.
  A GUI/TUI Run that evaluates a snippet has these evaluator constraints; a
  complete native program built through the backend has native-provider behavior.
- **Native boundary:** [Native Interface 1.0](../standard/native/OpenC_Native_Current.md)
  defines explicit ABI adaptation, encoding, allocator matching and foreign
  lifetime obligations. Ordinary OpenC structs/resources/text/status are not
  automatically C ABI structs. The backend's named adapters supply the bridge.
  General callbacks and foreign unwinding through OpenC frames are not promised.

## Shared result, ownership and text rules

For a `status` result, inspect `status.ok` before using any associated `out`
value. Failure does not provide a usable partial resource unless explicitly
stated. Status-code families differ: some wrappers preserve Win32 codes, while
COM/WinRT provider HRESULT failures commonly become generic `status{code = 1}`.
Do not treat every nonzero code as a losslessly preserved HRESULT or GetLastError.
A resource/allocation limit may terminate a native program rather than returning
a recoverable status; these wrappers do not catch every language/runtime fault.

Acquire resources through their factory functions. Public fields describe the
representation, not permission to copy ownership, set `open`/`owned` arbitrarily,
forge raw pointers, or destroy a borrowed OS handle. `own` consumes the source
value even on a reported failure; `ref` borrows it for the call. Void consuming
cleanup functions do not report cleanup errors and are not retry tokens.
Pair each resource with its own destructor/allocator family; do not substitute
`CloseHandle`, `DeleteObject`, `FreeLibrary`, `HeapFree` or `memory.free` for one
another. Keep heaps/libraries/COM initialization alive while dependent values
are used.

Public `text` is UTF-8. Explicit transcoding counts UTF-16 code units, not bytes
or Unicode scalar values. An allocated terminator is not part of the reported
payload length. **Length-bearing conversions can preserve embedded NUL data;
zero-terminated Windows paths, registry names, titles and shell targets cannot.**
Exclude embedded NUL from such arguments: these source wrappers do not uniformly
reject it, and an OS call can stop at the first NUL. No path canonicalization,
normalization, environment expansion, shell quoting or BOM removal should be
inferred unless the individual operation says so.

COM/WinRT initialization belongs to the calling thread. Balance every successful
initialization, including an already-initialized success, on that thread; do not
assume an interface is marshalled merely because it is wrapped in `Unknown`.
See [CoInitializeEx](https://learn.microsoft.com/en-us/windows/win32/api/combaseapi/nf-combaseapi-coinitializeex).
Windows HSTRING uses a null handle for the empty string; that is distinct from
this wrapper's narrower nonzero-handle `valid` predicate. See
[HSTRING](https://learn.microsoft.com/en-us/windows/win32/winrt/hstring).

## Module lookup

- [windows.foundation](#module-windows-foundation)
- [windows.file](#module-windows-file)
- [windows.memory](#module-windows-memory)
- [windows.process](#module-windows-process)
- [windows.thread](#module-windows-thread)
- [windows.console](#module-windows-console)
- [windows.window](#module-windows-window)
- [windows.graphics](#module-windows-graphics)
- [windows.resources](#module-windows-resources)
- [windows.network](#module-windows-network)
- [windows.registry](#module-windows-registry)
- [windows.shell](#module-windows-shell)
- [windows.com](#module-windows-com)
- [windows.winrt](#module-windows-winrt)
- [windows.raw.foundation](#module-windows-raw-foundation)
- [windows.raw.file](#module-windows-raw-file)
- [windows.raw.memory](#module-windows-raw-memory)
- [windows.raw.process](#module-windows-raw-process)
- [windows.raw.thread](#module-windows-raw-thread)
- [windows.raw.window](#module-windows-raw-window)
- [windows.raw.graphics](#module-windows-raw-graphics)

<a id="module-windows-foundation"></a>
## windows.foundation

UTF-8/UTF-16 conversion, owned text and Windows error descriptions.

Source: [windows.foundation/source/foundation.p](windows.foundation/source/foundation.p). Source SHA-256: `0aee33516b4f2cc12c374e9ed5169fa9595c54620758280492563c698cc1fcdf`.

Embedded source and dedicated friendly Windows VM bridge are available for this module; native project use still follows the module map. See [target, modes and registration](#target-modes-registration).

<a id="windows.foundation.Utf16"></a>
### windows.foundation.Utf16

```openc
export resource Utf16 {
    own ptr byte data;
    usize units;
}
```

**Behavior and construction:** Owned UTF-16LE payload produced by encode_utf16. An empty successful conversion still owns storage; the terminator is not counted in units.

**Ownership and failure:** Move rather than copy ownership; consume with utf16_destroy. Borrowing its data does not transfer or extend ownership.

**Target/modes/registration:** [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.Utf16.data"></a>
#### Utf16.data

`own ptr byte data`. Owned byte pointer to UTF-16LE storage plus a terminating zero code unit. Do not free it with a different allocator or retain it after utf16_destroy.

<a id="windows.foundation.Utf16.units"></a>
#### Utf16.units

`usize units`. Number of UTF-16 code units in the payload, excluding the terminator; byte extent is two times this count. A supplementary scalar uses two units.

<a id="windows.foundation.OwnedText"></a>
### windows.foundation.OwnedText

```openc
export resource OwnedText {
    own ptr byte data;
    usize length;
}
```

**Behavior and construction:** Owned byte buffer with an explicit length. Conversion/OS-text factories produce UTF-8; file.read_text uses this same representation without validating file encoding.

**Ownership and failure:** Consume with text_destroy. Unsafe view borrows the buffer and must not survive it.

**Target/modes/registration:** [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.OwnedText.data"></a>
#### OwnedText.data

`own ptr byte data`. Owned allocation backing the bytes. A view is not another owner; do not free or modify this pointer independently of its resource.

<a id="windows.foundation.OwnedText.length"></a>
#### OwnedText.length

`usize length`. Payload length in bytes, excluding any added zero terminator, not the number of characters or UTF-16 units.

<a id="windows.foundation.encode-utf16"></a>
### windows.foundation.encode_utf16

```openc
export status encode_utf16(text value, out Utf16 encoded);
```

**Parameters:** value is borrowed UTF-8 text; encoded is assigned only on success.

**Behavior and result:** Strictly transcodes the explicit UTF-8 byte extent to an owned Utf16 value. Empty input succeeds with an empty terminated allocation; embedded NUL can be preserved as payload.

**Failure:** Returns non-ok for rejected encoding, conversion/length limits or provider failure; native allocation-budget faults are not caught.

**Ownership:** Does not consume value; caller owns encoded and must call utf16_destroy.

**Encoding:** UTF-8 to UTF-16LE; units excludes the added terminator and counts surrogate pairs as two.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.decode-utf16"></a>
### windows.foundation.decode_utf16

```openc
export status decode_utf16(ref const Utf16 value, out OwnedText decoded);
```

**Parameters:** value is a borrowed live Utf16; decoded is the successful output.

**Behavior and result:** Transcodes exactly value.units UTF-16 code units to OwnedText; it does not search for a terminator.

**Failure:** Malformed UTF-16, invalid extents or provider limits/conversion failure produce non-ok; no usable decoded result on failure.

**Ownership:** value remains owned by caller; decoded is a separate allocation released with text_destroy.

**Encoding:** UTF-16LE to UTF-8; explicit-length NUL payload can be retained; no BOM stripping or normalization.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.format-error"></a>
### windows.foundation.format_error

```openc
export status format_error(u32 code, out OwnedText message);
```

**Parameters:** code is an explicit Windows error number; message is the output.

**Behavior and result:** Requests the OS error-message text and converts it to owned UTF-8. Message wording, locale and trailing line endings are OS supplied.

**Failure:** Non-ok if a message cannot be formatted, conversion fails or the provider is unavailable; an arbitrary code need not have a message.

**Ownership:** Does not create an error object; destroy the successful message with text_destroy.

**Encoding:** Windows Unicode message text to UTF-8; not a stable machine-readable diagnostic string.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.last-error"></a>
### windows.foundation.last_error

```openc
export u32 last_error();
```

**Parameters:** No parameters.

**Behavior and result:** Returns the provider's current thread-local Windows last-error number as u32. It is an observation, not an explanation of every preceding OpenC call.

**Failure:** No status result. Zero can mean no recorded error; unrelated successful calls may change the observed state.

**Ownership:** No resource acquired or consumed.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.view"></a>
### windows.foundation.view

```openc
export unsafe text view(ref const OwnedText value);
```

**Parameters:** value is a borrowed live OwnedText with readable data covering length bytes.

**Behavior and result:** Returns a text view of that allocation without copying, validating or owning its contents.

**Failure:** No status or UTF-8 validation. A forged extent, invalid encoding or use after release violates caller obligations.

**Ownership:** The view must not outlive the resource, its backing allocation or a mutation that invalidates the bytes.

**Encoding:** Assumes the bytes already satisfy the text representation's UTF-8 requirements; file.read_text alone does not establish that.

**Safety:** Declared unsafe: establish readable extent, valid UTF-8 and lifetime; this is not a checked decoding function.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.utf16-destroy"></a>
### windows.foundation.utf16_destroy

```openc
export void utf16_destroy(own Utf16 value);
```

**Parameters:** value is the owned Utf16 to consume.

**Behavior and result:** Releases its backing buffer; returns void.

**Failure:** No cleanup status; the consumed resource cannot be retried or used again.

**Ownership:** Consumes value exactly once with its matching buffer-release provider.

**Encoding:** No transcoding or content inspection.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="windows.foundation.text-destroy"></a>
### windows.foundation.text_destroy

```openc
export void text_destroy(own OwnedText value);
```

**Parameters:** value is the owned OwnedText to consume.

**Behavior and result:** Releases its backing buffer; returns void.

**Failure:** No cleanup status; invalid/duplicate ownership is not made safe by this call.

**Ownership:** Consumes value; every borrowed text view becomes unusable afterward.

**Encoding:** No transcoding or validation.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.foundation](#module-windows-foundation); [shared constraints](#target-modes-registration).

<a id="module-windows-file"></a>
## windows.file

Owned file handles and whole-file byte/text-buffer operations. This is not a transactional filesystem or streaming reader abstraction.

Source: [windows.file/source/file.p](windows.file/source/file.p). Source SHA-256: `4470b9a682cd9c0668519f39041b016f6da9a7418c116ba310a1ebe11ecbfc05`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.file.File"></a>
### windows.file.File

```openc
export resource File {
    usize value;
    bool open;
}
```

**Behavior and construction:** Owned Windows file handle returned by open/open_read/create_new/replace.

**Ownership and failure:** Use close once; keep the resource alive for ref operations. Do not forge value/open or duplicate the handle by copying fields.

**Target/modes/registration:** [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.File.value"></a>
#### File.value

`usize value`. Windows file HANDLE owned by this resource; it is not a CRT file descriptor or a portable integer file ID.

<a id="windows.file.File.open"></a>
#### File.open

`bool open`. Factory lifecycle flag used by close. It records ownership intent, not an independent OS validity/access check.

<a id="windows.file.Bytes"></a>
### windows.file.Bytes

```openc
export resource Bytes {
    own ptr byte data;
    usize length;
}
```

**Behavior and construction:** Owned allocation returned by read_bytes, with raw bytes and their length.

**Ownership and failure:** Consume with bytes_destroy, not with a heap or text destructor chosen from the pointer's numeric value.

**Target/modes/registration:** [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.Bytes.data"></a>
#### Bytes.data

`own ptr byte data`. Owned byte pointer. Borrow only within the resource's lifetime; the allocation may include a non-payload terminator.

<a id="windows.file.Bytes.length"></a>
#### Bytes.length

`usize length`. Number of payload bytes, including any embedded zero bytes. It is not a Unicode character count.

<a id="windows.file.OpenOptions"></a>
### windows.file.OpenOptions

```openc
export struct OpenOptions {
    bool write;
    bool create;
    bool truncate;
    bool exclusive;
}
```

**Behavior and construction:** Plain value controlling file access and CreateFileW disposition/sharing. No path or handle is stored here.

**Ownership and failure:** Copyable options; constructing options does not acquire a file or validate the requested combination.

**Target/modes/registration:** [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.OpenOptions.write"></a>
#### OpenOptions.write

`bool write`. false requests read access; true enables writes (current native provider requests read/write access).

<a id="windows.file.OpenOptions.create"></a>
#### OpenOptions.create

`bool create`. Allows creation when true. With neither truncate nor exclusive, the current provider opens or creates rather than always truncating.

<a id="windows.file.OpenOptions.truncate"></a>
#### OpenOptions.truncate

`bool truncate`. Requests truncation: existing-file truncation without create, replacement/creation with create. Destructive effects occur during a successful open.

<a id="windows.file.OpenOptions.exclusive"></a>
#### OpenOptions.exclusive

`bool exclusive`. Current provider denies sharing. Together with create it selects create-new, so an existing path is refused even if truncate is also true.

<a id="windows.file.read-options"></a>
### windows.file.read_options

```openc
export OpenOptions read_options();
```

**Parameters:** No parameters.

**Behavior and result:** Returns OpenOptions with write/create/truncate/exclusive all false: open an existing file for reading.

**Failure:** No status, filesystem access or validation.

**Ownership:** Returns only a plain options value.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.create-options"></a>
### windows.file.create_options

```openc
export OpenOptions create_options();
```

**Parameters:** No parameters.

**Behavior and result:** Returns write=true, create=true, truncate=false, exclusive=true, for non-clobbering creation.

**Failure:** No status or filesystem access; actual existence/access checks occur in open/create_new.

**Ownership:** No handle acquired.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.replace-options"></a>
### windows.file.replace_options

```openc
export OpenOptions replace_options();
```

**Parameters:** No parameters.

**Behavior and result:** Returns write=true, create=true, truncate=true, exclusive=false, for replacement or creation.

**Failure:** No status or filesystem access; this constructor does not itself overwrite anything.

**Ownership:** No handle acquired.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.open"></a>
### windows.file.open

```openc
export status open(text path, OpenOptions options, out File file);
```

**Parameters:** path is a filesystem path; options selects access/disposition/sharing; file is the successful output.

**Behavior and result:** Encodes the path and opens/creates it under the supplied options. Read mode requires existence; create-new refuses existence; truncating modes can destroy prior contents.

**Failure:** Non-ok for conversion, path/access/sharing/disposition or OS open failure. No usable output handle on failure. There is no rollback promise for effects after an OS operation has begun.

**Ownership:** Borrows arguments and returns a File owned by caller; close it. Temporary UTF-16 storage is internal.

**Encoding:** UTF-8 path to zero-terminated UTF-16LE. Exclude embedded NUL; no automatic path normalization, environment expansion or shell parsing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.open-read"></a>
### windows.file.open_read

```openc
export status open_read(text path, out File file);
```

**Parameters:** path is the path; file receives the handle on success.

**Behavior and result:** Calls open with read_options: existing file, read access, no creation/truncation.

**Failure:** Same conversion/open failures as open, including missing paths and access restrictions.

**Ownership:** Own the successful File until close; input path remains borrowed.

**Encoding:** UTF-8 path through UTF-16; exclude embedded NUL.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.create-new"></a>
### windows.file.create_new

```openc
export status create_new(text path, out File file);
```

**Parameters:** path is the new file path; file is the output.

**Behavior and result:** Uses create_options to create a new file without replacing an existing entry.

**Failure:** Existing file, missing parent, conversion, access or sharing failures return non-ok. This is not a unique-name generator.

**Ownership:** Successful File is owned; close after use.

**Encoding:** UTF-8 path through UTF-16; exclude embedded NUL.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.replace"></a>
### windows.file.replace

```openc
export status replace(text path, out File file);
```

**Parameters:** path is the target; file is the output.

**Behavior and result:** Uses replace_options to create or truncate the file. It is an explicit destructive open, not an atomic temporary-file replacement.

**Failure:** Non-ok on encoding/open failure; subsequent writes may fail after existing data has already been truncated.

**Ownership:** Own and close the returned File. No old-file backup is returned.

**Encoding:** UTF-8 path through UTF-16; exclude embedded NUL.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.read-bytes"></a>
### windows.file.read_bytes

```openc
export status read_bytes(ref File file, out Bytes bytes);
```

**Parameters:** file is a borrowed open readable seekable file; bytes is the owned output.

**Behavior and result:** Current native implementation obtains file size, seeks to the start, and reads up to that size or EOF into an owned Bytes allocation. It changes the file position and does not provide an atomic snapshot under concurrent writes.

**Failure:** Non-ok on invalid handle, size/seek/read failure or implementation size limit (current native bound 268435455 payload bytes). Resource-budget faults remain possible.

**Ownership:** File stays owned by caller; release successful Bytes with bytes_destroy. A prior returned buffer is not reused or silently freed.

**Encoding:** Raw bytes including NUL; no UTF-8 checking, newline conversion or BOM removal.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.read-text"></a>
### windows.file.read_text

```openc
export status read_text(ref File file, out foundation.OwnedText value);
```

**Parameters:** file is a borrowed readable seekable File; value is the owned output.

**Behavior and result:** Uses the same read provider as read_bytes but wraps its bytes as foundation.OwnedText. It reads from the beginning in the current native provider.

**Failure:** Same size/seek/read failures as read_bytes. Despite its name, this wrapper does not validate UTF-8 or reject binary bytes.

**Ownership:** Keep File for later use/close; destroy value with foundation.text_destroy. Establish encoding before an unsafe foundation.view.

**Encoding:** No decoding or normalization is performed by this source wrapper; bytes must actually be UTF-8 before treated as text.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.write-bytes"></a>
### windows.file.write_bytes

```openc
export status write_bytes(ref File file, const byte[] data);
```

**Parameters:** file is borrowed; data is a borrowed byte slice whose extent is its length.

**Behavior and result:** Writes bytes in order at the current file position, stopping on first reported failure. The source wrapper invokes its one-byte provider per element; an empty slice performs no provider call.

**Failure:** Non-ok can follow a successfully written prefix. No count is returned, and no transaction/rollback or retry-without-duplication guarantee exists.

**Ownership:** Consumes neither File nor slice; keep their storage valid during the call.

**Encoding:** Exact byte payload, including NUL; no encoding conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.write-text"></a>
### windows.file.write_text

```openc
export status write_text(ref File file, text value);
```

**Parameters:** file is borrowed and writable; value is borrowed text.

**Behavior and result:** Writes the UTF-8 bytes at the current file position. It does not append a newline, seek or automatically flush.

**Failure:** Provider/write errors return non-ok; a prefix may already have reached the file. No atomic-write guarantee.

**Ownership:** Retains caller ownership of both handle and text.

**Encoding:** UTF-8 bytes; no UTF-16 file output, BOM insertion or newline translation is implied.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.flush"></a>
### windows.file.flush

```openc
export status flush(ref File file);
```

**Parameters:** file is borrowed and open.

**Behavior and result:** Requests FlushFileBuffers for the handle.

**Failure:** Non-ok on unsupported/invalid handle, access, missing provider or OS flush failure. This does not create an atomic multi-operation transaction.

**Ownership:** Does not close or consume File.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.remove"></a>
### windows.file.remove

```openc
export status remove(text path);
```

**Parameters:** path names the file to delete.

**Behavior and result:** Encodes path and asks Windows to remove that file; this is not recursive directory removal or recycling.

**Failure:** Non-ok for conversion, missing path, access/sharing or OS deletion failure.

**Ownership:** No File handle is returned or consumed. Existing handles remain subject to Windows sharing/lifetime rules.

**Encoding:** UTF-8 path to UTF-16; exclude embedded NUL.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.close"></a>
### windows.file.close

```openc
export void close(own File file);
```

**Parameters:** file is the owned File to consume.

**Behavior and result:** If file.open, invokes the matching handle close; returns void.

**Failure:** No status is exposed for close failure. Reusing the consumed wrapper or a copied raw handle as an owner is invalid.

**Ownership:** Consumes File, not other outstanding buffers from reads.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="windows.file.bytes-destroy"></a>
### windows.file.bytes_destroy

```openc
export void bytes_destroy(own Bytes bytes);
```

**Parameters:** bytes is the owned Bytes to consume.

**Behavior and result:** Releases its read buffer through the matching provider.

**Failure:** No cleanup status; double release or stale views are caller lifetime violations.

**Ownership:** Consumes the allocation exactly once; does not close its originating File.

**Encoding:** No content validation or transcoding.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.file](#module-windows-file); [shared constraints](#target-modes-registration).

<a id="module-windows-memory"></a>
## windows.memory

Private/process heap wrappers. Heap blocks are a distinct allocator family from foundation text buffers.

Source: [windows.memory/source/memory.p](windows.memory/source/memory.p). Source SHA-256: `040e41199f4cdacb960fe1a06b24aa31e73f79ec58a5451a36f1aef4570399e8`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.memory.Heap"></a>
### windows.memory.Heap

```openc
export resource Heap {
    usize value;
    bool owned;
}
```

**Behavior and construction:** A heap handle plus whether the wrapper owns that heap.

**Ownership and failure:** create returns an owned heap; process_heap returns a borrowed one. Destroy blocks first; heap_destroy consumes the wrapper and destroys only owned heaps.

**Target/modes/registration:** [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.Heap.value"></a>
#### Heap.value

`usize value`. Windows heap handle used for allocation/reallocation/release, not an allocation pointer.

<a id="windows.memory.Heap.owned"></a>
#### Heap.owned

`bool owned`. true means heap_destroy will destroy the heap; false means the wrapper borrows the process heap and must not destroy that OS heap.

<a id="windows.memory.Block"></a>
### windows.memory.Block

```openc
export resource Block {
    usize heap;
    own ptr byte data;
    usize length;
}
```

**Behavior and construction:** Owned heap allocation tied to a particular heap, with its requested extent.

**Ownership and failure:** Use block_destroy or consume in resize. The heap must remain alive while the block and its views are used.

**Target/modes/registration:** [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.Block.heap"></a>
#### Block.heap

`usize heap`. The allocator heap handle required by resize/block_destroy; it is borrowed from the Heap owner.

<a id="windows.memory.Block.data"></a>
#### Block.data

`own ptr byte data`. Owned pointer to allocation bytes. Do not pass it to another allocator family's free or keep it after resize/release.

<a id="windows.memory.Block.length"></a>
#### Block.length

`usize length`. Requested accessible byte extent. A zero-length allocation does not authorize indexing even if a provider reserves a physical byte.

<a id="windows.memory.create"></a>
### windows.memory.create

```openc
export status create(out Heap heap);
```

**Parameters:** heap is assigned on success.

**Behavior and result:** Creates a private Windows heap and returns Heap{owned=true}.

**Failure:** Non-ok if the provider/API is unavailable or heap creation fails.

**Ownership:** Caller must release all Blocks before heap_destroy.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.process-heap"></a>
### windows.memory.process_heap

```openc
export Heap process_heap();
```

**Parameters:** No parameters.

**Behavior and result:** Returns a wrapper for the process heap with owned=false; no new private heap is created.

**Failure:** No status result; this is not a proof of an arbitrary user-supplied handle's validity.

**Ownership:** Borrowed heap: consuming heap_destroy does not destroy the OS process heap.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.allocate"></a>
### windows.memory.allocate

```openc
export status allocate(ref Heap heap, usize length, out Block block);
```

**Parameters:** heap is borrowed and live; length is the requested byte extent; block is the output.

**Behavior and result:** Allocates a Block from that heap. The current native provider requests zero-initialized memory; zero length is represented with length zero.

**Failure:** Non-ok on provider/allocation failure. Do not assume the numeric status is a stable HeapAlloc GetLastError code.

**Ownership:** Heap remains owned by caller. Successful Block must be released with block_destroy before the heap dies.

**Encoding:** Raw storage; no text interpretation.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.resize"></a>
### windows.memory.resize

```openc
export status resize(own Block block, usize length, out Block resized);
```

**Parameters:** block is consumed; length is the replacement byte extent; resized is assigned only on success.

**Behavior and result:** Reallocates within block.heap. The data address may change, invalidating all prior views. The returned Block records the new extent.

**Failure:** Non-ok leaves no usable resized output. The signature has consumed block and provides no old-block recovery output; do not retry using the moved value or infer an atomic rollback guarantee.

**Ownership:** Consumes the old resource on both result paths; only a successful replacement is an owned output. Do not independently free stale data.

**Encoding:** Raw storage; no UTF conversion or character-length meaning.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.block-destroy"></a>
### windows.memory.block_destroy

```openc
export void block_destroy(own Block block);
```

**Parameters:** block is the owned allocation to consume.

**Behavior and result:** Frees block.data with its recorded heap.

**Failure:** Void cleanup does not expose a failed free or permit recovery/retry; wrong-heap or forged-pointer use violates the resource contract.

**Ownership:** Consumes Block while borrowing its live heap.

**Encoding:** No content inspection.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="windows.memory.heap-destroy"></a>
### windows.memory.heap_destroy

```openc
export void heap_destroy(own Heap heap);
```

**Parameters:** heap is the Heap wrapper to consume.

**Behavior and result:** Destroys a private heap when owned=true; borrowed process-heap wrappers perform no destroy call.

**Failure:** No cleanup status. Calling while dependent Blocks remain is not a safe way to keep those Blocks usable.

**Ownership:** Consumes wrapper; invalidate all dependent storage before destroying an owned heap.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.memory](#module-windows-memory); [shared constraints](#target-modes-registration).

<a id="module-windows-process"></a>
## windows.process

Child-process creation and handle lifetime. Starts a Windows command line; it does not expose a shell, PTY, cancellation tree or full process-control framework.

Source: [windows.process/source/process.p](windows.process/source/process.p). Source SHA-256: `ef43b6b0d680144041599bb4ebbfd7ba1eb142af401ebb010d382214f12963f1`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.process.Process"></a>
### windows.process.Process

```openc
export resource Process {
    usize process_handle;
    usize thread_handle;
    u32 id;
    bool open;
}
```

**Behavior and construction:** Owns the process and initial-thread handles returned by process creation.

**Ownership and failure:** Keep live for wait/exit_code; close consumes both handles but does not terminate a running process.

**Target/modes/registration:** [windows.process](#module-windows-process); [shared constraints](#target-modes-registration).

<a id="windows.process.Process.process_handle"></a>
#### Process.process_handle

`usize process_handle`. Owned process HANDLE used for waits and exit-code queries. Its numeric value is process-local, not the process ID.

<a id="windows.process.Process.thread_handle"></a>
#### Process.thread_handle

`usize thread_handle`. Owned handle for the initial thread returned by creation, distinct from process_handle; close releases it as well.

<a id="windows.process.Process.id"></a>
#### Process.id

`u32 id`. Windows process ID returned at creation. It is an identifier, not ownership or a permanent lifetime guarantee.

<a id="windows.process.Process.open"></a>
#### Process.open

`bool open`. Factory lifecycle flag checked by close; it is not a live-running predicate.

<a id="windows.process.start"></a>
### windows.process.start

```openc
export status start(text command, bool hidden, out Process child);
```

**Parameters:** command is a Windows executable command line, hidden requests hidden creation/presentation, child is the successful output.

**Behavior and result:** Encodes the command and creates a process using the caller's current directory. Quoting the executable and its arguments is the caller's job; no shell grammar or environment expansion is supplied by this wrapper.

**Failure:** Encoding, OS creation, access or executable lookup failure returns non-ok with no usable child. Hidden mode does not promise that arbitrary child code can never display its own UI.

**Ownership:** Returns owned process/thread handles. The child has an independent lifetime; close handles when finished.

**Encoding:** UTF-8 command to mutable terminated UTF-16 for CreateProcessW; exclude embedded NUL. No quoting is added.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.process](#module-windows-process); [shared constraints](#target-modes-registration).

<a id="windows.process.start-in"></a>
### windows.process.start_in

```openc
export status start_in(
    text command, text directory, bool hidden, out Process child
);
```

**Parameters:** command is the Windows command line; directory is the child's working directory; hidden is the presentation request; child is the output.

**Behavior and result:** Like start, with an explicit working directory. Does not change the OpenC caller's current directory.

**Failure:** Non-ok on either string conversion or process/directory/access failure.

**Ownership:** Own the returned Process and close it; command/directory buffers are borrowed and temporary conversion storage is internal.

**Encoding:** UTF-8 command/directory to UTF-16; exclude embedded NUL and provide your own command-line quoting.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.process](#module-windows-process); [shared constraints](#target-modes-registration).

<a id="windows.process.wait"></a>
### windows.process.wait

```openc
export status wait(
    ref Process child, optional u32 timeout, out bool timed_out
);
```

**Parameters:** child is borrowed and live; timeout is optional milliseconds; timed_out is assigned only on success.

**Behavior and result:** Waits for the process to signal exit. Absent timeout waits indefinitely; present zero polls. A successful wait with timed_out=true means timeout elapsed, not that the process exited.

**Failure:** Non-ok for an invalid/closed handle or OS wait failure. Closing the handle concurrently with a pending wait violates the precondition. Win32's u32 all-ones value also denotes an infinite wait, even if passed as a present timeout.

**Ownership:** Does not consume child or terminate it; the caller must still close the Process.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.process](#module-windows-process); [shared constraints](#target-modes-registration).

<a id="windows.process.exit-code"></a>
### windows.process.exit_code

```openc
export status exit_code(ref Process child, out u32 code);
```

**Parameters:** child is borrowed; code receives the OS exit-code value on success.

**Behavior and result:** Queries the process handle without waiting. Windows can return its still-active sentinel while a process runs; this call alone is not an exit-state test.

**Failure:** Non-ok on invalid handle/provider/query failure.

**Ownership:** No ownership change; the Process remains open for later wait/close.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.process](#module-windows-process); [shared constraints](#target-modes-registration).

<a id="windows.process.close"></a>
### windows.process.close

```openc
export void close(own Process child);
```

**Parameters:** child is the owned Process to consume.

**Behavior and result:** If open, closes the initial-thread handle and then the process handle. It does not kill, wait for or cancel the process.

**Failure:** No status result for either close. Do not close while another operation is using those same handles.

**Ownership:** Consumes both owned handles; the process may continue independently after closure.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.process](#module-windows-process); [shared constraints](#target-modes-registration).

<a id="module-windows-thread"></a>
## windows.thread

Unnamed Windows event resources and current-thread utilities. [CreateEventW semantics](https://learn.microsoft.com/en-us/windows/desktop/api/synchapi/nf-synchapi-createeventw) distinguish manual and auto reset; no ResetEvent export or thread-creation API is supplied.

Source: [windows.thread/source/thread.p](windows.thread/source/thread.p). Source SHA-256: `5daab839a16f5aaa557ff78e23ada4f491261f5b2038240bf0952e128380c2f3`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.thread.Event"></a>
### windows.thread.Event

```openc
export resource Event {
    usize value;
    bool open;
}
```

**Behavior and construction:** Owns an unnamed event HANDLE, not a thread or queued-message object.

**Ownership and failure:** Use create_event then close once; do not copy the handle into another owning Event.

**Target/modes/registration:** [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="windows.thread.Event.value"></a>
#### Event.value

`usize value`. Owned event HANDLE used by set/wait; it must originate from the matching event factory.

<a id="windows.thread.Event.open"></a>
#### Event.open

`bool open`. Lifecycle flag for conditional cleanup, not the event's signaled state.

<a id="windows.thread.create-event"></a>
### windows.thread.create_event

```openc
export status create_event(
    bool manual_reset, bool initially_signaled, out Event event
);
```

**Parameters:** manual_reset selects manual versus auto reset, initially_signaled selects the starting state, event is the output.

**Behavior and result:** Creates an unnamed event. Manual-reset events stay signaled until reset by an external operation; this module exposes no reset function. Auto-reset events release one waiter and reset.

**Failure:** Non-ok if event creation/provider resolution fails.

**Ownership:** The successful Event is owned; close after all users/waits finish.

**Encoding:** No text or event name parameter.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="windows.thread.set"></a>
### windows.thread.set

```openc
export status set(ref Event event);
```

**Parameters:** event is a borrowed live Event.

**Behavior and result:** Signals the event. Repeated set calls are not a counter or a queue of future wakeups; reset behavior follows its creation mode.

**Failure:** Non-ok on an invalid handle or provider/SetEvent failure.

**Ownership:** Does not consume event or transfer it to a waiter.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="windows.thread.wait"></a>
### windows.thread.wait

```openc
export status wait(ref Event event, optional u32 timeout, out bool timed_out);
```

**Parameters:** event is borrowed; timeout is optional milliseconds; timed_out is the successful result.

**Behavior and result:** Waits for signal or timeout. Absent timeout is infinite; zero polls. timed_out=true is a successful timeout outcome. Auto-reset signaling may be consumed by a successful waiter.

**Failure:** Non-ok on OS/provider failure. Do not close concurrently. The all-ones u32 millisecond value is Win32 INFINITE, not a finite duration.

**Ownership:** Does not consume event; close separately. No ordering/fairness guarantee between competing waiters is added.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="windows.thread.current-id"></a>
### windows.thread.current_id

```openc
export u32 current_id();
```

**Parameters:** No parameters.

**Behavior and result:** Returns the current Windows thread ID as u32; not a new thread or handle.

**Failure:** No status result; not a portable identifier beyond the executing Windows context.

**Ownership:** No acquired resource.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="windows.thread.sleep"></a>
### windows.thread.sleep

```openc
export void sleep(u32 milliseconds);
```

**Parameters:** milliseconds is the requested delay for the calling thread.

**Behavior and result:** Calls the Windows sleep operation. It is blocking, not an asynchronous timer or an exact scheduling guarantee; zero yields according to Windows scheduling.

**Failure:** No status or cancellation result is exposed.

**Ownership:** No resource acquired or consumed.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="windows.thread.close"></a>
### windows.thread.close

```openc
export void close(own Event event);
```

**Parameters:** event is the owned Event to consume.

**Behavior and result:** Closes its handle when open=true.

**Failure:** No cleanup status; a pending/concurrent wait must be resolved before closure.

**Ownership:** Consumes Event; does not provide reset/signaled-state inspection.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.thread](#module-windows-thread); [shared constraints](#target-modes-registration).

<a id="module-windows-console"></a>
## windows.console

UTF-8 output to the standard output/error handle, adapting to real Windows consoles or redirected streams.

Source: [windows.console/source/console.p](windows.console/source/console.p). Source SHA-256: `f6d56d299106c6674fffa91f83112f55f0dc0ed0cf6f7fc1a5d9350b4effbfdc`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.console.write"></a>
### windows.console.write

```openc
export status write(text value);
```

**Parameters:** value is borrowed text.

**Behavior and result:** Writes to standard output without appending a newline. Console output uses its UTF-16 representation; redirected output uses the UTF-8 bytes.

**Failure:** Non-ok on encoding, missing/invalid output handle or write/provider failure. A prefix can already be visible/written; this is not transactional.

**Ownership:** Does not own or close the standard handle; temporary UTF-16 storage is released internally.

**Encoding:** UTF-8 boundary; wide console output versus UTF-8 redirected bytes. No file BOM or newline conversion is added.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.console](#module-windows-console); [shared constraints](#target-modes-registration).

<a id="windows.console.write-error"></a>
### windows.console.write_error

```openc
export status write_error(text value);
```

**Parameters:** value is borrowed text.

**Behavior and result:** Same operation as write, targeting standard error. It does not append a newline.

**Failure:** Non-ok for conversion/handle/write failure; no partial-byte count or rollback is returned.

**Ownership:** Does not consume text or close standard error.

**Encoding:** UTF-8 boundary, UTF-16 console conversion, UTF-8 bytes when redirected.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.console](#module-windows-console); [shared constraints](#target-modes-registration).

<a id="module-windows-window"></a>
## windows.window

Borrowed HWND values, desktop/title queries and a modal message box. This is not a window-creation or message-loop framework.

Source: [windows.window/source/window.p](windows.window/source/window.p). Source SHA-256: `d6dcc0586af4d708145521c75b42b03a43465c041909b05d40aa823ed86226d2`.

Embedded source and dedicated friendly Windows VM bridge are available for this module; native project use still follows the module map. See [target, modes and registration](#target-modes-registration).

<a id="windows.window.Window"></a>
### windows.window.Window

```openc
export struct Window { usize value; }
```

**Behavior and construction:** Plain borrowed HWND wrapper, not an owned resource.

**Ownership and failure:** No matching destroy export; copying the wrapper does not own or extend the OS window's lifetime.

**Target/modes/registration:** [windows.window](#module-windows-window); [shared constraints](#target-modes-registration).

<a id="windows.window.Window.value"></a>
#### Window.value

`usize value`. Borrowed HWND numeric value. Zero can be passed as a no-owner MessageBox owner, but is not a generally valid window.

<a id="windows.window.desktop"></a>
### windows.window.desktop

```openc
export status desktop(out Window window);
```

**Parameters:** window is assigned on success.

**Behavior and result:** Retrieves the desktop window and wraps its borrowed HWND.

**Failure:** Non-ok if the provider/API is unavailable or no handle is returned.

**Ownership:** Do not destroy the desktop; no owned window is created.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.window](#module-windows-window); [shared constraints](#target-modes-registration).

<a id="windows.window.valid"></a>
### windows.window.valid

```openc
export bool valid(Window window);
```

**Parameters:** window is a borrowed Window.

**Behavior and result:** Returns the current IsWindow-style validity result. A true result is a momentary observation, not a lifetime lock or ownership proof.

**Failure:** False also covers invalid/unavailable provider outcomes; no separate status is returned.

**Ownership:** Does not acquire, retain or destroy the window.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.window](#module-windows-window); [shared constraints](#target-modes-registration).

<a id="windows.window.title"></a>
### windows.window.title

```openc
export status title(Window window, out foundation.OwnedText value);
```

**Parameters:** window is borrowed; value is the owned output.

**Behavior and result:** Queries title text through the Unicode Windows API and returns UTF-8 OwnedText. An empty title can be a successful result.

**Failure:** Invalid window, provider/read/conversion failures return non-ok. A title/window can change during the separate length/read operations; no atomic snapshot is guaranteed.

**Ownership:** Window remains borrowed. Destroy successful title with foundation.text_destroy.

**Encoding:** UTF-16 OS title to UTF-8; length is payload bytes, not screen columns.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.window](#module-windows-window); [shared constraints](#target-modes-registration).

<a id="windows.window.message-box"></a>
### windows.window.message_box

```openc
export status message_box(
    Window owner, text message, text title_text, u32 flags, out i32 selection
);
```

**Parameters:** owner is a borrowed HWND wrapper (zero for no owner); message and title_text are borrowed text; flags is a Windows MessageBox flag word; selection is output.

**Behavior and result:** Displays a modal message box and returns the selected Windows button/result code after it closes. It does not evaluate source or start a GUI event framework.

**Failure:** Non-ok on either conversion, missing provider or OS message-box failure. It can block for user interaction; a zero/error result is not a successful selection.

**Ownership:** No window resource is returned; input strings remain borrowed, temporary encodings are internal.

**Encoding:** UTF-8 text to zero-terminated UTF-16; exclude embedded NUL to avoid truncation.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 operation and the dedicated friendly Windows script/REPL bridge; source loading and evaluator limits still apply. [windows.window](#module-windows-window); [shared constraints](#target-modes-registration).

<a id="module-windows-graphics"></a>
## windows.graphics

Small GDI drawing wrappers. Rectangle coordinates follow the acquired DC's mapping; there is no retained drawing scene or automatic repaint framework.

Source: [windows.graphics/source/graphics.p](windows.graphics/source/graphics.p). Source SHA-256: `d6f145ec795cd472c1842b1b62718286d514475c6f4eb370cfe978a20efdeb1b`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.graphics.Rectangle"></a>
### windows.graphics.Rectangle

```openc
export struct Rectangle {
    i32 left;
    i32 top;
    i32 right;
    i32 bottom;
}
```

**Behavior and construction:** Plain signed-coordinate rectangle passed by value to fill.

**Ownership and failure:** No resource; copying does not acquire a DC or brush. No normalization/reordering of edges is performed.

**Target/modes/registration:** [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.Rectangle.left"></a>
#### Rectangle.left

`i32 left`. Signed left edge in the target DC's logical coordinate system; FillRect includes it.

<a id="windows.graphics.Rectangle.top"></a>
#### Rectangle.top

`i32 top`. Signed top edge in the target DC's logical coordinates; FillRect includes it.

<a id="windows.graphics.Rectangle.right"></a>
#### Rectangle.right

`i32 right`. Signed right edge excluded by FillRect, not a width value.

<a id="windows.graphics.Rectangle.bottom"></a>
#### Rectangle.bottom

`i32 bottom`. Signed bottom edge excluded by FillRect, not a height value.

<a id="windows.graphics.DeviceContext"></a>
### windows.graphics.DeviceContext

```openc
export resource DeviceContext {
    usize value;
    usize window_value;
    bool open;
}
```

**Behavior and construction:** Owns the obligation to release the GetDC result with its originating window.

**Ownership and failure:** Use context_destroy rather than DeleteObject/DeleteDC; keep the borrowed target window appropriate for the DC lifetime.

**Target/modes/registration:** [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.DeviceContext.value"></a>
#### DeviceContext.value

`usize value`. HDC returned by acquire, not a window handle. Preserve the originating window pairing and release through context_destroy rather than a generic handle close.

<a id="windows.graphics.DeviceContext.window_value"></a>
#### DeviceContext.window_value

`usize window_value`. Original borrowed HWND needed for ReleaseDC; preserve it unchanged.

<a id="windows.graphics.DeviceContext.open"></a>
#### DeviceContext.open

`bool open`. Lifecycle flag controlling cleanup; not a validation of either HWND or HDC.

<a id="windows.graphics.Brush"></a>
### windows.graphics.Brush

```openc
export resource Brush {
    usize value;
    bool open;
}
```

**Behavior and construction:** Owned solid-brush GDI object returned by solid_brush.

**Ownership and failure:** Destroy with brush_destroy after use; it is not a stock borrowed brush or general HANDLE.

**Target/modes/registration:** [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.Brush.value"></a>
#### Brush.value

`usize value`. Owned HBRUSH passed to fill; do not substitute a process/event handle or an invented system-color integer.

<a id="windows.graphics.Brush.open"></a>
#### Brush.open

`bool open`. Lifecycle flag used by brush_destroy; not a query of whether the brush is selected into some other DC.

<a id="windows.graphics.acquire"></a>
### windows.graphics.acquire

```openc
export status acquire(window.Window target, out DeviceContext context);
```

**Parameters:** target is a borrowed Window; context receives the successful DC wrapper.

**Behavior and result:** Acquires GetDC(target.value), recording that same window for release. No window is created.

**Failure:** Non-ok on provider/unavailable/failed DC acquisition.

**Ownership:** The returned DeviceContext owns a ReleaseDC obligation; context_destroy when finished.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.solid-brush"></a>
### windows.graphics.solid_brush

```openc
export status solid_brush(u32 color, out Brush brush);
```

**Parameters:** color is a Windows COLORREF value; brush is the output.

**Behavior and result:** Creates a solid-color GDI brush. COLORREF packs red in the low byte, then green and blue; it is not the workbench terminal's packed style word.

**Failure:** Non-ok if the provider cannot resolve/create the brush.

**Ownership:** The successful Brush is owned and must reach brush_destroy.

**Encoding:** No text conversion; color components are numeric bytes.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.fill"></a>
### windows.graphics.fill

```openc
export status fill(
    ref DeviceContext context, Rectangle area, ref Brush brush
);
```

**Parameters:** context and brush are borrowed live resources; area supplies signed rectangle edges.

**Behavior and result:** Calls FillRect with the DC, rectangle and brush. Left/top are included and right/bottom excluded; see [FillRect](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-fillrect). Coordinates are not normalized by the wrapper.

**Failure:** Non-ok on provider/drawing failure. Drawing may already affect the target; this is not an undoable transaction or repaint registration.

**Ownership:** Consumes neither DC nor brush; retain both for the call and release afterward with their distinct destructors.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.context-destroy"></a>
### windows.graphics.context_destroy

```openc
export void context_destroy(own DeviceContext context);
```

**Parameters:** context is the owned DeviceContext to consume.

**Behavior and result:** If open, releases its DC with the originally recorded window value.

**Failure:** No cleanup status. Wrong pairing/forged resources are not repaired.

**Ownership:** Consumes the GetDC/ReleaseDC obligation; does not destroy the window.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="windows.graphics.brush-destroy"></a>
### windows.graphics.brush_destroy

```openc
export void brush_destroy(own Brush brush);
```

**Parameters:** brush is the owned Brush to consume.

**Behavior and result:** If open, deletes its GDI brush object.

**Failure:** No cleanup status; do not release an object still in a usage state that forbids deletion.

**Ownership:** Consumes Brush, not any DC/window.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.graphics](#module-windows-graphics); [shared constraints](#target-modes-registration).

<a id="module-windows-resources"></a>
## windows.resources

Owned module references, current executable location and two deliberately narrow unsafe symbol/call primitives.

Source: [windows.resources/source/resources.p](windows.resources/source/resources.p). Source SHA-256: `bc1a876d8005b45eee43ed3e6538befdab15b0c16f9f3a6110ba91eea715704b`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.resources.Library"></a>
### windows.resources.Library

```openc
export resource Library {
    usize value;
    bool open;
}
```

**Behavior and construction:** Owns one successful library-load reference, not every reference to that module in the process.

**Ownership and failure:** Keep live while using borrowed symbol addresses; close exactly once. Numeric handle copying does not acquire another loader reference.

**Target/modes/registration:** [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="windows.resources.Library.value"></a>
#### Library.value

`usize value`. Windows HMODULE returned by the library loader. It is not a callable function address.

<a id="windows.resources.Library.open"></a>
#### Library.open

`bool open`. Lifecycle flag checked by symbol lookup/cleanup. It does not prove a copied symbol address remains safe after closure.

<a id="windows.resources.executable-path"></a>
### windows.resources.executable_path

```openc
export status executable_path(out foundation.OwnedText path);
```

**Parameters:** path is the successful output.

**Behavior and result:** Asks Windows for the current process executable's path and converts it to OwnedText. This is not argv[0], the current directory or the path of a calling DLL.

**Failure:** Non-ok on API/provider/conversion failure. The current native provider has a bounded path buffer; do not infer an unlimited or filesystem-canonical path result.

**Ownership:** Destroy successful path with foundation.text_destroy.

**Encoding:** OS UTF-16 path to UTF-8; no path normalization or environment expansion is performed.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="windows.resources.load-system"></a>
### windows.resources.load_system

```openc
export status load_system(text name, out Library library);
```

**Parameters:** name is the system DLL name; library is assigned on success.

**Behavior and result:** Loads a module using the system-directory loader policy. Loading executes the DLL's own initialization; it is not just querying metadata.

**Failure:** Non-ok on encoding, loader, dependency or policy failure. It does not make arbitrary names into existing system modules.

**Ownership:** Successful Library owns one reference released with close. Keep it alive for all resolved-address use.

**Encoding:** UTF-8 name to terminated UTF-16; exclude embedded NUL. Use a library name appropriate to the system search policy.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="windows.resources.load-absolute"></a>
### windows.resources.load_absolute

```openc
export status load_absolute(text path, out Library library);
```

**Parameters:** path identifies an explicitly chosen absolute DLL; library is the output.

**Behavior and result:** Loads through the native absolute-path loader policy (DLL directory/default dependency search flags). This is separate from shell.open and does not discover exports automatically.

**Failure:** Encoding, nonabsolute/invalid path, dependency, access or loader failures return non-ok. The OpenC wrapper does not supply a prior filesystem-security/canonicalization check.

**Ownership:** Own one module reference; close after all address uses. Loading trusted code is the application's responsibility.

**Encoding:** UTF-8 path through UTF-16; exclude embedded NUL; no automatic path resolution/quoting.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="windows.resources.close"></a>
### windows.resources.close

```openc
export void close(own Library library);
```

**Parameters:** library is the owned Library to consume.

**Behavior and result:** If open, releases its loader reference. Other loader references may keep the physical DLL mapped.

**Failure:** Void result; it is not a retryable unload confirmation.

**Ownership:** Consumes Library. Do not retain callable addresses under an assumption that this resource still keeps the module alive.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="windows.resources.symbol-ascii-z"></a>
### windows.resources.symbol_ascii_z

```openc
export unsafe status symbol_ascii_z(
    ref const Library library,
    ptr const byte name,
    out usize address
);
```

**Parameters:** library is a borrowed live Library; name is a raw zero-terminated ASCII export name; address is the successful output.

**Behavior and result:** If library.open, resolves that exact named export through GetProcAddress. It returns an untyped numeric address, not a checked function signature.

**Failure:** Closed wrapper returns status code 1; provider/lookup failure is non-ok with no usable output. There is no bounds/terminator scan protecting an arbitrary name pointer.

**Ownership:** Does not consume Library or name. Address borrows the loaded module's lifetime and must not outlive its valid mapping.

**Encoding:** Explicit ASCII bytes ending in NUL, not OpenC text or UTF-16. No case folding or ordinal lookup interface is added.

**Safety:** Declared unsafe: name must be readable through its terminator; keep the correct module alive. The returned address does not certify ABI, type or permission to call arbitrary data.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="windows.resources.call-i32-two"></a>
### windows.resources.call_i32_two

```openc
export unsafe i32 call_i32_two(
    usize address,
    i32 left,
    i32 right
);
```

**Parameters:** address is a live function address with the exact target C ABI signature; left/right are signed i32 arguments.

**Behavior and result:** Invokes the address as a function taking exactly two i32 values and returning i32. No symbol resolution or type discovery occurs here.

**Failure:** No status result or null/signature validation. An invalid pointer/ABI can fault; foreign exceptions must not escape through OpenC frames.

**Ownership:** Does not own or retain the module behind address; the caller must keep it loaded through the call.

**Encoding:** No text conversion; values follow the pinned Windows x64 integer ABI.

**Safety:** Declared unsafe: verify address, executable mapping, exact ABI/signature and callee lifetime. This is not a generic FFI dispatcher or a callback framework.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.resources](#module-windows-resources); [shared constraints](#target-modes-registration).

<a id="module-windows-network"></a>
## windows.network

Winsock session lifetime and local host-name lookup only; no socket/connect/listen/HTTP exports.

Source: [windows.network/source/network.p](windows.network/source/network.p). Source SHA-256: `06cce7881d35b32ebc0058180c13ed4f7c8b04125927bd9e9eb7e89daf9f8215`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.network.Session"></a>
### windows.network.Session

```openc
export resource Session {
    usize module;
    bool active;
}
```

**Behavior and construction:** Owns a successful Winsock startup obligation together with its loaded provider module.

**Ownership and failure:** Close once after all session uses; do not replace close with a bare module unload.

**Target/modes/registration:** [windows.network](#module-windows-network); [shared constraints](#target-modes-registration).

<a id="windows.network.Session.module"></a>
#### Session.module

`usize module`. Owned ws2_32.dll loader reference retained by the provider for the initialized session.

<a id="windows.network.Session.active"></a>
#### Session.active

`bool active`. Successful-start lifecycle flag controlling cleanup; it is not a connection/online-state indicator.

<a id="windows.network.start"></a>
### windows.network.start

```openc
export status start(out Session session);
```

**Parameters:** session is assigned on success.

**Behavior and result:** Loads the Winsock provider and initializes version 2.2 in the current native bridge. It does not connect to a server or create a socket.

**Failure:** Non-ok on loader, symbol or Winsock startup failure; no active output on failure.

**Ownership:** Successful Session owns matching cleanup/module-release obligations, released by close.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.network](#module-windows-network); [shared constraints](#target-modes-registration).

<a id="windows.network.host-name"></a>
### windows.network.host_name

```openc
export status host_name(
    ref Session session, out foundation.OwnedText name
);
```

**Parameters:** session is borrowed and active; name is the owned successful output.

**Behavior and result:** Queries the local host name using the session's provider and converts the result to UTF-8. It does not resolve an arbitrary host, open a connection or provide a DNS client.

**Failure:** Non-ok for missing/invalid session/provider, name-query or conversion failure; native scratch storage is bounded.

**Ownership:** Does not consume Session. Destroy name with foundation.text_destroy independently of later session close.

**Encoding:** OS wide host name to UTF-8; no IDNA conversion, lowercasing or network-name normalization is promised.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.network](#module-windows-network); [shared constraints](#target-modes-registration).

<a id="windows.network.close"></a>
### windows.network.close

```openc
export void close(own Session session);
```

**Parameters:** session is the owned Session to consume.

**Behavior and result:** If active, balances its Winsock startup and releases the retained provider module reference.

**Failure:** No status is exposed for cleanup; repeated destruction is not valid ownership.

**Ownership:** Consumes Session, not returned OwnedText buffers from previous host_name calls.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.network](#module-windows-network); [shared constraints](#target-modes-registration).

<a id="module-windows-registry"></a>
## windows.registry

Existing current-user registry keys and text-value reads. Write-access selection is not an exported setter or key-creation facility.

Source: [windows.registry/source/registry.p](windows.registry/source/registry.p). Source SHA-256: `284f5fdec0ec6da7bf9f07f457707a96e63fa4fc1aa3e48d7b2aeeb6bffe73e2`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.registry.Key"></a>
### windows.registry.Key

```openc
export resource Key {
    usize value;
    bool open;
}
```

**Behavior and construction:** Owns an opened key handle rooted at the current user's registry hive.

**Ownership and failure:** Close once with registry.close. The predefined hive root itself is not returned as an independently owned raw resource to destroy.

**Target/modes/registration:** [windows.registry](#module-windows-registry); [shared constraints](#target-modes-registration).

<a id="windows.registry.Key.value"></a>
#### Key.value

`usize value`. Opened HKEY value used by read_text and matching RegCloseKey cleanup.

<a id="windows.registry.Key.open"></a>
#### Key.open

`bool open`. Lifecycle flag controlling cleanup, not a permission check or guarantee that values remain unchanged.

<a id="windows.registry.open-current-user"></a>
### windows.registry.open_current_user

```openc
export status open_current_user(text subkey, bool write, out Key key);
```

**Parameters:** subkey is relative to HKEY_CURRENT_USER; write selects requested access; key is the successful output.

**Behavior and result:** Opens an existing current-user subkey. The current native provider chooses read or read/write access. It does not create the key, register an application or change a file association.

**Failure:** Non-ok for encoding, absent key, requested-access restrictions, loader or OS open failure.

**Ownership:** Caller owns the returned Key and must close it; subkey text is borrowed.

**Encoding:** UTF-8 subkey to terminated UTF-16; exclude embedded NUL. No path/environment expansion or machine-wide hive selection.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.registry](#module-windows-registry); [shared constraints](#target-modes-registration).

<a id="windows.registry.read-text"></a>
### windows.registry.read_text

```openc
export status read_text(
    ref Key key, text name, out foundation.OwnedText value
);
```

**Parameters:** key is borrowed; name selects a value (empty name selects the default value); value is the owned output.

**Behavior and result:** Queries a text value and converts it to UTF-8. Current native handling accepts REG_SZ and REG_EXPAND_SZ, strips trailing terminators and does not expand environment placeholders.

**Failure:** Non-ok on missing value, wrong value type, provider/conversion failure or a size/type change between query and read. Binary/multi-string values are not a successful text result.

**Ownership:** Key remains owned by caller. Destroy successful OwnedText with foundation.text_destroy.

**Encoding:** UTF-8 value name through UTF-16; exclude embedded NUL in the name. The result is decoded text, not an expanded filesystem path.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.registry](#module-windows-registry); [shared constraints](#target-modes-registration).

<a id="windows.registry.close"></a>
### windows.registry.close

```openc
export void close(own Key key);
```

**Parameters:** key is the owned Key to consume.

**Behavior and result:** If open, releases it with the matching registry-key close operation.

**Failure:** Void result; no close-status or retry guarantee.

**Ownership:** Consumes only Key, not previously returned text buffers.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.registry](#module-windows-registry); [shared constraints](#target-modes-registration).

<a id="module-windows-shell"></a>
## windows.shell

Local application-data location and the shell's open action. Editor-specific association/reveal/clipboard features are separate implementation code, not exports here.

Source: [windows.shell/source/shell.p](windows.shell/source/shell.p). Source SHA-256: `215388349f34c1373290dfeab7afe5216041fa614bf73b357d419f0c34f68363`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.shell.local-app-data"></a>
### windows.shell.local_app_data

```openc
export status local_app_data(out foundation.OwnedText path);
```

**Parameters:** path is the owned successful output.

**Behavior and result:** Requests the current user's local application-data folder through Windows and returns its UTF-8 spelling. It does not create OpenC directories or a scratch file.

**Failure:** Non-ok if the shell provider/folder query/conversion fails; current native lookup uses bounded scratch storage.

**Ownership:** Destroy successful path with foundation.text_destroy.

**Encoding:** OS UTF-16 path to UTF-8; no trailing-component append, lexical normalization or environment-variable expansion API is supplied.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.shell](#module-windows-shell); [shared constraints](#target-modes-registration).

<a id="windows.shell.open"></a>
### windows.shell.open

```openc
export status open(text target);
```

**Parameters:** target is the borrowed shell target, such as a path or URI.

**Behavior and result:** Invokes the shell's open verb for that target. The shell can start another application or show UI. This is not a compiler run command and does not wait for or return a child Process.

**Failure:** Non-ok on target conversion, missing shell provider or shell execution failure. Success means dispatch accepted, not that the chosen application later completed successfully.

**Ownership:** No process/library resource is returned to the caller; temporary conversion is internal.

**Encoding:** UTF-8 to terminated UTF-16. Exclude embedded NUL; no shell-command quoting, source validation or sandbox is added.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.shell](#module-windows-shell); [shared constraints](#target-modes-registration).

<a id="module-windows-com"></a>
## windows.com

GUID/HRESULT values, thread apartment initialization and owned IUnknown-style references. The [projection manifest](windows.com/generated/manifest.json) is a bounded interface description, not every COM API.

Source: [windows.com/source/com.p](windows.com/source/com.p). Source SHA-256: `ceb8afccf5cdbdcb273d6d7b4fed4bf845337925fd6f222badb4b4ab770461c9`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.com.Guid"></a>
### windows.com.Guid

```openc
export struct Guid {
    u64 low;
    u64 high;
}
```

**Behavior and construction:** Plain two-word GUID representation used by the named native adapters. This ordinary OpenC struct is not automatically a layout(c) declaration for arbitrary FFI.

**Ownership and failure:** No allocated storage or interface reference; copying is a value copy.

**Target/modes/registration:** [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.Guid.low"></a>
#### Guid.low

`u64 low`. Low 64-bit word assembled by guid from data1/data2/data3, or supplied by the named IID helper. Preserve the adapter's bit representation.

<a id="windows.com.Guid.high"></a>
#### Guid.high

`u64 high`. High 64-bit word supplied as data4. No automatic parsing of GUID strings or byte-order rewriting occurs.

<a id="windows.com.HResult"></a>
### windows.com.HResult

```openc
export struct HResult {
    i32 value;
}
```

**Behavior and construction:** Plain signed i32 HRESULT value for explicit success/failure inspection and conversion.

**Ownership and failure:** No resource or Windows error object is owned; copying retains only the number.

**Target/modes/registration:** [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.HResult.value"></a>
#### HResult.value

`i32 value`. Signed 32-bit HRESULT. Nonnegative values are success, including nonzero success; negative values are failure. This is not a GetLastError code.

<a id="windows.com.Apartment"></a>
### windows.com.Apartment

```openc
export resource Apartment {
    usize module;
    bool initialized;
}
```

**Behavior and construction:** Owns one successful COM initialization and the native provider reference associated with it.

**Ownership and failure:** Balance with apartment_destroy on the initializing thread; release dependent interface ownership before teardown. Multiple successful initializations require matching cleanup.

**Target/modes/registration:** [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.Apartment.module"></a>
#### Apartment.module

`usize module`. Retained ole32.dll loader reference used for the corresponding CoUninitialize/loader release, not an interface pointer.

<a id="windows.com.Apartment.initialized"></a>
#### Apartment.initialized

`bool initialized`. Factory flag for a successful initialization, including a nonzero success HRESULT; apartment_destroy consults it. It does not record a transferable thread identity.

<a id="windows.com.Unknown"></a>
### windows.com.Unknown

```openc
export resource Unknown {
    ptr byte value;
    bool owned;
}
```

**Behavior and construction:** Owned COM interface reference represented by an untyped pointer and ownership flag; its actual IID is not encoded in this resource type.

**Ownership and failure:** Obtain via memory_stream/query_interface/clone or another documented adapter; unknown_destroy balances that owned reference. Do not copy pointer/owned fields to duplicate ownership.

**Target/modes/registration:** [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.Unknown.value"></a>
#### Unknown.value

`ptr byte value`. COM interface pointer whose first word is the interface vtable. It is not necessarily IInspectable or IActivationFactory and must match the operation being used.

<a id="windows.com.Unknown.owned"></a>
#### Unknown.owned

`bool owned`. Ownership flag, and the ONLY field consulted by com.valid. It is not a null-pointer, generation, IID or OS validity check.

<a id="windows.com.guid"></a>
### windows.com.guid

```openc
export Guid guid(u32 data1, u16 data2, u16 data3, u64 data4);
```

**Parameters:** data1:u32, data2:u16, data3:u16 and data4:u64 are the explicit GUID components.

**Behavior and result:** Returns low=data1 | (data2 shifted 32) | (data3 shifted 48), high=data4, exactly as defined by the source. It does not parse a textual GUID.

**Failure:** No status or external validation; arbitrary bit patterns can be constructed without proving that an interface/class exists.

**Ownership:** Returns only a plain value.

**Encoding:** Numeric bit packing, not UTF text or an inferred cross-target C layout.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.iid-unknown"></a>
### windows.com.iid_unknown

```openc
export Guid iid_unknown();
```

**Parameters:** No parameters.

**Behavior and result:** Returns the source-defined IID_IUnknown Guid constant. This is interface identity, not a loaded interface or class instance.

**Failure:** No status, registry lookup or COM initialization.

**Ownership:** Plain value only.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.hresult"></a>
### windows.com.hresult

```openc
export HResult hresult(i32 value);
```

**Parameters:** value is a signed i32 value.

**Behavior and result:** Wraps value unchanged in HResult. It does not query Windows or reinterpret it as a status object.

**Failure:** No status/validation; any i32 can be wrapped.

**Ownership:** No resource acquired.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.succeeded"></a>
### windows.com.succeeded

```openc
export bool succeeded(HResult value);
```

**Parameters:** value is an HResult value.

**Behavior and result:** Returns true exactly when value.value >= 0; nonzero successful HRESULTs also return true.

**Failure:** No error result. This does not inspect a thread's last error or an output pointer.

**Ownership:** No ownership change.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.failed"></a>
### windows.com.failed

```openc
export bool failed(HResult value);
```

**Parameters:** value is an HResult value.

**Behavior and result:** Returns true exactly when value.value < 0.

**Failure:** No separate failure; this is a numeric predicate, not a COM operation.

**Ownership:** No ownership change.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.as-status"></a>
### windows.com.as_status

```openc
export status as_status(HResult value);
```

**Parameters:** value is an HResult.

**Behavior and result:** Maps negative HRESULTs to status{code=1}, all nonnegative values to status{code=0}.

**Failure:** The original HRESULT and distinct success codes are deliberately lost; the returned code is not a lossless Windows error.

**Ownership:** No resource acquired/consumed.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.initialize-multithreaded"></a>
### windows.com.initialize_multithreaded

```openc
export status initialize_multithreaded(out Apartment apartment);
```

**Parameters:** apartment is the successful output for the calling thread.

**Behavior and result:** Requests multithreaded COM initialization (source passes mode 0). A successful already-initialized outcome also creates a cleanup obligation.

**Failure:** Non-ok for incompatible thread initialization, unavailable provider or COM initialization failure; the current native bridge reports generic failure rather than preserving the HRESULT.

**Ownership:** Own Apartment; destroy on the same thread once for every successful call. It does not create worker threads.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.initialize-apartment-threaded"></a>
### windows.com.initialize_apartment_threaded

```openc
export status initialize_apartment_threaded(out Apartment apartment);
```

**Parameters:** apartment is the successful output for the calling thread.

**Behavior and result:** Requests apartment-threaded COM initialization (source passes mode 2). It does not start a message loop.

**Failure:** Non-ok on incompatible apartment state, provider or initialization failure; no successful output on failure.

**Ownership:** Own one matching apartment_destroy obligation on the initializing thread.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.apartment-destroy"></a>
### windows.com.apartment_destroy

```openc
export void apartment_destroy(own Apartment apartment);
```

**Parameters:** apartment is the owned Apartment to consume.

**Behavior and result:** If initialized, balances COM initialization and releases its retained provider module reference.

**Failure:** Void cleanup: no failure status. Destroying on another thread or using interfaces after their required apartment lifetime is not made safe.

**Ownership:** Consumes Apartment; it does not traverse and release all Unknown values automatically.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.valid"></a>
### windows.com.valid

```openc
export bool valid(ref const Unknown value);
```

**Parameters:** value is a borrowed Unknown.

**Behavior and result:** Returns value.owned exactly. It does not dereference the pointer or query the object's vtable/IID.

**Failure:** False means the ownership flag is false; true is not a comprehensive pointer or lifetime validation.

**Ownership:** No AddRef/Release or ownership change.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.memory-stream"></a>
### windows.com.memory_stream

```openc
export status memory_stream(
    ref const Apartment apartment,
    out Unknown stream
);
```

**Parameters:** apartment is a borrowed initialized Apartment; stream is the owned output.

**Behavior and result:** Creates a COM memory-backed stream object and returns its interface pointer wrapped as Unknown. The stream supports IUnknown-style operations; no read/write/seek stream methods are exported here.

**Failure:** An uninitialized Apartment returns code 1 before calling the provider. COM creation/provider failure returns non-ok with no usable stream.

**Ownership:** Keep initialization valid while needed; release the successful stream with unknown_destroy.

**Encoding:** No text conversion or filename input.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.query-interface"></a>
### windows.com.query_interface

```openc
export status query_interface(
    ref const Unknown source,
    Guid iid,
    out Unknown result
);
```

**Parameters:** source is a borrowed valid owned interface; iid selects the requested interface; result is the successful output.

**Behavior and result:** Calls the source interface's QueryInterface using iid. A successful result owns its own reference and can have a different pointer value for the same object.

**Failure:** Source owned=false returns code 1; unsupported IID/provider/COM failure returns non-ok. The wrapper does not validate a forged nonnull pointer or retain an IID tag in result.

**Ownership:** Does not consume source. Release result independently with unknown_destroy; do not infer pointer identity across IIDs.

**Encoding:** Guid numeric representation, no GUID-string parsing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.retain"></a>
### windows.com.retain

```openc
export u32 retain(ref const Unknown value);
```

**Parameters:** value is a borrowed valid owned Unknown.

**Behavior and result:** Calls AddRef and returns its u32 result; it does not return a new Unknown wrapper.

**Failure:** Returns 0 when owned=false. There is no status or pointer-validation guard for forged owned=true values.

**Ownership:** Adds a raw reference without a new owning wrapper: arrange a matching external reference transfer/release deliberately. Prefer clone when another owned OpenC value is desired.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.reference-count"></a>
### windows.com.reference_count

```openc
export u32 reference_count(ref const Unknown value);
```

**Parameters:** value is a borrowed valid owned Unknown.

**Behavior and result:** Performs AddRef followed by Release and returns the latter count, balancing its temporary reference.

**Failure:** Returns 0 for owned=false. The numeric result is observational and is not a stable concurrency/lifetime decision or success status.

**Ownership:** No net added reference on the normal call path; does not create an owner.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.clone"></a>
### windows.com.clone

```openc
export status clone(ref const Unknown source, out Unknown result);
```

**Parameters:** source is a borrowed owned Unknown; result is the new owner.

**Behavior and result:** If valid(source), calls AddRef and wraps the same pointer with owned=true in result.

**Failure:** Source owned=false returns code 1. AddRef has no separate status channel here, and forged pointers can fault.

**Ownership:** Adds an independent owned reference; each clone and original requires its own unknown_destroy.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="windows.com.unknown-destroy"></a>
### windows.com.unknown_destroy

```openc
export void unknown_destroy(own Unknown value);
```

**Parameters:** value is the owned Unknown to consume.

**Behavior and result:** If owned (the same condition as valid), calls Release on its interface pointer.

**Failure:** No cleanup status. A true ownership flag does not validate a forged or stale pointer; Release can destroy the underlying object.

**Ownership:** Consumes one owned reference; borrowed aliases can become stale when the final reference is released.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.com](#module-windows-com); [shared constraints](#target-modes-registration).

<a id="module-windows-winrt"></a>
## windows.winrt

WinRT initialization, owned HSTRING values and narrowly typed IInspectable/IActivationFactory operations represented through com.Unknown. See the [projection manifest](windows.winrt/generated/manifest.json); there is no universal WinRT class projection.

Source: [windows.winrt/source/winrt.p](windows.winrt/source/winrt.p). Source SHA-256: `93ca7c1b84de96a8813a1714fd45b540e2c8cd6f96197cb4c6d4741a2f130dcf`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.winrt.Runtime"></a>
### windows.winrt.Runtime

```openc
export resource Runtime {
    usize module;
    bool initialized;
}
```

**Behavior and construction:** Owns one successful WinRT initialization on the calling thread and the associated provider reference.

**Ownership and failure:** Balance with runtime_destroy on the initializing thread. It is not a transferable scheduler, thread or universal interface owner.

**Target/modes/registration:** [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.Runtime.module"></a>
#### Runtime.module

`usize module`. Retained combase.dll reference used by the matching RoUninitialize/loader cleanup.

<a id="windows.winrt.Runtime.initialized"></a>
#### Runtime.initialized

`bool initialized`. Successful-initialization lifecycle flag consulted by runtime_destroy; not a runtime-class availability predicate.

<a id="windows.winrt.HString"></a>
### windows.winrt.HString

```openc
export resource HString {
    usize value;
    bool owned;
}
```

**Behavior and construction:** Owned HSTRING handle and ownership flag. A null Windows HSTRING represents empty text, while this module's valid predicate checks only nonzero handle.

**Ownership and failure:** Release nonempty owned handles through string_destroy; do not substitute foundation.text_destroy or a process-heap free.

**Target/modes/registration:** [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.HString.value"></a>
#### HString.value

`usize value`. HSTRING handle, not a directly readable UTF-16 pointer. Zero denotes the Windows empty string; valid returns false for it.

<a id="windows.winrt.HString.owned"></a>
#### HString.owned

`bool owned`. Whether the wrapper owns the HSTRING reference. string_destroy checks owned plus valid; valid alone does not inspect this flag.

<a id="windows.winrt.iid-activation-factory"></a>
### windows.winrt.iid_activation_factory

```openc
export com.Guid iid_activation_factory();
```

**Parameters:** No parameters.

**Behavior and result:** Returns the source-defined IActivationFactory Guid constant.

**Failure:** No status or class activation occurs.

**Ownership:** Plain value only.

**Encoding:** GUID representation, no text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.iid-inspectable"></a>
### windows.winrt.iid_inspectable

```openc
export com.Guid iid_inspectable();
```

**Parameters:** No parameters.

**Behavior and result:** Returns the source-defined IInspectable Guid constant.

**Failure:** No status, interface query or type validation occurs.

**Ownership:** Plain value only.

**Encoding:** GUID representation, no text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.initialize-multithreaded"></a>
### windows.winrt.initialize_multithreaded

```openc
export status initialize_multithreaded(out Runtime runtime);
```

**Parameters:** runtime is the successful output for this thread.

**Behavior and result:** Requests WinRT multithreaded initialization (source mode 1), without creating threads.

**Failure:** Non-ok on unavailable provider, incompatible initialization or RoInitialize failure. Native status conversion is generic and not a preserved HRESULT.

**Ownership:** Own Runtime and balance every successful initialization on its originating thread.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.initialize-apartment-threaded"></a>
### windows.winrt.initialize_apartment_threaded

```openc
export status initialize_apartment_threaded(out Runtime runtime);
```

**Parameters:** runtime is the successful output for this thread.

**Behavior and result:** Requests WinRT apartment-threaded initialization (source mode 0). No message loop is started by this function.

**Failure:** Non-ok on provider/initialization failure or incompatible thread state.

**Ownership:** Own one runtime_destroy obligation on the current thread.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.runtime-destroy"></a>
### windows.winrt.runtime_destroy

```openc
export void runtime_destroy(own Runtime runtime);
```

**Parameters:** runtime is the owned Runtime to consume.

**Behavior and result:** If initialized, calls the matching runtime uninitialization and releases its retained provider reference.

**Failure:** Void cleanup, no status. Does not marshal references or discover unclosed HString/Unknown values for you.

**Ownership:** Consumes Runtime on the initialization thread; manage dependent interface lifetimes explicitly.

**Encoding:** No text processing.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.string-create"></a>
### windows.winrt.string_create

```openc
export status string_create(text value, out HString string);
```

**Parameters:** value is borrowed UTF-8 text; string is the successful HString output.

**Behavior and result:** Encodes text and asks Windows to create an HSTRING. It does not implicitly initialize a Runtime. Empty-string creation can succeed with value==0; check status rather than interpreting valid=false as the creation failure.

**Failure:** Non-ok for conversion, provider or HSTRING creation failure. No usable output on failure; native runtime allocation faults are not caught.

**Ownership:** Own the successful HString representation and use string_destroy; temporary conversion is internal.

**Encoding:** UTF-8 to the provider's UTF-16/HSTRING boundary. No BOM removal/normalization; do not infer a null-terminated char pointer from the handle.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.valid"></a>
### windows.winrt.valid

```openc
export bool valid(ref const HString value);
```

**Parameters:** value is a borrowed HString.

**Behavior and result:** Returns value.value != 0, without consulting value.owned or validating handle provenance. Windows' successful empty-string handle therefore returns false.

**Failure:** No status. False can represent an empty string, not just an error; true is not a general handle validation.

**Ownership:** No duplicate or release operation.

**Encoding:** No character decoding or length query.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Pure OpenC operation with no foreign call of its own. It can be evaluated when its source/types are available; this does not enable other native-only provider calls in the module. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.string-destroy"></a>
### windows.winrt.string_destroy

```openc
export void string_destroy(own HString value);
```

**Parameters:** value is the owned HString to consume.

**Behavior and result:** If owned and nonzero, calls WindowsDeleteString. The empty/null representation causes no provider delete call in this wrapper.

**Failure:** No cleanup status; a foreign/freed/forged handle is not made valid.

**Ownership:** Consumes the HString ownership; does not release a com.Unknown or foundation buffer.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.activation-factory"></a>
### windows.winrt.activation_factory

```openc
export status activation_factory(
    ref const HString class_name,
    com.Guid iid,
    out com.Unknown factory
);
```

**Parameters:** class_name is a borrowed nonempty HString naming a runtime class; iid requests the factory interface; factory is the successful com.Unknown.

**Behavior and result:** Requests the named class's activation factory for the specified IID. This module does not enumerate/install classes. To use activate_instance, request iid_activation_factory and keep the resulting interface type correct.

**Failure:** class_name.value==0 returns code 1. Missing class/registration/interface, provider and activation errors return non-ok, generally without the original HRESULT.

**Ownership:** Class-name ownership remains with caller. Factory is an independent owned COM reference released with com.unknown_destroy; initialize the calling thread appropriately.

**Encoding:** Runtime class name is the HSTRING's Unicode content, not a path or a GUID string.

**Safety:** Not declared unsafe. Use valid factory-produced resources and the lifetime preconditions stated here; public fields do not authorize forged handles.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.activate-instance"></a>
### windows.winrt.activate_instance

```openc
export status activate_instance(
    ref const com.Unknown factory,
    out com.Unknown value
);
```

**Parameters:** factory is a borrowed com.Unknown that actually points to IActivationFactory; value is the owned instance result.

**Behavior and result:** Invokes the IActivationFactory activation method. No automatic QueryInterface is performed to establish that the pointer has this interface.

**Failure:** owned=false fails with code 1; activation failure is non-ok. The source's ownership-flag check cannot detect an Unknown holding some unrelated IID.

**Ownership:** Does not consume factory. Release the successful instance with com.unknown_destroy.

**Encoding:** No text processing.

**Safety:** Not declared unsafe, but the erased Unknown representation is not runtime interface validation: pass an actual IActivationFactory from the appropriate query/factory request, never an arbitrary valid(Unknown).

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.runtime-class-name"></a>
### windows.winrt.runtime_class_name

```openc
export status runtime_class_name(
    ref const com.Unknown value,
    out HString class_name
);
```

**Parameters:** value is a borrowed com.Unknown with an actual IInspectable interface; class_name is the owned output.

**Behavior and result:** Invokes IInspectable's runtime-class-name method and wraps the returned HSTRING. There is no HSTRING-to-text getter exported by this module.

**Failure:** owned=false returns code 1; provider/interface call failure is non-ok. No automatic IID check/query protects an unrelated Unknown.

**Ownership:** Keep the interface live; destroy class_name with string_destroy, not with a COM destructor.

**Encoding:** Returned Windows HSTRING handle; no borrowed UTF-8 view is synthesized.

**Safety:** Not declared unsafe; the caller must supply IInspectable, not merely any owned COM pointer. The wrapper only checks com.valid's ownership flag.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

<a id="windows.winrt.trust-level"></a>
### windows.winrt.trust_level

```openc
export status trust_level(
    ref const com.Unknown value,
    out i32 level
);
```

**Parameters:** value is a borrowed com.Unknown with actual IInspectable; level is the successful i32 output.

**Behavior and result:** Calls IInspectable's trust-level method. The numeric result is an interface-reported value, not an OpenC sandbox or a system authorization grant.

**Failure:** owned=false or interface/provider failure produces non-ok; the original HRESULT is not preserved.

**Ownership:** No owner created; value remains live and borrowed.

**Encoding:** No text conversion.

**Safety:** Not declared unsafe; use an actual IInspectable pointer. No automatic QueryInterface or comprehensive runtime pointer validation occurs.

**Target/modes/registration:** Compiled Windows x64 native-provider operation. A source import does not add its private provider aliases to the script/REPL VM; see the module and shared mode restrictions. [windows.winrt](#module-windows-winrt); [shared constraints](#target-modes-registration).

## Interpreting raw metadata queries

These seven generated modules each export exactly the four zero-argument
functions documented below. Their large comment blocks encode selected metadata
records (type references, DLLs, types, fields, methods, parameters, imports,
constants, layouts and attributes); comments are not OpenC declarations.
In particular, raw_function_count counts described metadata methods, not callable
exports from the generated OpenC module. Each module has four callable query
functions regardless of how large those returned counts are.

The [raw manifest](windows.raw/generated/manifest.json) identifies the pinned
Microsoft.Windows.SDK.Win32Metadata input, generator and x86_64 projection.
Counts are generation-specific constants, not runtime detection of installed
Windows features. Inspect that manifest and generated source comments for record
payload; no record-at-index, method-by-name resolver, symbol address, or generic
Win32 invocation API is exported here. Register the actual raw source to call its
query bodies; an import being accepted as a declared built-in is not equivalent
to materializing those function bodies. Avoid ambiguous short module qualifiers
when importing different modules with the same final component.

<a id="module-windows-raw-foundation"></a>
## windows.raw.foundation

Generated foundation metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.foundation.p](windows.raw/generated/windows.raw.foundation.p). Source SHA-256: `bcee0f0dc80d92c5233e1bff1ae31db014803787772b58ea7a8440042fbd361d`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.foundation.raw-module-name"></a>
### windows.raw.foundation.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "foundation", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.foundation](#module-windows-raw-foundation); [shared constraints](#target-modes-registration).

<a id="windows.raw.foundation.raw-record-count"></a>
### windows.raw.foundation.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 38262 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.foundation](#module-windows-raw-foundation); [shared constraints](#target-modes-registration).

<a id="windows.raw.foundation.raw-type-count"></a>
### windows.raw.foundation.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 59 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.foundation](#module-windows-raw-foundation); [shared constraints](#target-modes-registration).

<a id="windows.raw.foundation.raw-function-count"></a>
### windows.raw.foundation.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 22 described metadata methods/functions. It does NOT mean that 22 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.foundation](#module-windows-raw-foundation); [shared constraints](#target-modes-registration).

<a id="module-windows-raw-file"></a>
## windows.raw.file

Generated file metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.file.p](windows.raw/generated/windows.raw.file.p). Source SHA-256: `344c152102fc627ace936a5f752640f97f313821f52bcfa0635cf26ebe6dd534`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.file.raw-module-name"></a>
### windows.raw.file.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "file", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.file](#module-windows-raw-file); [shared constraints](#target-modes-registration).

<a id="windows.raw.file.raw-record-count"></a>
### windows.raw.file.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 8626 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.file](#module-windows-raw-file); [shared constraints](#target-modes-registration).

<a id="windows.raw.file.raw-type-count"></a>
### windows.raw.file.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 378 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.file](#module-windows-raw-file); [shared constraints](#target-modes-registration).

<a id="windows.raw.file.raw-function-count"></a>
### windows.raw.file.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 424 described metadata methods/functions. It does NOT mean that 424 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.file](#module-windows-raw-file); [shared constraints](#target-modes-registration).

<a id="module-windows-raw-memory"></a>
## windows.raw.memory

Generated memory metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.memory.p](windows.raw/generated/windows.raw.memory.p). Source SHA-256: `f050981dc31fe891af27cc073aef504f68a04725475acc37e222d40f0c9d96ad`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.memory.raw-module-name"></a>
### windows.raw.memory.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "memory", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.memory](#module-windows-raw-memory); [shared constraints](#target-modes-registration).

<a id="windows.raw.memory.raw-record-count"></a>
### windows.raw.memory.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 1440 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.memory](#module-windows-raw-memory); [shared constraints](#target-modes-registration).

<a id="windows.raw.memory.raw-type-count"></a>
### windows.raw.memory.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 48 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.memory](#module-windows-raw-memory); [shared constraints](#target-modes-registration).

<a id="windows.raw.memory.raw-function-count"></a>
### windows.raw.memory.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 106 described metadata methods/functions. It does NOT mean that 106 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.memory](#module-windows-raw-memory); [shared constraints](#target-modes-registration).

<a id="module-windows-raw-process"></a>
## windows.raw.process

Generated process metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.process.p](windows.raw/generated/windows.raw.process.p). Source SHA-256: `21f5dd21893bb59a504f7179d30f4658e3f73dca11af805e64682a808e400d8b`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.process.raw-module-name"></a>
### windows.raw.process.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "process", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.process](#module-windows-raw-process); [shared constraints](#target-modes-registration).

<a id="windows.raw.process.raw-record-count"></a>
### windows.raw.process.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 1149 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.process](#module-windows-raw-process); [shared constraints](#target-modes-registration).

<a id="windows.raw.process.raw-type-count"></a>
### windows.raw.process.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 30 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.process](#module-windows-raw-process); [shared constraints](#target-modes-registration).

<a id="windows.raw.process.raw-function-count"></a>
### windows.raw.process.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 70 described metadata methods/functions. It does NOT mean that 70 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.process](#module-windows-raw-process); [shared constraints](#target-modes-registration).

<a id="module-windows-raw-thread"></a>
## windows.raw.thread

Generated thread metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.thread.p](windows.raw/generated/windows.raw.thread.p). Source SHA-256: `179a46f0353e3da8713218a6507ec5a1d085d2692746b4fdf7e92efc3667dad6`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.thread.raw-module-name"></a>
### windows.raw.thread.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "thread", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.thread](#module-windows-raw-thread); [shared constraints](#target-modes-registration).

<a id="windows.raw.thread.raw-record-count"></a>
### windows.raw.thread.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 3132 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.thread](#module-windows-raw-thread); [shared constraints](#target-modes-registration).

<a id="windows.raw.thread.raw-type-count"></a>
### windows.raw.thread.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 72 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.thread](#module-windows-raw-thread); [shared constraints](#target-modes-registration).

<a id="windows.raw.thread.raw-function-count"></a>
### windows.raw.thread.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 269 described metadata methods/functions. It does NOT mean that 269 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.thread](#module-windows-raw-thread); [shared constraints](#target-modes-registration).

<a id="module-windows-raw-window"></a>
## windows.raw.window

Generated window metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.window.p](windows.raw/generated/windows.raw.window.p). Source SHA-256: `5bc982e6ecb6b248bb8a7c7218726f66f55904b32d208c1a64299622907ef573`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.window.raw-module-name"></a>
### windows.raw.window.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "window", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.window](#module-windows-raw-window); [shared constraints](#target-modes-registration).

<a id="windows.raw.window.raw-record-count"></a>
### windows.raw.window.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 9890 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.window](#module-windows-raw-window); [shared constraints](#target-modes-registration).

<a id="windows.raw.window.raw-type-count"></a>
### windows.raw.window.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 202 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.window](#module-windows-raw-window); [shared constraints](#target-modes-registration).

<a id="windows.raw.window.raw-function-count"></a>
### windows.raw.window.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 424 described metadata methods/functions. It does NOT mean that 424 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.window](#module-windows-raw-window); [shared constraints](#target-modes-registration).

<a id="module-windows-raw-graphics"></a>
## windows.raw.graphics

Generated graphics metadata identity/count queries; comments carry the descriptive projection, not additional public declarations.

Source: [windows.raw/generated/windows.raw.graphics.p](windows.raw/generated/windows.raw.graphics.p). Source SHA-256: `3072613f060c8350eae6332db991a70e92a7c33a0614122a63056545aeab8d95`.

Not an embedded library module: map this source and its imports in the project. Pure local operations do not supply missing foreign provider bridges. See [target, modes and registration](#target-modes-registration).

<a id="windows.raw.graphics.raw-module-name"></a>
### windows.raw.graphics.raw_module_name

```openc
export text raw_module_name();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns "graphics", the short identity of this generated projection. It is not the full import name, a DLL name, an executable path or an address.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** No allocation, reference count or cleanup obligation. A returned text literal is borrowed static text, not an OwnedText.

**Encoding:** Static UTF-8 ASCII identity; no normalization or runtime conversion.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.graphics](#module-windows-raw-graphics); [shared constraints](#target-modes-registration).

<a id="windows.raw.graphics.raw-record-count"></a>
### windows.raw.graphics.raw_record_count

```openc
export usize raw_record_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 8926 selected serialized metadata records in this generation. This counts descriptive record rows, not executable OpenC functions or memory that can be indexed through another API.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no record array or buffer is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.graphics](#module-windows-raw-graphics); [shared constraints](#target-modes-registration).

<a id="windows.raw.graphics.raw-type-count"></a>
### windows.raw.graphics.raw_type_count

```openc
export usize raw_type_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 270 described metadata types in this projection. It is not the number of exported OpenC structs/resources and does not establish layouts or instantiation support for all those types.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no type handle or owned reflection object.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.graphics](#module-windows-raw-graphics); [shared constraints](#target-modes-registration).

<a id="windows.raw.graphics.raw-function-count"></a>
### windows.raw.graphics.raw_function_count

```openc
export usize raw_function_count();
```

**Parameters:** No parameters or lookup key; the module itself selects the generated data set.

**Behavior and result:** Returns 396 described metadata methods/functions. It does NOT mean that 396 Windows functions are exported, callable, dynamically resolved, implemented or runtime-tested by this module.

**Failure:** No status and no OS/provider lookup. The source returns a literal; missing source/module resolution is a compilation/loading problem, not an error result from this query.

**Ownership:** Numeric value only; no symbol pointer, callable table or library reference is returned.

**Encoding:** No text processing.

**Safety:** Not declared unsafe; returns a source literal without dereferencing a foreign resource. Described metadata methods are not callable addresses.

**Target/modes/registration:** Pure generated OpenC query. Its returned data describes Windows x64 metadata; it performs no operating-system or foreign-function lookup. [windows.raw.graphics](#module-windows-raw-graphics); [shared constraints](#target-modes-registration).
