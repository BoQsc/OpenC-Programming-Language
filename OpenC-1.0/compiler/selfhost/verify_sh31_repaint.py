"""Sample actual owned GDI surfaces during Run and resize; never force painting."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import threading
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment


def verify(executable, output, baseline=False):
    output.mkdir(parents=True)
    source = output / 'paint.p'
    source.write_text('import system.io;\ni32 main() { io.println("PAINT-RUN"); while true {} return 0; }\n', encoding='utf-8')
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'method': 'GetPixel on owned control backing surfaces, without PrintWindow or redraw injection',
              'scope': 'Detect whole-toolbar wipes and Run output wipes; resize backing-surface transitions are retained, not claimed as visible compositor frames',
              'private_desktop': True, 'desktop_switched': False, 'phases': {}}
    stop = threading.Event()
    failures = []
    phase = ['idle']
    sampler = None
    try:
        with GuiDesktop() as desktop, desktop.process([executable, 'gui', '--new-window', source], output,
                isolated_environment(output / 'state'), output / 'owner') as owner:
            native = desktop.windows(owner)
            window = native.wait(lambda: next(iter(native.find(False)), None), 'paint test editor')['hwnd']
            status = native.control(window, 204)
            native.wait(lambda: native.text(status) == 'Opened', 'paint test ready')
            user = native.user
            user.GetDC.argtypes = [wintypes.HWND]
            user.GetDC.restype = wintypes.HDC
            user.ReleaseDC.argtypes = [wintypes.HWND, wintypes.HDC]
            user.MoveWindow.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.BOOL]
            graphics = ctypes.WinDLL('gdi32', use_last_error=True)
            graphics.GetPixel.argtypes = [wintypes.HDC, ctypes.c_int, ctypes.c_int]
            graphics.GetPixel.restype = wintypes.DWORD
            targets = [('run', native.control(window, 107), 0xdd7e08),
                       ('terminal', native.control(window, 201), 0x2a1710)]
            dpi = user.GetDpiForWindow(window)
            report['style'] = user.GetWindowLongPtrW(window, -16)
            report['extended_style'] = user.GetWindowLongPtrW(window, -20)
            time.sleep(.2)
            user.GetGuiResources.argtypes = [wintypes.HANDLE, wintypes.DWORD]
            user.GetGuiResources.restype = wintypes.DWORD
            report['gdi_objects_before'] = user.GetGuiResources(owner.handle, 0)
            assert report['gdi_objects_before'] > 0

            def sample():
                previous = desktop.user.GetThreadDesktop(desktop.kernel.GetCurrentThreadId())
                try:
                    assert desktop.user.SetThreadDesktop(desktop.handle)
                    desktop.user.SetThreadDpiAwarenessContext(ctypes.c_void_p(-4))
                    while not stop.is_set():
                        current = report['phases'].setdefault(phase[0], {'samples': 0, 'run_valid': 0, 'terminal_valid': 0, 'run_changed': 0, 'terminal_changed': 0, 'invalid': 0, 'examples': []})
                        current['samples'] += 1
                        for name, control, expected in targets:
                            rectangle = wintypes.RECT()
                            assert user.GetClientRect(control, ctypes.byref(rectangle))
                            horizontal, vertical = 5 * dpi // 96, 5 * dpi // 96
                            if name == 'terminal':
                                horizontal, vertical = max(5, rectangle.right - 40), max(5, rectangle.bottom // 2)
                            dc = user.GetDC(control)
                            assert dc
                            try:
                                color = graphics.GetPixel(dc, horizontal, vertical)
                            finally:
                                user.ReleaseDC(control, dc)
                            if color == 0xffffffff:
                                current['invalid'] += 1
                            else:
                                current[name + '_valid'] += 1
                                if color != expected:
                                    current[name + '_changed'] += 1
                                    if sum(row['control'] == name for row in current['examples']) < 12:
                                        current['examples'].append({'control': name, 'color': hex(color)})
                        time.sleep(.001)
                except BaseException as error:
                    failures.append(repr(error))
                finally:
                    desktop.user.SetThreadDesktop(previous)

            sampler = threading.Thread(target=sample, daemon=True)
            sampler.start()
            native.wait(lambda: report['phases'].get('idle', {}).get('terminal_valid', 0) > 30,
                        'idle backing-surface samples', timeout=10)
            phase[0] = 'run-stop'
            for attempt in range(6):
                native.action(window, 107)
                native.wait(lambda: native.text(status).startswith('Program terminal active'), 'running program ' + str(attempt), timeout=15)
                time.sleep(.04)
                native.wait(lambda: native.text(native.control(window, 107)) == 'Stop (F8)', 'combined Stop state')
                native.action(window, 107)
                native.wait(lambda: native.text(status) == 'Stopped', 'stopped program ' + str(attempt))
            phase[0] = 'resize'
            for attempt in range(40):
                assert user.MoveWindow(window, 0, 0, 1000 + (attempt % 9) * 21, 700 + (attempt % 6) * 13, True)
                time.sleep(.012)
            time.sleep(.1)
            phase[0] = 'settled'
            native.wait(lambda: report['phases'].get('settled', {}).get('terminal_valid', 0) > 30,
                        'settled backing-surface samples', timeout=10)
            stop.set()
            sampler.join(5)
            assert not sampler.is_alive() and not failures, failures
            report['gdi_objects_after'] = user.GetGuiResources(owner.handle, 0)
            assert 0 < report['gdi_objects_after'] <= report['gdi_objects_before'] + 8, report
            assert all(row['run_valid'] > 20 and row['terminal_valid'] > 20 for row in report['phases'].values()), report['phases']
            if not baseline:
                assert report['style'] & 0x02000000, 'parent must clip child surfaces'
                assert not report['extended_style'] & 0x02000000, 'global descendant compositing must not delay native scrollbar tracking'
                assert all(row['run_changed'] == 0 for row in report['phases'].values()), report['phases']
                assert all(report['phases'][name]['terminal_changed'] == 0 for name in ('idle', 'run-stop', 'settled')), report['phases']
            report['status'] = 'OBSERVED' if baseline else 'PASS'
            native.post(window, 16)
            assert owner.wait(10) == 0
    finally:
        stop.set()
        if sampler is not None:
            sampler.join(5)
        report['sampler_errors'] = failures
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--baseline', action='store_true')
    arguments = parser.parse_args()
    print(json.dumps(verify(arguments.executable.resolve(strict=True), arguments.output.resolve(), arguments.baseline), indent=2))


if __name__ == '__main__':
    main()
