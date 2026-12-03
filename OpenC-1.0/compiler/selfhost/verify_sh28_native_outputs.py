"""Exercise native ABI output destinations through public library wrappers."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
PUBLIC = {
    "file_handle": b"4\n",
    "file_text": "payload 🙂\n".encode(),
    "file_bytes": b"3:66\n",
    "memory_bytes": b"0\n",
    "path_public": b"true\n",
    "text_utf8": b"2:5:128578:false\n",
    "text_bytes": b"true:-1\n",
    "text_slice_concat": b"b!\n",
    "process_run": b"7:child\n",
    "process_locations": b"true:true:true\n",
}
EXTRA = {
    "renamed-abi-direct": ('import system.io; external(c,"oc_text_scalar_at") status arbitrary_name(text v,usize i,out u32 s); i32 main(){u32 s;status q=arbitrary_name("A🙂",1,out s);if !q.ok{return 1;}io.print(s);return 0;}', b"128578"),
    "renamed-abi-forward": ('import system.io; external(c,"oc_text_scalar_at") status arbitrary_name(text v,usize i,out u32 s); status wrap(text v,usize i,out u32 s){return arbitrary_name(v,i,out s);} i32 main(){u32 s;status q=wrap("A🙂",1,out s);if !q.ok{return 1;}io.print(s);return 0;}', b"128578"),
    "ordinary-out-pointer": ('import system.io;import system.memory; external(c,"oc_file_read_bytes_raw") unsafe status read(text p,out ptr byte d,out usize n); unsafe i32 main(){ptr byte p;usize n;status s=read("missing-file-6a127.bin",out p,out n);io.print(s.code);return 0;}', b"-9"),
    "concat-embedded-nul": ('import system.io;import system.text; unsafe i32 main(){text s=text.concat("A\\0","🙂");io.print(text.byte_length(s));io.print(":");io.print(cast(u8,text.byte_at_unchecked(s,1)));return 0;}', b"6:0"),
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    identity = hashlib.sha256(compiler.read_bytes()).hexdigest()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    for name in list(PUBLIC) + list(EXTRA):
        folder = output / name
        folder.mkdir()
        if name in PUBLIC:
            source = (ROOT / f"tests/sh28_core_differential/{name}.p").read_bytes()
            expected = PUBLIC[name]
        else:
            program, expected = EXTRA[name]
            source = program.encode("utf-8")
        (folder / "main.p").write_bytes(source)
        modules = {"app": ["main.p"]}
        # Explicit public source modules prove their wrappers/exports execute;
        # leaving them implicit exercises only compiler builtin shortcuts.
        for module in ("file", "io", "memory", "path", "process", "text"):
            modules["system." + module] = [f"@openc/standard_library/system.{module}/source/{module}.p"]
        project = folder / "openc.project.json"
        project.write_text(json.dumps({"edition": "OpenC 1.0", "profile": "standard", "target": "windows-x86_64", "modules": modules}), encoding="utf-8")
        executable = folder / "program.exe"
        built = subprocess.run([str(compiler), "build", f"--project={project}", f"--output={executable}", "--no-cache"], capture_output=True, timeout=30)
        row = {"case": name, "source_sha256": hashlib.sha256(source).hexdigest(), "build_exit": built.returncode, "build_stdout": built.stdout.decode("utf-8", "replace"), "build_stderr": built.stderr.decode("utf-8", "replace"), "passed": False}
        if built.returncode == 0:
            ran = subprocess.run([str(executable)], cwd=folder, capture_output=True, timeout=10)
            row.update(exit=ran.returncode, stdout=ran.stdout.decode("utf-8", "replace"), stderr=ran.stderr.decode("utf-8", "replace"))
            row["passed"] = ran.returncode == 0 and ran.stdout.replace(b"\r\n", b"\n") == expected and not ran.stderr
        rows.append(row)
        print("PASS" if row["passed"] else "FAIL", name, flush=True)
    unchanged = hashlib.sha256(compiler.read_bytes()).hexdigest() == identity
    passed = unchanged and all(row["passed"] for row in rows)
    report = {"schema": "openc.sh28.native_outputs.v1", "status": "PASS" if passed else "FAIL", "compiler": str(compiler), "compiler_sha256": identity, "compiler_unchanged": unchanged, "cases": rows}
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
