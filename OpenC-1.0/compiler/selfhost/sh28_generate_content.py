#!/usr/bin/env python3
"""Build the allowlisted SH-28 bundle without reading private/build artifacts.

Codec lzss-128-v1: 0..127 => token+1 literal bytes; 128..255 =>
(token&127)+3 bytes copied from a following little-endian u16 distance.
Greedy longest match of at least four bytes; most recent match wins ties;
at most 256 candidates. Three-byte references can split literal runs without
saving payload bytes, so the encoder leaves those bytes in the literal run.
No timestamps, absolute paths, platform compression libraries or random seeds.
"""
from __future__ import annotations

import argparse
from collections import defaultdict, deque
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
SELFHOST = Path(__file__).resolve().parent
MAX_RESOURCE = 262144
MAX_DECODED = 2097152
MAX_PACKED = 655360
MAX_RESOURCES = 192
HOSTED = ("file", "io", "memory", "path", "process", "text", "script", "data", "document", "binary", "numeric", "utility", "http", "net", "task")
HOSTED_SOURCES = {name: (name + ".p",) for name in HOSTED}
HOSTED_SOURCES["http"] = ("http.p", "server.p")
HOSTED_SOURCES["document"] = ("document.p", "watch.p", "json.p")
WINDOWS = ("foundation", "window")
FILE_INPUTS = tuple(
    f"standard_library/system.{name}/source/{source}" for name in HOSTED for source in HOSTED_SOURCES[name]
) + tuple(
    f"standard_library/windows.{name}/source/{name}.p" for name in WINDOWS
) + (
    "standard/core/metadata/OpenC_Core_Rule_Index.json",
    "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json",
    "conformance/fixtures/NATIVE_PLAN.tsv",
)

HELP = """OpenC offline compiler and workbench help

Start a workbench
  openc                              graphical workbench on desktop launch
  openc tui                          explicit terminal workbench
  openc gui                          native graphical workbench
  openc --open FILE.p                 open a file as an editor tab
  openc FILE.p                        open a .p file without executing it
  openc repl                         persistent plain prompt

Starting without arguments from an existing terminal opens the terminal
workbench. A desktop launch opens the graphical editor without a console.
No-argument redirected input/output prints plain CLI help. Use repl for a
line-oriented session through pipes. Both workbenches provide source editing,
file browsing, diagnostics, build/run, evaluation and a program terminal.
The interactive program terminal uses Windows ConPTY (Windows 10 1809+ or 11).

Windows integration
  Show in Explorer selects the current file in its containing folder.
  For untitled code, this first saves a unique recovery .p file, without a dialog.
  Copy Path copies the full disk location. The visible location opens Explorer.
  Graphical shortcuts: Ctrl+Shift+E shows Explorer; Ctrl+Shift+C copies the path.
  Opening another .p file adds a tab to the existing matching editor.
  openc gui --new-window FILE.p explicitly starts a separate editor.
  Opening source never runs it automatically; click Run when ready.
  openc associate                    register OpenC for .p files for this user
  openc associate --default          register and open Windows Default Apps
  Design v1 provides an icon toolbar, syntax colors, line numbers, a project
  tree, closable tabs, inline Find, settings and draggable/keyboard splitters.
  Output keeps build/run logs; REPL keeps evaluation input/results; Program
  accepts interactive child input. F2 selects Program or returns to the editor.
  The graphical editor provides direct per-user registration controls.
  Enable .p opening registers directly and verifies the active handler without
  opening Settings. Use associate --default only to open Windows Settings.
  The button reads Windows' state and changes to Disable .p opening when active.
  Disable restores the recorded previous ordinary default, or releases only
  OpenC's default if none was recorded, plus its own automatic candidate entries.
  Registration adds Open with OpenC without replacing an existing chosen app.
  Explicit Enable sets the ordinary per-user .p default directly; a protected
  Windows UserChoice can still take precedence and is reported accurately.
  Keep openc.exe at the registered location; register again after moving it.

Evaluate or execute
  openc eval "1 + 2"
  openc script task.p -- arg1 arg2
  openc build hello.p --output=hello.exe
  openc run hello.p -- arg1 arg2
  openc build --script task.p --output=task.exe
  openc run --script task.p -- arg1 arg2

eval prints the expression's value. Scripts accept imports, declarations and
ordered top-level statements. The scripting prelude provides print, println,
input, read, write, append, open and download; text(...) explicitly constructs
text from ordered primitive parts without separators. Ordinary source-file
build/run expects a main entry; --script compiles ordered top-level statements.
Generated native programs run without openc.exe.
File builds also accept --timings=FILE.json and --no-cache; omitting --output
uses the source path with an .exe extension. Script/program arguments follow --.

Create editable starter files
  openc new hello --template=console
  openc new hello-window --template=window
  openc new task --template=script

The default template is console. The destination must not already exist.
Each starter contains main.p and openc.project.json. The window starter opens
a native message box. The script starter also contains task.p for script mode;
its main.p provides the corresponding native project entry.

Project commands
  openc build --project=hello/openc.project.json --output=hello.exe
  openc run --project=hello/openc.project.json -- arg1 arg2
  openc check --project=hello/openc.project.json
  openc fmt --check --project=hello/openc.project.json
  openc fmt --write --project=hello/openc.project.json
  openc info --project=hello/openc.project.json
  openc test --project=hello/openc.project.json --no-run
  openc lsp --stdio
  openc explain RULE-ID
  openc version
  openc target
  openc help

Persistent REPL
  Enter an expression, declaration or statement; incomplete cells continue at
  the ...> prompt. Successful cells retain bindings, definitions and values.
  Previous successful cells do not execute again when a new cell is submitted.
  Parse/type/ownership failures execute nothing and commit no new bindings.
  A runtime fault requires :reset; reset clears bindings and releases resources.

  :help                  list session commands
  :type EXPRESSION        inspect the type without executing the expression
  :vars                  show retained variables and values
  :reset                 start a fresh session
  :load FILE             read and evaluate a script in this session
  :save FILE             export normalized declarations and statements
  :export FILE           alias for :save
  :quit                  close the plain REPL

Workbench keys (terminal and graphical hosts)
  F1                     workbench help
  F2                     switch editor/program-terminal focus
  F3 or Ctrl+F           search source
  F4                     navigate the next diagnostic location
  F5                     save automatically and run the current source
  F6                     evaluate the editor contents in the session
  F7                     save and build the current source
  F8                     cancel the active build/program/evaluation
  Ctrl+N / Ctrl+O        new document / open source
  Ctrl+S                 save editor source
  Ctrl+Z / Ctrl+Y        undo / redo
  Ctrl+P / Ctrl+R        command entry / REPL entry
  Ctrl+Q                 close the workbench
  Shift+PageUp/PageDown  scroll program-terminal history

Run accepts statements such as io.println("Hello") without an import, main
function or final semicolon. Each Run starts fresh. Complete programs with
main and selected projects keep native build/run behavior. Untitled source
gets a unique .p recovery file in LOCALAPPDATA/OpenC/Scratch (or the system
temporary folder if LOCALAPPDATA is unavailable); Run never asks for a name.
Recovery files remain after close. Save As (Ctrl+Shift+S in the graphical
host) keeps a named copy. Quick scripts are limited to 64 KiB; complete native
programs retain the editor's 1 MiB source limit.

The terminal host prompts for open/save/search/REPL/command input; Escape
cancels a prompt. The graphical host has native source/terminal controls,
toolbar actions, command entry, file dialogs, mouse selection and clipboard.
Editor-source saving with Ctrl+S is separate from session export with :save.

Workbench command entry
  :open PATH             open source
  :write PATH            save editor source at PATH
  :find TEXT             search editor source
  :browse DIRECTORY      list a directory
  :newproject PATH       create and open a console starter project
  :build / :run          build / build and run the editor source
  :cancel                cancel owned work; cancelled evaluation loses bindings
  :eof                   close the running program's input
  :help                  show workbench keys and commands
  :reset                 reset the evaluation session
  :save PATH             export normalized evaluation-session source
  :export PATH           alias for :save

Other session commands and cells entered here go to the shared evaluator.
After evaluation-worker exit/cancellation, the next evaluation starts fresh;
editor source and history remain visible. Old cells are not replayed silently.

Offline content and module paths
Built-in library paths start with @openc/ and are read from this executable.
Explicit project module definitions take precedence. Ordinary source paths use
the filesystem; they never fall back to embedded files when missing. @openc/
paths use only the read-only embedded bundle and never consult a companion
directory. Project formatting changes editable files and skips embedded modules.
Rule explanations use the embedded canonical rule index and compatibility data.
No install directory, extraction, network access, compiler DLL, SDK or hidden
toolchain is required to read built-in content or build a starter.
"""

CONSOLE = '''import system.io;

i32 main() {
    io.println("Hello from OpenC!");
    return 0;
}
'''
SCRIPT = '''import system.io;

// This explicit entry also builds as a standalone native console program.
i32 main() {
    io.println("OpenC script starter");
    return 0;
}
'''
SCRIPT_TASK = '''import system.io;

io.println("OpenC script starter");
'''
WINDOW = '''import windows.window;

i32 main() {
    i32 selection;
    status shown = window.message_box(
        window.Window{ value = 0 }, "Hello from OpenC!", "OpenC", 0,
        out selection
    );
    if !shown.ok { return 1; }
    return 0;
}
'''


def project_template(kind: str) -> str:
    modules = {"starter.main": ["main.p"]}
    modules.update({f"system.{name}": [f"@openc/standard_library/system.{name}/source/{source}" for source in HOSTED_SOURCES[name]] for name in HOSTED})
    if kind == "window":
        modules.update({
            f"windows.{name}": [
                f"@openc/standard_library/windows.{name}/source/{name}.p"
            ] for name in WINDOWS
        })
    return json.dumps({
        "name": "openc-starter", "version": "0.1.0", "edition": "OpenC 1.0",
        "profile": "standard", "target": "windows-x86_64", "modules": modules,
        "output_directory": "build",
    }, ensure_ascii=True, indent=2) + "\n"


def normalize(raw: bytes) -> bytes:
    value = raw.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
    if "\0" in value:
        raise ValueError("NUL in text resource")
    return value.encode("utf-8")


def resources(root: Path = ROOT) -> dict[str, tuple[bytes, str]]:
    result = {}
    for relative in FILE_INPUTS:
        candidate = root / relative
        # A symlink must not turn a public allowlist entry into a private file.
        if candidate.resolve() != root.resolve().joinpath(relative):
            raise ValueError(f"symlink input forbidden: {relative}")
        result["@openc/" + relative] = (normalize(candidate.read_bytes()), relative)
    result["@openc/help/workbench.txt"] = (HELP.encode(), "generator:HELP")
    for kind, source in (("console", CONSOLE), ("script", SCRIPT), ("window", WINDOW)):
        result[f"@openc/templates/{kind}/main.p"] = (source.encode(), f"generator:{kind}")
        result[f"@openc/templates/{kind}/openc.project.json"] = (
            project_template(kind).encode(), f"generator:project:{kind}")
    result["@openc/templates/script/task.p"] = (SCRIPT_TASK.encode(), "generator:script-task")
    # Both repository and single-binary presentations derive from the same
    # authored reference sources. No companion files or private build outputs.
    sys.path.insert(0, str(root / "scripts"))
    from generate_sh29_reference import embedded_resources
    for logical, value in embedded_resources(root).items():
        if logical in result: raise ValueError("duplicate SH-29 resource: " + logical)
        result[logical] = value
    return dict(sorted(result.items()))


def compress(raw: bytes) -> bytes:
    positions: dict[bytes, deque[int]] = defaultdict(lambda: deque(maxlen=256))
    packed = bytearray()
    literals = bytearray()

    def flush() -> None:
        if literals:
            packed.append(len(literals) - 1)
            packed.extend(literals)
            literals.clear()

    at = 0
    while at < len(raw):
        key = raw[at:at + 3]
        best, distance = 0, 0
        if len(key) == 3:
            for previous in reversed(positions[key]):
                delta = at - previous
                if delta > 65535:
                    break
                length = 3
                while length < 130 and at + length < len(raw) and raw[previous + length] == raw[at + length]:
                    length += 1
                if length > best:
                    best, distance = length, delta
                    if best == 130:
                        break
        used = best if best >= 4 else 1
        if best >= 4:
            flush()
            packed.extend((128 + best - 3, distance & 255, distance >> 8))
        else:
            literals.append(raw[at])
            if len(literals) == 128:
                flush()
        for index in range(at, at + used):
            if index + 3 <= len(raw):
                positions[raw[index:index + 3]].append(index)
        at += used
    flush()
    return bytes(packed)


def decompress(packed: bytes, expected: int) -> bytes:
    if not 0 <= expected <= MAX_RESOURCE or len(packed) > MAX_PACKED:
        raise ValueError("resource limit")
    raw = bytearray()
    at = 0
    while at < len(packed):
        token = packed[at]
        at += 1
        count = token + 1 if token < 128 else token - 128 + 3
        if count > expected - len(raw):
            raise ValueError("output overflow")
        if token < 128:
            if count > len(packed) - at:
                raise ValueError("truncated literal")
            raw.extend(packed[at:at + count])
            at += count
        else:
            if len(packed) - at < 2:
                raise ValueError("truncated distance")
            delta = packed[at] | packed[at + 1] << 8
            at += 2
            if delta == 0 or delta > len(raw):
                raise ValueError("invalid distance")
            for _ in range(count):
                raw.append(raw[-delta])
    if len(raw) != expected:
        raise ValueError("wrong decoded length")
    return bytes(raw)


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def generate(root: Path = ROOT) -> dict[str, bytes]:
    entries = []
    blobs = []
    for logical, (raw, origin) in resources(root).items():
        if len(raw) > MAX_RESOURCE:
            raise ValueError(f"resource too large: {logical}")
        packed = compress(raw)
        if decompress(packed, len(raw)) != raw:
            raise ValueError("codec round trip")
        entries.append({"id": len(entries), "path": logical, "origin": origin,
                        "decoded_bytes": len(raw), "packed_bytes": len(packed),
                        "sha256": sha(raw), "packed_sha256": sha(packed)})
        blobs.append(packed)
    if len(entries) > MAX_RESOURCES or sum(e["decoded_bytes"] for e in entries) > MAX_DECODED:
        raise ValueError(f"bundle decoded limit: resources={len(entries)}/{MAX_RESOURCES}, decoded={sum(e['decoded_bytes'] for e in entries)}/{MAX_DECODED}, packed={sum(map(len, blobs))}/{MAX_PACKED}")
    total_packed = sum(map(len, blobs))
    if total_packed > MAX_PACKED:
        raise ValueError(f"bundle packed limit: {total_packed}/{MAX_PACKED}")
    identity = sha(json.dumps(entries, sort_keys=True, separators=(",", ":")).encode())
    manifest = {"schema": "openc.sh28.content.v1", "codec": "lzss-128-v1",
                "bundle_sha256": identity, "normalization": "UTF-8 without BOM; LF",
                "limits": {"resources": MAX_RESOURCES, "resource_decoded_bytes": MAX_RESOURCE,
                           "bundle_decoded_bytes": MAX_DECODED, "bundle_packed_bytes": MAX_PACKED},
                "totals": {"resources": len(entries), "decoded_bytes": sum(e["decoded_bytes"] for e in entries),
                           "packed_bytes": total_packed, "hex_literal_bytes": total_packed * 2},
                "resources": entries}
    outputs = {"sh28_content_manifest.json": (json.dumps(manifest, indent=2) + "\n").encode()}
    header = "// Generated by sh28_generate_content.py; DO NOT EDIT.\n"
    index = [header, "import system.text;\n\n",
             f"usize sh28_content_count() {{ return {len(entries)}; }}\n",
             f"usize sh28_content_total_decoded_bytes() {{ return {manifest['totals']['decoded_bytes']}; }}\n",
             f'text sh28_content_bundle_hash() {{ return "{identity}"; }}\n']
    fields = (("path", "text", '""'), ("decoded_bytes", "usize", "0"),
              ("sha256", "text", '""'), ("packed_bytes", "usize", "0"))
    for field, type_name, fallback in fields:
        index.append(f"{type_name} sh28_content_{field}(usize id) {{\n")
        for entry in entries:
            value = json.dumps(entry[field])
            index.append(f"    if id == {entry['id']} {{ return {value}; }}\n")
        index.append(f"    return {fallback};\n}}\n\n")
    index.append("text sh28_content_packed(usize id) {\n")
    for entry in entries:
        index.append(f"    if id == {entry['id']} {{ return sh28_content_blob_{entry['id']}(); }}\n")
    index.append('    return "";\n}\n\n')
    index.append("text sh28_content_module_path(text module) {\n")
    for prefix, modules in (("system", HOSTED), ("windows", WINDOWS)):
        for name in modules:
            index.append(f'    if module == "{prefix}.{name}" {{ return "@openc/standard_library/{prefix}.{name}/source/{name}.p"; }}\n')
    index.append('    return "";\n}\n')
    all_modules = tuple("system." + name for name in HOSTED) + tuple("windows." + name for name in WINDOWS)
    index.append(f"usize sh28_content_module_count() {{ return {len(all_modules)}; }}\n")
    index.append("text sh28_content_module_name(usize index) {\n")
    for position, name in enumerate(all_modules):
        index.append(f'    if index == {position} {{ return "{name}"; }}\n')
    index.append('    return "";\n}\n')
    index.append("usize sh28_content_module_source_count(text module) {\n")
    for name in HOSTED:
        index.append(f'    if module == "system.{name}" {{ return {len(HOSTED_SOURCES[name])}; }}\n')
    for name in WINDOWS:
        index.append(f'    if module == "windows.{name}" {{ return 1; }}\n')
    index.append('    return 0;\n}\n')
    index.append("text sh28_content_module_source_path(text module, usize index) {\n")
    index.append('    if index == 0 { return sh28_content_module_path(module); }\n')
    for name in HOSTED:
        for position, source in enumerate(HOSTED_SOURCES[name][1:], 1):
            index.append(f'    if module == "system.{name}" && index == {position} {{ return "@openc/standard_library/system.{name}/source/{source}"; }}\n')
    index.append('    return "";\n}\n')
    outputs["source/sh28_content_index.p"] = "".join(index).encode()
    # One resource per file keeps parser/cache units bounded and avoids raw duplication.
    for entry, packed in zip(entries, blobs):
        outputs[f"source/sh28_content_data_{entry['id']:02d}.p"] = (
            header + f"text sh28_content_blob_{entry['id']}() {{\n    return \"" + packed.hex() + '\";\n}\n'
        ).encode()
    return outputs


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="compare generated files without writing")
    parser.add_argument("--output", type=Path, default=SELFHOST)
    args = parser.parse_args()
    outputs = generate()
    stale = []
    for relative, raw in outputs.items():
        target = args.output / relative
        if args.check:
            if not target.is_file() or target.read_bytes() != raw:
                stale.append(relative)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
    expected_data = {Path(key).name for key in outputs if key.startswith("source/sh28_content_data_")}
    extras = sorted(p.name for p in (args.output / "source").glob("sh28_content_data_*.p") if p.name not in expected_data)
    if stale or extras:
        parser.exit(1, "stale SH-28 content: " + ", ".join(stale + extras) + "\n")
    print(json.dumps(json.loads(outputs["sh28_content_manifest.json"])["totals"], sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
