"""Inspect every button tooltip and exercise native popup/state updates privately."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import struct

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_ui import tab_rectangle


class Tools:
    def __init__(self, native, window):
        self.native = native
        self.window = window
        self.kernel = native.owner.kernel
        self.kernel.VirtualAllocEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
        self.kernel.VirtualAllocEx.restype = ctypes.c_void_p
        self.kernel.VirtualFreeEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD]
        self.kernel.ReadProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
        self.kernel.WriteProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
        self.process = self.kernel.OpenProcess(0x38, False, native.identity(window)['pid'])
        assert self.process
        self.remote = self.kernel.VirtualAllocEx(self.process, None, 4096, 0x3000, 4)
        assert self.remote
        self.buttons = {}
        callback_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
        native.user.EnumChildWindows.argtypes = [wintypes.HWND, callback_type, wintypes.LPARAM]
        native.user.GetDlgCtrlID.argtypes = [wintypes.HWND]

        def collect(control, parameter):
            name = ctypes.create_unicode_buffer(128)
            native.user.GetClassNameW(control, name, len(name))
            if name.value.lower() == 'button':
                assert native.owns(control)
                self.buttons[native.user.GetDlgCtrlID(control)] = control
            return True

        callback = callback_type(collect)
        native.user.EnumChildWindows(window, callback, 0)
        native.user.GetWindow.argtypes = [wintypes.HWND, wintypes.UINT]
        native.user.GetWindow.restype = wintypes.HWND
        self.tooltip = native.wait(lambda: next((row['hwnd'] for row in native.windows()
            if row['class'] == 'tooltips_class32' and native.user.GetWindow(row['hwnd'], 4) == window
            and native.message(row['hwnd'], 1037) >= len(self.buttons)), None), 'shared button tooltip window')

    def write(self, data):
        source = ctypes.create_string_buffer(data)
        transferred = ctypes.c_size_t()
        assert self.kernel.WriteProcessMemory(self.process, self.remote, source, len(data), ctypes.byref(transferred))

    def read(self, address, length):
        data = ctypes.create_string_buffer(length)
        transferred = ctypes.c_size_t()
        assert self.kernel.ReadProcessMemory(self.process, address, data, length, ctypes.byref(transferred))
        return data.raw

    def info(self, control):
        data = bytearray(72)
        struct.pack_into('<IIQQ', data, 0, 64, 17, self.window, self.native.control(self.window, control))
        struct.pack_into('<Q', data, 48, self.remote + 128)
        self.write(bytes(data))
        assert self.native.message(self.tooltip, 1077, 0, self.remote), ('missing tooltip', control)
        return self.read(self.remote, 72)

    def text(self, control):
        info = self.info(control)
        address = struct.unpack_from('<Q', info, 48)[0]
        assert address and address != 0xffffffffffffffff
        data = bytearray()
        for offset in range(512):
            unit = self.read(address + 2 * offset, 2)
            if unit == b'\0\0':
                return data.decode('utf-16-le')
            data.extend(unit)
        raise AssertionError('unbounded tooltip text')

    def inspect(self):
        descriptions = {str(control): self.text(control) for control in self.buttons}
        assert descriptions and all(len(text) > 15 for text in descriptions.values())
        for control in self.buttons:
            assert struct.unpack_from('<I', self.info(control), 4)[0] & 17 == 17
        return descriptions

    def show(self, control):
        caption = self.text(control)
        tracking = bytearray(128)
        struct.pack_into('<IIQQ', tracking, 0, 64, 32 | 128, self.window, 9000)
        struct.pack_into('<Q', tracking, 48, self.remote + 128)
        self.write(bytes(tracking) + caption.encode('utf-16-le') + b'\0\0')
        assert self.native.message(self.tooltip, 1074, 0, self.remote)
        self.native.message(self.tooltip, 1042, 0, (200 << 16) | 200)
        self.native.message(self.tooltip, 1041, 1, self.remote)
        try:
            self.native.wait(lambda: self.native.user.IsWindowVisible(self.tooltip), 'native tooltip visibly rendered')
            text = self.native.text(self.tooltip)
            assert text == caption, (text, caption)
            rectangle = wintypes.RECT()
            assert self.native.user.GetWindowRect(self.tooltip, ctypes.byref(rectangle))
            assert 0 < rectangle.right - rectangle.left <= 480 * self.native.user.GetDpiForWindow(self.window) // 96 + 32
            return {'control': control, 'text': text, 'width': rectangle.right - rectangle.left,
                    'method': 'temporary tracking tool renders the registered button description on a private desktop; no cursor motion'}
        finally:
            self.native.message(self.tooltip, 1041, 0, self.remote)
            self.native.message(self.tooltip, 1075, 0, self.remote)
            self.native.message(self.tooltip, 1052)

    def close(self):
        assert self.kernel.VirtualFreeEx(self.process, self.remote, 0, 0x8000)
        self.kernel.CloseHandle(self.process)


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'private_desktop': True, 'desktop_switched': False, 'cursor_moved': False, 'checks': []}
    source = output / 'tooltips.p'
    source.write_text('import system.io;\ni32 main() {io.println("TOOLTIP-RUN");while true {}return 0;}\n', encoding='utf-8')
    environment = isolated_environment(output / 'state')
    try:
        with GuiDesktop() as desktop:
            for mode in ('editor', 'reference'):
                command = [executable, 'edit', '--new-window', source] if mode == 'editor' else [executable, 'docs', '--gui']
                with desktop.process(command, output, environment, output / mode) as owner:
                    native = desktop.windows(owner)
                    window = native.wait(lambda: next(iter(native.find(mode == 'reference')), None), mode + ' window')['hwnd']
                    if mode == 'editor':
                        native.wait(lambda: native.text(native.control(window, 204)) == 'Opened', 'editor ready')
                    else:
                        native.wait(lambda: native.message(native.control(window, 203), 395) > 0, 'reference ready')
                    tools = Tools(native, window)
                    try:
                        report[mode] = {'button_count': len(tools.buttons), 'descriptions': tools.inspect()}
                        report[mode]['popup'] = tools.show(107 if mode == 'editor' else 100)
                        if mode == 'editor':
                            for control in range(230, 236):
                                assert 'Scroll' in tools.text(control)
                            assert 'Ctrl+S' in tools.text(102) and 'Ctrl+N' in tools.text(100)
                            assert 'F1' in tools.text(116) and 'Ctrl+W' in tools.text(208)
                            caption = native.text(native.control(window, 113))
                            assert ('Disable' in tools.text(113)) == caption.startswith('Disable'), (caption, tools.text(113))
                            native.action(window, 107)
                            native.wait(lambda: native.text(native.control(window, 107)) == 'Stop (F8)' and 'Stop' in tools.text(107), 'Stop tooltip follows active run')
                            native.wait(lambda: 'TOOLTIP-RUN' in native.text(native.control(window, 201)), 'program running')
                            report[mode]['running_tooltip'] = tools.text(107)
                            native.action(window, 107)
                            native.wait(lambda: native.text(native.control(window, 204)) == 'Stopped' and 'Ctrl+Enter' in tools.text(107), 'Run tooltip restored after Stop')
                            tabs = native.control(window, 207)
                            rectangle = tab_rectangle(native, tabs, 0)
                            native.post(tabs, 512, 0, (((rectangle[1] + rectangle[3]) // 2) << 16) | (rectangle[2] - 3))
                            native.wait(lambda: tools.text(207).startswith('Close this tab'), 'tab-close-specific tooltip')
                            native.post(tabs, 512, 0, (((rectangle[1] + rectangle[3]) // 2) << 16) | (rectangle[0] + 8))
                            native.wait(lambda: 'Switch source files' in tools.text(207), 'tab tooltip restored over its body')
                            report['checks'].append('every editor button, icon, divider and tab-close action has an owned Unicode tooltip; dynamic Run/Stop text matches state')
                        else:
                            assert 'Alt+Left' in tools.text(101) and 'Alt+Right' in tools.text(102)
                            assert 'never runs' in tools.text(107)
                            report['checks'].append('all reference reader buttons have descriptive shortcut/action tooltips')
                    finally:
                        tools.close()
                    native.post(window, 16)
                    assert owner.wait(10) == 0
        report['status'] = 'PASS'
    finally:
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
