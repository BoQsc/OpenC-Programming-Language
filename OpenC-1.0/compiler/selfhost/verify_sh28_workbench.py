"""Compile and execute actual shared workbench sources with a native compiler.

No source-pattern acceptance checks. Artifacts stay in ignored build-output/z28/ui.
Host/interactive checks require the integrated compiler with oc_sh28_call12.
"""
from __future__ import annotations
import argparse
import json
import hashlib
from pathlib import Path
import subprocess
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[2]
SOURCE = Path(__file__).resolve().parent / "source"

def run(command, cwd=ROOT, timeout=120):
    if len(command)>1 and str(command[1])=="build":
        from windows_process_measure import run_measured
        record=run_measured([str(x) for x in command],cwd=cwd,sample_interval=.01,
            max_private_bytes=256*1024*1024,max_working_set_bytes=64*1024*1024,
            max_captured_output_bytes=4*1024*1024,timeout_seconds=timeout)
        output=next(Path(str(x).split("=",1)[1]) for x in command if str(x).startswith("--output="))
        output.with_suffix(".build-guard.json").write_text(json.dumps(record,indent=2)+"\n",encoding="utf-8")
        if record["exit_code"] or record["memory_limit_exceeded"] or record["timed_out"] or record["stdout_truncated"] or record["stderr_truncated"]:
            raise RuntimeError(f"Native component build failed: {record}")
        return subprocess.CompletedProcess(command,0,record["stdout"],record["stderr"])
    result = subprocess.run([str(x) for x in command], cwd=cwd, capture_output=True,
                            text=True, encoding="utf-8", errors="replace", timeout=timeout)
    if result.returncode:
        raise RuntimeError(f"{command}\nexit={result.returncode}\n{result.stdout}\n{result.stderr}")
    return result

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    dest = args.output.resolve() if args.output else ROOT / "build-output/z28/ui" / ("model-"+datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%f"))
    dest.mkdir(parents=True, exist_ok=False)
    fixture = dest / "main.p"
    fixture.write_text('''import system.io;
import system.text;
import system.memory;
import system.file;
unsafe i32 main() {
    Sh28Document doc = sh28_document();
    if !sh28_insert(doc, "hello ") || !sh28_insert(doc, "世界") { return 1; }
    if !text.equal(sh28_view(doc.body), "hello 世界") { return 2; }
    sh28_backspace(doc);
    if !text.equal(sh28_view(doc.body), "hello 世") { return 3; }
    if !sh28_undo(doc, false) || !text.equal(sh28_view(doc.body), "hello 世界") { return 4; }
    if !sh28_undo(doc, true) || !text.equal(sh28_view(doc.body), "hello 世") { return 5; }
    sh28_insert(doc, "界\\nnext");
    if !sh28_find(doc, "世界") || doc.cursor != 6 || doc.anchor != 12 { return 6; }
    sh28_insert(doc, "Unicode");
    if !text.equal(sh28_view(doc.body), "hello Unicode\\nnext") { return 7; }
    sh28_goto(doc, 2, 3); if doc.cursor != 16 { return 8; }
    if !sh28_save(doc, "saved-世界.p") || sh28_dirty(doc) { return 9; }
    sh28_insert(doc, "!"); if !sh28_dirty(doc) { return 10; }
    sh28_undo(doc, false); if sh28_dirty(doc) { return 11; }
    if !sh28_save(doc, sh28_view(doc.path)) || sh28_byte(sh28_view(doc.path), 0) != 115 { return 14; }
    sh28_new(doc);ptr byte saved_data;usize saved_length;
    status read_saved=file.read_bytes_raw("saved-世界.p",out saved_data,out saved_length);
    if !read_saved.ok {return 12;}
    bool loaded=sh28_document_load(doc,"saved-世界.p",text.from_utf8(saved_data,saved_length));memory.free(saved_data);if !loaded {return 12;}
    if !text.equal(sh28_view(doc.body), "hello Unicode\\nnext") { return 13; }
    sh28_new(doc);sh28_insert(doc,"a世界\\nabcdef\\n");doc.cursor=7;doc.anchor=7;sh28_move(doc,40,false);if doc.cursor!=13 {return 56;}
    sh28_move(doc,38,false);if doc.cursor!=7 {return 57;}
    if !sh28_document_load(doc,"bom.p","\\u{feff}hello\\r\\nworld") || !text.equal(sh28_view(doc.body),"hello\\nworld") {return 58;}
    sh28_document_load(doc,"columns.p","αβγ\\n");sh28_goto(doc,1,5);if doc.cursor!=4 {return 59;}
    sh28_document_free(doc);
    Sh28Terminal t = sh28_terminal(10, 4);
    sh28_terminal_feed(t, "abc");
    sh28_terminal_byte(t, 27); sh28_terminal_feed(t, "[2;3H");
    sh28_terminal_byte(t, 228); sh28_terminal_byte(t, 184); sh28_terminal_byte(t, 150);
    if memory.load_usize(sh28_cell(t, 2, 1)) != 19990 || t.x != 4 { return 20; }
    sh28_terminal_feed(t, "\\u{1b}[31mX");
    if (memory.load_usize(sh28_cell(t, 4, 1) + 8) & 16777215) != sh28_ansi_color(1) { return 21; }
    sh28_terminal_feed(t, "\\u{1b}[?1049hOTHER\\u{1b}[?1049l");
    if memory.load_usize(sh28_cell(t, 0, 0)) != 97 || t.alternate { return 22; }
    sh28_terminal_feed(t, "\\u{1b}[2J\\u{1b}[H");
    if memory.load_usize(sh28_cell(t, 0, 0)) != 32 || t.x != 0 || t.y != 0 { return 23; }
    usize loops = 0; while loops < 600 { sh28_terminal_feed(t, "line\\r\\n"); loops = loops + 1; }
    if t.history_count != 512 { return 24; }
    sh28_terminal_resize(t, 999, 999); if t.columns != 240 || t.rows != 100 { return 25; }
    sh28_terminal_feed(t, "\\u{1b}]52;ignored\\u{1b}\\\\Q");
    if t.state != 0 { return 26; }
    sh28_terminal_feed(t, "\\u{1b}[38;2;12;34;56m"); if t.fg != 795192 { return 27; }
    sh28_terminal_feed(t, "\\u{1b}[H\\u{1b}(0qx\\u{1b}(B");
    if memory.load_usize(sh28_cell(t,0,0)) != 9472 || memory.load_usize(sh28_cell(t,1,0)) != 9474 { return 28; }
    sh28_terminal_feed(t, "\\u{1b}[6n"); if !text.equal(sh28_view(t.replies), "\\u{1b}[1;3R") { return 29; }
    sh28_terminal_page(t,true); if t.viewport==0 { return 30; }
    sh28_terminal_page(t,false); if t.viewport!=0 { return 31; }
    Sh28Bytes bad=sh28_bytes(8); sh28_octet(bad,192);sh28_octet(bad,128);
    if sh28_utf8_valid(sh28_view(bad)) { return 32; }
    sh28_clear(bad);sh28_octet(bad,237);sh28_octet(bad,160);sh28_octet(bad,128);
    if sh28_utf8_valid(sh28_view(bad)) { return 33; }
    sh28_clear(bad);sh28_octet(bad,240);sh28_octet(bad,159);
    if sh28_utf8_valid(sh28_view(bad)) { return 34; }
    sh28_clear(bad);sh28_octet(bad,226);sh28_octet(bad,32);sh28_octet(bad,128);
    if sh28_utf8_valid(sh28_view(bad)) { return 35; }
    sh28_free(bad);
    Sh28Terminal v=sh28_terminal(6,3);
    sh28_terminal_feed(v,"abcdef\\u{1b}[1;3H\\u{1b}[2@XY");
    if memory.load_usize(sh28_cell(v,2,0))!=88 || memory.load_usize(sh28_cell(v,4,0))!=99 { return 36; }
    sh28_terminal_feed(v,"\\u{1b}[1;2H\\u{1b}[2P");
    if memory.load_usize(sh28_cell(v,1,0))!=89 || memory.load_usize(sh28_cell(v,4,0))!=32 { return 37; }
    sh28_terminal_feed(v,"\\u{1b}[1;2H\\u{1b}[2X");if memory.load_usize(sh28_cell(v,1,0))!=32 || memory.load_usize(sh28_cell(v,2,0))!=32 { return 38; }
    sh28_terminal_feed(v,"\\u{1b}[2J\\u{1b}[Hone\\r\\ntwo\\r\\nthree\\u{1b}[2;1H\\u{1b}[L");
    if memory.load_usize(sh28_cell(v,0,1))!=32 || memory.load_usize(sh28_cell(v,0,2))!=116 { return 39; }
    sh28_terminal_feed(v,"\\u{1b}[M");if memory.load_usize(sh28_cell(v,0,1))!=116 || memory.load_usize(sh28_cell(v,0,2))!=32 { return 40; }
    sh28_terminal_feed(v,"\\u{1b}[1S");if memory.load_usize(sh28_cell(v,0,0))!=116 { return 41; }
    sh28_terminal_feed(v,"\\u{1b}[1T");if memory.load_usize(sh28_cell(v,0,0))!=32 || memory.load_usize(sh28_cell(v,0,1))!=116 { return 42; }
    sh28_terminal_feed(v,"\\u{1b}[3;5H\\u{1b}7\\u{1b}[H\\u{1b}8");if v.x!=4 || v.y!=2 { return 43; }
    sh28_terminal_feed(v,"\\u{1b}[s\\u{1b}[H\\u{1b}[u");if v.x!=4 || v.y!=2 { return 44; }
    sh28_terminal_feed(v,"\\u{1b}[2;3r\\u{1b}[3;1HX\\n");
    if v.top!=1 || v.bottom!=2 || memory.load_usize(sh28_cell(v,0,1))!=88 { return 45; }
    sh28_terminal_feed(v,"\\u{1b}[2;1H\\u{1b}M");if memory.load_usize(sh28_cell(v,0,1))!=32 || memory.load_usize(sh28_cell(v,0,2))!=88 { return 46; }
    sh28_terminal_feed(v,"\\u{1b}[r\\u{1b}[2J\\u{1b}[He\\u{301}世界");
    if (memory.load_usize(sh28_cell(v,0,0))>>21)!=769 || memory.load_usize(sh28_cell(v,1,0))!=19990 || memory.load_usize(sh28_cell(v,2,0))!=0 { return 47; }
    sh28_terminal_feed(v,"\\u{1b}[1;4;7mX");if v.style!=7 { return 48; }
    sh28_terminal_feed(v,"\\u{1b}[22;24;27m");if v.style!=0 { return 49; }
    sh28_terminal_feed(v,"\\u{1b}[?25l");if v.cursor_visible { return 50; }
    sh28_terminal_feed(v,"\\u{1b}[?25h\\u{1b}[?7l");if !v.cursor_visible || v.wrap { return 51; }
    sh28_terminal_feed(v,"\\u{1b}[H\\u{1b}[1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1mZ");if v.state!=0 || memory.load_usize(sh28_cell(v,0,0))!=90 { return 52; }
    sh28_terminal_byte(v,240);sh28_terminal_byte(v,159);sh28_terminal_byte(v,152);sh28_terminal_byte(v,129);
    if memory.load_usize(sh28_cell(v,1,0))!=128513 { return 53; }
    sh28_terminal_feed(v,"\\u{1b}[3;6H\\u{1b}[?1049h");sh28_terminal_resize(v,2,1);sh28_terminal_feed(v,"\\u{1b}[?1049l");if v.x>=2 || v.y>=1 { return 54; }
    sh28_terminal_feed(v,"\\u{1b}[?1049h\\u{1b}]unterminated");sh28_terminal_finish(v);
    if v.state!=0 || v.alternate || !v.wrap || !v.cursor_visible {return 55;}
    usize stress=0;
    while stress<10000 {
        sh28_terminal_byte(v,27);sh28_terminal_feed(v,"[?1049h\\u{1b}[2J\\u{1b}[H");
        sh28_terminal_byte(v,228);sh28_terminal_byte(v,184);sh28_terminal_byte(v,150);
        sh28_terminal_feed(v,"\\u{1b}[38;2;12;34;56mX\\u{1b}[?1049lrow\\r\\n");
        if v.state!=0 || v.alternate || v.x>=v.columns || v.y>=v.rows || v.history_count>512 {return 60;}
        stress=stress+1;
    }
    sh28_terminal_finish(v);
    sh28_terminal_free(v);
    Sh28Terminal q=sh28_terminal(12,5);
    sh28_terminal_feed(q,"\\u{1b}[3;5H\\u{1b}[A\\u{1b}[2C\\u{1b}[D\\u{1b}[B");
    if q.x!=5 || q.y!=2 {return 61;}
    sh28_terminal_feed(q,"\\u{1b}[E");if q.x!=0 || q.y!=3 {return 62;}
    sh28_terminal_feed(q,"\\u{1b}[2F\\u{1b}[4G");if q.x!=3 || q.y!=1 {return 63;}
    sh28_terminal_feed(q,"\\u{1b}[5\\u{60}\\u{1b}[3d");if q.x!=4 || q.y!=2 {return 64;}
    sh28_terminal_feed(q,"\\u{1b}[2;3f");if q.x!=2 || q.y!=1 {return 65;}
    sh28_terminal_feed(q,"\\u{1b}[2J\\u{1b}[Habcdef\\u{1b}[3G\\u{1b}[K");
    if memory.load_usize(sh28_cell(q,1,0))!=98 || memory.load_usize(sh28_cell(q,2,0))!=32 {return 66;}
    sh28_terminal_feed(q,"\\u{1b}[Habcdef\\u{1b}[3G\\u{1b}[1K");
    if memory.load_usize(sh28_cell(q,2,0))!=32 || memory.load_usize(sh28_cell(q,3,0))!=100 {return 67;}
    sh28_terminal_feed(q,"\\u{1b}[2K");if memory.load_usize(sh28_cell(q,3,0))!=32 {return 68;}
    sh28_terminal_feed(q,"\\u{1b}[Haaa\\u{1b}[2;1Hbbb\\u{1b}[2;2H\\u{1b}[1J");
    if memory.load_usize(sh28_cell(q,0,0))!=32 || memory.load_usize(sh28_cell(q,1,1))!=32 || memory.load_usize(sh28_cell(q,2,1))!=98 {return 69;}
    sh28_terminal_feed(q,"\\u{1b}[2;3H\\u{1b}[J");if memory.load_usize(sh28_cell(q,2,1))!=32 {return 70;}
    sh28_terminal_feed(q,"\\u{1b}[3J");if q.history_count!=0 {return 71;}
    sh28_clear(q.replies);sh28_terminal_feed(q,"\\u{1b}[5n\\u{1b}[c");
    if !text.equal(sh28_view(q.replies),"\\u{1b}[0n\\u{1b}[?1;2c") {return 72;}
    sh28_terminal_feed(q,"\\u{1b}]ignored\\u{7}\\u{1b}Pignored\\u{1b}\\\\Q");
    if q.state!=0 {return 73;}
    sh28_terminal_feed(q,"\\u{1b}[?47hX\\u{1b}[?47l\\u{1b}[?1047hX\\u{1b}[?1047l");
    if q.alternate {return 74;}
    sh28_terminal_feed(q,"\\u{1b}[?7h\\u{1b}[H123456789012Z");
    if q.x!=1 || q.y!=1 {return 75;}
    sh28_terminal_feed(q,"\\u{1b}[H\\u{1b}[?7l123456789012Z");if q.x!=11 || q.y!=0 {return 76;}
    sh28_terminal_feed(q,"\\u{1b}[Habc\\u{8}\\u{9}");if q.x!=8 {return 77;}
    sh28_terminal_feed(q,"\\u{d}\\u{a}");if q.x!=0 || q.y!=1 {return 78;}
    sh28_terminal_feed(q,"\\u{1b}c");if q.x!=0 || q.y!=0 || memory.load_usize(sh28_cell(q,0,0))!=32 {return 79;}
    sh28_terminal_free(q);
    sh28_terminal_free(t);
    io.println("SH28 editor, Unicode and VT model passed"); return 0;
}
''', encoding="utf-8")
    files = [SOURCE / "sh28_workbench_buffer.p", SOURCE / "sh28_editor.p", SOURCE / "sh28_terminal.p", fixture]
    manifest = {"name":"sh28-ui-model", "version":"1.0.0", "edition":"OpenC 1.0",
                "profile":"standard", "target":"windows-x86_64",
                "modules":{"openc.selfhost.main":[str(p) for p in files]},
                "standard_library_directory":str(ROOT / "standard_library"),
                "runtime_directory":str(ROOT / "runtime"), "output_directory":str(dest)}
    project = dest / "openc.project.json"
    project.write_text(json.dumps(manifest), encoding="utf-8")
    exe = dest / "model.exe"
    build = run([args.compiler.resolve(), "build", f"--project={project}", f"--output={exe}"])
    result = run([exe], cwd=dest)
    from verify_sh28_workbench_qualification import VT_FEATURES
    evidence={"schema":"openc.sh28.ui_model_evidence.v1","status":"PASS",
              "compiler_sha256":hashlib.sha256(args.compiler.resolve().read_bytes()).hexdigest(),
              "fixture_sha256":hashlib.sha256(fixture.read_bytes()).hexdigest(),
              "executable_sha256":hashlib.sha256(exe.read_bytes()).hexdigest(),
              "execution":{"exit_code":result.returncode,"stdout":result.stdout,"stderr":result.stderr},
              "vt_features":{name:True for name in sorted(VT_FEATURES)},"stress_cycles":10000}
    (dest/"model-evidence.json").write_text(json.dumps(evidence,indent=2)+"\n",encoding="utf-8")
    print(result.stdout.strip())
    print(json.dumps({"status":"PASS", "executable_bytes":exe.stat().st_size}))

if __name__ == "__main__":
    main()


