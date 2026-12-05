"""Exercise the actual embedded Design v1 UI on a noninteractive desktop."""
from __future__ import annotations

import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment


def rich_font_pixels(native, editor, dpi):
    kernel = native.owner.kernel
    kernel.VirtualAllocEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
    kernel.VirtualAllocEx.restype = ctypes.c_void_p
    kernel.VirtualFreeEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD]
    kernel.VirtualFreeEx.restype = wintypes.BOOL
    kernel.WriteProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
    kernel.ReadProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
    process = kernel.OpenProcess(0x38, False, native.identity(editor)['pid'])
    assert process
    remote = kernel.VirtualAllocEx(process, None, 4096, 0x3000, 4)
    assert remote
    try:
        data = ctypes.create_string_buffer(116)
        struct.pack_into('<I', data, 0, len(data))
        transferred = ctypes.c_size_t()
        assert kernel.WriteProcessMemory(process, remote, data, len(data), ctypes.byref(transferred))
        native.message(editor, 1082, 0, remote)
        assert kernel.ReadProcessMemory(process, remote, data, len(data), ctypes.byref(transferred))
        height = struct.unpack_from('<i', data, 12)[0]
        return (height * dpi + 720) // 1440
    finally:
        assert kernel.VirtualFreeEx(process, remote, 0, 0x8000)
        kernel.CloseHandle(process)


def rich_zoom(native, editor):
    kernel = native.owner.kernel
    kernel.VirtualAllocEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
    kernel.VirtualAllocEx.restype = ctypes.c_void_p
    kernel.VirtualFreeEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD]
    kernel.ReadProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
    assert native.owns(editor)
    remote = kernel.VirtualAllocEx(native.owner.handle, None, 4096, 0x3000, 4)
    assert remote
    try:
        assert native.message(editor, 1248, remote, remote + 4)
        result = ctypes.create_string_buffer(8)
        transferred = ctypes.c_size_t()
        assert kernel.ReadProcessMemory(native.owner.handle, remote, result, 8, ctypes.byref(transferred)) and transferred.value == 8
        return struct.unpack('<ii', result)
    finally:
        assert kernel.VirtualFreeEx(native.owner.handle, remote, 0, 0x8000)


def tab_rectangle(native, tabs, index):
    kernel = native.owner.kernel
    process = kernel.OpenProcess(0x38, False, native.identity(tabs)['pid'])
    assert process
    remote = kernel.VirtualAllocEx(process, None, 4096, 0x3000, 4)
    assert remote
    try:
        assert native.message(tabs, 4874, index, remote)
        data = ctypes.create_string_buffer(16)
        transferred = ctypes.c_size_t()
        assert kernel.ReadProcessMemory(process, remote, data, len(data), ctypes.byref(transferred))
        return struct.unpack('<iiii', data.raw)
    finally:
        assert kernel.VirtualFreeEx(process, remote, 0, 0x8000)
        kernel.CloseHandle(process)


def tree_items(native, tree):
    kernel = native.owner.kernel
    process = kernel.OpenProcess(0x38, False, native.identity(tree)['pid'])
    assert process
    remote = kernel.VirtualAllocEx(process, None, 4096, 0x3000, 4)
    assert remote
    try:
        pending = [native.message(tree, 4362, 0)]
        result = []
        while pending:
            item = pending.pop()
            if not item:
                continue
            data = ctypes.create_string_buffer(56)
            struct.pack_into('<I', data, 0, 1)
            struct.pack_into('<Q', data, 8, item)
            struct.pack_into('<Q', data, 24, remote + 64)
            struct.pack_into('<i', data, 32, 1800)
            transferred = ctypes.c_size_t()
            assert kernel.WriteProcessMemory(process, remote, data, len(data), ctypes.byref(transferred))
            assert native.message(tree, 4414, 0, remote)
            text = ctypes.create_string_buffer(3600)
            assert kernel.ReadProcessMemory(process, remote + 64, text, len(text), ctypes.byref(transferred))
            result.append((item, text.raw.decode('utf-16-le').split('\0', 1)[0]))
            pending.extend([native.message(tree, 4362, 1, item), native.message(tree, 4362, 4, item)])
            assert len(result) <= 2048
        return result
    finally:
        assert kernel.VirtualFreeEx(process, remote, 0, 0x8000)
        kernel.CloseHandle(process)


def verify_chrome(native, window, path, report, density):
    from PIL import Image
    outer = wintypes.RECT()
    assert native.user.GetWindowRect(window, ctypes.byref(outer))
    origin = wintypes.POINT()
    assert native.user.ClientToScreen(window, ctypes.byref(origin))
    dpi = native.user.GetDpiForWindow(window)
    stroke = max(1, dpi // 96)

    def rectangle(control):
        value = wintypes.RECT()
        assert native.user.GetWindowRect(native.control(window, control), ctypes.byref(value))
        return (value.left - outer.left, value.top - outer.top, value.right - outer.left, value.bottom - outer.top)

    with Image.open(path) as capture:
        frame = capture.convert('RGB')
    close = rectangle(208)
    close_ink = [(column,row) for row in range(close[1],close[3]) for column in range(close[0],close[2])
                 if all(channel<limit for channel,limit in zip(frame.getpixel((column,row)),(150,160,180)))]
    assert close_ink, 'close glyph is missing'
    glyph_width=max(point[0] for point in close_ink)-min(point[0] for point in close_ink)+1
    glyph_height=max(point[1] for point in close_ink)-min(point[1] for point in close_ink)+1
    glyph_limit=(7 if density=='compact' else 9)*dpi//96
    assert glyph_width<=glyph_limit and glyph_height<=glyph_limit,(glyph_width,glyph_height,glyph_limit)
    assert close[2]-close[0]==(22 if density=='compact' else 26)*dpi//96,'close click target was reduced'
    editor = rectangle(200)
    terminal = rectangle(201)
    gutter = rectangle(213)
    search = rectangle(211)
    status = rectangle(204)
    icon = rectangle(228)
    integration = rectangle(113)
    run = rectangle(107)
    details = rectangle(223)
    guide = rectangle(206)
    client_left, client_top = origin.x - outer.left, origin.y - outer.top
    toolbar = (40 if density == 'compact' else 56) * dpi // 96
    probes = {
        'toolbar-divider': (client_left + 4, client_top + toolbar - 1),
        'integration-divider': (client_left + 4, rectangle(207)[1] - 1),
        'integration-divider-under-actions': ((integration[0] + integration[2]) // 2, rectangle(207)[1] - 1),
        'integration-section-divider': (integration[2] - 1, (integration[1] + integration[3]) // 2),
        'toolbar-section-divider': (run[2] + 2 * dpi // 96, (run[1] + run[3]) // 2),
        'project-left': (client_left, (editor[1] + editor[3]) // 2),
        'project-right': (gutter[0] - stroke - 6 * dpi // 96 - 1, (editor[1] + editor[3]) // 2),
        'project-header-divider': (client_left + 4, editor[1] - stroke * 2),
        'editor-left': (gutter[0] - stroke, (editor[1] + editor[3]) // 2),
        'editor-top': ((editor[0] + editor[2]) // 2, editor[1] - stroke),
        'editor-right': (editor[2], (editor[1] + editor[3]) // 2),
        'gutter-divider': (gutter[2] - 1, (gutter[1] + gutter[3]) // 2),
        'output-left': (terminal[0] - stroke, (terminal[1] + terminal[3]) // 2),
        'output-right': (terminal[2], (terminal[1] + terminal[3]) // 2),
        'output-header-divider': ((terminal[0] + terminal[2]) // 2, terminal[1] - 1),
        'output-bottom': ((terminal[0] + terminal[2]) // 2, terminal[3]),
        'status-divider': (client_left + 4, status[1] - stroke),
        'status-details-divider': (details[0] - 6 * dpi // 96, (icon[1] + icon[3]) // 2),
        'search-frame': ((search[0] + search[2]) // 2, search[1] - 3 * dpi // 96),
    }
    colors = {name: frame.getpixel(point) for name, point in probes.items()}
    assert all(color == (200, 211, 225) for color in colors.values()), colors
    for control in (204, 206, 223):
        assert native.user.GetWindowLongPtrW(native.control(window, control), -16) & 512, 'status text is not vertically centered'
    assert not native.user.GetWindowLongPtrW(native.control(window, 201), -16) & 0x800000, 'legacy output bevel retained'
    assert status[1] == icon[1] and status[3] == icon[3] - 3 * dpi // 96, (status, icon)
    assert guide[2] + 8 * dpi // 96 <= details[0], 'status guidance touches the position details'
    green = [(column, row) for row in range(icon[1], icon[3]) for column in range(icon[0], icon[2])
             if (color := frame.getpixel((column, row)))[1] > 90 and color[1] > color[0] * 1.35 and color[1] > color[2] * 1.2]
    assert green, 'status success marker is missing'
    green_bounds = (min(point[0] for point in green), min(point[1] for point in green),
                    max(point[0] for point in green) + 1, max(point[1] for point in green) + 1)
    assert abs(green_bounds[0] + green_bounds[2] - icon[0] - icon[2]) <= 3, (green_bounds, icon)
    assert abs(green_bounds[1] + green_bounds[3] - icon[1] - icon[3]) <= 3, (green_bounds, icon)
    ink = [row for row in range(status[1], status[3]) for column in range(status[0], status[2])
           if all(channel < ceiling for channel, ceiling in zip(frame.getpixel((column, row)), (140, 150, 180)))]
    assert ink
    assert abs(green_bounds[1] + green_bounds[3] - min(ink) - max(ink) - 1) <= max(4, 4 * dpi // 96), (green_bounds, min(ink), max(ink))
    report.setdefault('visual_chrome', []).append({'capture': path.name, 'density': density, 'dpi': dpi,
        'border_probes': len(probes), 'status_icon_bounds': green_bounds, 'status_text_ink_rows': [min(ink), max(ink)],
        'tab_close_ink': [glyph_width,glyph_height], 'tab_close_target_width': close[2]-close[0]})


def verify(executable, output):
    output.mkdir(parents=True)
    product = output / 'copied-alone'
    product.mkdir()
    copied = product / 'openc.exe'
    shutil.copyfile(executable, copied)
    assert sorted(path.name for path in product.iterdir()) == ['openc.exe']
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(copied.read_bytes()).hexdigest(),
              'bytes': copied.stat().st_size, 'checks': [], 'interactive_desktop_switched': False,
              'foreground_activation': False, 'initial_product_files': ['openc.exe']}
    assert report['bytes'] < 12 * 1024 * 1024
    fixtures = output / 'project'
    fixtures.mkdir()
    first = fixtures / 'window.p'
    body = 'import system.io;\n\n// Native workbench: 世界 🙂\ni32 main() {\n    io.println("DESIGN-V1-RUN");\n    return 0;\n}\n'
    first.write_text(body, encoding='utf-8')
    second = fixtures / 'second-世界.p'
    second_body = 'io.println("SECOND-MUST-NOT-RUN");\n'
    second.write_text(second_body, encoding='utf-8')
    folder = fixtures / 'nested'
    folder.mkdir()
    (folder / 'third.p').write_text('io.println("THIRD");\n', encoding='utf-8')
    environment = isolated_environment(output / 'state')
    try:
        with GuiDesktop() as desktop, desktop.process(
                [copied, 'gui', '--new-window', first], product, environment, output / 'owner') as owner:
            native = desktop.windows(owner)
            window = native.wait(lambda: next(iter(native.find(False)), None), 'Design v1 editor', timeout=15)['hwnd']
            editor = native.control(window, 200)
            terminal = native.control(window, 201)
            status = native.control(window, 204)
            tabs = native.control(window, 207)
            native.wait(lambda: native.text(status) == 'Opened', 'initial source')
            digest = hashlib.sha256(copied.read_bytes()).hexdigest()
            identity = subprocess.run([str(copied), '--version'], capture_output=True, text=True, timeout=15, check=True).stdout
            assert 'build-sha256: ' + digest in identity, identity
            assert 'executable: ' + str(copied) in identity, identity
            build_label = '/ build ' + digest[:12] + ']'
            assert build_label in native.text(window), native.text(window)
            report['build_identity'] = {'sha256': digest, 'title': native.text(window), 'cli': identity}
            report['checks'].append('copied-alone GUI title and CLI identify exact executable SHA-256 and path')
            assert native.text(editor) == body
            native.user.MoveWindow.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.BOOL]
            assert native.user.MoveWindow(window, 0, 0, 1400, 1000, True)
            time.sleep(.25)

            def bounds(control):
                rectangle = wintypes.RECT()
                assert native.user.GetWindowRect(native.control(window, control), ctypes.byref(rectangle))
                return [rectangle.left, rectangle.top, rectangle.right, rectangle.bottom]

            native.user.ChildWindowFromPointEx.argtypes = [wintypes.HWND, wintypes.POINT, wintypes.UINT]
            native.user.ChildWindowFromPointEx.restype = wintypes.HWND
            for control in (208, 226):
                rectangle = bounds(control)
                point = wintypes.POINT((rectangle[0] + rectangle[2]) // 2, (rectangle[1] + rectangle[3]) // 2)
                parent=native.user.GetDlgItem(window,299) or window
                assert native.user.ScreenToClient(parent, ctypes.byref(point))
                assert native.user.ChildWindowFromPointEx(parent, point, 1) == native.control(window, control), 'overlay clipped by a sibling'
            report['checks'].append('tab close and search hint are above overlapping siblings and hit-testable')

            graphics = ctypes.WinDLL('gdi32', use_last_error=True)
            graphics.GetObjectW.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p]
            graphics.GetObjectW.restype = ctypes.c_int

            def font_pixels(control):
                if control == 200:
                    return rich_font_pixels(native, native.control(window, control), native.user.GetDpiForWindow(window))
                font = native.message(native.control(window, control), 49)
                data = ctypes.create_string_buffer(92)
                assert graphics.GetObjectW(font, len(data), data)
                return abs(struct.unpack_from('<i', data)[0])

            def choose_setting(down_count):
                native.action(window, 215)
                native.wait(lambda: any(row['class'] == '#32768' for row in native.windows()), 'Settings popup')
                for key in [40] * down_count + [13]:
                    native.post(window, 256, key)
                native.wait(lambda: not any(row['class'] == '#32768' for row in native.windows()), 'Settings choice completed')

            dpi = native.user.GetDpiForWindow(window)
            assert font_pixels(203) == 13 * dpi // 96
            assert font_pixels(200) == 14 * dpi // 96
            assert bounds(107)[3] - bounds(107)[1] == (40 * dpi // 96 - 8 * dpi // 96)
            assert bounds(207)[3] - bounds(207)[1] == 30 * dpi // 96
            report['checks'].append('Compact is the default: DPI-scaled 13 px chrome, 14 px editor, 40/30/30 rows')

            assert not native.user.GetDlgItem(window,114), 'Default Apps button was not removed'
            assert not native.user.IsWindowVisible(native.control(window, 109)), 'separate Stop control must stay hidden'
            assert not native.user.IsWindowVisible(native.control(window, 211)), 'Find input starts inactive'
            assert all(not native.user.IsWindowVisible(native.control(window, control)) for control in (111, 112)), 'file location actions belong to the tab menu'
            for control in (107, 102, 101, 100, 106, 108, 113, 116,
                            214, 215, 216, 219, 220, 221, 222, 223, 224, 225, 227, 228):
                assert native.user.IsWindowVisible(native.control(window, control)), control
                rectangle = bounds(control)
                assert rectangle[2] > rectangle[0] and rectangle[3] > rectangle[1], (control, rectangle)
            assert native.tab_items(tabs) == ['window.p']
            assert native.text(native.control(window,108))=='Tools'
            assert native.text(native.control(window,216))=='Console'
            assert all(not native.user.IsWindowVisible(native.control(window,control)) for control in (217,218,229))
            report['checks'].append('copied-alone embedded shell, icons, controls, horizontal tabs and Unicode source')

            native.action(window, 107)
            native.wait(lambda: native.text(status) == 'Run finished successfully', 'native build and Run', timeout=30)
            native.wait(lambda: 'DESIGN-V1-RUN' in native.text(terminal), 'program output')
            assert build_label in native.text(window)
            assert first.read_text(encoding='utf-8') == body
            report['checks'].append('Run compiles and executes; source remains plain UTF-8')
            desktop.capture(native, window, output / 'design-v1.png')
            verify_chrome(native, window, output / 'design-v1.png', report, 'compact')
            compact_editor = bounds(200)
            from verify_sh28_workbench_gui import native_range_color
            choose_setting(7)
            native.wait(lambda: font_pixels(203) == 16 * dpi // 96 and
                        bounds(207)[3] - bounds(207)[1] == 42 * dpi // 96 and
                        bounds(228)[3] - bounds(228)[1] == 26 * dpi // 96 - max(1, dpi // 96),
                        'Comfortable density fully laid out')
            native.wait(lambda: native_range_color(editor, 0, 6)['COLORREF'] == 0xb5007a, 'Comfortable syntax color restored')
            assert font_pixels(200) == 14 * dpi // 96
            assert bounds(200)[1] > compact_editor[1]
            assert native.text(editor) == body
            desktop.capture(native, window, output / 'comfortable.png')
            verify_chrome(native, window, output / 'comfortable.png', report, 'comfortable')
            choose_setting(6)
            native.wait(lambda: font_pixels(203) == 13 * dpi // 96 and
                        bounds(207)[3] - bounds(207)[1] == 30 * dpi // 96 and
                        bounds(228)[3] - bounds(228)[1] == 22 * dpi // 96 - max(1, dpi // 96),
                        'Compact density fully restored')
            assert font_pixels(200) == 14 * dpi // 96
            assert bounds(200)[1] == compact_editor[1]
            report['checks'].append('real density menu changes geometry without changing editor size or source')

            purple = native.wait(lambda: (result if (result := native_range_color(editor, 0, 6))['COLORREF'] == 0xb5007a else None), 'syntax color restored after density change')
            assert purple['text'] == 'import' and purple['COLORREF'] == 0xb5007a, purple
            changed = body + '// undo and redo\n'
            native.set_text(editor, changed)
            native.message(editor, 185, 1)
            native.wait(lambda: native.text(window).endswith(' *'), 'edited source')
            native.action(window, 103)
            native.wait(lambda: native.text(editor) == body, 'model Undo after highlighting')
            native.action(window, 104)
            native.wait(lambda: native.text(editor) == changed, 'model Redo after highlighting')
            native.action(window, 102)
            native.wait(lambda: first.read_text(encoding='utf-8') == changed, 'plain text Save')
            native.set_text(editor, body)
            native.message(editor, 185, 1)
            native.action(window, 102)
            native.wait(lambda: first.read_text(encoding='utf-8') == body, 'restore test source')
            report['checks'].append('actual syntax color, plain-text Save and model Undo/Redo survive formatting')

            native.action(window, 217)
            command = native.control(window, 202)
            native.wait(lambda: native.user.IsWindowVisible(command), 'REPL command visible')
            native.set_text(command, '40 + 2')
            native.post(command, 256, 13)
            native.wait(lambda: '42' in native.text(terminal), 'REPL result', timeout=15)
            assert 'DESIGN-V1-RUN' not in native.text(terminal)
            repl_text = native.text(terminal)
            assert '> 40 + 2' in repl_text
            native.action(window, 216)
            native.wait(lambda: 'DESIGN-V1-RUN' in native.text(terminal), 'retained Output')
            assert not native.user.IsWindowVisible(command)
            assert '40 + 2' not in native.text(terminal)
            native.action(window, 217)
            native.wait(lambda: native.text(terminal) == repl_text, 'retained REPL')
            native.action(window, 219)
            native.wait(lambda: not native.text(terminal).strip(), 'clear selected view')
            native.action(window, 216)
            native.wait(lambda: 'DESIGN-V1-RUN' in native.text(terminal), 'other view unaffected by Clear')
            report['checks'].append('Console and optional Interactive Session retain independent transcripts; evaluation, echo and scoped Clear work')

            native.action(window, 226)
            native.wait(lambda: not native.user.IsWindowVisible(native.control(window, 226)), 'Find hint focuses real input')
            native.set_text(native.control(window, 211), 'DESIGN-V1-RUN')
            native.post(native.control(window, 211), 256, 13)
            native.wait(lambda: native.text(status) == 'Found', 'inline Find')
            assert native.message(editor, 176) & 65535 != native.message(editor, 176) >> 16
            report['checks'].append('inline search selects actual editor text')

            before = bounds(200)
            native.post(native.control(window, 224), 256, 39)
            native.wait(lambda: bounds(200)[0] > before[0], 'keyboard project splitter')
            before = bounds(200)
            native.post(native.control(window, 225), 256, 38)
            native.wait(lambda: bounds(200)[3] < before[3], 'keyboard output splitter')
            settings = Path(environment['LOCALAPPDATA']) / 'OpenC/workbench-v1.ini'
            native.wait(settings.is_file, 'persisted pane settings')
            report['checks'].append('keyboard splitters resize and persist per-user settings')
            choose_setting(4)
            def font_saved():
                try:return 'font=18' in settings.read_text(encoding='utf-8')
                except PermissionError:return False
            native.wait(font_saved, 'Settings font persisted')
            native.wait(lambda: font_pixels(200) == 18 * dpi // 96, 'independent editor font applied')
            assert font_pixels(203) == 13 * dpi // 96
            report['checks'].append('real Settings menu changes and persists editor font')
            unzoomed = rich_zoom(native, editor)
            selected = native.message(editor, 176)
            modified = native.message(editor, 184)
            undo_available = native.message(editor, 198)
            from verify_sh31_night import settings as night_setting
            font_resets = []
            for night in (False, True):
                if night:
                    assert not night_setting(native, window, True)
                for ordinal, logical in enumerate((12, 14, 16, 18, 20), 1):
                    choose_setting(ordinal)
                    native.wait(lambda: font_pixels(200) == logical * dpi // 96, 'configured font size applied')
                    for numerator, denominator in ((2, 1), (1, 2), (3, 2)):
                        assert native.message(editor, 1249, numerator, denominator)
                        assert rich_zoom(native, editor) == (numerator, denominator)
                        choose_setting(ordinal)
                        native.wait(lambda: rich_zoom(native, editor) == unzoomed, 'same selected font resets editor zoom')
                        assert font_pixels(200) == logical * dpi // 96 and font_pixels(203) == 13 * dpi // 96
                        assert native.text(editor) == body and native.message(editor, 176) == selected
                        assert native.message(editor, 184) == modified and native.message(editor, 198) == undo_available
                        font_resets.append({'night': night, 'size': logical, 'zoom_before_reset': [numerator, denominator], 'reset_ratio': unzoomed})
                if night:
                    assert night_setting(native, window, True)
            choose_setting(4)
            native.wait(lambda: font_pixels(200) == 18 * dpi // 96, 'persisted test font restored')
            report['font_reapply'] = font_resets
            report['checks'].append('selecting the already checked font size resets temporary zoom without changing source, selection or undo availability')

            tree = native.control(window, 203)
            loaded = tree_items(native, tree)
            directory_item = next(item for item, name in loaded if name == 'nested')
            native.message(tree, 4354, 2, directory_item)
            native.wait(lambda: any(name == 'third.p' for _, name in tree_items(native, tree)), 'lazy directory expansion')
            second_item = next(item for item, name in tree_items(native, tree) if name == second.name)
            native.message(tree, 4363, 9, second_item)
            native.wait(lambda: native.text(editor) == second_body, 'project tree file as tab')
            assert native.message(tabs, 4868) == 2
            native.action(window, 208)
            native.wait(lambda: native.message(tabs, 4868) == 1, 'close tree-opened file')
            report['checks'].append('real tree expansion lazily loads directories and file selection opens a tab')

            with desktop.process([copied, '--open', second], product, environment, output / 'second-launch') as launcher:
                assert launcher.wait(10) == 0
            native.wait(lambda: native.message(tabs, 4868) == 2 and native.text(editor) == second_body,
                        'same-process file launch as tab')
            assert len(native.find(False)) == 1
            assert 'SECOND-MUST-NOT-RUN' not in native.text(terminal)
            native.action(window, 208)
            native.wait(lambda: native.message(tabs, 4868) == 1 and native.text(editor) == body, 'close active tab')
            report['checks'].append('file launch reuses GUI as a tab without executing; Close restores prior document')

            native.action(window, 221)
            native.wait(lambda: native.message(tabs, 4868) == 2 and native.text(editor) == '', 'New file')
            script = 'io.println("AUTOSAVE-V1 世界");\n'
            native.set_text(editor, script)
            native.message(editor, 185, 1)
            native.action(window, 107)
            native.wait(lambda: native.text(status) == 'Run finished successfully', 'untitled script Run', timeout=30)
            native.wait(lambda: 'AUTOSAVE-V1 世界' in native.text(terminal), 'Unicode script output')
            scratch = list((Path(environment['LOCALAPPDATA']) / 'OpenC/Scratch').rglob('*.p'))
            assert any(path.read_text(encoding='utf-8') == script for path in scratch)
            report['checks'].append('New, Unicode scripting, random autosave and Run need no file dialog')

            def close_inactive(index, release_outside=False, cancel=False):
                selected = native.message(tabs, 4875)
                unchanged = native.text(editor)
                rectangle = tab_rectangle(native, tabs, index)
                close_point = (((rectangle[1] + rectangle[3]) // 2) << 16) | (rectangle[2] - 3)
                native.post(tabs, 513, 1, close_point)
                time.sleep(.12)
                assert native.message(tabs, 4875) == selected and native.text(editor) == unchanged, 'pressing an inactive close must not activate its tab'
                if cancel:
                    native.message(tabs, 31)
                native.post(tabs, 514, 0, 0 if release_outside else close_point)

            close_inactive(0, release_outside=True)
            time.sleep(.12)
            assert native.message(tabs, 4868) == 2 and native.text(editor) == script
            close_inactive(0, cancel=True)
            time.sleep(.12)
            assert native.message(tabs, 4868) == 2 and native.text(editor) == script
            close_inactive(0)
            native.wait(lambda: native.message(tabs, 4868) == 1 and native.text(editor) == script, 'smaller inactive close target')
            report['checks'].append('one full mouse down/up closes an inactive tab; release outside and canceled capture do not close it')

            for label, opened in (('first', first), ('second', second)):
                with desktop.process([copied, '--open', opened], product, environment, output / ('close-' + label)) as launcher:
                    assert launcher.wait(10) == 0
                native.wait(lambda: native.text(editor) == (body if opened == first else second_body), 'open ' + label + ' close fixture')
            assert native.message(tabs, 4868) == 3
            native.message(editor, 177, 2, 8)
            selection = native.message(editor, 176)
            close_inactive(0)
            native.wait(lambda: native.message(tabs, 4868) == 2 and native.message(tabs, 4875) == 1, 'nonadjacent left tab closes without activating its neighbor')
            assert native.text(editor) == second_body and native.message(editor, 176) == selection
            rectangle = tab_rectangle(native, tabs, 0)
            body_point = (((rectangle[1] + rectangle[3]) // 2) << 16) | (rectangle[0] + 8)
            native.post(tabs, 513, 1, body_point)
            native.post(tabs, 514, 0, body_point)
            native.wait(lambda: native.text(editor) == body and native.message(tabs, 4875) == 0, 'tab body still selects normally')
            close_inactive(1)
            native.wait(lambda: native.message(tabs, 4868) == 1 and native.text(editor) == body, 'right inactive tab closes in one click')
            report['checks'].append('left, right and nonadjacent inactive closes preserve active document and selection; body clicks still select')

            with desktop.process([copied, '--open', second], product, environment, output / 'close-dirty') as launcher:
                assert launcher.wait(10) == 0
            native.wait(lambda: native.text(editor) == second_body, 'dirty close fixture')
            dirty_body = second_body + 'io.println("unsaved close regression");\n'
            native.set_text(editor, dirty_body)
            native.message(editor, 185, 1)
            native.wait(lambda: native.text(window).endswith(' *'), 'dirty close source captured')
            rectangle = tab_rectangle(native, tabs, 0)
            body_point = (((rectangle[1] + rectangle[3]) // 2) << 16) | (rectangle[0] + 8)
            native.post(tabs, 513, 1, body_point)
            native.post(tabs, 514, 0, body_point)
            native.wait(lambda: native.text(editor) == body, 'leave unsaved tab inactive')
            for answer in (2, 7):
                close_inactive(1)
                dialog = native.wait(lambda: next((row['hwnd'] for row in native.windows() if row['class'] == '#32770' and native.user.IsWindowVisible(row['hwnd'])), None), 'unsaved tab confirmation', allow_dialog=True)
                native.action(dialog, answer)
                native.wait(lambda: native.text(editor) == body and native.message(tabs, 4875) == 0, 'active tab restored after dirty close', allow_dialog=True)
                expected_count = 2 if answer == 2 else 1
                native.wait(lambda: native.message(tabs, 4868) == expected_count, 'Cancel keeps tab; Discard closes it')
            assert second.read_text(encoding='utf-8') == second_body
            report['checks'].append('inactive unsaved close respects Cancel and Discard without changing the prior active tab or disk source')

            assert native.user.MoveWindow(window, 0, 0, 680, 520, True)
            time.sleep(.15)
            panel_rectangles = [bounds(control) for control in (216, 217, 218, 229, 219, 220) if native.user.IsWindowVisible(native.control(window,control))]
            assert all(left[2] <= right[0] for left, right in zip(panel_rectangles, panel_rectangles[1:])), panel_rectangles
            desktop.capture(native, window, output / 'narrow.png')
            verify_chrome(native, window, output / 'narrow.png', report, 'compact')
            report['checks'].append('rendered borders, pane separators and optically centered status icon/text in both densities and narrow windows')
            report['checks'].append('narrow-window panel controls do not overlap')
            native.post(window, 16)
            assert owner.wait(10) == 0
            with desktop.process([copied, 'gui', '--new-window', first], product, environment, output / 'reopened') as reopened:
                persisted = desktop.windows(reopened)
                next_window = persisted.wait(lambda: next(iter(persisted.find(False)), None), 'reopened editor')['hwnd']
                persisted.wait(lambda: persisted.text(persisted.control(next_window, 204)) == 'Opened', 'reopened ready')
                next_dpi = persisted.user.GetDpiForWindow(next_window)
                for control, logical in ((203, 13), (200, 18)):
                    if control == 200:
                        assert rich_font_pixels(persisted, persisted.control(next_window, control), next_dpi) == logical * next_dpi // 96
                        continue
                    font = persisted.message(persisted.control(next_window, control), 49)
                    data = ctypes.create_string_buffer(92)
                    assert graphics.GetObjectW(font, len(data), data)
                    assert abs(struct.unpack_from('<i', data)[0]) == logical * next_dpi // 96
                persisted.post(next_window, 16)
                assert reopened.wait(10) == 0
            report['checks'].append('Compact density and independently selected editor font persist after restart')
        report['status'] = 'PASS'
    finally:
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    arguments = parser.parse_args()
    print(json.dumps(verify(arguments.executable.resolve(strict=True), arguments.output.resolve()), indent=2))


if __name__ == '__main__':
    main()
