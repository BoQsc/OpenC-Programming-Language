# A bounded Windows UI lifetime in script mode

```powershell
openc script task.p
openc script task.p -- --show
```

Both print `window_result=0` and exit normally on success. The default creates
an actual hidden HWND of the system `STATIC` class, updates its Unicode text,
checks the UTF-16 title length, destroys the window and verifies that the HWND
is no longer valid. No clicking, foreground activation, cursor movement,
registry or clipboard changes are involved. A nonzero printed result identifies
an internal failed step; the exact-output test fails even if the script command
itself exits 0.

The optional `--show` command shows the small window without activation, pumps
messages for at most 1.2 seconds and closes it. Closing it yourself sooner is
also safe. Unattended qualification uses only the hidden default.

This is a Windows x64 **script-evaluator FFI** example, not a claim that arbitrary
Win32 externals are supported by the native linker. The evaluator's current
scalar/pointer ABI bridge supplies the calls. `foundation.Utf16` resources own
the zero-terminated strings until calls finish. An owned `memory.Bytes` buffer
holds the x64 message record. `scope` actions release those buffers and the
window on early return as well as success. A private window procedure or
function-pointer callback is not required: the system class supplies one.

The raw declarations are limited to the used Win32 signatures. Consult
[CreateWindowExW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-createwindowexw)
and [PeekMessageW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-peekmessagew)
before changing styles, parameter widths or message storage. A raw pointer's
validity remains the caller's responsibility inside `unsafe`.
