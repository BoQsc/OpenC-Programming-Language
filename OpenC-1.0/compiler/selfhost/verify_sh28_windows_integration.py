"""Exercise owned Explorer, clipboard and real .p ShellExecute integration.

Registration is temporary and restored in finally. Protected UserChoice keys
are inspected only. All application input uses messages to owned controls.
"""
from __future__ import annotations

import argparse
import base64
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
import uuid

from verify_sh28_workbench_metrics import configure_utf8_output

CHOICE = r'Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.p\UserChoice'
OPENWITH = (r'Software\Classes\.p\OpenWithProgids',
            r'Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.p\OpenWithProgids')
TREES = (r'Software\Classes\.p', r'Software\Classes\OpenC.Source',
         r'Software\Classes\Applications\openc.exe', r'Software\OpenC\Capabilities',
         r'Software\OpenC\Association', OPENWITH[1])
REGISTERED = r'Software\RegisteredApplications'


def canonical(path):
    return os.path.normcase(str(Path(path).resolve(strict=True)))


def encode_registry(value):
    if isinstance(value, bytes):
        return {'binary_base64': base64.b64encode(value).decode('ascii')}
    return value


def registry_tree(hive, path):
    import winreg as R
    try:
        with R.OpenKey(hive, path, 0, R.KEY_READ) as key:
            count, values, _ = R.QueryInfoKey(key)
            return {'values': {name: {'type': kind, 'data': encode_registry(value)}
                    for name, value, kind in (R.EnumValue(key, i) for i in range(values))},
                    'keys': {name: registry_tree(hive, path + '\\' + name)
                             for name in (R.EnumKey(key, i) for i in range(count))}}
    except FileNotFoundError:
        return None


def registry_value(hive, path, name=''):
    import winreg as R
    try:
        with R.OpenKey(hive, path) as key:
            value, kind = R.QueryValueEx(key, name)
            return {'type': kind, 'data': encode_registry(value)}
    except FileNotFoundError:
        return None


def registry_key_exists(hive, path):
    import winreg as R
    try:
        with R.OpenKey(hive, path):return True
    except FileNotFoundError:
        return False


def without_own_openwith(tree):
    tree = tree or {'values': {}, 'keys': {}}
    return {'values': {name: row for name, row in tree['values'].items()
                       if name.casefold() != 'openc.source'}, 'keys': tree['keys']}


def association_state():
    import winreg as R
    try:
        choice = registry_tree(R.HKEY_CURRENT_USER, CHOICE)
        choice_error = None
    except PermissionError as error:
        choice, choice_error = None, str(error)
    return {'hkcu_default': registry_value(R.HKEY_CURRENT_USER, TREES[0]),
            'merged_hkcr_default': registry_value(R.HKEY_CLASSES_ROOT, '.p'),
            'user_choice_present': choice is not None, 'user_choice_read_error': choice_error,
            'user_choice_fingerprint': hashlib.sha256(json.dumps(choice, sort_keys=True).encode()).hexdigest()}


def association_string(kind, field):
    library=C.WinDLL('shlwapi')
    query=library.AssocQueryStringW
    query.argtypes=[W.DWORD,W.DWORD,W.LPCWSTR,W.LPCWSTR,W.LPWSTR,C.POINTER(W.DWORD)]
    query.restype=C.c_long
    value=C.create_unicode_buffer(32768);length=W.DWORD(len(value))
    result=query(0,kind,'.p','open',value,C.byref(length))
    return {'hresult':f'{result & 0xffffffff:08x}',field:value.value if result==0 else None}


def effective_open_executable():
    return association_string(2,'executable')


def effective_open_progid():
    return association_string(20,'progid')


def own_default_matches(initial, effective, executable):
    if initial['user_choice_present'] or initial['user_choice_read_error']:return False
    expected={'type':1,'data':'OpenC.Source'}
    if initial['hkcu_default']!=expected or initial['merged_hkcr_default']!=expected:return False
    try:return bool(effective) and canonical(effective)==canonical(executable)
    except OSError:return False


def notify_associations():
    shell = C.WinDLL('shell32')
    shell.SHChangeNotify.argtypes = [C.c_long, W.UINT, C.c_void_p, C.c_void_p]
    shell.SHChangeNotify(0x08000000, 0, None, None)


class RegistryBackup:
    def __init__(self):
        import winreg as R
        self.trees = {path: registry_tree(R.HKEY_CURRENT_USER, path) for path in TREES}
        self.application = registry_value(R.HKEY_CURRENT_USER, REGISTERED, 'OpenC')
        parents = {REGISTERED}
        for root in TREES:
            parent = root.rsplit('\\', 1)[0]
            while parent != 'Software':
                parents.add(parent); parent = parent.rsplit('\\', 1)[0]
        self.parents = {path: registry_key_exists(R.HKEY_CURRENT_USER, path) for path in parents}
        self.choice = association_state()

    def evidence(self):
        return {'trees': self.trees, 'registered_applications_OpenC': self.application,
                'parent_existed': self.parents, 'association': self.choice}

    def restore(self):
        import winreg as R
        def remove(path):
            # Never delete a protected Explorer/UserChoice key or a broad hive.
            assert any(path == root or path.startswith(root + '\\') for root in TREES)
            tree = registry_tree(R.HKEY_CURRENT_USER, path)
            if tree is None:
                return
            for name in tree['keys']:
                remove(path + '\\' + name)
            R.DeleteKey(R.HKEY_CURRENT_USER, path)
        def apply(path, saved):
            if saved is None:
                remove(path); return
            current = registry_tree(R.HKEY_CURRENT_USER, path) or {'values': {}, 'keys': {}}
            with R.CreateKeyEx(R.HKEY_CURRENT_USER, path, 0, R.KEY_ALL_ACCESS) as key:
                for name in current['values'].keys() - saved['values'].keys():
                    R.DeleteValue(key, name)
                for name, row in saved['values'].items():
                    value = row['data']
                    if isinstance(value, dict):
                        value = base64.b64decode(value['binary_base64'])
                    R.SetValueEx(key, name, 0, row['type'], value)
            for name in current['keys'].keys() - saved['keys'].keys():
                remove(path + '\\' + name)
            for name, tree in saved['keys'].items():
                apply(path + '\\' + name, tree)
        for path, tree in self.trees.items():
            apply(path, tree)
        with R.CreateKeyEx(R.HKEY_CURRENT_USER, REGISTERED, 0, R.KEY_ALL_ACCESS) as key:
            if self.application is None:
                try:R.DeleteValue(key, 'OpenC')
                except FileNotFoundError:pass
            else:
                row = self.application
                value = row['data']
                if isinstance(value, dict):value = base64.b64decode(value['binary_base64'])
                R.SetValueEx(key, 'OpenC', 0, row['type'], value)
        # Remove only empty parents created by this registration, never an
        # original parent or unrelated newly registered application/value.
        for path in sorted(self.parents, key=lambda value:value.count('\\'), reverse=True):
            existed = self.parents[path]
            if not existed:
                try:
                    with R.OpenKey(R.HKEY_CURRENT_USER, path) as key:
                        children, values, _ = R.QueryInfoKey(key)
                    if not children and not values:R.DeleteKey(R.HKEY_CURRENT_USER, path)
                except FileNotFoundError:pass
        notify_associations()
        assert self.trees == {p: registry_tree(R.HKEY_CURRENT_USER, p) for p in TREES}
        assert self.application == registry_value(R.HKEY_CURRENT_USER, REGISTERED, 'OpenC')
        assert self.choice['user_choice_fingerprint'] == association_state()['user_choice_fingerprint']


class ClipboardBackup:
    def __init__(self, desktop):
        from verify_sh28_clipboard_formats import duplicate, payload_digest, free_duplicate
        self.duplicate, self.digest, self.free_duplicate = duplicate, payload_digest, free_duplicate
        self.user, self.kernel = desktop.user, desktop.kernel
        self.formats, self.payloads, self.handles = [], {}, {}
        self.supported, self.mutated, self.window = False, False, 0
        self.original_object = C.c_void_p()
        self.ole = C.WinDLL('ole32')
        self.ole.OleInitialize.argtypes=[C.c_void_p];self.ole.OleInitialize.restype=C.c_long
        self.ole.OleGetClipboard.argtypes=[C.POINTER(C.c_void_p)];self.ole.OleGetClipboard.restype=C.c_long
        self.ole.OleUninitialize.argtypes=[]
        self.ole_initialized=self.ole.OleInitialize(None)>=0
        self.user.CreateWindowExW.argtypes=[W.DWORD,W.LPCWSTR,W.LPCWSTR,W.DWORD,C.c_int,C.c_int,C.c_int,C.c_int,W.HWND,W.HMENU,W.HINSTANCE,C.c_void_p]
        self.user.CreateWindowExW.restype=W.HWND
        self.user.DestroyWindow.argtypes=[W.HWND]
        self.user.EmptyClipboard.argtypes=[];self.user.EmptyClipboard.restype=W.BOOL
        self.user.SetClipboardData.argtypes=[W.UINT,W.HANDLE];self.user.SetClipboardData.restype=W.HANDLE
        try:
            assert self.ole_initialized,'cannot retain original OLE clipboard object'
            assert self.ole.OleGetClipboard(C.byref(self.original_object))>=0 and self.original_object.value,'cannot retain original OLE clipboard object'
            self.window=self.user.CreateWindowExW(0,'STATIC','OpenC verifier clipboard owner',0,0,0,0,0,W.HWND(-3),None,None,None)
            assert self.window,'private message-only clipboard window unavailable'
            assert self.user.OpenClipboard(self.window),'clipboard busy; mutation not safe'
            try:
                self.formats=self.enumerate_formats()
                # Materialize delayed representations, then use the complete
                # format set. The clipboard remains locked throughout.
                for item in self.formats:assert self.user.GetClipboardData(item),('clipboard data unavailable',item)
                self.formats=self.enumerate_formats()
                for item in self.formats:
                    original=self.user.GetClipboardData(item)
                    assert original,('clipboard data unavailable',item)
                    payload=self.digest(original,item)
                    handle=self.duplicate(original,item)
                    assert handle,('independent clipboard duplicate unavailable',item)
                    self.handles[item]=handle
                    assert self.digest(handle,item)==payload,('clipboard duplicate differs before mutation',item)
                    self.payloads[item]=payload
                assert set(self.formats)==set(self.enumerate_formats()),'clipboard formats changed during materialization'
                assert all(self.read(item)==payload for item,payload in self.payloads.items()),'original clipboard changed during backup'
                self.supported=True
            finally:self.user.CloseClipboard()
        except Exception as error:
            self.unsupported_reason = str(error)

    def enumerate_formats(self):
        result,item=[],0
        while True:
            C.set_last_error(0);item=self.user.EnumClipboardFormats(item)
            if not item:
                assert not C.get_last_error(),'clipboard format enumeration failed'
                return result
            result.append(item)

    def read(self,item):
        handle=self.user.GetClipboardData(item);assert handle,'original clipboard data unavailable'
        return self.digest(handle,item)

    def restore(self):
        try:
            if self.supported and self.mutated:
                assert self.user.OpenClipboard(self.window),'cannot restore original clipboard'
                try:
                    assert self.user.EmptyClipboard()
                    for item in self.formats:
                        assert self.user.SetClipboardData(item,self.handles[item]),'clipboard restoration failed'
                        del self.handles[item]  # Windows now owns the allocation.
                    after=self.enumerate_formats()
                    assert set(self.formats)<=set(after),'original clipboard format lost'
                    assert all(self.read(item)==data for item,data in self.payloads.items()),'original clipboard payload differs'
                finally:self.user.CloseClipboard()
                return {'status':'PASS','method':'verified format-specific independent HGLOBAL/GDI duplicates; original OLE object retained',
                        'original_format_ids':self.formats,'restored_format_ids':after,'all_payloads_verified_exact':True}
            return {'status': 'UNSUPPORTED' if not self.supported else 'UNCHANGED', 'mutation_skipped': True}
        finally:
            for item,handle in self.handles.items():self.free_duplicate(handle,item)
            if self.window:self.user.DestroyWindow(self.window)
            if self.original_object.value:
                table=C.cast(self.original_object,C.POINTER(C.POINTER(C.c_void_p))).contents
                C.WINFUNCTYPE(W.ULONG,C.c_void_p)(table[2])(self.original_object)
            if self.ole_initialized:self.ole.OleUninitialize()


EXPLORER_SCRIPT = r'''
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false,$true)
$ErrorActionPreference = 'Stop'
$request = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('REQUEST')) | ConvertFrom-Json
$shell = New-Object -ComObject Shell.Application
try {
  if ($request.action -eq 'open') { $shell.Explore([string]$request.path) }
  $result = @()
  foreach ($window in @($shell.Windows())) {
    try {
      if ([IO.Path]::GetFileName([string]$window.FullName) -ine 'explorer.exe') { continue }
      $hwnd = [long]$window.HWND
      $folder = [string]$window.Document.Folder.Self.Path
      $root = ([string]$request.root).TrimEnd('\')
      $inside = $folder.Equals($root,[StringComparison]::OrdinalIgnoreCase) -or $folder.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)
      if ($request.action -eq 'close' -and $hwnd -eq [long]$request.hwnd -and $inside) { $window.Quit(); continue }
      $selected = @()
      if ($inside) { foreach ($item in @($window.Document.SelectedItems())) { $selected += [string]$item.Path } }
      $ready = $null
      try { $ready = [int]$window.ReadyState } catch { }
      $result += @{ hwnd=$hwnd; test_folder=$(if ($inside) {$folder} else {$null}); selected=$selected; busy=[bool]$window.Busy; ready_state=$ready; item_count=$(if ($inside) {$window.Document.Folder.Items().Count} else {$null}) }
    } catch { }
  }
  ConvertTo-Json -InputObject @{status='PASS';windows=$result} -Depth 5 -Compress
} finally { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell) }
'''


class Explorer:
    def __init__(self, root):
        self.root, self.owned, self.history = root, set(), []
        self.before = {row['hwnd'] for row in self.call('snapshot')}

    def call(self, action, **arguments):
        request = {'action': action, 'root': str(self.root), **arguments}
        encoded = base64.b64encode(json.dumps(request).encode()).decode('ascii')
        script = EXPLORER_SCRIPT.replace('REQUEST', encoded)
        command = ['powershell.exe', '-NoLogo', '-NoProfile', '-NonInteractive', '-Sta',
                   '-EncodedCommand', base64.b64encode(script.encode('utf-16-le')).decode('ascii')]
        result = subprocess.run(command, capture_output=True, timeout=15,
                                creationflags=subprocess.CREATE_NO_WINDOW)
        assert result.returncode == 0, result.stderr.decode('utf-8', errors='strict')
        rows=json.loads(result.stdout.decode('utf-8', errors='strict'))['windows']
        self.history.append({'action':action,'windows':rows})
        if hasattr(self,'before'):
            self.owned.update(row['hwnd'] for row in rows if row['hwnd'] not in self.before and row['test_folder'])
        return rows

    def prepare(self, folder):
        for row in self.call('snapshot'):
            if row['hwnd'] in self.owned and row['test_folder'] and canonical(row['test_folder'])==canonical(folder):
                return row['hwnd']
        self.call('open', path=str(folder))
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            rows = self.call('snapshot')
            matches = [row for row in rows if row['hwnd'] not in self.before and row['test_folder']
                       and canonical(row['test_folder']) == canonical(folder)]
            if len(matches) == 1:
                self.owned.add(matches[0]['hwnd']); return matches[0]['hwnd']
            time.sleep(.05)
        raise AssertionError('Could not isolate a new test Explorer window; existing windows left untouched')

    def selected(self, path):
        rows = self.call('snapshot')
        for row in rows:
            if row['hwnd'] in self.owned and row['selected']:
                if [canonical(p) for p in row['selected']] == [canonical(path)]:
                    return row
        return None

    def close(self):
        self.call('snapshot')  # Also discover a frame created by the product.
        for hwnd in tuple(self.owned):self.call('close', hwnd=hwnd)


def native_reveal_probe(path, explorer):
    # Failure evidence only: neither native baseline can turn a failed product
    # check into PASS. All calls target the same private test file.
    ole, shell = C.WinDLL('ole32'), C.WinDLL('shell32')
    ole.CoInitializeEx.argtypes = [C.c_void_p, W.DWORD]
    ole.CoInitializeEx.restype = C.c_long
    ole.CoTaskMemFree.argtypes = [C.c_void_p]
    shell.SHParseDisplayName.argtypes = [W.LPCWSTR, C.c_void_p, C.POINTER(C.c_void_p), W.DWORD, C.c_void_p]
    shell.SHParseDisplayName.restype = C.c_long
    shell.SHGetPathFromIDListW.argtypes = [C.c_void_p, W.LPWSTR]
    shell.SHGetPathFromIDListW.restype = W.BOOL
    shell.SHOpenFolderAndSelectItems.argtypes = [C.c_void_p, W.UINT, C.POINTER(C.c_void_p), W.DWORD]
    shell.SHOpenFolderAndSelectItems.restype = C.c_long
    shell.ILClone.argtypes = [C.c_void_p]; shell.ILClone.restype = C.c_void_p
    shell.ILFindLastID.argtypes = [C.c_void_p]; shell.ILFindLastID.restype = C.c_void_p
    shell.ILRemoveLastID.argtypes = [C.c_void_p]; shell.ILRemoveLastID.restype = W.BOOL
    initialized = ole.CoInitializeEx(None, 2)
    item, parent = C.c_void_p(), None
    evidence = {'com_hresult': initialized, 'attempts': []}
    try:
        evidence['parse_hresult'] = shell.SHParseDisplayName(str(path), None, C.byref(item), 0, None)
        if not item.value:return evidence
        roundtrip=C.create_unicode_buffer(32768)
        evidence['path_roundtrip_ok']=bool(shell.SHGetPathFromIDListW(item,roundtrip))
        evidence['path_roundtrip']=roundtrip.value
        length=0
        while length<65534:
            count=C.c_ushort.from_address(item.value+length).value
            if count==0:
                length+=2;break
            assert count>=2 and length+count<=65534, 'invalid native probe PIDL'
            length+=count
        evidence['pidl_base64']=base64.b64encode(C.string_at(item,length)).decode('ascii')
        for mode in ('full-item', 'parent-and-child'):
            if mode == 'full-item':
                result = shell.SHOpenFolderAndSelectItems(item, 0, None, 0)
            else:
                parent = shell.ILClone(item)
                assert parent and shell.ILRemoveLastID(parent)
                child = (C.c_void_p * 1)(shell.ILFindLastID(item))
                result = shell.SHOpenFolderAndSelectItems(parent, 1, child, 0)
            selected = None
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                selected = explorer.selected(path)
                if selected:break
                time.sleep(.05)
            evidence['attempts'].append({'mode': mode, 'hresult': result, 'selected': selected})
        return evidence
    finally:
        if parent:ole.CoTaskMemFree(parent)
        if item.value:ole.CoTaskMemFree(item)
        if initialized in (0, 1):ole.CoUninitialize()


class ShellExecuteInfo(C.Structure):
    _fields_ = [('size', W.DWORD), ('mask', W.ULONG), ('window', W.HWND),
                ('verb', W.LPCWSTR), ('file', W.LPCWSTR), ('parameters', W.LPCWSTR),
                ('directory', W.LPCWSTR), ('show', C.c_int), ('instance', W.HINSTANCE),
                ('id_list', C.c_void_p), ('class_name', W.LPCWSTR), ('class_key', W.HKEY),
                ('hot_key', W.DWORD), ('icon_or_monitor', W.HANDLE), ('process', W.HANDLE)]


def open_clipboard_for_read(user, timeout=2.0, *, now=time.monotonic, pause=time.sleep):
    # Clipboard viewers (including the hosted desktop bridge) can briefly
    # acquire the clipboard after CF_UNICODETEXT is published. Retry only the
    # read lock; never clear data, close another owner's lock, or skip checks.
    deadline=now()+timeout
    while True:
        if user.OpenClipboard(None):return
        remaining=deadline-now()
        if remaining<=0:
            query=getattr(user,'GetOpenClipboardWindow',None)
            holder=query() if query else None
            raise AssertionError('clipboard busy after bounded read-lock retry; holder='+str(holder))
        pause(min(.02,remaining))


class Desktop:
    def __init__(self):
        self.user, self.kernel = C.WinDLL('user32', use_last_error=True), C.WinDLL('kernel32', use_last_error=True)
        self.callback = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
        for name, arguments, result in (
            ('EnumWindows', [self.callback, W.LPARAM], W.BOOL),
            ('EnumChildWindows', [W.HWND, self.callback, W.LPARAM], W.BOOL),
            ('GetWindowThreadProcessId', [W.HWND, C.POINTER(W.DWORD)], W.DWORD),
            ('GetClassNameW', [W.HWND, W.LPWSTR, C.c_int], C.c_int),
            ('GetDlgItem', [W.HWND, C.c_int], W.HWND),
            ('IsWindow', [W.HWND], W.BOOL), ('IsWindowVisible', [W.HWND], W.BOOL),
            ('PostMessageW', [W.HWND, W.UINT, W.WPARAM, W.LPARAM], W.BOOL),
            ('SendMessageTimeoutW', [W.HWND, W.UINT, W.WPARAM, W.LPARAM, W.UINT, W.UINT, C.POINTER(C.c_size_t)], W.LPARAM),
            ('OpenClipboard', [W.HWND], W.BOOL), ('CloseClipboard', [], W.BOOL),
            ('EnumClipboardFormats', [W.UINT], W.UINT),
            ('GetClipboardData', [W.UINT], W.HANDLE)):
            function = getattr(self.user, name); function.argtypes, function.restype = arguments, result
        for name, arguments, result in (
            ('GetProcessId', [W.HANDLE], W.DWORD), ('CloseHandle', [W.HANDLE], W.BOOL),
            ('GetExitCodeProcess', [W.HANDLE, C.POINTER(W.DWORD)], W.BOOL),
            ('WaitForSingleObject', [W.HANDLE, W.DWORD], W.DWORD),
            ('TerminateProcess', [W.HANDLE, W.UINT], W.BOOL),
            ('OpenProcess', [W.DWORD, W.BOOL, W.DWORD], W.HANDLE),
            ('GetSystemTimeAsFileTime', [C.POINTER(W.FILETIME)], None),
            ('GetProcessTimes', [W.HANDLE,C.POINTER(W.FILETIME),C.POINTER(W.FILETIME),C.POINTER(W.FILETIME),C.POINTER(W.FILETIME)], W.BOOL),
            ('QueryFullProcessImageNameW', [W.HANDLE, W.DWORD, W.LPWSTR, C.POINTER(W.DWORD)], W.BOOL),
            ('GlobalLock', [W.HGLOBAL], C.c_void_p), ('GlobalUnlock', [W.HGLOBAL], W.BOOL)):
            function = getattr(self.kernel, name); function.argtypes, function.restype = arguments, result

    def pid(self, hwnd):
        pid = W.DWORD(); self.user.GetWindowThreadProcessId(hwnd, C.byref(pid)); return pid.value

    def image(self, handle):
        value, length = C.create_unicode_buffer(32768), W.DWORD(32768)
        assert self.kernel.QueryFullProcessImageNameW(handle, 0, value, C.byref(length))
        return value.value

    def windows(self, parent=None):
        rows = []
        @self.callback
        def visit(hwnd, _):
            name = C.create_unicode_buffer(256)
            self.user.GetClassNameW(hwnd, name, len(name))
            rows.append({'hwnd': hwnd, 'pid': self.pid(hwnd), 'class': name.value})
            return True
        if parent is None:self.user.EnumWindows(visit, 0)
        else:self.user.EnumChildWindows(parent, visit, 0)
        return rows

    def settings_windows(self, include_hidden=False):
        found = []
        for root in self.windows():
            if not include_hidden and not self.user.IsWindowVisible(root['hwnd']):continue
            candidates = [root]
            if root['class'] == 'ApplicationFrameWindow':candidates += self.windows(root['hwnd'])
            for candidate in candidates:
                handle = self.kernel.OpenProcess(0x1000, False, candidate['pid'])
                if not handle:continue
                try:
                    if Path(self.image(handle)).name.casefold() == 'systemsettings.exe':
                        found.append({**root,'application_pid':candidate['pid'],'application_hwnd':candidate['hwnd']}); break
                finally:self.kernel.CloseHandle(handle)
        return found

    def settings_process_ids(self):
        library=C.WinDLL('psapi',use_last_error=True)
        library.EnumProcesses.argtypes=[C.POINTER(W.DWORD),W.DWORD,C.POINTER(W.DWORD)]
        library.EnumProcesses.restype=W.BOOL
        data=(W.DWORD*16384)();used=W.DWORD()
        assert library.EnumProcesses(data,C.sizeof(data),C.byref(used))
        assert used.value<C.sizeof(data),'process inventory truncated'
        found=[]
        for pid in data[:used.value//C.sizeof(W.DWORD)]:
            handle=self.kernel.OpenProcess(0x1000,False,pid)
            if not handle:continue
            try:
                if Path(self.image(handle)).name.casefold()=='systemsettings.exe':found.append(pid)
            except (OSError,AssertionError):pass
            finally:self.kernel.CloseHandle(handle)
        return sorted(found)

    def clipboard_text(self):
        open_clipboard_for_read(self.user)
        try:
            handle = self.user.GetClipboardData(13)
            assert handle, 'Copy Path did not publish CF_UNICODETEXT'
            pointer = self.kernel.GlobalLock(handle)
            assert pointer
            try:return C.wstring_at(pointer)
            finally:self.kernel.GlobalUnlock(handle)
        finally:self.user.CloseClipboard()


class Gui:
    def __init__(self, desktop, executable, record, handle=None, process=None):
        self.desktop, self.record, self.process = desktop, record, process
        self.handle = handle if handle is not None else int(process._handle)
        self.close_handle = handle is not None
        self.pid = desktop.kernel.GetProcessId(self.handle)
        assert self.pid and canonical(desktop.image(self.handle)) == canonical(executable), 'wrong associated executable'
        self.window, self.controls = 0, {}
        record.update(pid=self.pid, executable=desktop.image(self.handle))

    def message(self, hwnd, message, first=0, second=0):
        assert self.desktop.pid(hwnd) == self.pid, 'refusing non-owned window message'
        result = C.c_size_t()
        assert self.desktop.user.SendMessageTimeoutW(hwnd, message, first, second, 2, 1000, C.byref(result)), 'owned GUI unresponsive'
        return result.value

    def text(self, hwnd):
        value = C.create_unicode_buffer(1048578)
        self.message(hwnd, 13, len(value), C.addressof(value))
        return value.value.replace('\r\n', '\n')

    def wait(self, condition, name):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            code = W.DWORD(); assert self.desktop.kernel.GetExitCodeProcess(self.handle, C.byref(code))
            assert code.value == 259, ('GUI exited', name, code.value)
            owned = [row for row in self.desktop.windows() if row['pid'] == self.pid]
            assert not [row for row in owned if row['class'] == '#32770' and self.desktop.user.IsWindowVisible(row['hwnd'])], ('unexpected owned modal', name)
            if condition():return
            time.sleep(.01)
        raise AssertionError('Timed out: ' + name)

    def ready(self, source=None):
        def find():
            for row in self.desktop.windows():
                if row['pid'] == self.pid and row['class'] == 'OpenC.SH28.Workbench.v1':
                    self.window = row['hwnd']; return True
            return False
        self.wait(find, 'owned associated GUI')
        self.wait(lambda: all(self.desktop.user.GetDlgItem(self.window, i) for i in (107, 111, 112, 113, 114, 115, 200, 201, 204,207,208)), 'integration controls')
        self.controls = {i:self.desktop.user.GetDlgItem(self.window, i) for i in (107,111,112,113,114,115,200,201,204,207,208)}
        if source is not None:self.wait(lambda:self.text(self.controls[200]) == source, 'exact shell-opened source')

    def select_tab(self,index,source):
        self.message(self.controls[207],4876,index)
        self.wait(lambda:self.message(self.controls[207],4875)==index and self.text(self.controls[200])==source,'selected file tab')

    def click(self, number):
        button = self.controls[number]
        assert self.desktop.pid(button) == self.pid
        assert self.desktop.user.PostMessageW(button, 245, 0, 0), ('BM_CLICK failed', number)

    def write(self, source):
        value = C.create_unicode_buffer(source.replace('\n', '\r\n'))
        assert self.message(self.controls[200], 12, 0, C.addressof(value))
        self.message(self.controls[200], 185, 1, 0)
        self.wait(lambda:self.text(self.controls[200]) == source, 'exact dirty source')

    def snapshot(self):
        return {'pid':self.pid, 'hwnd':self.window, 'title':self.text(self.window),
                'source':self.text(self.controls[200]), 'output':self.text(self.controls[201]),
                'status':self.text(self.controls[204]), 'file_label':self.text(self.controls[115]),
                'tab_count':self.message(self.controls[207],4868),'active_tab':self.message(self.controls[207],4875)}

    def close(self):
        try:
            if self.window:self.desktop.user.PostMessageW(self.window, 16, 0, 0)
            if self.desktop.kernel.WaitForSingleObject(self.handle, 1500) != 0:
                self.record['forced_owned_termination'] = True
                assert self.desktop.kernel.TerminateProcess(self.handle, 1)
                self.desktop.kernel.WaitForSingleObject(self.handle, 3000)
            code=W.DWORD();self.desktop.kernel.GetExitCodeProcess(self.handle,C.byref(code))
            self.record['exit_code']=code.value
        finally:
            if self.close_handle:self.desktop.kernel.CloseHandle(self.handle)


def shell_open(desktop, executable, path, record, existing=None):
    shell = C.WinDLL('shell32', use_last_error=True)
    shell.ShellExecuteExW.argtypes = [C.POINTER(ShellExecuteInfo)]
    shell.ShellExecuteExW.restype = W.BOOL
    info = ShellExecuteInfo(); info.size = C.sizeof(info)
    info.mask, info.verb, info.file = 0x40 | 0x100 | 0x400, 'open', str(path)
    info.directory, info.show = str(path.parent), 4
    assert shell.ShellExecuteExW(C.byref(info)), ('registered ShellExecuteExW failed', C.get_last_error())
    assert info.process, 'registered open did not return an owned process'
    record['route'] = 'ShellExecuteExW verb=open, file=.p, registered OS default'
    if existing is not None:
        assert canonical(desktop.image(existing.handle))==canonical(executable),'unexpected receiver executable'
        record['launcher_pid']=desktop.kernel.GetProcessId(info.process)
        try:
            if desktop.kernel.WaitForSingleObject(info.process,5000)!=0:
                record['launcher_forced_cleanup']=True
                desktop.kernel.TerminateProcess(info.process,1)
                raise AssertionError('associated launcher did not hand off to the existing GUI')
            code=W.DWORD();assert desktop.kernel.GetExitCodeProcess(info.process,C.byref(code)) and code.value==0
            record.update(launcher_exit=code.value,receiver_pid=existing.pid,receiver_hwnd=existing.window,reused_existing_gui=True)
        finally:desktop.kernel.CloseHandle(info.process)
        return existing
    return Gui(desktop, executable, record, handle=info.process)


def close_owned_settings_window(desktop, owned, *, timeout=10, now=time.monotonic, pause=time.sleep, force_close=None):
    hwnd = owned['hwnd']; attempts = 0
    def closed():
        return not desktop.user.IsWindow(hwnd) or not desktop.user.IsWindowVisible(hwnd)
    deadline = now() + timeout
    while now() < deadline:
        if closed():return {'close_attempts':attempts,'closed_only_new_window':True}
        # A previous Close can destroy the frame between IsWindow and the PID
        # query. That is successful cleanup, not a change of window ownership.
        pid = desktop.pid(hwnd)
        if pid != owned['pid']:
            if closed():return {'close_attempts':attempts,'closed_only_new_window':True,'closed_during_owner_query':True}
            raise AssertionError('Settings window ownership changed; refusing closure')
        # SC_CLOSE follows the modern frame's title-bar close route. Activation
        # can consume an early request; retry only while this exact owner lives.
        if not desktop.user.PostMessageW(hwnd,274,61536,0):
            if closed():return {'close_attempts':attempts,'closed_only_new_window':True,'closed_before_post':True}
            raise AssertionError('owned Settings Close post failed')
        attempts += 1
        pause(.25)
    forced = {}
    if not closed() and force_close is not None:
        if desktop.pid(hwnd)!=owned['pid']:
            if closed():return {'close_attempts':attempts,'closed_only_new_window':True,'closed_during_owner_query':True}
            raise RuntimeError('Settings window ownership changed; refusing forced cleanup')
        forced = force_close()
        deadline = now() + 5
        while now() < deadline and not closed():pause(.05)
    if not closed():raise RuntimeError('owned Settings window did not close')
    return {'close_attempts':attempts,'closed_only_new_window':True,**forced}


def validate_new_settings_frames(desktop, owned, before):
    # UWP can expose a CoreWindow plus hidden auxiliary windows, or reparent
    # the CoreWindow into a new ApplicationFrameWindow during activation.
    # Uniqueness of the original application, not a count of hidden frames,
    # establishes ownership. Every root must still have been created by us.
    frames = [row for row in desktop.settings_windows(include_hidden=True)
              if row['application_pid'] == owned['application_pid']]
    valid = bool(frames) and any(row['application_hwnd'] == owned['application_hwnd'] for row in frames)
    for row in frames:
        valid = (valid and row['hwnd'] not in before
                 and desktop.pid(row['hwnd']) == row['pid']
                 and desktop.pid(row['application_hwnd']) == owned['application_pid'])
    if not valid:
        raise RuntimeError('Settings application frame ownership is ambiguous: ' + json.dumps(frames))
    return frames


def settings_launch(desktop, gui):
    existing = desktop.settings_windows()
    if existing:
        gui.click(114)
        gui.wait(lambda:gui.text(gui.controls[204])=='Windows Default apps opened. Choose an application for .p files.', 'Default Apps Shell success')
        assert any(desktop.user.IsWindow(row['hwnd']) and desktop.user.IsWindowVisible(row['hwnd']) for row in existing), 'existing Settings window is no longer visible'
        return {'status':'PASS','existing_window_reused':True,'left_open':True,
                'shell_success_status':gui.text(gui.controls[204]),'chooser_selection_tested':False}
    before = {row['hwnd'] for row in desktop.windows()}
    before_processes = set(desktop.settings_process_ids())
    launched = W.FILETIME(); desktop.kernel.GetSystemTimeAsFileTime(C.byref(launched))
    launched_at = (launched.dwHighDateTime << 32) | launched.dwLowDateTime
    gui.click(114)
    deadline = time.monotonic() + 10
    owned = None
    while time.monotonic() < deadline:
        new = [row for row in desktop.settings_windows() if row['hwnd'] not in before]
        if len(new) == 1:owned=new[0];break
        assert len(new) < 2, 'Settings ownership ambiguous; no arbitrary window closure'
        time.sleep(.05)
    assert owned, 'Default Apps launch did not expose a uniquely new Settings window'
    # UWP Settings can ignore frame-close messages on the hosted desktop.
    # A fallback is permitted only for an exclusively new application process,
    # never an existing Settings process or the shared ApplicationFrameHost.
    app_pid = owned['application_pid']; app_handle = None
    expected_image = Path(os.environ['SystemRoot'])/'ImmersiveControlPanel/SystemSettings.exe'
    exclusive_host = os.environ.get('GITHUB_ACTIONS')=='true' and os.environ.get('RUNNER_ENVIRONMENT')=='github-hosted'
    def validate_application(handle):
        if app_pid in before_processes or desktop.kernel.GetProcessId(handle)!=app_pid:
            raise RuntimeError('refusing cleanup of pre-existing or changed Settings process')
        if canonical(desktop.image(handle))!=canonical(expected_image):
            raise RuntimeError('unexpected Settings application image')
        created=W.FILETIME();exited=W.FILETIME();kernel=W.FILETIME();user=W.FILETIME()
        if not desktop.kernel.GetProcessTimes(handle,C.byref(created),C.byref(exited),C.byref(kernel),C.byref(user)):
            raise RuntimeError('Settings creation time unavailable')
        created_at=(created.dwHighDateTime << 32) | created.dwLowDateTime
        if created_at < launched_at:raise RuntimeError('Settings process predates the test launch')
        validate_new_settings_frames(desktop, owned, before)
        return created_at
    created_at = None
    if exclusive_host and app_pid not in before_processes:
        app_handle = desktop.kernel.OpenProcess(0x101001,False,app_pid)
        if app_handle:
            try:created_at=validate_application(app_handle)
            except BaseException:
                desktop.kernel.CloseHandle(app_handle);raise
    def force_close():
        if not app_handle or not exclusive_host:raise RuntimeError('Settings fallback requires an exclusive hosted desktop')
        # The retained handle names the original application process even if a
        # numeric PID is later reused. Never open/terminate the frame's PID.
        state=desktop.kernel.WaitForSingleObject(app_handle,0)
        terminated=False
        if state==258:
            try:
                validate_application(app_handle)
                if desktop.kernel.TerminateProcess(app_handle,1):terminated=True
                elif desktop.kernel.WaitForSingleObject(app_handle,0)!=0:
                    raise RuntimeError('owned Settings process cleanup failed')
            except BaseException:
                # Natural shutdown may win the race with validation/termination.
                # A signaled retained handle is sufficient here; the caller
                # still requires the frame to disappear before reporting PASS.
                if desktop.kernel.WaitForSingleObject(app_handle,0)!=0:raise
        elif state!=0:raise RuntimeError('Settings process state unavailable')
        if desktop.kernel.WaitForSingleObject(app_handle,5000)!=0:raise RuntimeError('owned Settings process cleanup timed out')
        if desktop.user.IsWindow(owned['hwnd']) and desktop.pid(owned['hwnd'])==owned['pid']:
            desktop.user.PostMessageW(owned['hwnd'],274,61536,0)
        return {'forced_owned_settings_cleanup':terminated,'settings_process_cleanup_fallback':True,'application_pid':app_pid,
                'application_image':str(expected_image),'application_pid_absent_before_launch':True,
                'exclusive_github_hosted_desktop':True,'launch_filetime':launched_at,'application_creation_filetime':created_at,
                'preexisting_settings_process_ids':sorted(before_processes),'shared_frame_host_terminated':False}
    try:
        try:
            gui.wait(lambda:gui.text(gui.controls[204])=='Windows Default apps opened. Choose an application for .p files.', 'Default Apps Shell success')
        finally:
            cleanup = close_owned_settings_window(desktop, owned, force_close=force_close if app_handle else None)
            # Closing the original CoreWindow is insufficient if activation
            # reparented it into a still-visible application frame. Close only
            # additional roots belonging to the same proven-new application.
            remaining = [row for row in desktop.settings_windows() if row['application_pid'] == app_pid]
            closed_frames = []
            for frame in remaining:
                validate_new_settings_frames(desktop, owned, before)
                closed_frames.append({**frame, **close_owned_settings_window(
                    desktop, frame, timeout=5, force_close=force_close if app_handle else None)})
            assert not [row for row in desktop.settings_windows() if row['application_pid'] == app_pid], 'owned Settings application still has a visible frame'
            cleanup['additional_owned_frames_closed'] = closed_frames
            cleanup['no_owned_visible_frames_remain'] = True
    finally:
        if app_handle:desktop.kernel.CloseHandle(app_handle)
    return {'status':'PASS','new_window':owned,**cleanup,'chooser_selection_tested':False}


class HelperTests(unittest.TestCase):
    def test_settings_hidden_auxiliary_frames_are_owned(self):
        owned={'hwnd':17,'pid':123,'application_pid':123,'application_hwnd':17}
        frames=[owned,{'hwnd':18,'pid':123,'application_pid':123,'application_hwnd':18}]
        class Desktop:
            def settings_windows(self,include_hidden=False):return frames
            def pid(self,hwnd):return 123
        self.assertEqual(validate_new_settings_frames(Desktop(),owned,{1,2}),frames)

    def test_settings_reparented_core_window_keeps_application_identity(self):
        owned={'hwnd':17,'pid':123,'application_pid':123,'application_hwnd':17}
        frames=[{'hwnd':19,'pid':456,'application_pid':123,'application_hwnd':17}]
        class Desktop:
            def settings_windows(self,include_hidden=False):return frames
            def pid(self,hwnd):return {17:123,19:456}[hwnd]
        self.assertEqual(validate_new_settings_frames(Desktop(),owned,{1,2}),frames)

    def test_settings_preexisting_frame_is_never_claimed(self):
        owned={'hwnd':17,'pid':123,'application_pid':123,'application_hwnd':17}
        class Desktop:
            def settings_windows(self,include_hidden=False):return [owned]
            def pid(self,hwnd):return 123
        with self.assertRaisesRegex(RuntimeError,'ambiguous'):
            validate_new_settings_frames(Desktop(),owned,{17})

    def test_settings_changed_application_owner_is_never_claimed(self):
        owned={'hwnd':17,'pid':123,'application_pid':123,'application_hwnd':17}
        class Desktop:
            def settings_windows(self,include_hidden=False):return [owned]
            def pid(self,hwnd):return 999
        with self.assertRaisesRegex(RuntimeError,'ambiguous'):
            validate_new_settings_frames(Desktop(),owned,set())

    def test_settings_missing_original_core_window_is_never_claimed(self):
        owned={'hwnd':17,'pid':123,'application_pid':123,'application_hwnd':17}
        class Desktop:
            def settings_windows(self,include_hidden=False):return [{'hwnd':18,'pid':123,'application_pid':123,'application_hwnd':18}]
            def pid(self,hwnd):return 123
        with self.assertRaisesRegex(RuntimeError,'ambiguous'):
            validate_new_settings_frames(Desktop(),owned,set())

    def test_settings_cleanup_fallback_runs_only_after_bounded_close_attempts(self):
        clock=[0.0];forced=[]
        class FakeDesktop:
            alive=True
            def __init__(self):self.user=self
            def IsWindow(self,hwnd):return self.alive
            def IsWindowVisible(self,hwnd):return self.alive
            def pid(self,hwnd):return 123
            def PostMessageW(self,*args):return True
        desktop=FakeDesktop()
        def pause(seconds):clock[0]+=seconds
        def force():forced.append(clock[0]);desktop.alive=False;return {'forced_owned_settings_cleanup':True}
        result=close_owned_settings_window(desktop,{'hwnd':17,'pid':123},timeout=.5,now=lambda:clock[0],pause=pause,force_close=force)
        self.assertEqual(forced,[.5])
        self.assertTrue(result['forced_owned_settings_cleanup'])
        self.assertEqual(result['close_attempts'],2)

    def test_settings_frame_destroyed_during_owner_query_is_closed(self):
        class FakeDesktop:
            alive = True
            def __init__(self):self.user=self
            def IsWindow(self,hwnd):return self.alive
            def IsWindowVisible(self,hwnd):return self.alive
            def pid(self,hwnd):self.alive=False;return 0
            def PostMessageW(self,*args):raise AssertionError('must not post to a destroyed frame')
        result=close_owned_settings_window(FakeDesktop(),{'hwnd':17,'pid':123})
        self.assertTrue(result['closed_during_owner_query'])
        self.assertEqual(result['close_attempts'],0)

    def test_settings_frame_changed_owner_is_never_closed(self):
        class FakeDesktop:
            def __init__(self):self.user=self
            def IsWindow(self,hwnd):return True
            def IsWindowVisible(self,hwnd):return True
            def pid(self,hwnd):return 999
            def PostMessageW(self,*args):raise AssertionError('must not post to another owner')
        with self.assertRaisesRegex(AssertionError,'ownership changed'):
            close_owned_settings_window(FakeDesktop(),{'hwnd':17,'pid':123})

    def test_settings_frame_retries_close_only_for_owned_window(self):
        clock=[0.0]
        class FakeDesktop:
            alive=True;posts=0
            def __init__(self):self.user=self
            def IsWindow(self,hwnd):return self.alive
            def IsWindowVisible(self,hwnd):return self.alive
            def pid(self,hwnd):return 123
            def PostMessageW(self,hwnd,message,first,second):
                assert (hwnd,message,first,second)==(17,274,61536,0)
                self.posts+=1
                if self.posts==2:self.alive=False
                return True
        def pause(seconds):clock[0]+=seconds
        desktop=FakeDesktop()
        result=close_owned_settings_window(desktop,{'hwnd':17,'pid':123},now=lambda:clock[0],pause=pause)
        self.assertEqual(result['close_attempts'],2)
        self.assertFalse(desktop.alive)

    def test_clipboard_read_lock_retries_transient_owner(self):
        clock=[0.0];attempts=[]
        class Clipboard:
            def OpenClipboard(self,owner):
                attempts.append(owner);return len(attempts)>=3
        def pause(seconds):clock[0]+=seconds
        open_clipboard_for_read(Clipboard(),now=lambda:clock[0],pause=pause)
        self.assertEqual(attempts,[None,None,None])
        self.assertLess(clock[0],2.0)

    def test_clipboard_read_lock_fails_when_owner_stays_busy(self):
        clock=[0.0]
        class Clipboard:
            def OpenClipboard(self,owner):return False
        def pause(seconds):clock[0]+=seconds
        with self.assertRaisesRegex(AssertionError,'bounded read-lock retry'):
            open_clipboard_for_read(Clipboard(),timeout=.05,now=lambda:clock[0],pause=pause)
        self.assertAlmostEqual(clock[0],.05)

    def test_openwith_guard_excludes_only_own_value_without_changing_snapshot(self):
        tree={'values': {'OPENC.Source': {'type':0,'data':None},
                         'Another.Application': {'type':0,'data':None}},
              'keys': {'unrelated': {'values': {}, 'keys': {}}}}
        saved=json.loads(json.dumps(tree))
        guarded=without_own_openwith(tree)
        self.assertEqual(guarded['values'], {'Another.Application': {'type':0,'data':None}})
        self.assertEqual(guarded['keys'], tree['keys'])
        self.assertEqual(tree, saved)

    def test_registry_binary_snapshot_is_lossless(self):
        value = b'\x00\xff\x01'
        self.assertEqual(base64.b64decode(encode_registry(value)['binary_base64']), value)

    def test_windows_fixture_name_uses_only_valid_quote_characters(self):
        name = "selected 世界 & O'Brien “quoted” 🙂.p"
        self.assertNotIn('"', name)
        self.assertIn('&', name)
        self.assertIn('“', name)

    def test_only_exact_test_owned_hkcu_default_can_be_unclaimed(self):
        executable=Path(__file__).resolve()
        state={'hkcu_default':{'type':1,'data':'OpenC.Source'},
               'merged_hkcr_default':{'type':1,'data':'OpenC.Source'},
               'user_choice_present':False,'user_choice_read_error':None}
        self.assertTrue(own_default_matches(state,str(executable),executable))
        for changed in ({'user_choice_present':True},{'user_choice_read_error':'denied'},
                        {'hkcu_default':{'type':1,'data':'Other.Handler'}}):
            self.assertFalse(own_default_matches({**state,**changed},str(executable),executable))
        self.assertFalse(own_default_matches(state,str(executable.with_name('verify_sh28_clipboard_formats.py')),executable))


def main():
    configure_utf8_output()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--self-test', action='store_true')
    args = parser.parse_args()
    if args.self_test:
        result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(HelperTests))
        return 0 if result.wasSuccessful() else 1
    if not args.executable or not args.output:parser.error('--executable and --output are required')
    return run(args.executable.resolve(strict=True), args.output.resolve())


def run(executable, output):
    import winreg as R
    output.mkdir(parents=True, exist_ok=False)
    report = {'schema':'openc.sh28.windows_integration.v1','status':'FAIL',
              'compiler':str(executable),'compiler_sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),
              'verifier_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              'initial_association':association_state(),'checks':{},'cleanup':{},'processes':[],
              'user_choice_written':False,'foreground_activation_calls':False,'cursor_movement_calls':False,
              'settings_user_selection_tested':False,'release_verdict':False}
    report['initial_effective_open']=effective_open_executable()
    desktop, guis, streams = Desktop(), [], []
    registry = RegistryBackup()
    (output/'registry-backup.json').write_text(json.dumps(registry.evidence(),indent=2)+'\n',encoding='utf-8')
    clipboard, explorer = None, None
    original_appdata = os.environ.get('LOCALAPPDATA')
    def associate(label):
        command = [str(executable),'associate']
        result = subprocess.run(command,cwd=output,capture_output=True,timeout=10)
        (output/(label+'.stdout.bin')).write_bytes(result.stdout)
        (output/(label+'.stderr.bin')).write_bytes(result.stderr)
        assert result.returncode==0, ('associate failed',result.returncode,result.stderr.decode('utf-8',errors='strict'))
        return {'command':command,'exit_code':result.returncode}
    def assert_choice_unchanged():
        assert report['initial_association']['user_choice_fingerprint']==association_state()['user_choice_fingerprint'], 'protected UserChoice changed'
    def open_associated(path, source):
        record={'opened_path':str(path)};report['processes'].append(record)
        gui=shell_open(desktop,executable,path,record,existing=enable_gui);gui.ready(source)
        return gui
    def reveal(gui,path,button=111):
        explorer.prepare(path.parent)
        gui.click(button)
        gui.wait(lambda:gui.text(gui.controls[204])=='Showing file in Explorer','Reveal acknowledgement')
        deadline=time.monotonic()+10
        while time.monotonic()<deadline:
            selected=explorer.selected(path)
            if selected:return {'status':'PASS','canonical_selected_path':str(path.resolve()),'explorer':selected,'button':button}
            time.sleep(.05)
        report['failed_reveal']={'requested_path':str(path),'gui':gui.snapshot()}
        try:
            from probe_sh29_shell import run_shell_diagnostics
            report['shell_launch_diagnostics']=run_shell_diagnostics(executable,explorer,desktop,output,guis,streams,path,gui)
        except Exception as error:
            report['shell_launch_diagnostics']={'error':repr(error),'qualification_complete':False}
        report['explorer_native_failure_probe']=native_reveal_probe(path,explorer)
        raise AssertionError('Explorer COM selected items did not contain exactly the canonical requested path')
    def gui_enable(gui):
        # A previous external association change may not have reached the
        # one-second GUI poll yet. Never click a stale Disable caption.
        gui.wait(lambda:gui.text(gui.controls[113])=='Enable .p opening','Enable caption reflects actual association')
        before={'windows':desktop.settings_windows(),'process_ids':desktop.settings_process_ids()}
        gui.click(113)
        def enabled():
            effective=effective_open_executable()['executable']
            return (gui.text(gui.controls[204])=='.p files now open with OpenC automatically' and
                    gui.text(gui.controls[113])=='Disable .p opening' and
                    registry_value(R.HKEY_CURRENT_USER,TREES[0])=={'type':R.REG_SZ,'data':'OpenC.Source'} and
                    bool(effective) and canonical(effective)==canonical(executable))
        try:gui.wait(enabled,'Enable .p opening automatically selects this executable')
        except Exception:
            report['enable_failure_before_restore']={'gui':gui.snapshot(),'caption':gui.text(gui.controls[113]),
                'association':association_state(),'effective':effective_open_executable(),'progid':effective_open_progid()}
            raise
        after={'windows':desktop.settings_windows(),'process_ids':desktop.settings_process_ids()}
        assert not ({row['hwnd'] for row in after['windows']}-{row['hwnd'] for row in before['windows']}), 'Enable .p opening launched Settings'
        assert not (set(after['process_ids'])-set(before['process_ids'])), 'Enable .p opening started Settings'
        assert_choice_unchanged()
        return {'button':113,'status':gui.text(gui.controls[204]),'effective_open':effective_open_executable(),
                'caption':gui.text(gui.controls[113]),'settings_before':before,'settings_after':after,
                'no_settings_launch':True,'user_choice_unchanged':True}
    def gui_disable(gui, previous=None):
        gui.wait(lambda:gui.text(gui.controls[113])=='Disable .p opening','Disable caption reflects actual association')
        assert effective_open_progid()['progid']=='OpenC.Source','refusing Disable while another handler owns .p'
        before={'windows':desktop.settings_windows(),'process_ids':desktop.settings_process_ids()}
        openwith_before={path:registry_tree(R.HKEY_CURRENT_USER,path) for path in OPENWITH}
        retained_paths=(r'Software\OpenC\Capabilities',r'Software\Classes\Applications\openc.exe\SupportedTypes')
        retained_before={path:registry_tree(R.HKEY_CURRENT_USER,path) for path in retained_paths}
        gui.click(113)
        try:
            gui.wait(lambda:gui.text(gui.controls[204])=='.p automatic opening with OpenC disabled' and
                gui.text(gui.controls[113])=='Enable .p opening' and
                effective_open_progid()['progid']!='OpenC.Source','Disable restores non-OpenC association')
        except Exception:
            report['toggle_failure_before_restore']={'status':gui.text(gui.controls[204]),
                'caption':gui.text(gui.controls[113]),'association':association_state(),
                'effective_progid':effective_open_progid(),'effective_open':effective_open_executable()}
            raise
        if previous is not None:
            assert registry_value(R.HKEY_CURRENT_USER,TREES[0])=={'type':R.REG_SZ,'data':previous},'Disable did not restore the previous legacy default'
        openwith_after={path:registry_tree(R.HKEY_CURRENT_USER,path) for path in OPENWITH}
        for path in OPENWITH:
            assert registry_value(R.HKEY_CURRENT_USER,path,'OpenC.Source') is None,('Disable retained an OpenC fallback candidate',path)
            assert without_own_openwith(openwith_before[path])==without_own_openwith(openwith_after[path]),('Disable changed another application OpenWith value or subkey',path)
        assert retained_before=={path:registry_tree(R.HKEY_CURRENT_USER,path) for path in retained_paths},'Disable changed Capabilities or application SupportedTypes'
        after={'windows':desktop.settings_windows(),'process_ids':desktop.settings_process_ids()}
        assert not ({row['hwnd'] for row in after['windows']}-{row['hwnd'] for row in before['windows']}),'Disable launched Settings'
        assert not (set(after['process_ids'])-set(before['process_ids'])),'Disable started Settings'
        assert_choice_unchanged()
        return {'button':113,'status':gui.text(gui.controls[204]),'caption':gui.text(gui.controls[113]),
                'effective_progid':effective_open_progid(),'effective_open':effective_open_executable(),
                'previous_legacy_restored':previous,'settings_before':before,'settings_after':after,'no_settings_launch':True,
                'own_openwith_candidates_removed':list(OPENWITH),'other_application_values_preserved':True,
                'capabilities_and_supported_types_unchanged':True}
    try:
        initial=report['initial_association']
        previous_preview=Path(__file__).resolve().parents[2]/'build-output/Windows-Integration-Preview/openc.exe'
        initial_effective=report['initial_effective_open']['executable']
        own_existing=(own_default_matches(initial,initial_effective,executable) or
                      own_default_matches(initial,initial_effective,previous_preview))
        # Retained, hash-pinned output of this worktree's previous toggle
        # qualification. Recognize it for repeat runs without broadening the
        # scope to arbitrary applications or protected UserChoice defaults.
        toggle_preview=Path(__file__).resolve().parents[2]/'build-output/Association-Toggle-Preview-04/openc.exe'
        if (toggle_preview.is_file() and
                hashlib.sha256(toggle_preview.read_bytes()).hexdigest()=='b454dbd1477063daa4ea1b128143cf7504480811894d8a1dbd356b6fbb18f733'):
            own_existing=own_existing or own_default_matches(initial,initial_effective,toggle_preview)
        legacy_default=initial['merged_hkcr_default']
        if (initial['user_choice_present'] or initial['user_choice_read_error'] or
                (legacy_default and legacy_default['data'] and not own_existing)):
            report['obstruction']='Existing/protected .p handler is not an explicitly test-owned preview; it was not overridden or unclaimed'
            report['status']='BLOCKED'
            return 1
        fixture=output/'foreign 世界 & quoted';fixture.mkdir()
        appdata=output/'private-localappdata-世界🙂';appdata.mkdir()
        record={'route':'Popen GUI before association; Enable .p opening button'};report['processes'].append(record)
        startup=subprocess.STARTUPINFO();startup.dwFlags=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=4
        for suffix in ('stdout','stderr'):
            stream=(output/('enable.'+suffix+'.bin')).open('wb');streams.append(stream)
        # ShellExecute's broker uses this hosted user's ordinary environment.
        # Match it for the receiver; the copied candidate path and retained
        # process handle scope every action to this disposable test instance.
        process=subprocess.Popen([str(executable),'gui'],cwd=fixture,env=os.environ.copy(),
            startupinfo=startup,stdout=streams[-2],stderr=streams[-1])
        enable_gui=Gui(desktop,executable,record,process=process);guis.append(enable_gui);enable_gui.ready()
        enable_gui.wait(lambda:'Ready' in enable_gui.text(enable_gui.controls[204]),'pre-association GUI Ready')
        initial_caption='Disable .p opening' if own_existing else 'Enable .p opening'
        enable_gui.wait(lambda:enable_gui.text(enable_gui.controls[113])==initial_caption,'startup toggle reads actual association')
        report['checks']['startup_toggle']={'caption':enable_gui.text(enable_gui.controls[113]),'existing_preview_detected':own_existing,
                                          'effective_progid':effective_open_progid(),'effective_open':effective_open_executable()}
        # A non-OpenC candidate in each exact mutation scope must survive every
        # Disable. These values belong to this fixture and rollback removes them.
        other_candidate='OpenC.Integration.Other.'+uuid.uuid4().hex
        for path in OPENWITH:
            with R.CreateKeyEx(R.HKEY_CURRENT_USER,path,0,R.KEY_SET_VALUE) as key:
                R.SetValueEx(key,other_candidate,0,R.REG_NONE,b'')
        if own_existing:
            report['checks']['disable_existing_preview']=gui_disable(enable_gui)
        # A conflicting default must survive registration. This is a temporary
        # HKCU Classes sentinel, never a protected Explorer UserChoice value.
        # A nonexistent ProgID lets Windows auto-select OpenC from Open With.
        # Use a valid inbox handler without launching it or changing its keys.
        assert registry_value(R.HKEY_CLASSES_ROOT,r'txtfile\shell\open\command'), 'inbox text handler unavailable'
        sentinel='txtfile'
        with R.CreateKeyEx(R.HKEY_CURRENT_USER,TREES[0],0,R.KEY_SET_VALUE) as key:
            R.SetValueEx(key,'',0,R.REG_SZ,sentinel)
        notify_associations()
        row=associate('associate-preserve-existing')
        assert registry_value(R.HKEY_CURRENT_USER,TREES[0])=={'type':R.REG_SZ,'data':sentinel}
        assert registry_value(R.HKEY_CLASSES_ROOT,'.p')=={'type':R.REG_SZ,'data':sentinel}
        assert_choice_unchanged()
        report['checks']['preserve_another_default']={**row,'sentinel_preserved':True,'user_choice_unchanged':True}
        report['checks']['gui_enable_overrides_explicit_legacy_sentinel']=gui_enable(enable_gui)
        probe_path=fixture/'toggle restart 世界 & quoted.p'
        probe_source='io.println("TOGGLE-OPEN-MUST-NOT-RUN")'
        probe_path.write_bytes(probe_source.encode('utf-8'))
        probe=open_associated(probe_path,probe_source)
        probe.wait(lambda:probe.text(probe.controls[113])=='Disable .p opening','reused process reads enabled association')
        assert probe is enable_gui,'registered open did not reuse the existing editor'
        assert 'TOGGLE-OPEN-MUST-NOT-RUN' not in probe.text(probe.controls[201]),'shell open executed source'
        report['checks']['enabled_shell_open_and_restart']={**probe.snapshot(),'caption':probe.text(probe.controls[113]),'source_not_executed':True}
        probe.close();guis.remove(probe)
        assert not probe.record.get('forced_owned_termination'),'association probe did not close normally'
        # A registered file open is now a tab in the owner. Closing it above
        # closes that owner too; restart explicitly to retain the independent
        # startup association check before continuing the toggle tests.
        record={'route':'Popen GUI restarted after registered tab open'};report['processes'].append(record)
        process=subprocess.Popen([str(executable),'gui'],cwd=fixture,env=os.environ.copy(),
            startupinfo=startup,stdout=streams[-2],stderr=streams[-1])
        enable_gui=Gui(desktop,executable,record,process=process);guis.append(enable_gui);enable_gui.ready()
        enable_gui.wait(lambda:enable_gui.text(enable_gui.controls[113])=='Disable .p opening',
            'restarted process startup reads enabled association')
        report['checks']['enabled_shell_open_and_restart'].update(restarted_pid=enable_gui.pid,
            restarted_caption=enable_gui.text(enable_gui.controls[113]),normal_close=True)
        report['checks']['disable_restores_legacy_sentinel']=gui_disable(enable_gui,sentinel)
        report['checks']['enable_again_after_disable']=gui_enable(enable_gui)
        external='txtfile'
        with R.OpenKey(R.HKEY_CURRENT_USER,TREES[0],0,R.KEY_SET_VALUE) as key:
            R.SetValueEx(key,'',0,R.REG_SZ,external)
        # A legacy value alone does not change Windows' effective handler
        # while its two saved OpenC candidates still take precedence.
        # Publish an actual non-OpenC state before testing GUI observation.
        for path in OPENWITH:
            try:
                with R.OpenKey(R.HKEY_CURRENT_USER,path,0,R.KEY_SET_VALUE) as key:R.DeleteValue(key,'OpenC.Source')
            except FileNotFoundError:pass
        changed=time.monotonic();notify_associations();deadline=changed+1.5
        assert effective_open_progid()['progid']!='OpenC.Source','external change did not alter the Windows handler'
        while time.monotonic()<deadline and enable_gui.text(enable_gui.controls[113])!='Enable .p opening':
            time.sleep(.005)
        observed=time.monotonic()-changed
        if enable_gui.text(enable_gui.controls[113])!='Enable .p opening' or observed>1.5:
            report['external_failure_before_restore']={'gui':enable_gui.snapshot(),'caption':enable_gui.text(enable_gui.controls[113]),
                'association':association_state(),'effective':effective_open_executable(),'progid':effective_open_progid(),'observed_seconds':observed}
            raise AssertionError('external association change exceeded one polling interval plus scheduling allowance')
        assert registry_value(R.HKEY_CURRENT_USER,TREES[0])=={'type':R.REG_SZ,'data':external},'GUI polling overwrote the external handler'
        report['checks']['external_handler_poll']={'caption':enable_gui.text(enable_gui.controls[113]),
            'observed_seconds':observed,'limit_seconds':1.5,'external_handler_untouched':True,'effective_progid':effective_open_progid()}
        registry.restore()
        if own_existing:
            assert registry_value(R.HKEY_CURRENT_USER,TREES[0])=={'type':R.REG_SZ,'data':'OpenC.Source'}
            # Deleting just the ordinary default still leaves Windows' real
            # OpenWith fallback active. Exercise the product Disable instead.
            report['checks']['disable_before_unclaimed_enable']=gui_disable(enable_gui)
            report['temporarily_unclaimed_own_preview']=initial_effective
        remaining=association_state()
        if remaining['merged_hkcr_default'] and remaining['merged_hkcr_default']['data']:
            report['obstruction']='Removing only our HKCU default exposed another merged handler; it was not changed'
            report['status']='BLOCKED'
            return 1
        report['checks']['associate_unclaimed_extension']=gui_enable(enable_gui)
        assert registry_value(R.HKEY_CLASSES_ROOT,'.p')=={'type':R.REG_SZ,'data':'OpenC.Source'}
        assert_choice_unchanged()
        report['checks']['associate_unclaimed_extension']['merged_default']='OpenC.Source'
        witness=fixture/'EXECUTION-MUST-NOT-HAPPEN-BEFORE-RUN.txt'
        name=json.dumps(witness.as_posix(),ensure_ascii=False)
        source=('import system.file;\n'
                f'file.write_text({name},"RUN-WITNESS");\n'
                'io.println("SHELL-RUN 世界🙂")')
        first_path=fixture/"selected 世界 & O'Brien “quoted” 🙂.p"
        second_path=fixture/'second 世界 & separate window.p'
        second_source='io.println("SECOND-MUST-NOT-EXECUTE")'
        first_path.write_bytes(source.encode('utf-8'));second_path.write_bytes(second_source.encode('utf-8'))
        original_time=first_path.stat().st_mtime_ns
        explorer=Explorer(output)
        first=open_associated(first_path,source)
        first_tab=first.message(first.controls[207],4875);first_window=first.window;first_pid=first.pid
        assert not witness.exists()
        assert first_path.read_bytes()==source.encode('utf-8') and first_path.stat().st_mtime_ns==original_time
        report['checks']['shell_open_no_execution']={**first.snapshot(),'exact_source':True,'no_execution_witness':True,'source_file_unchanged':True}
        report['checks']['named_reveal']=reveal(first,first_path)
        # The clickable full path is an independent visible entry to Reveal.
        report['checks']['clickable_full_path']=reveal(first,first_path,115)
        clipboard=ClipboardBackup(desktop)
        if clipboard.supported:
            clipboard.mutated=True
            first.click(112)
            first.wait(lambda:first.text(first.controls[204])=='File location copied to clipboard','Copy Path acknowledgement')
            copied=desktop.clipboard_text()
            assert copied==str(first_path.resolve()), ('Copy Path did not preserve the exact Unicode path',copied)
            report['checks']['copy_path']={'status':'PASS','exact_test_path':copied,'all_original_formats_independently_copied':True}
        else:
            report['checks']['copy_path']={'status':'UNSUPPORTED','mutation_skipped':True,
                'format_ids_only':clipboard.formats,'reason':clipboard.unsupported_reason}
            raise AssertionError('not all original clipboard formats could be independently backed up and verified; Copy Path was not invoked')
        assert not witness.exists()
        assert first_path.stat().st_mtime_ns==original_time and first_path.read_bytes()==source.encode('utf-8')
        first.click(107)
        first.wait(lambda:first.text(first.controls[204])=='Run finished successfully' and
            'SHELL-RUN 世界🙂' in [line.strip() for line in first.text(first.controls[201]).splitlines()], 'Run after shell open')
        assert witness.read_bytes()==b'RUN-WITNESS'
        report['checks']['loaded_script_run']={**first.snapshot(),'execution_witness':str(witness),'witness_bytes_exact':True}
        dirty=source+'\n// unsaved first document 世界\n'
        first.write(dirty);first.wait(lambda:first.text(first.window).endswith(' *'),'first document remains dirty')
        disk_time=first_path.stat().st_mtime_ns
        report['checks']['dirty_named_reveal']=reveal(first,first_path)
        assert first.text(first.controls[200])==dirty and first.text(first.window).endswith(' *')
        assert first_path.read_bytes()==source.encode('utf-8') and first_path.stat().st_mtime_ns==disk_time
        dirty_snapshot=first.snapshot()
        second=open_associated(second_path,second_source)
        assert first.pid==second.pid==first_pid and first.window==second.window==first_window
        second_tab=second.message(second.controls[207],4875);assert second_tab!=first_tab
        second_snapshot=second.snapshot();first.select_tab(first_tab,dirty)
        assert first.text(first.window).endswith(' *')
        assert first_path.read_bytes()==source.encode('utf-8')
        assert second_path.read_bytes()==second_source.encode('utf-8')
        assert 'SECOND-MUST-NOT-EXECUTE' not in second.text(second.controls[201])
        report['checks']['two_opens_preserve_dirty_document']={'first':dirty_snapshot,'second':second_snapshot,'same_process_tabs':True,'first_dirty_preserved':True}
        second.select_tab(second_tab,second_source);count=second.message(second.controls[207],4868)
        again=open_associated(first_path,dirty)
        assert again.message(again.controls[207],4868)==count and again.message(again.controls[207],4875)==first_tab
        assert again.text(again.window).endswith(' *') and first_path.read_bytes()==source.encode('utf-8')
        report['checks']['shell_reopen_selects_dirty_tab']={'status':'PASS','same_pid':again.pid,'tab_count':count,'dirty_source_not_reloaded':True}
        # Revert only our test document before ordinary close; never answer a
        # user window's discard prompt or send input to an unrelated process.
        first.write(source);first.wait(lambda:not first.text(first.window).endswith(' *'),'test document cleanup')
        record={'route':'Popen gui with child-private LOCALAPPDATA'};report['processes'].append(record)
        startup=subprocess.STARTUPINFO();startup.dwFlags=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=4
        for suffix in ('stdout','stderr'):
            stream=(output/('unnamed.'+suffix+'.bin')).open('wb');streams.append(stream)
        process=subprocess.Popen([str(executable),'gui','--new-window'],cwd=fixture,env={**os.environ,'LOCALAPPDATA':str(appdata)},
            startupinfo=startup,stdout=streams[-2],stderr=streams[-1])
        unnamed=Gui(desktop,executable,record,process=process);guis.append(unnamed);unnamed.ready()
        unsaved='io.println("Reveal unnamed 世界🙂")'
        unnamed.write(unsaved)
        # The product creates OpenC/Scratch on demand. The containing folder
        # is created here only for isolating a new test Explorer frame.
        scratch=appdata/'OpenC/Scratch';scratch.mkdir(parents=True)
        explorer.prepare(scratch)
        unnamed.click(111)
        unnamed.wait(lambda:unnamed.text(unnamed.controls[204])=='Showing file in Explorer','unnamed Reveal autosave')
        label=unnamed.text(unnamed.controls[115]);assert label.startswith('File: '),label
        saved=Path(label[len('File: '):]).resolve(strict=True)
        assert saved.parent==scratch.resolve() and re.fullmatch(r'scratch-[0-9a-f]{32}\.p',saved.name)
        assert saved.read_bytes()==unsaved.encode('utf-8')
        deadline=time.monotonic()+10;selected=None
        while time.monotonic()<deadline:
            selected=explorer.selected(saved)
            if selected:break
            time.sleep(.05)
        if not selected:
            report['failed_unnamed_reveal']={'requested_path':str(saved),'gui':unnamed.snapshot()}
            try:
                from probe_sh29_shell import run_shell_diagnostics
                report['shell_launch_diagnostics']=run_shell_diagnostics(executable,explorer,desktop,output,guis,streams,saved,unnamed)
            except Exception as error:
                report['shell_launch_diagnostics']={'error':repr(error),'qualification_complete':False}
            report['explorer_native_failure_probe']=native_reveal_probe(saved,explorer)
            raise AssertionError('unnamed Reveal did not select the actual saved recovery file')
        assert 'Reveal unnamed' not in unnamed.text(unnamed.controls[201]), 'Reveal executed source'
        report['checks']['unnamed_reveal_autosaves']={'status':'PASS','path':str(saved),'source_utf8_exact':True,'explorer':selected,'no_save_dialog':True,'no_execution':True}
        report['checks']['default_apps_launch']=settings_launch(desktop,unnamed)
        assert_choice_unchanged()
        assert os.environ.get('LOCALAPPDATA')==original_appdata
        assert report['compiler_sha256']==hashlib.sha256(executable.read_bytes()).hexdigest()
        report['status']='PASS'
    except Exception as error:
        report['error']=repr(error)
    finally:
        for gui in reversed(guis):
            try:gui.close()
            except Exception as error:report['cleanup']['gui_'+str(gui.pid)]=repr(error)
        for stream in streams:stream.close()
        if explorer is not None:
            try:explorer.close();report['cleanup']['explorer']='only test-created private-folder windows closed'
            except Exception as error:report['cleanup']['explorer_error']=repr(error)
            report['explorer_observations']=explorer.history
        if clipboard is not None:
            try:report['cleanup']['clipboard']=clipboard.restore()
            except Exception as error:report['cleanup']['clipboard_error']=repr(error)
        try:
            registry.restore();report['cleanup']['registry_restored_exactly']=True
            restored=effective_open_executable()
            report['cleanup']['effective_open_after_restore']=restored
            before=report['initial_effective_open']['executable']
            if before:
                assert restored['executable'] and canonical(restored['executable'])==canonical(before), 'effective original .p handler was not restored'
        except Exception as error:report['cleanup']['registry_error']=repr(error)
        if any('error' in key for key in report['cleanup']):report['status']='FAIL'
        (output/'windows-integration.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'status':report['status'],'report':str(output/'windows-integration.json'),'error':report.get('error')}))
    return 0 if report['status']=='PASS' else 1


if __name__ == '__main__':
    sys.exit(main())
