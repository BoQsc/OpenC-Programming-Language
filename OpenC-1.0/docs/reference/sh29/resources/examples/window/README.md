# Open a Windows GUI until you close it

In Reference, open `example.window`, choose **Open example**, then **Run (F5)**
in the example's tab. A separate small window titled **Ready 世界🙂** opens.
It stays open until you choose its **Close (X)** button. The editor remains
in its running state while the window is open; **Stop (F8)** cancels the run.
Opening the example alone does not execute it.

```powershell
openc script task.p
openc script task.p -- --hidden
```

The first command opens the same visible window and waits until you close it;
there is no automatic close timer. The explicit `--hidden` command is for
automated tests: it creates a hidden HWND, checks and destroys it, and exits
without user interaction. `--show` remains compatible with the visible default.

Both print `window_result=0` and exit normally on success. The example uses
the system `STATIC` class, updates its Unicode title, checks its UTF-16 length,
and verifies that the HWND is invalid after normal destruction. The visible
window is shown without foreground activation or cursor movement. No registry
or clipboard changes are involved. The message loop waits for input instead of
polling, so an idle window does not consume evaluator steps repeatedly.
It handles message errors and quit messages explicitly. A nonzero printed result identifies
an internal failed step; the exact-output test fails even if the script command
itself exits 0.

Unattended example execution passes `--hidden` explicitly. The hosted GUI
workflow also exercises Reference → Open example → Run/F5, verifies the visible
window survives beyond the old 1.2-second limit, closes it normally, and checks
successful output and rerunning. Tests that require visible windows run on the
disposable hosted desktop rather than the current computer user's desktop.

This is a Windows x64 **script-evaluator FFI** example, not a claim that arbitrary
Win32 externals are supported by the native linker. The evaluator's current
scalar/pointer ABI bridge supplies the calls. `foundation.Utf16` resources own
the zero-terminated strings until calls finish. An owned `memory.Bytes` buffer
holds the x64 message record. `scope` actions release those buffers and the
window on early return as well as success. A private window procedure or
function-pointer callback is not required: the system class supplies one.

The raw declarations are limited to the used Win32 signatures. Consult
[CreateWindowExW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-createwindowexw)
and [GetMessageW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getmessagew)
before changing styles, parameter widths or message storage. A raw pointer's
validity remains the caller's responsibility inside `unsafe`.
