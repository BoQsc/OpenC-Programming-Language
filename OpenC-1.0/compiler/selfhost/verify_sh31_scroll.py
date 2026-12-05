"""Replay precision wheel and scrollbar messages on an isolated Windows desktop."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import struct
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_ui import rich_font_pixels


def verify(executable, output, baseline=False):
    output.mkdir(parents=True)
    source = output / 'scroll.p'
    body = 'import system.io;\ni32 main() {\ntext wide = "' + 'x' * 600 + '";\n'
    body += ''.join('i32 value_' + str(index) + ' = ' + str(index) + ';\n' for index in range(6000))
    body += 'return 0;\n}\n'
    source.write_text(body, encoding='utf-8')
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'method': 'owned WM_MOUSEWHEEL/WM_MOUSEHWHEEL/WM_VSCROLL messages; no cursor movement or desktop switching',
              'hardware_touchpad_tested': False}
    report['physical_scrollbar_drag_tested'] = False
    try:
        with GuiDesktop() as desktop, desktop.process([executable, 'gui', '--new-window', source], output,
                isolated_environment(output / 'state'), output / 'owner') as owner:
            native = desktop.windows(owner)
            window = native.wait(lambda: next(iter(native.find(False)), None), 'scroll editor')['hwnd']
            editor = native.control(window, 200)
            status = native.control(window, 204)
            native.wait(lambda: native.text(status) == 'Opened', 'source ready')
            report['title'] = native.text(window)
            report['global_compositing'] = bool(native.user.GetWindowLongPtrW(window, -20) & 0x02000000)
            if not baseline:
                assert '/ build ' + report['sha256'][:12] + ']' in report['title']
                assert report['global_compositing'], 'native descendant buffering must remain enabled without style toggles'
                assert not native.user.GetWindowLongPtrW(window, -20) & 0x00080000, 'the root must not use a layered snapshot surface'
            rich_font_pixels(native, editor, native.user.GetDpiForWindow(window))
            remote = owner.kernel.VirtualAllocEx(owner.handle, None, 4096, 0x3000, 4)
            assert remote
            try:
                def point():
                    native.message(editor, 1245, 0, remote)
                    value = ctypes.create_string_buffer(8)
                    transferred = ctypes.c_size_t()
                    assert owner.kernel.ReadProcessMemory(owner.handle, remote, value, 8, ctypes.byref(transferred))
                    return struct.unpack('<ii', value.raw)

                def first():
                    return native.message(editor, 206)

                def setting(action):
                    value = wintypes.DWORD()
                    assert native.user.SystemParametersInfoW(action, 0, ctypes.byref(value), 0)
                    return value.value

                def wheel(control, delta, message=522):
                    native.post(control, message, (delta & 65535) << 16)

                time.sleep(.4)
                native.message(editor, 182, 0, 80)
                time.sleep(.25)
                start = first()
                wheel(editor, 0)
                time.sleep(.05)
                report['zero_editor_delta'] = first() - start
                for attempt in range(12):
                    wheel(editor, -10)
                    time.sleep(.003)
                time.sleep(.25)
                report['precision_editor_rows'] = first() - start
                lines = setting(104)
                report['wheel_lines'] = lines
                for attempt in range(12):
                    wheel(editor, 10)
                    time.sleep(.003)
                time.sleep(.25)
                report['editor_reversal_rows'] = first() - start
                horizontal = point()[0]
                for attempt in range(12):
                    wheel(editor, 10, 526)
                    time.sleep(.003)
                time.sleep(.25)
                report['horizontal_pixels'] = point()[0] - horizontal
                report['wheel_characters'] = setting(108)
                report['thumb_tracking'] = []
                for position in (10000, 20000, 30000, 50000, 60000, 30000, 20000):
                    started = time.perf_counter()
                    native.message(editor, 277, 5 | (position << 16))
                    elapsed = time.perf_counter() - started
                    report['thumb_tracking'].append({'requested': position, 'first': first(), 'point': point(), 'message_seconds': elapsed})
                    if not baseline:
                        assert elapsed <= .150, ('Scrollbar callback exceeded 150 ms', elapsed)
                    time.sleep(.025)
                native.message(editor, 277, 8)
                before = (first(), point())
                time.sleep(.7)
                after = (first(), point())
                report['idle_anchor'] = {'before': before, 'after': after}
                report['source_preserved'] = native.text(editor) == body and native.message(editor, 184) == 0
                report['default_apps_present'] = bool(native.user.GetDlgItem(window, 114))
                if not baseline:
                    assert report['zero_editor_delta'] == 0
                    if 0 < lines < 101:
                        assert report['precision_editor_rows'] == lines, report
                        assert report['editor_reversal_rows'] == 0, report
                    if report['wheel_characters']:
                        assert report['horizontal_pixels'] > 0, report
                    assert before == after, report['idle_anchor']
                    assert report['source_preserved'] and not report['default_apps_present']
            finally:
                assert owner.kernel.VirtualFreeEx(owner.handle, remote, 0, 0x8000)
            program = output / 'output.p'
            program.write_text('import system.io;\ni32 main() { usize row = 0; while row < 400 { io.print("ROW "); io.print(row); io.println(""); row = row + 1; } return 0; }\n', encoding='utf-8')
            with desktop.process([executable, '--open', program], output, owner.environment, output / 'launcher') as launcher:
                assert launcher.wait(10) == 0
            native.wait(lambda: native.text(editor) == program.read_text(), 'output fixture opened')
            native.action(window, 107)
            terminal = native.control(window, 201)
            native.wait(lambda: native.text(status) == 'Run finished successfully' and 'ROW 399' in native.text(terminal), 'output history', timeout=30)
            initial = native.text(terminal)
            wheel(terminal, 0)
            time.sleep(.1)
            report['zero_terminal_unchanged'] = native.text(terminal) == initial
            for attempt in range(12):
                wheel(terminal, 10)
                time.sleep(.003)
            time.sleep(.15)
            report['terminal_precision_text'] = native.text(terminal)
            for attempt in range(12):
                wheel(terminal, -10)
                time.sleep(.003)
            time.sleep(.15)
            report['terminal_reversed_to_live'] = native.text(terminal) == initial
            if not baseline:
                assert report['zero_terminal_unchanged'], report
                assert report['terminal_reversed_to_live'], report
                if 0 < report['wheel_lines'] < 101:
                    assert report['terminal_precision_text'] != initial
            native.post(window, 16)
            assert owner.wait(10) == 0
            report['status'] = 'OBSERVED' if baseline else 'PASS'
    finally:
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
