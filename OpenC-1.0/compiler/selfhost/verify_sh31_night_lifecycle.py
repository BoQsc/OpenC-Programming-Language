"""Stress Night mode initialization, synchronous geometry and frame transitions."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import struct
import threading
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_night_chrome import bounds, capture_chrome


def frame_state(native, window, dark):
    native.user.GetTitleBarInfo.argtypes = [wintypes.HWND, ctypes.c_void_p]
    data = ctypes.create_string_buffer(44)
    struct.pack_into('<I', data, 0, 44)
    assert native.user.GetTitleBarInfo(window, data)
    rectangle = struct.unpack_from('<iiii', data, 4)
    state = struct.unpack_from('<I', data, 20)[0]
    assert rectangle[2] > rectangle[0] and rectangle[3] > rectangle[1] and not state & 0x18000
    style = native.user.GetWindowLongPtrW(window, -16)
    assert style & 0xc00000 == 0xc00000, 'caption style was lost'
    assert native.text(window).startswith('OpenC Editor - [') and '/ build ' in native.text(window)
    library = ctypes.WinDLL('dwmapi')
    library.DwmGetWindowAttribute.argtypes = [wintypes.HWND, wintypes.DWORD, ctypes.c_void_p, wintypes.DWORD]
    library.DwmGetWindowAttribute.restype = ctypes.c_long
    value = wintypes.DWORD()
    result = library.DwmGetWindowAttribute(window, 20, ctypes.byref(value), 4)
    if result >= 0:
        assert value.value == int(dark)
    return {'caption': rectangle, 'caption_state': state, 'maximized': bool(style & 0x1000000),
            'dwm_hresult': result, 'dwm_dark': value.value if result >= 0 else None}


def synchronized(native, window):
    native.user.GetScrollBarInfo.argtypes = [wintypes.HWND, wintypes.LONG, ctypes.c_void_p]
    native.user.GetPropW.argtypes = [wintypes.HWND, wintypes.LPCWSTR]
    native.user.GetPropW.restype = ctypes.c_void_p
    native.message(window, 0)
    for identifier, target in ((230, 200), (232, 201), (234, 203)):
        backing = native.control(window, target)
        native.wait(lambda: not native.user.GetPropW(backing, 'SysSetRedraw'), 'completed native redraw transaction')
        style = native.user.GetWindowLongPtrW(backing, -16)
        for axis in (0, 1):
            control = native.control(window, identifier + axis)
            data = ctypes.create_string_buffer(60)
            struct.pack_into('<I', data, 0, 60)
            valid = native.user.GetScrollBarInfo(backing, -6 + axis, data)
            expected = struct.unpack_from('<iiii', data, 4)
            shown = bool(style & (0x100000 << axis)) and valid and expected[2] > expected[0] and expected[3] > expected[1]
            assert bool(native.user.IsWindowVisible(control)) == bool(shown), ('scroll visibility lag', identifier + axis, style, bool(shown), bool(native.user.IsWindowVisible(control)))
            if shown:
                assert bounds(native, control) == expected, ('scroll geometry lag', identifier + axis, bounds(native, control), expected)


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'private_desktop': True, 'desktop_switched': False, 'cursor_moved': False, 'checks': [],
              'sampling_scope': 'owned GDI backing surfaces, not physical composed-desktop frames',
              'caption_scope': 'native caption geometry/style and supported DWM attribute; not a physical compositor capture'}
    source = output / 'lifecycle.p'
    body = 'import system.io;\ni32 main() {io.println("NIGHT-LIFE");while true {}return 0;}\n'
    body += ('// ' + 'wide ' * 180 + '\n') * 30 + '// Scroll preservation\n' * 1200
    source.write_text(body, encoding='utf-8')
    for index in range(70):
        (output / ('sample-' + str(index).zfill(3) + '.p')).write_text('io.println("not run");\n', encoding='utf-8')
    environment = isolated_environment(output / 'state')
    ini = Path(environment['LOCALAPPDATA']) / 'OpenC/workbench-v1.ini'
    ini.parent.mkdir(parents=True, exist_ok=True)
    ini.write_text('[DesignV1]\nnight=1\n', encoding='utf-8')
    with GuiDesktop() as desktop, desktop.process([executable, 'edit', '--new-window', source], output,
            environment, output / 'owner') as owner:
        native = desktop.windows(owner)
        stop = threading.Event()
        errors = []
        samples = {'valid': 0, 'unavailable': 0, 'offscreen': 0, 'white': []}
        phase = ['startup']
        frame_sampling = threading.Lock()
        sampler = None
        try:
            window = native.wait(lambda: next(iter(native.find(False)), None), 'editor')['hwnd']
            native.wait(lambda: native.text(native.control(window, 204)) == 'Opened' and native.user.IsWindowVisible(window), 'visible ready editor')
            native.user.GetClassLongPtrW.argtypes = [wintypes.HWND, ctypes.c_int]
            native.user.GetClassLongPtrW.restype = ctypes.c_size_t
            assert native.user.GetClassLongPtrW(window, -10) == 0, 'white class brush can erase Night mode'
            report['normal_before_maximizing'] = frame_state(native, window, True)
            assert not report['normal_before_maximizing']['maximized']
            native.user.GetDC.argtypes = [wintypes.HWND]
            native.user.GetDC.restype = wintypes.HDC
            native.user.ReleaseDC.argtypes = [wintypes.HWND, wintypes.HDC]
            dc = native.user.GetDC(window)
            assert dc
            try:
                background = native.message(window, 312, dc, native.control(window, 214))
                assert background
                for message in range(306, 313):
                    brush = native.message(window, message, dc, native.control(window, 214))
                    assert brush == background, ('native color fallback', message, brush, background)
            finally:
                native.user.ReleaseDC(window, dc)
            report['checks'].append('all native control-color messages return Night brushes, including button/dialog/scrollbar fallback backgrounds')
            synchronized(native, window)
            for target, first_bar in ((200, 230), (201, 232), (203, 234)):
                backing = native.control(window, target)
                before = [bool(native.user.IsWindowVisible(native.control(window, identifier))) for identifier in (first_bar, first_bar + 1)]
                native.message(backing, 11, 0)
                try:
                    time.sleep(.025)
                    assert before == [bool(native.user.IsWindowVisible(native.control(window, identifier))) for identifier in (first_bar, first_bar + 1)], 'redraw suspension exposed native scrollbars'
                finally:
                    native.message(backing, 11, 1)
                synchronized(native, window)
            native.user.GetDC.argtypes = [wintypes.HWND]
            native.user.GetDC.restype = wintypes.HDC
            native.user.ReleaseDC.argtypes = [wintypes.HWND, wintypes.HDC]
            native.user.IsIconic.argtypes = [wintypes.HWND]
            native.user.ClientToScreen.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.POINT)]
            native.user.GetSystemMetrics.argtypes = [ctypes.c_int]
            screen = (native.user.GetSystemMetrics(76), native.user.GetSystemMetrics(77),
                      native.user.GetSystemMetrics(78), native.user.GetSystemMetrics(79))
            native.user.MoveWindow.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.BOOL]
            native.user.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
            graphics = ctypes.WinDLL('gdi32')
            graphics.GetPixel.argtypes = [wintypes.HDC, ctypes.c_int, ctypes.c_int]
            graphics.GetPixel.restype = wintypes.DWORD

            def sample():
                previous = desktop.user.GetThreadDesktop(desktop.kernel.GetCurrentThreadId())
                try:
                    assert desktop.user.SetThreadDesktop(desktop.handle)
                    desktop.user.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
                    while not stop.is_set():
                        if native.user.IsWindowVisible(window) and not native.user.IsIconic(window):
                            for identifier in (200, 201, 214):
                                control = native.control(window, identifier)
                                before_bounds = bounds(native, window)
                                before_iconic = bool(native.user.IsIconic(window))
                                rectangle = wintypes.RECT()
                                native.user.GetClientRect(control, ctypes.byref(rectangle))
                                horizontal, vertical = 2, 2
                                if identifier == 201:
                                    horizontal, vertical = max(2, rectangle.right - 40), max(2, rectangle.bottom // 2)
                                origin = wintypes.POINT(horizontal, vertical)
                                native.user.ClientToScreen(control, ctypes.byref(origin))
                                if not (screen[0] <= origin.x < screen[0] + screen[2] and screen[1] <= origin.y < screen[1] + screen[3]):
                                    samples['offscreen'] += 1
                                    continue
                                with frame_sampling:
                                    if native.user.IsIconic(window):
                                        continue
                                    retained=native.user.GetDlgItem(window,300)
                                    before_covered=bool(retained and native.user.IsWindowVisible(retained))
                                    dc = native.user.GetDC(control)
                                    if not dc:
                                        continue
                                    try:
                                        color = graphics.GetPixel(dc, horizontal, vertical)
                                    finally:
                                        native.user.ReleaseDC(control, dc)
                                    after_covered=bool(retained and native.user.IsWindowVisible(retained))
                                if color == 0xffffffff:
                                    samples['unavailable'] += 1
                                else:
                                    samples['valid'] += 1
                                    if all((color >> shift) & 255 > 210 for shift in (0, 8, 16)) and len(samples['white']) < 20:
                                        samples['white'].append({'control': identifier, 'color': hex(color), 'phase': phase[0], 'screen': [origin.x, origin.y], 'before_covered':before_covered,'after_covered':after_covered,
                                            'before_bounds': before_bounds, 'after_bounds': bounds(native, window),
                                            'before_iconic': before_iconic, 'after_iconic': bool(native.user.IsIconic(window))})
                        time.sleep(.001)
                except BaseException as error:
                    errors.append(repr(error))
                finally:
                    desktop.user.SetThreadDesktop(previous)

            sampler = threading.Thread(target=sample, daemon=True)
            sampler.start()
            native.wait(lambda: samples['valid'] > 30, 'initial backing samples')
            phase[0] = 'resize'
            for attempt in range(30):
                assert native.user.MoveWindow(window, 0, 0, 1000 + attempt % 4 * 19, 700 + attempt % 3 * 17, True)
                synchronized(native, window)
            phase[0] = 'negative-coordinate-move'
            for horizontal, vertical in ((-240, 0), (-100, -35), (0, 0)):
                assert native.user.MoveWindow(window, horizontal, vertical, 1050, 760, True)
                synchronized(native, window)
            phase[0] = 'native-child-resize'
            for identifier in (200, 201, 203):
                control = native.control(window, identifier)
                original = wintypes.RECT(*bounds(native, control))
                native.user.MapWindowPoints.argtypes = [wintypes.HWND, wintypes.HWND, ctypes.c_void_p, wintypes.UINT]
                native.user.MapWindowPoints(None, window, ctypes.byref(original), 2)
                for attempt in range(12):
                    assert native.user.MoveWindow(control, original.left, original.top,
                        original.right - original.left - attempt % 3 * 7,
                        original.bottom - original.top - attempt % 3 * 5, False)
                    synchronized(native, window)
                assert native.user.MoveWindow(control, original.left, original.top,
                    original.right - original.left, original.bottom - original.top, True)
            editor = native.control(window, 200)
            phase[0] = 'text-replacement'
            for attempt in range(8):
                native.set_text(editor, 'i32 main(){return 0;}\n' if attempt % 2 == 0 else body)
                synchronized(native, window)
            native.set_text(editor, body)
            phase[0] = 'theme-composition'
            for message in (794, 798, 26):
                native.message(window, message)
                for identifier in (200, 201, 203):
                    native.message(native.control(window, identifier), 794)
                synchronized(native, window)
                frame_state(native, window, True)
            report['checks'].append('scroll surfaces synchronize at native resize/text/theme message boundaries, without waiting for the UI idle loop')
            report['frame_transitions'] = []
            phase[0] = 'maximize-minimize-restore'
            for mode in (3, 9, 6, 9, 3, 9):
                with frame_sampling:
                    native.user.ShowWindow(window, mode)
                    if mode != 6:
                        native.wait(lambda: not native.user.IsIconic(window), 'restored window')
                        report['frame_transitions'].append(frame_state(native, window, True))
                        synchronized(native, window)
                time.sleep(.01)
            report['frame_sampling_scope'] = 'show-state changes serialize with DC reads to avoid a minimize race between IsIconic and GetPixel; no compositor-frame assertion'
            phase[0] = 'run-stop'
            for attempt in range(3):
                native.action(window, 107)
                native.wait(lambda: native.text(native.control(window, 204)).startswith('Program terminal active'), 'Run with Night mode', timeout=30)
                native.action(window, 107)
                native.wait(lambda: native.text(native.control(window, 204)) == 'Stopped', 'Stop with Night mode')
                synchronized(native, window)
            native.wait(lambda: samples['valid'] > 200, 'stress backing samples')
            stop.set()
            sampler.join(5)
            assert not sampler.is_alive() and not errors and not samples['white'], (errors, samples)
            report['samples'] = samples
            report['checks'].append('no white sampled on owned editor/terminal/chrome backing surfaces during resize, theme/composition notifications and Run/Stop, or between completed show-state transitions')
            report['checks'].append('normal caption exists before any maximize; caption geometry and supported DWM state survive maximize/minimize/restore')
            root = native.message(native.control(window, 203), 4362, 0)
            native.message(native.control(window, 203), 4363, 9, root)
            report['settled_surfaces'] = capture_chrome(desktop, native, window, output / 'night-after-stress.png')
            assert native.text(editor) == body and source.read_text(encoding='utf-8') == body
            native.post(window, 16)
            assert owner.wait(10) == 0
            report['status'] = 'PASS'
        finally:
            stop.set()
            if sampler is not None:
                sampler.join(5)
            report['sampler_errors'] = errors
            report['samples'] = samples
            (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(verify(args.executable.resolve(strict=True), args.output.resolve()), indent=2))


if __name__ == '__main__':
    main()
