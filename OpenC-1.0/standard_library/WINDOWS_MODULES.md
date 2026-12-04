# OpenC Windows module reference

The public Windows modules are hand-authored OpenC `.p` sources. Their catalogue
is [standard_library/openc.project.json](openc.project.json). Follow the source
links below for exact parameter types, `own`/`ref` modes, return values and
`out` results. The function lists describe the exported surface, not all Win32.

The released **v1.1.0** compiler uses the first-party Windows x86-64/PE32+ native
backend. The current working-tree preview retains these public module sources;
its additional editor and Windows-shell integration is not a new general Win32
or socket framework. Windows x86-64 Hosted is the implementation target described
here. This page does not extend that claim to other architectures, operating
systems or experimental runtime profiles.

## Complete per-declaration contracts

The [Windows API contract reference](WINDOWS_API_REFERENCE.md) explains every
exported function, resource, struct and field, including all seven generated raw
modules. Its stable declaration/field IDs are indexed by the
[machine-checkable coverage map](../docs/reference/WINDOWS_CONTRACT_COVERAGE.json).
Coverage is 142 Windows declarations and 50 fields across 21 modules; the generated
[whole-library inventory](../docs/reference/API_CATALOG.md) also includes the six
Hosted modules, for 191 declarations and 54 fields in total. These are source and
explanatory-coverage counts, not runtime-test counts.

## Public module index

After `import windows.file;`, for example, exported names are qualified as
`file.open_read`, `file.File`, and so on. Imports must resolve as described under
[Module resolution and embedded content](#module-resolution-and-embedded-content).

| Module and source | Public types | Exported operations |
| --- | --- | --- |
| [windows.foundation](WINDOWS_API_REFERENCE.md#module-windows-foundation) ([source](windows.foundation/source/foundation.p)) | `Utf16`, `OwnedText` | `encode_utf16`, `decode_utf16`, `format_error`, `last_error`, unsafe `view`, `utf16_destroy`, `text_destroy` |
| [windows.file](WINDOWS_API_REFERENCE.md#module-windows-file) ([source](windows.file/source/file.p)) | `File`, `Bytes`, `OpenOptions` | `read_options`, `create_options`, `replace_options`, `open`, `open_read`, `create_new`, `replace`, `read_bytes`, `read_text`, `write_bytes`, `write_text`, `flush`, `remove`, `close`, `bytes_destroy` |
| [windows.memory](WINDOWS_API_REFERENCE.md#module-windows-memory) ([source](windows.memory/source/memory.p)) | `Heap`, `Block` | `create`, `process_heap`, `allocate`, consuming `resize`, `block_destroy`, `heap_destroy` |
| [windows.process](WINDOWS_API_REFERENCE.md#module-windows-process) ([source](windows.process/source/process.p)) | `Process` | `start`, `start_in`, `wait`, `exit_code`, `close` |
| [windows.thread](WINDOWS_API_REFERENCE.md#module-windows-thread) ([source](windows.thread/source/thread.p)) | `Event` | `create_event`, `set`, `wait`, `current_id`, `sleep`, `close` |
| [windows.console](WINDOWS_API_REFERENCE.md#module-windows-console) ([source](windows.console/source/console.p)) | — | `write`, `write_error` |
| [windows.window](WINDOWS_API_REFERENCE.md#module-windows-window) ([source](windows.window/source/window.p)) | `Window` | `desktop`, `valid`, `title`, `message_box` |
| [windows.graphics](WINDOWS_API_REFERENCE.md#module-windows-graphics) ([source](windows.graphics/source/graphics.p)) | `Rectangle`, `DeviceContext`, `Brush` | `acquire`, `solid_brush`, `fill`, `context_destroy`, `brush_destroy` |
| [windows.resources](WINDOWS_API_REFERENCE.md#module-windows-resources) ([source](windows.resources/source/resources.p)) | `Library` | `executable_path`, `load_system`, `load_absolute`, `close`, unsafe `symbol_ascii_z`, unsafe `call_i32_two` |
| [windows.network](WINDOWS_API_REFERENCE.md#module-windows-network) ([source](windows.network/source/network.p)) | `Session` | `start`, `host_name`, `close` |
| [windows.registry](WINDOWS_API_REFERENCE.md#module-windows-registry) ([source](windows.registry/source/registry.p)) | `Key` | `open_current_user`, `read_text`, `close` |
| [windows.shell](WINDOWS_API_REFERENCE.md#module-windows-shell) ([source](windows.shell/source/shell.p)) | — | `local_app_data`, `open` |
| [windows.com](WINDOWS_API_REFERENCE.md#module-windows-com) ([source](windows.com/source/com.p)) | `Guid`, `HResult`, `Apartment`, `Unknown` | GUID/HRESULT helpers, apartment initialization, `memory_stream`, `query_interface`, `retain`, `reference_count`, `clone`, resource cleanup; see [COM and WinRT](#com-and-winrt) |
| [windows.winrt](WINDOWS_API_REFERENCE.md#module-windows-winrt) ([source](windows.winrt/source/winrt.p)) | `Runtime`, `HString` | interface IDs, runtime initialization, HSTRING creation/cleanup, activation factory and instance operations, class name and trust level; see [COM and WinRT](#com-and-winrt) |

These are deliberately small interfaces:

- `windows.thread` exposes events and current-thread utilities, not a public
  thread-creation or scheduling framework.
- `windows.network` provides Winsock initialization/cleanup and the host name;
  it does not export sockets, connect/listen/accept, HTTP or an asynchronous
  networking framework.
- `windows.window` and `windows.graphics` provide the listed window/GDI
  primitives, not the workbench's complete widget or message-loop implementation.
- `windows.registry` can open a current-user key and read text values. Its
  `write` access option does not imply exported create/set/delete operations.
- `windows.shell.open` opens a target through the shell. The preview editor's
  Show in Explorer, Copy Path and file-association controls are compiler/editor
  features, not additional exports from this module.
- `resources.call_i32_two` is a specific two-`i32` call bridge, not an arbitrary
  foreign-function signature dispatcher. `symbol_ascii_z` takes a caller-owned,
  zero-terminated ASCII symbol name through an unsafe pointer boundary.

## COM and WinRT

Both modules have actual source files and entries in the standard-library
catalogue; they are not merely future module names.

`windows.com` exports:

- `guid`, `iid_unknown`, `hresult`, `succeeded`, `failed`, `as_status`;
- `initialize_multithreaded`, `initialize_apartment_threaded`,
  `apartment_destroy`;
- `valid`, `memory_stream`, `query_interface`, `retain`, `reference_count`,
  `clone`, `unknown_destroy`.

Its [projection manifest](windows.com/generated/manifest.json) identifies the
Microsoft x64 GUID/HRESULT and `IUnknown` boundary: QueryInterface, AddRef and
Release, plus apartment initialization. `Unknown` is an owned interface reference;
`clone` produces another owned reference. A successful `query_interface` result
also needs its matching cleanup. `retain` exposes an additional raw reference
increment; it does not return a new owned wrapper.

`windows.winrt` exports:

- `iid_activation_factory`, `iid_inspectable`;
- `initialize_multithreaded`, `initialize_apartment_threaded`, `runtime_destroy`;
- `string_create`, `valid`, `string_destroy`;
- `activation_factory`, `activate_instance`, `runtime_class_name`, `trust_level`.

Its [projection manifest](windows.winrt/generated/manifest.json) describes the
`IInspectable`/`IActivationFactory` and UTF-8/UTF-16 HSTRING boundary. Factory and
instance results use `com.Unknown`; returned class names use `HString`.
`windows.winrt` imports `windows.com`, so an explicit project must make both
modules available. These primitives do not constitute a complete projection of
Windows Runtime classes, XAML, asynchronous operations or every COM interface.
Activation remains dependent on the requested class/interface being available
on the executing Windows installation.

The complete explicit-project example is
[tests/sh23_com_winrt/openc.project.json](../tests/sh23_com_winrt/openc.project.json),
with [executable fixture source](../tests/sh23_com_winrt/source/main.p).

## Ownership, text and failure

Check `status.ok` before reading an `out` result. Public text arguments use UTF-8;
the Windows wrappers encode/decode UTF-16 where required. `foundation.view` is
unsafe because the returned text borrows an `OwnedText` buffer: retain that buffer
for the entire use of its view.

Use the matching consuming cleanup for each successfully acquired resource,
directly or through a local `scope` adapter:

| Resource | Cleanup |
| --- | --- |
| `foundation.Utf16`, `foundation.OwnedText` | `utf16_destroy`, `text_destroy` |
| `file.File`, `file.Bytes` | `close`, `bytes_destroy` |
| `memory.Block`, owned `memory.Heap` | `block_destroy`, `heap_destroy` |
| `process.Process`, `thread.Event` | the respective module's `close` |
| `graphics.DeviceContext`, `graphics.Brush` | `context_destroy`, `brush_destroy` |
| `resources.Library`, `network.Session`, `registry.Key` | the respective module's `close` |
| `com.Apartment`, `com.Unknown` | `apartment_destroy`, `unknown_destroy` |
| `winrt.Runtime`, `winrt.HString` | `runtime_destroy`, `string_destroy` |

Free heap blocks before destroying their heap. `memory.process_heap()` is
borrowed; `heap_destroy` destroys only an owned heap. `resize(own Block, ...)`
consumes the old owned value; use the replacement only after success. A desktop
`Window` is a borrowed handle, not an owned window-creation result.

`file.create_new` refuses to replace an existing file; replacement is the explicit
`file.replace` operation. `process.start` accepts a Windows command line, and
`start_in` additionally takes a working directory. Callers remain responsible
for command-line quoting. `resources.load_system` and `load_absolute` distinguish
a system-library name from an explicit absolute library path.

## Module resolution and embedded content

The standard-library catalogue is an explicit module-to-source mapping, not a
promise that every `import windows.*` searches an installed library directory.
Resolution depends on the command and its project:

| Context | Source lookup |
| --- | --- |
| Project build/check with `openc.project.json` | Use the project's `modules` definitions and the declared built-ins. Register other friendly Windows modules with their source paths and dependencies. |
| SH28 source-file build/run | The CLI constructs a project containing the six Hosted `system.*` modules and `windows.foundation`/`windows.window` from embedded paths. |
| SH28 script/REPL module collection | Explicit project definitions take precedence; missing imports can use the embedded module resolver's allowlist below. |
| Other Windows modules, including COM/WinRT | Use explicit source mappings such as the checked-in fixture projects; they are not automatically added to the embedded bundle. |

The embedded library allowlist in the released SH28/v1.1.0 baseline and current
preview is exactly:

```text
system.file       system.io       system.memory
system.path       system.process  system.text
windows.foundation               windows.window
```

For example, the embedded window source is
`@openc/standard_library/windows.window/source/window.p`. Such paths read the
compiler's immutable bundled content; they do not extract a companion library
tree or fall back to disk. Ordinary source paths use the filesystem and do not
silently fall back to the bundle when missing. A module being present in this
repository does not mean it is present in that executable's embedded allowlist.

The complete twelve-module explicit mapping is
[tests/sh18_windows_modules/openc.project.json](../tests/sh18_windows_modules/openc.project.json).
The [bundle generator](../compiler/selfhost/sh28_generate_content.py), generated
[module-path resolver](../compiler/selfhost/source/sh28_content_index.p),
[source-file CLI project builder](../compiler/selfhost/source/sh28_driver.p) and
[evaluator module collector](../compiler/selfhost/source/sh28_eval_modules.p)
are the corresponding implementation references.

## Native backend and raw metadata

The old description of generated C, TinyCC and `msvcrt.dll` was the historical
SH18 implementation path. It is not the normal released v1.1.0 native-build path.
The first-party Windows x64 backend emits PE32+ code directly; it does not require
a C compiler, a C provider DLL or a CRT for these native bridges. The `.p` files'
`external(c, "ocw_...")` declarations name ABI bindings handled by the compiler;
their spelling alone does not require compiling C.

See the native [Windows dispatch](../compiler/selfhost/source/sh28_windows_backend.p),
[friendly-module bridges](../compiler/selfhost/source/sh28_windows_compat_backend.p)
and [COM/WinRT runtime dispatch](../compiler/selfhost/source/backend_native_runtime_part2b.p).
Optional Windows components are resolved from system DLLs as needed; the absence
of a CRT dependency does not mean an application uses no Windows DLLs.

The separate generated `windows.raw.*` catalogue contains foundation, file,
memory, process, thread, window and graphics projections. Its
[metadata manifest](windows.raw/generated/manifest.json) records the generated
surface. Raw declarations and metadata records are not a guarantee of callable
implementations for every Windows API, nor a replacement for the bounded friendly
surface above.

## Raw query reference

The four exported queries in each raw module report projection identity and
metadata counts. They do not retrieve a callable method, resolve an arbitrary
Win32 symbol or turn the serialized comment records into exported OpenC types.
See the [raw interpretation contract](WINDOWS_API_REFERENCE.md#interpreting-raw-metadata-queries).

| Generated module | Contracts | Source |
| --- | --- | --- |
| `windows.raw.foundation` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-foundation) | [Source](windows.raw/generated/windows.raw.foundation.p) |
| `windows.raw.file` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-file) | [Source](windows.raw/generated/windows.raw.file.p) |
| `windows.raw.memory` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-memory) | [Source](windows.raw/generated/windows.raw.memory.p) |
| `windows.raw.process` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-process) | [Source](windows.raw/generated/windows.raw.process.p) |
| `windows.raw.thread` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-thread) | [Source](windows.raw/generated/windows.raw.thread.p) |
| `windows.raw.window` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-window) | [Source](windows.raw/generated/windows.raw.window.p) |
| `windows.raw.graphics` | [Four identity/count queries](WINDOWS_API_REFERENCE.md#module-windows-raw-graphics) | [Source](windows.raw/generated/windows.raw.graphics.p) |

## Verification references

From the repository root, an external verifier can exercise the twelve-module
fixture through the native backend:

```powershell
python scripts/verify_sh18_windows_modules.py --compiler PATH_TO_OPENC --native-only --output build-output/windows-modules-report.json
```

COM/WinRT has a separate compiler-owned audit:

```powershell
openc com-winrt-audit --root=. --artifacts=build-output/com-winrt --output=build-output/com-winrt-report.json
```

See the [Windows fixture](../tests/sh18_windows_modules/source/main.p),
[SH18 verifier](../scripts/verify_sh18_windows_modules.py),
[COM/WinRT audit implementation](../compiler/selfhost/source/cli_com_winrt_audit.p)
and [SH28 qualification policy](../docs/SH28_QUALIFICATION.md).
Reports combine source/ABI/import checks with particular executable probes.
A suite's total passing checks are not a claim that every exported function has
that many runtime probes, or that all Win32/COM/WinRT behavior is covered.
Python is an external verification tool here, not a normal `openc build` child
dependency. This documentation audit does not claim a fresh execution of those
suites or qualification of an unreleased preview.
