"""Failure-only Shell launch evidence; never a qualification or native baseline.

The caller retains its failed Reveal verdict and owns GUI/stream/Explorer
cleanup. Importing this module neither loads the verifier nor opens windows.
"""
from __future__ import annotations

import ctypes as C
from ctypes import wintypes as W
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import uuid


def _error(stage, error):
    return {'stage': stage, 'error': repr(error),
            'winerror': getattr(error, 'winerror', None)}


def _process_context(pid):
    """Query a PID with new limited-query/token handles, closing only those.

    Never borrow or close a Popen, Gui, Desktop or pseudo process handle.
    Individual query failures leave the other fields available as evidence.
    """
    result = {'pid': int(pid), 'process_access': 'PROCESS_QUERY_LIMITED_INFORMATION',
              'token_access': 'TOKEN_QUERY', 'errors': []}
    process, token = None, W.HANDLE()
    try:
        kernel = C.WinDLL('kernel32', use_last_error=True)
        security = C.WinDLL('advapi32', use_last_error=True)
        for library, name, arguments, restype in (
            (kernel, 'OpenProcess', [W.DWORD, W.BOOL, W.DWORD], W.HANDLE),
            (kernel, 'CloseHandle', [W.HANDLE], W.BOOL),
            (kernel, 'ProcessIdToSessionId', [W.DWORD, C.POINTER(W.DWORD)], W.BOOL),
            (kernel, 'QueryFullProcessImageNameW',
             [W.HANDLE, W.DWORD, W.LPWSTR, C.POINTER(W.DWORD)], W.BOOL),
            (security, 'OpenProcessToken',
             [W.HANDLE, W.DWORD, C.POINTER(W.HANDLE)], W.BOOL),
            (security, 'GetTokenInformation',
             [W.HANDLE, C.c_int, C.c_void_p, W.DWORD, C.POINTER(W.DWORD)], W.BOOL),
            (security, 'IsValidSid', [C.c_void_p], W.BOOL),
            (security, 'GetSidSubAuthorityCount', [C.c_void_p], C.POINTER(W.BYTE)),
            (security, 'GetSidSubAuthority',
             [C.c_void_p, W.DWORD], C.POINTER(W.DWORD)),
        ):
            function = getattr(library, name)
            function.argtypes, function.restype = arguments, restype

        def check(value):
            if not value:
                raise C.WinError(C.get_last_error())
            return value

        def query(stage, operation):
            try:
                operation()
            except Exception as error:
                result['errors'].append(_error(stage, error))

        def session():
            value = W.DWORD()
            check(kernel.ProcessIdToSessionId(pid, C.byref(value)))
            result['session_id'] = value.value

        query('ProcessIdToSessionId', session)
        # PID zero has special meaning to OpenProcess; don't query it on a
        # failed HWND lookup and accidentally describe a different process.
        if not 0 < int(pid) <= 0xffffffff:
            raise ValueError('invalid process PID')
        process = check(kernel.OpenProcess(0x1000, False, pid))

        def image():
            value, length = C.create_unicode_buffer(32768), W.DWORD(32768)
            check(kernel.QueryFullProcessImageNameW(process, 0, value, C.byref(length)))
            result['executable'] = value.value

        query('QueryFullProcessImageNameW', image)
        check(security.OpenProcessToken(process, 0x0008, C.byref(token)))

        def token_dword(kind):
            value, used = W.DWORD(), W.DWORD()
            check(security.GetTokenInformation(token, kind, C.byref(value),
                                               C.sizeof(value), C.byref(used)))
            return value.value

        def elevation():
            result['elevated'] = bool(token_dword(20))  # TokenElevation

        def elevation_type():
            value = token_dword(18)  # TokenElevationType
            result['elevation_type'] = value
            result['elevation_type_name'] = {1: 'Default', 2: 'Full', 3: 'Limited'}.get(value, 'Unknown')

        def integrity():
            class Label(C.Structure):
                _fields_ = [('sid', C.c_void_p), ('attributes', W.DWORD)]

            used = W.DWORD()
            C.set_last_error(0)
            ok = security.GetTokenInformation(token, 25, None, 0, C.byref(used))
            if not ok and C.get_last_error() != 122:  # ERROR_INSUFFICIENT_BUFFER
                raise C.WinError(C.get_last_error())
            if not C.sizeof(Label) <= used.value <= 65536:
                raise ValueError('unexpected TokenIntegrityLevel size: ' + str(used.value))
            buffer = C.create_string_buffer(used.value)
            check(security.GetTokenInformation(token, 25, buffer, len(buffer), C.byref(used)))
            label = C.cast(buffer, C.POINTER(Label)).contents
            check(security.IsValidSid(label.sid))
            count = security.GetSidSubAuthorityCount(label.sid)
            if not count or not count[0]:
                raise ValueError('integrity SID has no subauthorities')
            rid = security.GetSidSubAuthority(label.sid, count[0] - 1)
            check(rid)
            result['integrity_rid'] = rid[0]
            result['integrity_rid_hex'] = f'0x{rid[0]:08x}'
            result['integrity_name'] = {
                0: 'Untrusted', 0x1000: 'Low', 0x2000: 'Medium',
                0x2100: 'MediumPlus', 0x3000: 'High', 0x4000: 'System',
                0x5000: 'ProtectedProcess',
            }.get(rid[0], 'Unknown')

        query('TokenElevation', elevation)
        query('TokenElevationType', elevation_type)
        query('TokenIntegrityLevel', integrity)
        query('TokenSessionId', lambda: result.update(token_session_id=token_dword(12)))
    except Exception as error:
        result['errors'].append(_error('process_context', error))
    finally:
        # Both handles were opened here. In particular do not close gui.handle.
        for name, handle in (('token', token.value), ('process', process)):
            if handle:
                try:
                    if not kernel.CloseHandle(handle):
                        raise C.WinError(C.get_last_error())
                except Exception as error:
                    result['errors'].append(_error('CloseHandle:' + name, error))
    return result


class _PendingGui:
    """Parent cleanup coverage even if the verifier Gui constructor fails."""
    def __init__(self, process, record):
        self.process, self.record, self.pid = process, record, process.pid

    def close(self):
        if self.process.poll() is None:
            self.record['forced_owned_termination'] = True
            self.process.terminate()
        self.record['exit_code'] = self.process.wait(timeout=3)


def run_shell_diagnostics(executable, explorer, desktop, output, guis, streams,
                          path, failed_gui):
    """Compare a fresh direct-open candidate after a failed associated Reveal.

    All input is through verifier-owned controls, with SW_SHOWNOACTIVATE (4)
    at launch. No foreground/cursor, registry, clipboard or native Reveal calls.
    Selection is an observation only: the returned verdict always stays FAIL.
    Explorer's existing per-call timeout also applies to the five-second poll.
    """
    evidence = {'schema': 'openc.sh29.shell_diagnostics.v1', 'status': 'FAIL',
                'qualification_complete': False, 'diagnostic_only': True,
                'original_reveal_failed': True, 'errors': [],
                'failed_path': str(path), 'candidate': str(executable),
                'python': {}, 'failed_gui': {}, 'explorer': {},
                'probe': {'record': {}, 'selection_observed': False}}
    gui, report_path = None, None
    started = time.monotonic()

    def capture(stage, operation):
        try:
            return operation()
        except Exception as error:
            evidence['errors'].append(_error(stage, error))
            return None

    def gui_snapshot(target, destination, key):
        value = capture(key, target.snapshot)
        if value is not None:
            destination[key] = value

    def explorer_context(key):
        context = {'owned_hwnds': sorted(int(h) for h in explorer.owned),
                   'windows': []}
        evidence['explorer'][key] = context
        rows = capture('explorer_snapshot:' + key, lambda: explorer.call('snapshot'))
        context['owned_hwnds'] = sorted(int(h) for h in explorer.owned)
        if rows is not None:
            # Only include test-owned Explorer windows, never unrelated folders.
            context['windows'] = [dict(row) for row in rows if row['hwnd'] in explorer.owned]
        processes = {}
        for row in context['windows']:
            pid = capture('explorer_hwnd_pid', lambda: desktop.pid(row['hwnd']))
            row['pid'] = pid
            if pid is not None:
                if pid not in processes:
                    processes[pid] = _process_context(pid)
                row['process_context'] = processes[pid]

    def persist():
        if report_path is not None:
            report_path.write_text(json.dumps(evidence, ensure_ascii=True, indent=2) + '\n',
                                   encoding='utf-8')

    try:
        evidence['python'] = _process_context(os.getpid())
        evidence['failed_gui']['process_context'] = _process_context(failed_gui.pid)
        gui_snapshot(failed_gui, evidence['failed_gui'], 'snapshot')
        capture('explorer_before', lambda: explorer_context('before'))

        unique = uuid.uuid4().hex
        report_path = Path(output) / ('shell-diagnostics-' + unique + '.json')
        evidence['report_path'] = str(report_path)
        capture('save_initial_evidence', persist)

        # Repeat on the same loaded process before creating another GUI or
        # invoking the native baseline. This isolates initial Explorer view
        # readiness from executable, launch route and token differences.
        retry = {'qualification_complete': False, 'selected': None}
        evidence['same_gui_retry'] = retry
        failed_gui.click(111)
        retry_started = time.monotonic()
        retry_deadline = retry_started + 5.0
        while time.monotonic() < retry_deadline:
            retry['selected'] = explorer.selected(path)
            if retry['selected']:
                break
            time.sleep(.05)
        retry['selection_observed'] = bool(retry['selected'])
        retry['elapsed_seconds'] = time.monotonic() - retry_started
        gui_snapshot(failed_gui, retry, 'snapshot')

        # Reuse the loaded verifier when it is running as __main__. Otherwise
        # import locally: importing this sidecar during verifier startup is safe.
        verifier = sys.modules.get(type(failed_gui).__module__)
        if (verifier is not None and
                Path(getattr(verifier, '__file__', '')).name == 'verify_sh28_windows_integration.py' and
                getattr(verifier, 'Gui', None) is type(failed_gui)):
            Gui = verifier.Gui
        else:
            from verify_sh28_windows_integration import Gui

        original = Path(path).resolve(strict=True)
        probe_path = original.with_name(unique + '-popen ' + original.name)
        source = 'io.println("PROBE-NOT-RUN")'
        probe = evidence['probe']
        probe.update(path=str(probe_path), source=source, source_utf8_exact=False,
                     selection_poll_seconds=5.0)
        # Exclusive creation and a fresh path prevent inherited selection from
        # looking like successful selection by this new candidate process.
        with probe_path.open('xb') as fixture:
            fixture.write(source.encode('utf-8'))
        probe['source_utf8_exact'] = probe_path.read_bytes() == source.encode('utf-8')

        handles = []
        for suffix in ('stdout', 'stderr'):
            log = Path(output) / ('shell-probe-' + unique + '.' + suffix + '.bin')
            stream = log.open('xb')
            streams.append(stream)
            handles.append(stream)
            probe[suffix + '_path'] = str(log)
        startup = subprocess.STARTUPINFO()
        startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 4
        command = [str(executable), '--open', str(probe_path)]
        record = probe['record']
        record.update(route='Popen direct open after failed associated Reveal',
                      command=command, opened_path=str(probe_path), show_window=4)
        # Inherit the verifier's environment, matching the failed associated
        # launch; the probe edits only its explicitly named private document.
        process = subprocess.Popen(command, cwd=original.parent, startupinfo=startup,
                                   stdout=handles[0], stderr=handles[1])
        record['pid'] = process.pid
        pending = _PendingGui(process, record)
        guis.append(pending)
        gui = Gui(desktop, executable, record, process=process)
        guis[guis.index(pending)] = gui
        probe['process_context'] = _process_context(process.pid)
        gui.ready(source)
        gui_snapshot(gui, probe, 'ready_snapshot')
        probe['source_not_executed_before_reveal'] = 'PROBE-NOT-RUN' not in gui.text(gui.controls[201])
        probe['prepared_explorer_hwnd'] = explorer.prepare(probe_path.parent)
        capture('explorer_prepared', lambda: explorer_context('prepared'))
        gui.click(111)
        probe['reveal_clicked'] = True
        # A missing acknowledgement must not suppress a selection observation.
        ack_started = time.monotonic()
        capture('reveal_acknowledgement', lambda: gui.wait(
            lambda: gui.text(gui.controls[204]) == 'Showing file in Explorer',
            'diagnostic direct-open Reveal acknowledgement'))
        probe['acknowledgement_wait_seconds'] = time.monotonic() - ack_started
        probe['acknowledged'] = gui.text(gui.controls[204]) == 'Showing file in Explorer'
        poll_started = time.monotonic()
        deadline = poll_started + 5.0
        selected = None
        while time.monotonic() < deadline:
            selected = explorer.selected(probe_path)
            probe['selection_poll_count'] = probe.get('selection_poll_count', 0) + 1
            if selected:
                break
            time.sleep(min(.05, max(0, deadline - time.monotonic())))
        probe['selection_elapsed_seconds'] = time.monotonic() - poll_started
        probe['selected'] = selected
        probe['selection_observed'] = bool(selected)
        probe['observation'] = 'SELECTED' if selected else 'NOT_SELECTED'
        probe['source_file_unchanged'] = probe_path.read_bytes() == source.encode('utf-8')
    except Exception as error:
        evidence['errors'].append(_error('shell_diagnostics', error))
    finally:
        if gui is not None:
            gui_snapshot(gui, evidence['probe'], 'final_snapshot')
            snapshot = evidence['probe'].get('final_snapshot')
            if snapshot is not None:
                evidence['probe']['source_not_executed_after_reveal'] = 'PROBE-NOT-RUN' not in snapshot['output']
        capture('explorer_after', lambda: explorer_context('after'))
        evidence['elapsed_seconds'] = time.monotonic() - started
        capture('save_final_evidence', persist)
    return evidence
