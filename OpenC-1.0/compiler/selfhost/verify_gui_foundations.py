"""Verify public script GUI lessons without switching the active desktop."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from windows_process_measure import _process_memory

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "docs/sh29_examples/gui-foundations/catalog.json"


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def percentile(values, ratio):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int((len(ordered) - 1) * ratio + .5))]


def cpu_seconds(owner):
    owner.kernel.GetProcessTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
    times = [wintypes.FILETIME() for _ in range(4)]
    assert owner.kernel.GetProcessTimes(owner.handle, *(ctypes.byref(value) for value in times))
    return sum((value.dwHighDateTime << 32) + value.dwLowDateTime for value in times[2:]) / 10000000


def handles(native, owner):
    native.user.GetGuiResources.argtypes = [wintypes.HANDLE, wintypes.DWORD]
    native.user.GetGuiResources.restype = wintypes.DWORD
    return {"gdi": native.user.GetGuiResources(owner.handle, 0), "user": native.user.GetGuiResources(owner.handle, 1)}


def settled_handles(native,owner,window):
    native.user.RedrawWindow.argtypes=[wintypes.HWND,ctypes.c_void_p,wintypes.HRGN,wintypes.UINT]
    native.user.RedrawWindow.restype=wintypes.BOOL
    native.message(window,0)
    assert native.user.RedrawWindow(window,None,None,384)
    native.message(window,0)
    return handles(native,owner)


def rectangle(native, window):
    value = wintypes.RECT()
    assert native.user.GetWindowRect(window, ctypes.byref(value))
    return [value.left, value.top, value.right, value.bottom]


def wait_until(predicate, description, timeout=5):
    deadline = time.perf_counter() + timeout
    while time.perf_counter() < deadline:
        value = predicate()
        if value:
            return value
        time.sleep(.001)
    raise AssertionError("Timed out: " + description)


def reference_workflows(desktop, executable, output, lessons):
    output.mkdir()
    completed = []
    with desktop.process([executable, "docs", "--gui"], output,
            isolated_environment(output / "state"), output / "owner") as owner:
        native = desktop.windows(owner)
        reader = native.wait(lambda: next(iter(native.find(True)), None), "F1 reference")["hwnd"]
        page = native.control(reader, 200)
        search = native.control(reader, 202)
        related = native.control(reader, 201)
        native.wait(lambda: "OpenC developer reference" in native.text(page), "Full reference opens first")
        links = native.list_items(related)
        destination = next(index for index, value in enumerate(links) if value.endswith("[gui-foundations]"))
        native.message(related, 390, destination)
        native.wait(lambda: "GUI foundations: small contracts before a framework" in native.text(page),
                    "Full reference link to GUI foundations")
        editor_window = None
        for lesson in lessons:
            identifier = lesson["id"]
            native.set_text(search, "gui-foundations")
            native.action(reader, 105)
            native.wait(lambda: "GUI foundations: small contracts before a framework" in native.text(page),
                        "foundation guide")
            links = native.list_items(related)
            destination = next(index for index, value in enumerate(links) if value.endswith("[example." + identifier + "]"))
            native.message(related, 390, destination)
            native.wait(lambda: identifier + " result=0" in native.text(page), "foundation reference page")
            native.action(reader, 107)
            editor_window = native.wait(lambda: next(iter(native.find(False)), None), "Open example editor")["hwnd"]
            editor = native.control(editor_window, 200)
            expected = (ROOT / "docs/sh29_examples" / identifier / "task.p").read_text(encoding="utf-8")
            native.wait(lambda: native.text(editor) == expected, "exact editable foundation source")
            native.action(editor_window, 107)
            sample = native.wait(lambda: next((row["hwnd"] for row in native.windows()
                if row["title"] == lesson["title"] and native.user.IsWindowVisible(row["hwnd"])), None),
                "Run opens the lesson window", timeout=20)
            native.post(sample, 16)
            native.wait(lambda: native.text(native.control(editor_window, 204)) == "Run finished successfully"
                        and identifier + " result=0" in native.text(native.control(editor_window, 201)),
                        "normal lesson closure and successful Console result", timeout=20)
            completed.append(identifier)
        if editor_window:
            native.post(editor_window, 16)
            native.wait(lambda: not native.user.IsWindow(editor_window), "example editor closed")
        native.post(reader, 16)
        assert owner.wait(10) == 0
    return completed


def verify(executable, output, embedded=False):
    output.mkdir(parents=True, exist_ok=False)
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    paths = [CATALOG, CATALOG.with_name("host.p.in"), Path(__file__), ROOT / "scripts/generate_gui_foundations.py"]
    paths.extend(ROOT / name for name in ("docs/GUI_FOUNDATIONS.md", "docs/sh29_examples/manifest.json",
        "docs/reference/sh29/resources/topics/gui-foundations.txt"))
    paths.extend(Path(__file__).with_name(name) for name in (
        "gui_test_desktop.py", "verify_sh29_gui.py", "verify_sh29_reference.py", "windows_process_measure.py"))
    for row in catalog["examples"]:
        paths.extend((ROOT / "docs/sh29_examples" / row["id"]).glob("*"))
    frozen = {path.relative_to(ROOT).as_posix(): sha(path) for path in paths if path.is_file()}
    report = {"status": "FAIL", "sha256": sha(executable), "bytes": executable.stat().st_size,
              "private_desktop": True, "desktop_switched": False, "physical_frames_verified": False,
              "native_linker_verified": False, "source_sha256": frozen, "cases": [],
              "embedded_exports_verified": False,
              "budgets": {"compiler_bytes": 12 * 1048576, "idle_cpu_seconds_per_second": .03,
                          "input_p95_ms": 50, "input_max_ms": 150, "layout_max_ms": 150,
                          "private_bytes": 128 * 1048576, "working_set_bytes": 128 * 1048576,
                          "user_objects": 32, "gdi_objects": 32, "layout_object_growth": 2}}
    try:
        assert report["bytes"] <= report["budgets"]["compiler_bytes"]
        with GuiDesktop() as desktop:
            if embedded:
                reference = output / "reference"
                reference.mkdir()
                with desktop.process([executable, "docs", "gui-foundations"], reference,
                        isolated_environment(reference / "state"), reference / "owner") as owner:
                    assert owner.wait(15) == 0
                    assert (reference / "owner/stderr.bin").read_bytes() == b""
                    assert (reference / "owner/stdout.bin").read_bytes() == (
                        ROOT / "docs/reference/sh29/resources/topics/gui-foundations.txt").read_bytes(), "Embedded reference topic is stale"
            for lesson in catalog["examples"]:
                identifier = lesson["id"]
                source = ROOT / "docs/sh29_examples" / identifier / "task.p"
                directory = output / identifier
                directory.mkdir()
                environment = isolated_environment(directory / "state")
                if embedded:
                    exported = directory / "exported"
                    with desktop.process([executable, "docs", "--export-example", identifier, exported], directory,
                            environment, directory / "export-owner") as owner:
                        assert owner.wait(15) == 0
                        assert (directory / "export-owner/stderr.bin").read_bytes() == b""
                    assert {path.name for path in exported.iterdir()} == {"task.p", "README.md"}
                    for name in ("task.p", "README.md"):
                        assert (exported / name).read_bytes() == (source.parent / name).read_bytes(), "Embedded lesson is stale"
                    source = exported / "task.p"
                case = {"id": identifier, "status": "FAIL"}
                report["cases"].append(case)
                for hidden in (True, False):
                    evidence = directory / ("hidden" if hidden else "interactive")
                    command = [executable, "script", source]
                    if hidden:
                        command.extend(["--", "--hidden"])
                    with desktop.process(command, directory, environment, evidence) as owner:
                        if hidden:
                            assert owner.wait(30) == 0
                        else:
                            native = desktop.windows(owner)
                            window = native.wait(lambda: next((row["hwnd"] for row in native.windows()
                                if row["title"] == lesson["title"] and native.user.IsWindowVisible(row["hwnd"])), None),
                                "visible lesson on private desktop", timeout=20)
                            editor = native.control(window, 200)
                            notice = native.control(window, 201)
                            expected = "OpenC row\n" * lesson["rows"]
                            native.wait(lambda: native.text(editor) == expected, "published exact initial text")
                            if lesson["mode"] == 2:
                                native.wait(lambda: native.text(notice).startswith("Ordered batch complete A"), "32 startup events")
                            native.user.GetUpdateRect.argtypes = [wintypes.HWND, ctypes.c_void_p, wintypes.BOOL]
                            time.sleep(.25)
                            started = time.perf_counter()
                            before_cpu = cpu_seconds(owner)
                            time.sleep(1)
                            elapsed = time.perf_counter() - started
                            case["idle_cpu_seconds_per_second"] = (cpu_seconds(owner) - before_cpu) / elapsed
                            assert case["idle_cpu_seconds_per_second"] <= report["budgets"]["idle_cpu_seconds_per_second"], case
                            case["handles_initial"] = handles(native, owner)
                            native.message(editor, 177, 0, 0)
                            original_units = native.message(editor, 14)
                            warmup="quick_input_identifier_0123456789"
                            for character in warmup:native.post(editor,258,ord(character))
                            wait_until(lambda: native.message(editor, 14) == original_units + len(warmup), "representative input warmup")
                            for attempt in range(2):
                                previous = rectangle(native, editor)
                                native.post(editor, 256, 117)
                                wait_until(lambda: rectangle(native, editor) != previous
                                           and not native.user.GetUpdateRect(editor, None, False), "layout warmup", timeout=.15)
                            if lesson["rows"] > 100:
                                native.message(editor, 182, 0, 40)
                                native.message(editor, 182, 0, -40)
                            for character in warmup:native.post(editor,258,8)
                            wait_until(lambda:native.message(editor,14)==original_units and not native.user.GetUpdateRect(editor,None,False),"input warmup cleanup")
                            assert native.text(editor)==expected
                            case["resource_measurement"] = "steady-state after representative input and narrow/wide layout exercise horizontal and vertical scrollbar caches"
                            baseline_handles = settled_handles(native, owner, window)
                            case["handles_before"] = baseline_handles
                            assert 0 < baseline_handles["user"] <= report["budgets"]["user_objects"], baseline_handles
                            assert baseline_handles["gdi"] <= report["budgets"]["gdi_objects"], baseline_handles
                            native.message(editor, 177, 0, 0)
                            original_units = native.message(editor, 14)
                            latencies = []
                            payload = "quick_input_identifier_0123456789"
                            for index, character in enumerate(payload):
                                began = time.perf_counter()
                                native.post(editor, 258, ord(character))
                                wait_until(lambda: native.message(editor, 14) == original_units + index + 1
                                           and not native.user.GetUpdateRect(editor, None, False), "input and native paint", timeout=1)
                                latencies.append((time.perf_counter() - began) * 1000)
                            assert native.text(editor) == payload + expected, "Input order/content changed"
                            case["input_ms"] = {"p95": percentile(latencies, .95), "max": max(latencies), "values": latencies}
                            assert case["input_ms"]["p95"] <= 50 and case["input_ms"]["max"] <= 150, case
                            if lesson["mode"] == 3:
                                wait_until(lambda: native.text(notice).startswith("Modified"), "dirty-state publication", timeout=.15)
                                native.post(editor, 256, 116)
                                wait_until(lambda: native.text(notice).startswith("Clean"), "explicit acknowledge", timeout=.15)
                            elif lesson["mode"] == 2:
                                native.post(editor, 256, 116)
                                native.post(editor, 256, 116)
                                wait_until(lambda: native.text(notice).startswith("Ordered batch complete B"),
                                           "next ordered event batch and duplicate-request coalescing", timeout=.15)
                                assert owner.poll() is None, "Repeated F5 broke sequence/backpressure"
                            layout_times = []
                            for attempt in range(24):
                                previous = rectangle(native, editor)
                                began = time.perf_counter()
                                native.post(editor, 256, 117)
                                wait_until(lambda: rectangle(native, editor) != previous
                                           and not native.user.GetUpdateRect(editor, None, False), "layout and paint", timeout=.15)
                                layout_times.append((time.perf_counter() - began) * 1000)
                            case["layout_ms"] = {"max": max(layout_times), "values": layout_times}
                            assert max(layout_times) <= report["budgets"]["layout_max_ms"]
                            if lesson["rows"] > 100:
                                native.post(editor, 182, 0, 40)
                                wait_until(lambda: native.message(editor, 206) > 0, "native large-text scrolling", timeout=.15)
                            final_handles = settled_handles(native, owner, window)
                            case["handles_after"] = final_handles
                            assert all(final_handles[key] <= baseline_handles[key] + 2 for key in baseline_handles), final_handles
                            memory = _process_memory(owner.handle)
                            case.update(handles_before=baseline_handles, handles_after=final_handles,
                                private_bytes=memory.PrivateUsage, peak_working_set_bytes=memory.PeakWorkingSetSize)
                            assert memory.PrivateUsage <= report["budgets"]["private_bytes"]
                            assert memory.PeakWorkingSetSize <= report["budgets"]["working_set_bytes"]
                            native.post(window, 16)
                            assert owner.wait(10) == 0, "Normal Close failed"
                        assert (evidence / "stdout.bin").read_bytes() == (identifier + " result=0\n").encode()
                        assert (evidence / "stderr.bin").read_bytes() == b""
                if lesson["mode"] == 2:
                    evidence = directory / "rejected-sequence"
                    with desktop.process([executable, "script", source], directory, environment, evidence) as owner:
                        native = desktop.windows(owner)
                        window = native.wait(lambda: next((row["hwnd"] for row in native.windows()
                            if row["title"] == lesson["title"] and native.user.IsWindowVisible(row["hwnd"])), None),
                            "sequence rejection test")
                        native.wait(lambda: native.text(native.control(window, 201)).startswith("Ordered batch complete A"),
                                    "sequence rejection readiness")
                        native.post(window, 32769, 9999)
                        assert owner.wait(10) == 0
                        assert (evidence / "stdout.bin").read_bytes() == (identifier + " result=17\n").encode()
                        assert (evidence / "stderr.bin").read_bytes() == b""
                        case["invalid_sequence_rejected_with_normal_cleanup"] = True
                case["status"] = "PASS"
            if embedded:
                report["reference_open_run_close"] = reference_workflows(desktop, executable,
                    output / "reference-workflows", catalog["examples"])
        assert sha(executable) == report["sha256"], "Compiler changed during verification"
        assert all(sha(ROOT / name) == digest for name, digest in frozen.items()), "Lesson inputs changed during verification"
        report["embedded_exports_verified"] = embedded
        report["status"] = "PASS"
    finally:
        (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--embedded", action="store_true", help="Require exact embedded F1 topic and exports; run the exported lessons")
    arguments = parser.parse_args()
    print(json.dumps(verify(arguments.executable.resolve(strict=True), arguments.output.resolve(), arguments.embedded), indent=2))


if __name__ == "__main__":
    main()
