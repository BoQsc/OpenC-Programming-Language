"""Verify practical GUI Run results using only messages to verifier-owned controls."""
from __future__ import annotations

import argparse
import ctypes as C
from ctypes import wintypes as W
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import unittest

from verify_sh28_workbench_metrics import configure_utf8_output
from verify_sh28_workbench_gui import install_scene_lookup

HELLO = 'io.println("Hello 世界🙂")'
NATIVE = 'import system.io;\ni32 main() {io.println("EASY-NATIVE-世界🙂");return 0;}\n'
BAD = 'io.println(easy_run_missing_name)'
FINISHED = 'Run finished successfully'


def child_environment(appdata):
    return {**os.environ, 'LOCALAPPDATA': str(appdata)}


def counter_source(witness):
    # The source stays byte-identical across both Run clicks. The independent
    # input nonce prevents old output/status from acknowledging the second Run.
    name = json.dumps(Path(witness).as_posix(), ensure_ascii=False)
    return ('import system.file;\n'
            'i32 easy_counter=0;\n'
            'easy_counter=easy_counter+1;\n'
            'io.print(easy_counter);io.println("");\n'
            'text easy_nonce;\n'
            f'status easy_read=file.read_text({name},out easy_nonce);\n'
            'if easy_read.ok {io.println(easy_nonce);} else {io.error("nonce read failed");}')


def output_lines(value):
    return [line.strip() for line in value.replace('\r\n', '\n').splitlines() if line.strip()]


def assert_visible_output(observation):
    x,y=observation['marker_client_position']
    left,top,right,bottom=observation['client_rect']
    assert observation['first_visible_line']==0, ('terminal grid origin scrolled away', observation)
    assert left<=x<right and top<=y<bottom, ('completed output is outside the visible client', observation)


def assert_counter_output(value, nonce):
    lines = output_lines(value)
    assert nonce in lines, ('fresh execution nonce absent', nonce, lines)
    numbers = [line for line in lines if re.fullmatch(r'-?\d+', line)]
    assert numbers == ['1'], ('fresh Run must print 1 exactly once, never 2', numbers, lines)


def scratch_files(directory):
    return {path.resolve() for path in directory.glob('*.p')} if directory.exists() else set()


def assert_scratch(path, directory, source):
    path = Path(path).resolve()
    assert path.parent == directory.resolve(), ('scratch escaped private AppData', path)
    assert re.fullmatch(r'untitled-[0-9]+-[0-9]+-[0-9]+\.p', path.name), path.name
    expected = source.encode('utf-8')
    actual = path.read_bytes()
    assert actual == expected, ('saved source bytes differ', actual, expected)
    return {'path': str(path), 'bytes': len(actual), 'sha256': hashlib.sha256(actual).hexdigest(),
            'utf8_exact': True}


class OwnedGui:
    def __init__(self, executable, directory, environment, record, desktop=False):
        self.record = record
        self.directory = directory
        directory.mkdir(parents=True, exist_ok=False)
        self.user = C.WinDLL('user32', use_last_error=True)
        u = self.user
        self.callback_type = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
        signatures = {
            'EnumWindows': ([self.callback_type, W.LPARAM], W.BOOL),
            'GetWindowThreadProcessId': ([W.HWND, C.POINTER(W.DWORD)], W.DWORD),
            'GetClassNameW': ([W.HWND, W.LPWSTR, C.c_int], C.c_int),
            'GetDlgItem': ([W.HWND, C.c_int], W.HWND),
            'IsWindowVisible': ([W.HWND], W.BOOL),
            'IsWindowEnabled': ([W.HWND], W.BOOL),
            'GetClientRect': ([W.HWND, C.POINTER(W.RECT)], W.BOOL),
            'PostMessageW': ([W.HWND, W.UINT, W.WPARAM, W.LPARAM], W.BOOL),
            'SendMessageTimeoutW': ([W.HWND, W.UINT, W.WPARAM, W.LPARAM, W.UINT,
                                    W.UINT, C.POINTER(C.c_size_t)], W.LPARAM),
        }
        for name, (arguments, result) in signatures.items():
            function = getattr(u, name)
            function.argtypes, function.restype = arguments, result
        install_scene_lookup(u)
        self.stdout = (directory / 'gui.stdout.bin').open('wb')
        self.stderr = (directory / 'gui.stderr.bin').open('wb')
        startup = subprocess.STARTUPINFO()
        startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 4  # SW_SHOWNOACTIVATE; no activation/cursor API.
        try:
            if desktop:
                self.process = subprocess.Popen([str(executable)], cwd=directory,
                    env=environment, startupinfo=startup, creationflags=subprocess.CREATE_NEW_CONSOLE)
            else:
                self.process = subprocess.Popen([str(executable), 'gui'], cwd=directory,
                    env=environment, startupinfo=startup, stdout=self.stdout, stderr=self.stderr)
        except BaseException:
            self.stdout.close(); self.stderr.close()
            raise
        self.window = 0
        self.controls = {}
        self.record.update(pid=self.process.pid, working_directory=str(directory),
                           localappdata=environment['LOCALAPPDATA'], snapshots=[], desktop_launch=desktop,
                           arguments=[] if desktop else ['gui'])

    def windows(self):
        found = []
        @self.callback_type
        def visit(hwnd, _):
            pid = W.DWORD()
            self.user.GetWindowThreadProcessId(hwnd, C.byref(pid))
            if pid.value == self.process.pid:
                name = C.create_unicode_buffer(128)
                self.user.GetClassNameW(hwnd, name, len(name))
                found.append((hwnd, name.value))
            return True
        if os.environ.get('OPENC_PRIVATE_TEST_DESKTOP') == '1':
            kernel = C.WinDLL('kernel32', use_last_error=True)
            self.user.GetThreadDesktop.argtypes = [W.DWORD]
            self.user.GetThreadDesktop.restype = W.HANDLE
            self.user.EnumDesktopWindows.argtypes = [W.HANDLE, self.callback_type, W.LPARAM]
            C.set_last_error(0)
            enumerated = self.user.EnumDesktopWindows(self.user.GetThreadDesktop(kernel.GetCurrentThreadId()), visit, 0)
            assert enumerated or not C.get_last_error(), ('private desktop enumeration failed', C.get_last_error())
        else:
            assert self.user.EnumWindows(visit, 0), 'EnumWindows failed'
        return found

    def message(self, hwnd, message, first=0, second=0):
        pid = W.DWORD()
        assert self.user.GetWindowThreadProcessId(hwnd, C.byref(pid)) and pid.value == self.process.pid
        result = C.c_size_t()
        assert self.user.SendMessageTimeoutW(hwnd, message, first, second, 2, 1000,
            C.byref(result)), ('owned control did not respond', hwnd, message, C.get_last_error())
        return result.value

    def text(self, hwnd):
        if not hwnd:
            return ''
        value = C.create_unicode_buffer(1048578)
        self.message(hwnd, 13, len(value), C.addressof(value))  # WM_GETTEXT
        return value.value.replace('\r\n', '\n')

    def wait(self, predicate, description):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            assert self.process.poll() is None, ('owned GUI exited', self.process.returncode, description)
            dialogs = [hwnd for hwnd, name in self.windows()
                       if name == '#32770' and self.user.IsWindowVisible(hwnd)]
            assert not dialogs, ('unexpected modal/Save As dialog', description, dialogs)
            if predicate():
                return
            time.sleep(.005)
        raise AssertionError('Timed out: ' + description)

    def ready(self):
        def find():
            for hwnd, name in self.windows():
                if name == 'OpenC.SH28.Workbench.v1':
                    self.window = hwnd
                    return True
            return False
        self.wait(find, 'owned workbench window')
        self.wait(lambda: all(self.user.GetDlgItem(self.window, number)
            for number in (107, 200, 201, 204)), 'Run/editor/output/status controls')
        self.controls = {number: self.user.GetDlgItem(self.window, number)
                         for number in (107, 200, 201, 204)}
        self.wait(lambda: 'Ready' in self.text(self.controls[204]), 'initial Ready status')
        assert 'Scratch (autosaved)' not in self.text(self.window), 'new window reused an old document'
        self.snapshot('ready')

    def snapshot(self, name):
        row = {'name': name, 'title': self.text(self.window),
               'editor': self.text(self.controls.get(200)),
               'output': self.text(self.controls.get(201)),
               'status': self.text(self.controls.get(204))}
        self.record['snapshots'].append(row)
        return row

    def write(self, source):
        value = C.create_unicode_buffer(source.replace('\n', '\r\n'))
        assert self.message(self.controls[200], 12, 0, C.addressof(value)), 'WM_SETTEXT failed'
        self.message(self.controls[200], 185, 1, 0)  # EM_SETMODIFY
        self.wait(lambda: self.text(self.controls[200]) == source, 'exact editor source')

    def visible_output(self, marker):
        # RichEdit WM_USER messages do not marshal POINTL across processes.
        # Read native layout using a buffer in this owned child; never select
        # text or scroll the widget to make the assertion pass.
        terminal=self.controls[201];output=self.text(terminal)
        cp=len(output[:output.index(marker)].encode('utf-16-le'))//2
        kernel=C.WinDLL('kernel32',use_last_error=True)
        kernel.VirtualAllocEx.argtypes=[W.HANDLE,C.c_void_p,C.c_size_t,W.DWORD,W.DWORD]
        kernel.VirtualAllocEx.restype=C.c_void_p
        kernel.WriteProcessMemory.argtypes=[W.HANDLE,C.c_void_p,C.c_void_p,C.c_size_t,C.POINTER(C.c_size_t)]
        kernel.ReadProcessMemory.argtypes=[W.HANDLE,C.c_void_p,C.c_void_p,C.c_size_t,C.POINTER(C.c_size_t)]
        kernel.VirtualFreeEx.argtypes=[W.HANDLE,C.c_void_p,C.c_size_t,W.DWORD]
        handle=int(self.process._handle);point=W.POINT(-2147483648,-2147483648)
        remote=kernel.VirtualAllocEx(handle,None,C.sizeof(point),0x3000,4)
        assert remote,'Owned POINTL allocation failed'
        before=self.message(terminal,176) # EM_GETSEL, observation only
        try:
            copied=C.c_size_t()
            assert kernel.WriteProcessMemory(handle,remote,C.byref(point),C.sizeof(point),C.byref(copied))
            assert copied.value==C.sizeof(point)
            self.message(terminal,1062,remote,cp) # EM_POSFROMCHAR, RichEdit POINTL syntax
            assert kernel.ReadProcessMemory(handle,remote,C.byref(point),C.sizeof(point),C.byref(copied))
            assert copied.value==C.sizeof(point)
        finally:
            assert kernel.VirtualFreeEx(handle,remote,0,0x8000)
        bounds=W.RECT();assert self.user.GetClientRect(terminal,C.byref(bounds))
        observation={'marker':marker,'marker_utf16_index':cp,'output':output,
            'first_visible_line':self.message(terminal,206), # EM_GETFIRSTVISIBLELINE
            'marker_client_position':[point.x,point.y],
            'client_rect':[bounds.left,bounds.top,bounds.right,bounds.bottom],
            'selection_before':before,'selection_after':self.message(terminal,176),
            'selection_or_scroll_changed_by_probe':False}
        self.record.setdefault('output_visibility',[]).append(observation)
        assert_visible_output(observation)
        return observation

    def run(self, marker, success=True):
        button = self.controls[107]
        assert self.user.IsWindowEnabled(button) and self.user.IsWindowVisible(button)
        assert self.user.PostMessageW(button, 245, 0, 0), 'BM_CLICK Run failed'
        def complete():
            state = self.text(self.controls[204])
            output = self.text(self.controls[201])
            if success:
                return state == FINISHED and marker in output_lines(output)
            return state.startswith(('Run failed', 'Build failed')) and bool(output.strip())
        self.wait(complete, 'actual Run completion: ' + marker)
        result = self.snapshot(marker)
        if success:
            assert result['status'] == FINISHED
            self.visible_output(marker)
        else:
            assert re.search(r'error|SH28|ACCEPTANCE|easy_run_missing_name', result['output'], re.I)
        return result

    def close(self, require_clean=False):
        try:
            if self.process.poll() is None:
                if self.window:
                    self.user.PostMessageW(self.window, 16, 0, 0)
                try:
                    self.process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    self.record['forced_termination'] = True
                    self.process.kill(); self.process.wait(timeout=5)
            self.record['exit_code'] = self.process.returncode
            if require_clean:
                assert not self.record.get('forced_termination'), 'owned GUI did not close normally'
                assert self.process.returncode == 0
        finally:
            self.stdout.close(); self.stderr.close()


class PureHelpersTests(unittest.TestCase):
    def test_completed_output_must_be_inside_client_at_grid_origin(self):
        good={'first_visible_line':0,'marker_client_position':[1,1],'client_rect':[0,0,800,180]}
        assert_visible_output(good)
        for update in ({'first_visible_line':1},{'marker_client_position':[1,-17]},
                       {'marker_client_position':[-1,1]},{'marker_client_position':[800,1]},
                       {'marker_client_position':[1,180]}):
            with self.subTest(update=update),self.assertRaises(AssertionError):
                assert_visible_output({**good,**update})

    def test_child_environment_does_not_change_parent(self):
        before = dict(os.environ)
        changed = child_environment(Path('private-世界'))
        self.assertEqual(changed['LOCALAPPDATA'], 'private-世界')
        self.assertEqual(dict(os.environ), before)

    def test_counter_requires_unique_nonce_and_exact_one(self):
        assert_counter_output('1\r\nnonce-two\r\n[Run finished successfully]', 'nonce-two')
        for output in ('1\nnonce-one', '2\nnonce-two', '1\n1\nnonce-two'):
            with self.subTest(output=output), self.assertRaises(AssertionError):
                assert_counter_output(output, 'nonce-two')

    def test_counter_code_is_identical_for_both_runs(self):
        source = counter_source(Path('C:/private-世界/nonce.txt'))
        self.assertIn('easy_counter=easy_counter+1', source)
        self.assertIn('file.read_text("C:/private-世界/nonce.txt",out easy_nonce)', source)


def main():
    configure_utf8_output()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--self-test', action='store_true')
    args = parser.parse_args()
    if args.self_test:
        result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(PureHelpersTests))
        return 0 if result.wasSuccessful() else 1
    if not args.executable or not args.output:
        parser.error('--executable and --output are required for the actual GUI journey')
    executable = args.executable.resolve(strict=True)
    directory = args.output.resolve()
    directory.mkdir(parents=True, exist_ok=False)
    appdata = directory / 'private-localappdata-世界🙂'
    appdata.mkdir()
    scratch = appdata / 'OpenC/Scratch'
    environment = child_environment(appdata)
    parent_appdata = os.environ.get('LOCALAPPDATA')
    report = {'schema': 'openc.sh28.easy_run.v1', 'status': 'FAIL',
              'compiler': str(executable), 'compiler_sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'verifier_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              'input': 'Win32 messages to owned controls; no activation or cursor movement',
              'foreground_activation_calls': False, 'cursor_movement_calls': False,
              'private_localappdata': str(appdata), 'checks': {}, 'processes': []}
    gui = None
    try:
        record = {}; report['processes'].append(record)
        gui = OwnedGui(executable, directory / 'foreign-first-世界', environment, record)
        gui.ready()
        assert not scratch_files(scratch)
        gui.write(HELLO)
        startup = subprocess.STARTUPINFO()
        startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
        repeated = subprocess.Popen([str(executable)], cwd=directory, env=environment,
            startupinfo=startup, creationflags=subprocess.CREATE_NEW_CONSOLE)
        try:
            assert repeated.wait(timeout=10) == 0, 'repeat desktop launch failed'
        finally:
            if repeated.poll() is None:
                repeated.terminate()
                repeated.wait(timeout=5)
        reused = gui.snapshot('repeat-desktop-launch')
        assert reused['editor'] == HELLO and not scratch_files(scratch)
        assert len([window for window, kind in gui.windows() if kind == 'OpenC.SH28.Workbench.v1']) == 1
        report['checks']['desktop_startup'] = {'arguments': [], 'repeat_exit_code': repeated.returncode,
            'reused_existing_editor': True, 'unsaved_source_preserved': True, 'no_automatic_execution': True}
        first = gui.run('Hello 世界🙂')
        paths = scratch_files(scratch)
        assert len(paths) == 1, ('expected one random recovery file', paths)
        saved = paths.pop()
        report['checks']['untitled_unicode_no_boilerplate'] = {
            **assert_scratch(saved, scratch, HELLO), 'output': first['output'],
            'status': first['status'], 'no_save_as_modal': True}
        assert 'untitled-' in first['title'] and 'Scratch (autosaved)' not in first['title'], first
        witness = directory / 'fresh-state-nonce-世界.txt'
        count_code = counter_source(witness)
        gui.write(count_code)
        counters = []
        for number in (1, 2):
            nonce = f'EASY-FRESH-STATE-{number}'
            witness.write_text(nonce, encoding='utf-8')
            result = gui.run(nonce)
            assert_counter_output(result['output'], nonce)
            assert scratch_files(scratch) == {saved}, 'Run changed recovery identity'
            counters.append({**assert_scratch(saved, scratch, count_code),
                             'nonce': nonce, 'output': result['output'], 'status': result['status']})
        report['checks']['same_file_repeated_fresh_state'] = counters
        gui.write(NATIVE); native = gui.run('EASY-NATIVE-世界🙂')
        report['checks']['native_entry'] = {**assert_scratch(saved, scratch, NATIVE),
            'output': native['output'], 'status': native['status']}
        assert Path(str(saved) + '.exe').is_file(), 'full main did not produce its native executable'
        gui.write(BAD); bad = gui.run('bad-code', success=False)
        report['checks']['errors_visible'] = {**assert_scratch(saved, scratch, BAD),
            'output': bad['output'], 'status': bad['status']}
        gui.write(HELLO); recovery = gui.run('Hello 世界🙂')
        assert_scratch(saved, scratch, HELLO)
        report['checks']['recover_after_error'] = {'output': recovery['output'], 'status': recovery['status']}
        gui.close(require_clean=True); gui = None
        report['checks']['persistent_after_close'] = assert_scratch(saved, scratch, HELLO)
        record = {}; report['processes'].append(record)
        gui = OwnedGui(executable, directory / 'foreign-second-世界', environment, record)
        gui.ready(); gui.write(HELLO); second = gui.run('Hello 世界🙂')
        paths = scratch_files(scratch)
        assert saved in paths and len(paths) == 2, ('fresh window must allocate a different random file', paths)
        new_saved = (paths - {saved}).pop()
        report['checks']['unique_no_clobber'] = {'first': assert_scratch(saved, scratch, HELLO),
            'second': assert_scratch(new_saved, scratch, HELLO), 'status': second['status']}
        gui.close(require_clean=True); gui = None
        assert_scratch(saved, scratch, HELLO); assert_scratch(new_saved, scratch, HELLO)
        assert os.environ.get('LOCALAPPDATA') == parent_appdata, 'parent environment changed'
        assert report['compiler_sha256'] == hashlib.sha256(executable.read_bytes()).hexdigest()
        report.update(status='PASS', recovery_files_retained=True, parent_environment_unchanged=True)
    except Exception as error:
        report['error'] = repr(error)
    finally:
        if gui is not None:
            try:
                if gui.window and gui.controls and gui.process.poll() is None:
                    gui.snapshot('failure')
            except Exception as error:
                report['diagnostic_error'] = repr(error)
            finally:
                gui.close()
        (directory / 'easy-run.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'status': report['status'], 'report': str(directory / 'easy-run.json'),
                      'error': report.get('error')}))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    sys.exit(main())
