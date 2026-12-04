# A two-module UTF-8 report tool

Build from this directory, then run with a dedicated output path:

```powershell
openc build --project=openc.project.json --output=report.exe
./report.exe input.txt report.txt
Get-Content -Encoding utf8 report.txt
./report.exe missing.txt unused.txt
$LASTEXITCODE
```

The successful run prints `Report written`, `lines=3`, `scalars=9`, `bytes=16`
on separate lines. `report.txt` contains `OpenC UTF-8 report`, LF, then the input
unchanged. The included fixture ends with LF. Files are read and written as
UTF-8; the program reports a read failure for an unavailable or undecodable
input. Missing input exits 3 before creating output. Missing output directory
exits 5; this tool does not create parent directories.

`main.p` handles arguments and effects. `summary.p` exports `Counts` and
`analyze` from logical module `lesson.summary`; callers use `summary.analyze`.
The project manifest maps that logical module to the source file. Native
single-file compilation of `main.p` cannot replace that mapping.

An empty file has zero lines. An unterminated nonempty last line counts as one
line. Each LF starts the next line, so CRLF does not count twice; scalar and
byte totals include both CR and LF. There is no Unicode normalization or
locale-dependent word splitting.

The program rejects *identically spelled* input/output arguments (exit 6). It
does not identify aliases, hard links or differently spelled paths to the same
file. Choose a new output file. Writing replaces that file and is not an
atomic transactional save; cleanup closes handles but cannot undo a write.
Usage errors exit 2, analysis failures exit 4. Every case is in the manifest.
