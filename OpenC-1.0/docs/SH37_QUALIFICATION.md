# SH-37 — everyday CLI programs and scripting

This is the completion contract for `1.4.0-dev.SH37`. Only a complete PASS from
`verify_sh37_final.py` qualifies the exact source fingerprint and executable
SHA-256 recorded by that run. Component passes and historical reports do not.
No stable release or GUI qualification is claimed here.

SH-37 covers Windows x86-64 Hosted language, compiler and libraries. GUI
rendering and editor changes are excluded. Existing GUI defects remain separate.

## Work order

1. Reproduce and correct pinned-bootstrap linking without bypassing the pinned
   seed, memory guards, or native fixed-point requirement.
2. Make source-local imports, visibility, short type names, aggregate
   constructors and ambiguity checks agree across compiler execution paths.
3. Give ordinary source failures actionable locations and explanations while
   preserving structured diagnostic identities.
4. Provide supported public APIs for bounded input, numeric conversion, text
   processing, directory operations and structured child execution. Share source
   implementations where possible; private compiler intrinsics are not a public
   library contract.
5. Implement three independently useful programs using only public APIs:
   a streaming text filter, recursive folder search/report, and supervised task
   runner. Include Unicode, EOF, invalid input, missing paths, failed children,
   quoting and timeout cases.
6. Generate reference resources from the same API and example inputs and verify
   native/script agreement within the explicitly supported execution subset.
7. Freeze source, build one candidate, and qualify that exact binary before
   committing and pushing. Component passes cannot complete SH-37.

## Completion gates

- All language positive and negative regression cases pass in check/build and
  applicable script paths, including missing imports and colliding type names.
- All three programs pass success and failure scenarios on the candidate.
- Public library contracts state ownership, encoding, errors, limits and modes.
- Core conformance, project/CLI/LSP regressions and native rebuild closure pass.
- Pinned bootstrap and existing compiler resource guards pass unchanged.
- Generated documentation and packaged sources are fresh and reproducible.
- The single executable is at most 12 MiB; evidence records its exact SHA-256,
  source fingerprint and build identity. No rebuilding after qualification.

General callbacks, concurrency, new targets, networking frameworks and a package
registry are not part of this milestone. They require separate design and
qualification rather than incidental additions here.

## Authoritative inputs and coverage

- `programs/SH37_TEXT_FILTER`: streaming byte preservation and optional ASCII
  uppercase; empty, Unicode, chunk-boundary and usage cases.
- `programs/SH37_FOLDER_SEARCH`: real recursive UTF-8 search; Unicode paths,
  absent matches, missing directories, invalid encoding and usage failures.
- `programs/SH37_TASK_RUNNER`: structured argv/cwd, quoting/empty arguments,
  separate streams, child exit, launch failure, timeout and output limits.
- `verify_sh37_language.py`: public check/build, execution and module-order
  reversal; missing imports, private access, collisions, constructors and
  success/failure output-publication regressions.
- `verify_sh37_libraries.py`: native/CLI-script exact-value tests, shared with
  generated Core differential cases. Public contracts derive from the same
  declarations and authored `docs/sh37/library_contracts.json`; signature drift,
  missing contracts and stale generated resources are errors.

The six Hosted modules expose 75 function declarations (including overloads),
three resource types, one metadata struct and eleven fields. Float formatting
is display-oriented, not shortest-round-trip serialization; float parsing is
not introduced. Filesystem directory APIs reject empty/NUL/wildcard paths,
including verbatim prefixes containing `?`; they do not offer security-grade
path canonicalization. Process argv quoting follows Windows CRT conventions,
not every application's private command language.

## Compiler matrix

The runner retains the non-GUI compiler gates from `verify_sh28_final.py`:
278 native fixtures, all Core differential/rule/diagnostic coverage, 144
evaluator checks, complete Hosted public/API bridge parity, public Windows
module graphs, worker/resource/cleanup/slice/ref/aggregate regressions, CLI,
project, LSP, native ABI/PE/COFF/COM/WinRT audits, object caches, source inventory
and reproducible packages. Every required gate must pass on the supplied EXE.

The existing production corpus is also checked with 31 alternating paired
samples against the exact SH-27 release binary: each workload must preserve
correctness/resource guards and have median compile time at most 1.05 times
baseline. This is native compiler retention, not a fresh C/D comparator claim.
The historical SH-28 cross-language comparison and workbench/terminal-layout
product suites are explicitly outside this compiler/library milestone; this
runner cannot certify SH-28 GUI completion or stable release publication.
Copy-alone CLI/content tests retain their functional assertions without requiring
administrator-only Firewall rule installation. Privileged network-denial and
exact-rule cleanup qualification remain external release gates, not an implied
SH-37 pass. The report explicitly records `network_isolation_qualified: false`.

Strict qualification requires the tracked seed through the unchanged pinned
bridge, then one explicitly non-product compiler-core stage. Only its generated
resource blobs/index are replaced with a consistent empty bundle in an evidence
snapshot; authored compiler code is unchanged and every transformation/hash is
recorded. This avoids asking the older backend to emit the complete newer bundle
before compact emission is available. The compiler-core EXE is never a product,
acceptance-program oracle or release asset.

That stage builds the complete unchanged product sources/resources through
20 current-source native generations. Generations 2–20 must be byte-identical.
Current-source builds retain 256 MiB private/64 MiB working-set limits and the
12 MiB complete-file limit. Only the original legacy seed has its existing,
documented bootstrap exception; no new exception is introduced.

Large projects stream per-source parse scratch while preserving the frontend
cache index, and bound physical validation concurrency independently of logical
source partitions. The PE linker releases consumed object storage before
assembling the final image. Persistent evaluation validates immutable embedded
Hosted modules once per session, but always validates user sources and any
module overrides. Long-session and cache-corruption tests retain their existing
resource limits. Bulky differential observations are exact, hash-checked files,
not duplicate decoded/base64 copies retained in the verifier's memory.
The cache accepts up to 8 MiB of project source with its existing 128 KiB unit,
512-source and serialized-record bounds. Generated resource units are split to
fit those bounds; no artwork or GUI behavior is changed. These input bounds do
not replace or increase the measured 256 MiB/64 MiB compiler memory limits.
Manifest-bearing executables can reuse native objects: each build still links
the current subsystem and manifest, rather than replaying a cached executable.
Cache tests change and restore manifest bytes and compare against fresh output.
Cache publication overlaps linking. For bundles over 4 MiB, bulk section
assembly waits for the encoded-cache owner to be released; smaller bounded
streams retain full overlap. A manual-reset Windows event signals
that release without timer polling or spinning, and is closed after all jobs
join. Event/setup failure takes serial publication before linking. Native parallel output is sized
after workers join instead of reserving an unused whole-project parent arena.
Ordinary calls without a recognized runtime span bypass the runtime dispatcher;
external declarations are still resolved before that fast rejection.
Evaluation performs semantic collection once for the complete module graph,
not first for a throwaway root-only graph. The preliminary syntax/AST-limit
check releases its scratch before module discovery. Symbol/detail arenas allow
one record per AST node plus slack: the resolver's two collection passes visit
disjoint declaration kinds. Derived types retain their separate larger bound.
Native current-directory, executable-directory and executable-path queries
release temporary UTF-16 buffers before returning UTF-8 snapshots. A shared
regression repeats all three queries 512 times, with an explicit 64 MiB runtime
memory guard in the library gate and the existing ten-second Core deadline.
The persistent-session gate still requires all 1,100 cells under its unchanged
128 MiB aggregate Job limit.

## Reproduce

Run the push/manual `.github/workflows/openc-sh37.yml` workflow, or locally:

```text
python scripts/refresh_reference.py --check
python compiler/selfhost/verify_sh37_final.py --freeze-source --output build-output/z28/sh37/freeze
python compiler/selfhost/sh28_sh27_baseline.py --method download --output build-output/z28/sh37/baseline
python compiler/selfhost/bootstrap_sh28.py --generations 20 --output build-output/z28/sh37/bootstrap
python compiler/selfhost/verify_sh37_final.py --compiler build-output/z28/sh37/bootstrap/candidate/stage20/openc.exe --bootstrap-report build-output/z28/sh37/bootstrap/bootstrap-result.json --source-freeze build-output/z28/sh37/freeze/source-freeze.json --baseline build-output/z28/sh37/baseline/openc.exe --output build-output/z28/sh37/matrix
```

Use fresh evidence directories. `qualification.json` retains the full gate list,
commands, failures, guard measurements, report hashes, source fingerprint and
EXE hash. A missing/failed gate, stale source or different binary is a failure.
Commit and push only the source bytes that produced the passing record; do not
rebuild or quietly substitute a newer executable after qualification.
