"""Generate GUI lessons from one public-API host and a small lesson catalog."""
import argparse
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
BASE = "docs/sh29_examples/gui-foundations"


def encoded(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def generate(root):
    root = Path(root)
    catalog = json.loads((root / BASE / "catalog.json").read_text(encoding="utf-8"))
    if catalog["schema"] != "openc.gui_foundations.v1":
        raise ValueError("Unknown GUI foundation catalog")
    host = (root / BASE / "host.p.in").read_text(encoding="utf-8")
    if host.count("@CONFIG@") != 1:
        raise ValueError("Expected exactly one host configuration marker")
    outputs = {}
    manifest_path = "docs/sh29_examples/manifest.json"
    manifest = json.loads((root / manifest_path).read_text(encoding="utf-8"))
    manifest["examples"] = [row for row in manifest["examples"] if not row["id"].startswith("gui-")]
    seen = set()
    for row in catalog["examples"]:
        identifier = row["id"]
        if not re.fullmatch(r"gui-[a-z-]+", identifier) or identifier in seen:
            raise ValueError("Invalid/duplicate GUI lesson ID")
        seen.add(identifier)
        if not all(type(row[field]) is int for field in ("mode", "rows", "cycles")):
            raise ValueError("GUI lesson bounds must be integers")
        if not 0 <= row["mode"] <= 5 or not 1 <= row["rows"] <= 8192 or not 0 <= row["cycles"] <= 128:
            raise ValueError("GUI lesson bounds exceeded")
        configuration = "\n".join([
            "text sample_id() { return " + json.dumps(identifier) + "; }",
            "text sample_title() { return " + json.dumps(row["title"], ensure_ascii=False) + "; }",
            "usize sample_mode() { return " + str(row["mode"]) + "; }",
            "usize sample_rows() { return " + str(row["rows"]) + "; }",
            "usize sample_cycles() { return " + str(row["cycles"]) + "; }",
        ])
        folder = "docs/sh29_examples/" + identifier
        source = host.replace("@CONFIG@", configuration).encode("utf-8")
        outputs[folder + "/task.p"] = source
        readme = f"""# {row['title']}

{row['focus']}

## Run

Open `example.{identifier}` in Reference, choose **Open example**, then **Run (F5)**.
The separate, fixed-size window stays open until you close it. Type in the editor;
F6 changes its layout. F5 acknowledges changes, or queues events in the event lesson.
Opening the source does not run it. The window does not request foreground activation.

```powershell
openc script task.p
openc script task.p -- --hidden
```

The explicit hidden mode creates real native controls, checks {row['rows']} text rows,
processes 32 ordered application events in batches of at most eight, and normally
destroys its windows. Success prints `{identifier} result=0`. A nonzero printed
result is a failed lesson even if the script command itself exits zero.
Do not treat terminating the process as successful cleanup.

## Scope and authority

This is a Windows x64 **script-evaluator scalar FFI** lesson using system window
classes. It does not depend on compiler-private callback hooks. It is not a native
linker, arbitrary callback, resizable-editor framework, Night-mode, or flash-free
transition qualification. Those remain separate engineering gates.
No timer, Sleep polling, automatic close, registry change, or file save is used.
One bounded UTF-16 allocation is published once. Application code does not read or
copy the entire document per keystroke; native EDIT manages its own text storage.
The native EDIT control manages editing and scrolling. Fonts/colors are Windows defaults.

The canonical host is `docs/sh29_examples/gui-foundations/host.p.in`; the lesson
configuration is `catalog.json` beside it. `scripts/generate_gui_foundations.py`
generates this self-contained source and README. Edit the canonical inputs, not
generated copies. Generation is not execution evidence. The verifier records the
exact compiler/source hashes, behavior, CPU time, memory and USER/GDI counts.
Physical-frame evidence is explicitly not supplied by private-desktop tests.

Source SHA-256: `{hashlib.sha256(source).hexdigest()}`.
Shared host SHA-256: `{hashlib.sha256(host.encode()).hexdigest()}`.
The repository also keeps `provenance.json`; export needs only this README and `task.p`.
"""
        outputs[folder + "/README.md"] = readme.encode("utf-8")
        outputs[folder + "/provenance.json"] = encoded({
            "schema": "openc.gui_foundation_source.v1", "id": identifier,
            "host_sha256": hashlib.sha256(host.encode()).hexdigest(),
            "configuration": row, "source_sha256": hashlib.sha256(source).hexdigest(),
            "execution_verified": False,
        })
        stdout = identifier + " result=0\n"
        manifest["examples"].append({
            "id": identifier, "title": row["title"], "source": "task.p", "mode": "script",
            "subsystem": "window", "directory": identifier, "entry_relative_path": "task.p",
            "project": None, "target": "windows-x86_64", "run_timeout_seconds": 30,
            "args": ["--hidden"], "expected_stdout": stdout, "expected_stderr": "", "expected_exit": 0,
            "cases": [{"id": "hidden-contract", "args": ["--hidden"], "expected_stdout": stdout,
                       "expected_stderr": "", "expected_exit": 0}],
            "resource_files": ["task.p", "README.md"],
        })
    outputs[manifest_path] = encoded(manifest)
    return outputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    arguments = parser.parse_args()
    outputs = generate(ROOT)
    stale = []
    for name, raw in outputs.items():
        path = ROOT / name
        if arguments.check:
            if not path.is_file() or path.read_bytes() != raw:
                stale.append(name)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(raw)
    if stale:
        raise ValueError("Stale GUI foundation outputs: " + ", ".join(stale))
    print(json.dumps({"status": "PASS", "mode": "check" if arguments.check else "generate",
                      "lessons": sum(name.endswith("/task.p") for name in outputs)}))


if __name__ == "__main__":
    main()
