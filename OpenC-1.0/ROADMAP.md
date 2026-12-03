# OpenC roadmap

The Windows x86-64 Hosted `1.0.1` release is finalized, owner-authorized, and
published. Its native compiler, deterministic VSIX, clean-profile editor run,
conformance, throughput, memory, independence, relocated-release, tag, and
16-asset remote-integrity gates pass. SH-27 is complete: two independent
production and cache/package certificates, representative/four-project
coverage and owner-authorized publication pass. The 1.0.0 tag and all 15
assets remain immutable. External-review intake continues without claiming
reviews not received. Linux,
freestanding, Native, and standalone Native-provider verification remain
optional future target work.

## Critical-path priority

SH-28 is the selected next milestone: **single-binary OpenC workbench**.
Its complete executable must compile and create programs, execute scripts,
evaluate code and retain REPL sessions, with both a terminal text interface
and a native graphical window. The owner selected a 10 MiB executable target
and a hard 12 MiB ceiling. Required content is embedded for offline copied-alone
use. Implementation and parallel verification are underway; the scope, architecture,
parallel workstreams and end-to-end gates are recorded in
[SH28_SINGLE_BINARY_WORKBENCH_PLAN.md](../SH28_SINGLE_BINARY_WORKBENCH_PLAN.md).

SH-27 completed (2026-11-02): released compiler `7c6f7bba...` combines compact checked
native updates with early owned compiler-identity hashing. The cold-build
architecture wins both planned hosted comparisons above noise. Full native
workflow 19/19, strict 20-generation closure, 32 integer/fallback cases and
fresh editor/finalization checks pass. Both restricted-host DMD series meet
the 1.20x large-function target (1.087x/1.133x) using pinned DMD 2.112.0. Both
five-tool hosted production certificates pass all 20 original ratios and both
scaling suites. Both independent cache/package certificates also pass, including
unchanged medium cold budgets and 11/11 warm/edit wins. The final 16-asset
candidate and all public downloads are verified. Owner-authorized `v1.0.1`
is published at commit `06cdba3e0e4ba5e2539e45bd7f7d142d532347b4`;
publication workflow `41521487125`, attempt 2, passes. See the
[current qualification](compiler/selfhost/SH27_1_0_1_QUALIFICATION.md).

SH-14 closed the compiler-throughput gap: the five-run OpenC-native clean
median is 4.137 seconds versus 12.731 seconds for the pinned same-host D
reference, with small/incremental, proportional-scaling, bounded-memory,
deterministic closure, and 20-run stability gates all passing. Those limits
remain enforced as regression budgets.

SH-15 through SH-26 are complete. The first-party compiler owns Microsoft x64
ABI lowering, PE32+/COFF emission, CRT-free runtime, Win32 metadata projection,
friendly Windows modules, DLL/library/resource production, optional COM/WinRT,
native workflows, and the packaged editor. SH-25 freezes the final Windows
evidence and opens five external-review tracks without claiming reviews that
have not occurred. SH-27 completes the declared post-release integrity and
production-performance milestone. Windows concepts remain outside Core, and
Linux/freestanding remain nonblocking targets. The architecture is in
`compiler/design/WINDOWS_NATIVE_INDEPENDENCE.md`.

The completed SH-27 engineering work retains its ordered implementation and
closure evidence in
[`compiler/selfhost/SH27_EXECUTION_PLAN.md`](compiler/selfhost/SH27_EXECUTION_PLAN.md),
with measurement history and redesign rationale in
[`compiler/selfhost/SH27_COMPLETION_ROADMAP.md`](compiler/selfhost/SH27_COMPLETION_ROADMAP.md).
The historical candidate results and architectural decisions are indexed in
[`compiler/selfhost/SH27_CANDIDATE_PORTFOLIO.md`](compiler/selfhost/SH27_CANDIDATE_PORTFOLIO.md).
The new branch-batch workflow enforces a gain on commit-triggered runs, but
that screen is not the final 1.25x C/D target; the full clean comparator and
release gates remain mandatory.

## Completed self-hosting path

SH-0 through SH-26 pass. The deterministic standalone package is relocatable,
rebuilds the OpenC-native compiler through byte-identical Stage 2 and Stage 3,
validates its internal manifest, passes all 278 current conformance fixtures,
and builds and executes all 4 maintained programs. The immutable RC8 baseline
is recorded in `release/SH6_STANDALONE_EVIDENCE.md`; the published RC9 refresh
is recorded in `release/RC9_STANDALONE_EVIDENCE.md`.

SH-4 is complete. SH-4A matches all 28 generated D files across the canonical
compiler and A/B/C projects byte for byte. SH-4B has Stage 1 invoke the
configured D compiler and build Stage 2 from the canonical `.p` compiler.
SH-4C has Stage 2 build Stage 3 and proves equal generated source, lexer
behavior, canonical IR, and normalized Windows PE artifacts. The compiler is
self-hosted through the retained bootstrap D backend.

SH-5 is complete. The compiler emits deterministic C11 and uses the shipped
TinyCC 0.9.27 Win64 backend. With DMD, DUB, and Python hidden from the build
environment, native Stage 2 builds native Stage 3 through `openc build`.
Generated C, raw Windows executables, lexer behavior, and canonical IR reach
closure; a compiled smoke program executes successfully.

SH-6 is complete. Two independently assembled archives are byte-identical.
The extracted compiler locates its runtime and backend relative to its own
executable, rebuilds from a foreign working directory, and reaches exact
packaged/Stage-2/Stage-3 executable closure. The supported package mode is
Windows x86-64 Hosted with the six compiler-provided system modules.

SH-7 is complete. The OpenC-authored compiler exposes native `openc validate`
and executes the complete 278-fixture plan: 278 pass, all 35 runtime fixtures
build and execute, all 153 diagnostic contracts match, and infrastructure
failures are zero. The required relocated-package gate calls native Stage 3;
the retained D seed is packaged only as an optional comparison oracle.

SH-8 is complete. The provenance-verified OpenC-native compiler is the default
Windows compiler-under-test. Complete validation and byte-identical
self-rebuild paths have enforced time/memory budgets; unchanged daily inputs
reuse exact conformance evidence without executing fixtures, while full and
release workflows force all 278 fixtures. The retained D seed remains a
separate optional audit.

SH-9 is complete. The OpenC-authored public CLI exposes `check`, `run`,
`version`, `target`, and `explain`. Human diagnostics retain stable machine
observation streams in `openc.check.v1`; all 466 active rules are explainable,
the 93 historical compatibility identities remain disclosed, and all six
demos execute directly through public `openc run`.

SH-10 is complete. The OpenC-authored compiler exposes deterministic
`fmt --check` and `fmt --write`, resolved project-context `info` views, and
name-sorted manifest/direct-project `test` execution. Stable
`openc.format.v1`, `openc.tool_context.v1`, and `openc.test_result.v1`
records are enforced by the relocated standalone release gate.

SH-11 is complete. The OpenC-authored compiler exposes `openc lsp --stdio`
with JSON-RPC 2.0 `Content-Length` framing, initialization/capability and
shutdown/exit lifecycle, full-document synchronization, compiler rule-ID
diagnostics, and SH-10 document formatting. All 19 native contracts pass,
including byte-identical independent transcripts and relocated standalone
verification.

SH-12 is complete. The native server synchronizes a bounded project document
set and publishes document symbols, typed hover, definition and reference
navigation, complete name-sorted completion, prepare-rename, and
collision-checked project rename. All 23 semantic contracts pass, including
opposite document-open orders producing byte-identical project-semantic
transcripts from the relocated standalone package.

SH-13 is complete. Native build phase records attribute 98.2% of the closed
compiler rebuild to OpenC-owned lowering/C emission and only 0.2% to TinyCC.
Indexed syntax, expression, declaration, and symbol lookups reduce the
96-source closed rebuild from 780.621 to 557.985 seconds while preserving
byte-identical generated C and compiler executables. OpenC `.p` is the sole
canonical compiler authority; standalone archives contain no D/Python source,
Python bytecode, or DUB manifests. TinyCC remains an explicit backend
dependency. The SH-13 result was the profiling and algorithmic foundation for
SH-14, not permission to treat multi-minute builds as done.

SH-14 is complete. Deterministic parallel source lowering, byte-addressed
compiler slicing, native hot paths, bounded memory, and direct resolution-owner
indexing reduce the five-run clean median to 4.137 seconds, with a 4.854-second
maximum and a 0.325 ratio to the pinned D median. Small and exact-dependency
one-source builds both reach 0.158-second medians; the worst scaling doubling
is 2.112x; 20 chained closures retain identical compiler/generated-source
hashes; conformance remains 278/278 and maintained programs remain 4/4.

SH-2A through SH-2D and full SH-2 pass. Lexer evidence covers 288 canonical
`.p` sources plus 16 probes (304/304). Parser evidence covers those canonical
sources plus 15 parser probes (303/303), all 52 parser-produced syntax kinds,
and all 15 reachable parser/recovery rules. Project/module evidence covers 7
checked-in projects plus 15 focused probes (22/22), including all 3 observed
composition diagnostic rules.
SH-3A evidence covers the canonical compiler project plus 16 focused semantic
projects (17/17), with exact declaration, symbol, type-table, and duplicate
diagnostic parity.
SH-3B evidence covers one maintained canonical project plus 9 focused
projects (10/10), with 32 exact bindings, 10 constant results, 4 overload
selections, and 4 exact diagnostic rules.
SH-3C flow/safety evidence covers 3 maintained projects and 263 authored
source fixtures: 232 semantic comparisons plus 34 SH-2 frontend cases, with
313 functions, 733 blocks, 464 edges, 34 cleanups, and 19 observed rules.
SH-3D matches all 149 rejection outcomes and exact canonical IR for 117
accepted programs: 183 functions, 275 blocks, 1,489 instructions, and all 33
reachable opcodes. Full SH-3 passes.
SH-4 closure produces 7 stable generated modules and identical normalized
Stage-2/Stage-3 PE hash
`e1776ad8492ea4181dff91885ea45d371f1288abbdad8423cb2e4a16ef6c9e65`.

## Completed post-SH-6 performance milestone

The native compiler now completes a full compiler self-rebuild in 381.049
seconds instead of 698.918 seconds on the recorded Windows host, a 45.5%
reduction. Peak working set is 11.37 MiB instead of an observed lower bound of
1,947.0 MiB, and peak private memory is 161.55 MiB instead of an observed lower
bound of 2,144.9 MiB.

Optimized Stage 2 and Stage 3 remain byte-identical, and generated C, normalized
PE, lexer behavior, canonical IR, semantic/flow parity, 268/268 conformance,
and all 4 maintained-program gates pass. Exact measurements and reproduction
commands are in `compiler/selfhost/PERFORMANCE.md`.

## Completed conformance-evidence granularity milestone

All 466 active Core rules now name at least one executed dedicated fixture,
and all 174 grammar productions now name both an accepting fixture and a
rejecting fixture. The Windows x86-64 Hosted reference run passes all 278
fixtures with zero failures and zero infrastructure failures.

The milestone also corrected initial UTF-8 BOM handling in the D, Python, and
OpenC-owned source loaders. Native Stage 2 and Stage 3 remain byte-identical;
their generated C, normalized PE artifacts, lexer observations, and canonical
IR reach closure. Exact evidence and reproduction commands are in
`conformance/COVERAGE_MILESTONE_EVIDENCE.md`.

## What comes next

1. **SH-8 native developer and release workflow hardening — complete**
   - the OpenC-native compiler is the default compiler-under-test for Windows
     Hosted development and release gates;
   - validation and self-rebuild paths have enforced elapsed-time and memory
     budgets;
   - exact-input daily caching removes unchanged 278-fixture re-execution,
     while full and release gates force fresh evidence;
   - the optional D oracle is separately invocable and absent from required
     daily, full, and release execution.
2. **SH-9 native CLI and diagnostic usability — complete**
   - public native `openc check` and `openc run` pass;
   - concise human diagnostics preserve stable machine records;
   - version, target, and rule-explanation commands pass;
   - all six demos execute directly through the public native CLI.
3. **SH-10 native project workflow completeness — complete**
   - native `openc fmt --check` and `openc fmt --write` pass;
   - native `openc info` project, target, and dependency inspection passes;
   - native `openc test` deterministic discovery and exit records pass;
   - all commands pass relocated standalone release verification.
4. **SH-11 native language-service completeness — complete**
   - native `openc lsp --stdio` lifecycle and capability negotiation pass;
   - synchronized document diagnostics use stable compiler rule IDs;
   - document formatting routes through the SH-10 native formatter;
   - deterministic protocol transcripts pass from the relocated standalone
     package.
5. **SH-12 native semantic language intelligence — complete**
   - publish native document symbols and typed hover information;
   - add definition and reference navigation over synchronized project
     context;
   - add deterministic completion and validated safe rename;
   - verify multi-document/project-aware semantic transcripts from the
     relocated standalone package.
6. **SH-13 native compiler throughput and implementation independence — complete**
   - keep canonical compiler authority exclusively in OpenC `.p` source;
   - publish native phase timings and enforce materially lower rebuild budgets;
   - replace repeated semantic/IR scans with indexed lookups while preserving
     byte-identical self-host closure;
   - exclude D and Python source from the standalone compiler distribution;
   - keep Python only as an external release-evidence orchestrator, never a
     runtime or compiler requirement;
   - measure the TinyCC phase separately and disclose it as the remaining
     temporary native-code backend dependency.
7. **SH-14 compiler throughput convergence and stability — complete**
   - replace the preliminary comparison with a reproducible same-host OpenC,
     D-reference, and generated-C benchmark suite;
   - reduce the five-run clean self-rebuild median to at most 30 seconds and
     every clean run to at most 45 seconds;
   - require the clean median to be no more than 1.25x the pinned D-reference
     build, small builds to complete within 250 ms median, and one-source
     rebuilds within 1 second median;
   - remove remaining superlinear scans, repeated parsing/validation, transient
     allocation, copying, and generated-compiler execution penalties;
   - enforce near-linear input scaling, exact dependency fingerprints, full
     conformance, byte-identical closure, memory ceilings, and 20 consecutive
     stable clean rebuilds;
   - freeze typed Core IR, target, runtime, ownership, and build-record
     contracts before first-party native backend implementation begins.
8. **SH-15 Windows x64 ABI and machine-code substrate — complete**
   - implement the Microsoft x64 register/stack convention, LLP64 layout,
     aggregates, callbacks, variadics, nonvolatile registers, and unwind rules;
   - add a typed x64 instruction encoder, register/stack assignment, and
     relocations without requiring an external assembler;
   - keep Windows names and types in libraries, not the Core language.
9. **SH-16 minimal PE32+ executable and CRT-free OpenC runtime — complete**
   - emit a complete deterministic PE32+ image, imports, relocations, sections,
     subsystem fields, and x64 `.pdata`/`.xdata` directly;
   - own entry, initialization, command line, environment, exit, allocation,
     cleanup, TLS contract, and panic reporting without the Microsoft CRT;
   - pass the first independent executable proof: UTF-8 output, memory, and
     files using only documented Windows system DLLs, with no C headers,
     compiler, runtime, assembler, or linker.
10. **SH-17 OpenC Win32 Metadata reader and raw projection — complete**
    - read the required ECMA-335 metadata tables and custom attributes from a
      pinned `Windows.Win32.winmd` using purpose-built OpenC code;
    - generate deterministic `windows.raw.*` `.p` modules for exact functions,
      constants, types, layouts, cleanup contracts, and documentation IDs;
    - never require the compiler to parse Windows C headers or regenerate
      bindings during ordinary builds.
11. **SH-18 idiomatic Windows modules — complete**
    - layer `windows.*` over `windows.raw.*` with typed handles, ownership and
      exact cleanup, slices, optionals, OpenC errors, and safer defaults;
    - keep OpenC text UTF-8 and convert to UTF-16 for Unicode `W` APIs at the
      Windows boundary;
    - cover files, memory, processes, threads, console, windowing, graphics,
      resources, networking, registry, and shell incrementally.
12. **SH-19 compiler-capable first-party backend and TinyCC exit — complete**
    - the 116-source OpenC compiler reaches a byte-identical 4,712,960-byte
      fixed point through direct x64/PE32+ emission;
    - the relocated package passes 278/278 conformance, 4/4 maintained
      programs, public CLI/project/LSP gates, and imports only `KERNEL32.dll`;
    - the default `openc build` and packaged compiler require no generated C,
      TinyCC, C headers/runtime, D, Python, assembler, or external linker;
    - allocation, validation, child-output, and process guards remain active;
      see [SH-19 evidence](release/SH19_COMPILER_CAPABLE_NATIVE_BACKEND_EVIDENCE.md).
13. **SH-20 native public throughput convergence — complete**
    - the fully validating public self-build has a 17.064-second five-run
      median and 11.352-second validation median without weakening checks;
    - OpenC beats the same-host 22.732-second optimized ISO C and 17.504-second
      D reference medians, while 20/20 builds close byte-identically;
    - 278/278 conformance, 4/4 maintained programs, and the 256 MiB private /
      64 MiB working-set guards remain green; see
      [SH-20 evidence](release/SH20_NATIVE_PUBLIC_THROUGHPUT_EVIDENCE.md).
14. **SH-21 OpenC-native build/test/release and bootstrap boundary — complete**
    - required workflow, benchmark, audit, deterministic packaging, and
      relocated release verification are OpenC-native;
    - the 13/13 full workflow passes 278/278 conformance, 5/5 programs,
      20/20 exact rebuilds, 380-file repository audit, 16/16 PE audit,
      42/42 LSP audit, and 29/29 residual contract audit;
    - standalone/source ZIP pairs are byte-identical and the standalone omits
      C, D, Python, TinyCC, CRTs, assemblers, and external linkers; see
      [SH-21 completion evidence](compiler/selfhost/SH21_COMPLETION_EVIDENCE.md).
15. **SH-22 PE/COFF ecosystem completeness — complete**
    - `openc artifact` emits deterministic AMD64 COFF objects, OpenC DLLs,
      static/import libraries, resources/manifests, and console/GUI images;
    - 40/40 OpenC-native checks cover relocations, symbols, exports, unwind,
      resources, CRT absence, byte determinism, load-time imports, and secure
      run-time linking, including two calls returning 42 from an OpenC DLL;
    - the required path uses no C source/headers, Python, D, TinyCC, assembler,
      or external linker; see
      [SH-22 evidence](compiler/selfhost/SH22_COMPLETION_EVIDENCE.md).
16. **SH-23 optional COM and WinRT projections — complete**
    - `windows.com` owns GUIDs, `HRESULT`, apartments, `IUnknown` vtable calls,
      `QueryInterface`, balanced reference counting, and typed cleanup;
    - `windows.winrt` owns apartment initialization, UTF-8 `HSTRING` boundaries,
      activation factories, and projection metadata;
    - the 33/33 native audit executes real COM/WinRT calls while preserving
      KERNEL32-only static imports, CRT freedom, deterministic output, and the
      no-Python/D/C/TinyCC/assembler/linker toolchain boundary; see
      [SH-23 evidence](compiler/selfhost/SH23_COMPLETION_EVIDENCE.md).
17. **SH-24 native editor integration and language-service resilience — complete**
    - the dependency-free first-party VS Code client launches the packaged
      native server and exposes diagnostics, formatting, symbols, navigation,
      completion, and rename for `.p` source;
    - incremental monotonic-version synchronization, cancellation, workspace
      lifecycle, bounded restart/resynchronization, and protocol/resource
      ceilings pass the 33/33 OpenC-native editor audit;
    - the complete gate remains independent of Python, D, C, TinyCC, Node/npm,
      an assembler, an external linker, and the network; see
      [SH-24 evidence](compiler/selfhost/SH24_COMPLETION_EVIDENCE.md).
18. **SH-25 Windows 1.0 finalization and independent-review intake — complete**
    - install and exercise the packaged editor in a clean Windows/VS Code
      profile and freeze the final Windows x64 usability evidence;
    - invite independent grammar, semantic, security, editor, and release
      reviews and honestly track received reviews and findings;
    - keep Linux and freestanding work outside the Windows Hosted 1.0 gate.
19. **SH-26 owner-authorized 1.0 publication and review response — complete**
    - owner authorization, annotated `v1.0.0` tag, and ordinary GitHub final
      release are recorded at one exact commit;
    - the successful hash-locked workflow published and re-downloaded 15/15
      deterministic Windows, VSIX, standard, hash, and release-record assets;
    - D, TinyCC, generated C, an assembler, and an external linker were absent.
20. **SH-27 post-release integrity and production performance — complete**
    - completed by owner-authorized `v1.0.1`, all 16 public asset hashes,
      two production and two cache/package certificates, representative and
      four-project coverage, strict closure and clean editor/package checks;
    - the chronological checkpoints below retain their original results,
      including earlier open deficits; current qualification supersedes them;
    - continuously stream-verify the final public asset set and immutable tag;
    - keep the five independent-review tracks open and route findings through
      the security or errata policies without claiming reviews not received;
    - expand fair cold/warm, incremental, parallel, scaling, runtime, output,
      and memory comparison to pinned MSVC, Clang, and D toolchains;
    - the first bounded generated corpus, one-source-edit lane, parallel batch,
      complete self-build lane, and automatic/manual Windows workflow are now
      implemented; clean Windows runs through 34810131926 rebuild current
      source to a byte-exact fixed point and pass all pinned-version,
      correctness, execution, output, and RAM guards;
    - semantic gating eliminates the 13.138-second pointer-arithmetic scan on
      pointer-free input and reduces the large median from 25.983 to 10.003
      seconds; indexed expression/block/call/control/return traversal then
      reduces the large median to 4.039 seconds; semantic source/project gates
      then reduce empty flow groups to zero and the median to 2.797 seconds,
      and the stateless-source flow fast path reduces it to 2.223 seconds,
      before bounded prefix-type lookup reduces it to 1.808 seconds, 93.0%
      below the original baseline. Exact parsed-source reuse then removes
      lowering's reparse and reduces the median to 1.550 seconds, 94.0% below
      the original baseline. Moving cache creation into declaration collection
      then removes resolution parsing and reduces the median to 0.931 seconds,
      96.4% below the original baseline. Small and many-file parity passes;
      flow validation then reuses the same cache and records zero parse time.
      Single-pass feature discovery then reduces the clean large median to
      0.805 seconds, 96.9% below the original baseline. A 1.235x Clang result
      was observed once but was not sustained by the next 1.342x run;
      candidate-gated expression passes and already-ordered IR emission then
      produce two consecutive passing Clang ratios of 1.218x and 1.213x.
      IR-bounded call-free constant pools reduce isolated native-emission work;
      the latest shared-runner Clang ratio moves to 1.302x, so Clang parity is
      still intermittent. Indexed duplicate-function validation then removes a
      quadratic all-functions comparison, reduces clean acceptance to 187–204
      milliseconds, and restores a 1.120x Clang pass. Checked bulk native
      copying then reduces the clean median to 1.045 seconds, beats Clang at
      0.991x, and passes every small and many-file gate. Direct single-operation
      unwind encoding then reaches 0.869 seconds and a 1.060x Clang ratio.
      Bulk retained-record transfer preserves exact-size parser caches, reduces
      the local declaration median from 344 to 328 milliseconds, and passes a
      byte-exact clean fixed point. The latest host observation is 1.096 seconds:
      2.162x MSVC, 1.148x Clang, and 3.502x DMD64; every small and many-file gate
      passes.
      IR-bounded code and relocation scratch for call-free, scope-free native
      functions then reduces the paired local large median from 1.500 to 1.453
      seconds with byte-identical output. Clean run 34809511246 records 1.091
      seconds: 2.118x MSVC, 1.117x Clang, and 3.209x DMD64; every small and
      many-file gate still passes.
      Separating the ordinary four-edge relocation bound from six-edge cast
      functions then gives 8 wins, 1 tie, and 2 losses across eleven local
      order-alternated pairs. Clean run 34810131926 reaches 1.075 seconds:
      2.125x MSVC, 1.116x Clang, and 3.446x DMD64.
      Indexed enum absence then skips the enum validator's full syntax pass
      without changing enum-bearing or non-indexed behavior. Clean run
      34811322028 proves the 7,175,680-byte `53394df7...dbde83e6` fixed point
      and reaches 1.058 seconds: 2.058x MSVC, 0.999x Clang, and 3.094x DMD64.
      Clean expression acceptance remains 139 milliseconds and combined
      lowering/emission 407 milliseconds; these are the next measured targets.
      Single-resolution plain-name assignments and lazy right-literal
      evaluation then reduce clean expression acceptance to 110 milliseconds
      and IR lowering to 125 milliseconds. Clean run 34835402812 proves the
      7,178,240-byte `d681b6fd...74ba3cee` fixed point and reaches 1.014
      seconds: 2.016x MSVC, 0.992x Clang, and 3.130x DMD64.
      Explicitly initialized, collision-safe source-text and path-join caches
      are then bounded from 10 MiB to 640 KiB and from 3 MiB to 768 KiB.
      The harness now permits one generated-runtime transition stage and
      requires byte-exact stage-two/stage-three closure. Local paired evidence
      removes 12,103,680 private bytes and 12,193,792 working-set bytes across
      the two changes, while the path-cache change wins 8 of 11 alternating
      pairs and reduces the paired total by 31 milliseconds. Clean run
      34864294052 proves the 7,178,240-byte `6c1baf87...d87e9` fixed point and
      records 1.056 seconds: 2.112x MSVC, 1.099x Clang, and 3.280x DMD64.
      Temporary profiling identifies parsing itself, rather than file I/O,
      lexing, or retained-record copying, as the next declaration target.
      Direct packed-token reads and direct parser match/check dispatch then
      remove three hot call layers. Across two eleven-pair local experiments,
      declaration time falls by paired medians of 94 and 31 milliseconds and
      total time by 109 and 47 milliseconds, with exact output and flat memory.
      Clean run 34866286255 proves the `ec395588...e73a0` fixed point and
      records 1.002 seconds: 1.942x MSVC, 1.018x Clang, and 3.074x DMD64.
      Declarations now measure 188 milliseconds; native emission becomes the
      largest measured subphase.
      Numeric IR immediates then remove text materialization and reparsing for
      signed-range integer constants while preserving fallback paths for large
      unsigned and negative literals. Eleven alternating local pairs show a
      46-millisecond median paired total gain, 9 wins and 1 tie, exact large
      output, flat RAM, byte-identical stage-two/stage-three closure, and
      278/278 conformance. Boundary-literal executable bytes also match the
      prior compiler. Clean run 35774378673 passes all guards and reaches a
      0.914-second large median: 1.796x MSVC, 0.890x Clang, and 2.821x DMD.
      Every small and many-file gate passes. Clean validation is now the
      largest phase at 265 milliseconds, including 186 acceptance and 79
      flow; expression acceptance is the next measured target.
      Assignment-specific telemetry then confirms that repetitive assignment
      validation dominates the expression group. Five local shortcuts are
      rejected for lack of net speed. Exact polynomial name hashing is
      grouped into four-byte chunks to reduce division count; 21 alternating
      local pairs for the final code show a 16-millisecond compiler-time,
      3-millisecond assignment-time, and 5-millisecond wall-time paired
      median gain with exact output, flat RAM, byte-exact bootstrap closure,
      and 278/278 conformance. Clean run 35782427590 passes all guards and
      records a 0.747-second large median, but same-run ratios remain
      1.826x MSVC and 2.976x DMD (Clang passes at 0.882x). Assignment
      validation is 93 of 108 clean expression milliseconds and remains
      the next target.
      A checked-in Windows runtime fixture now adds equivalent OpenC/C/D
      startup, repeated 4 KiB allocation, file write/read, verification,
      and cleanup. Compiler and produced executables both run under bounded
      private/working-set RAM and captured-output guards; the executable also
      has a timeout. The local OpenC/DMD run passes exact payload SHA-256 and
      output parity. Clean Windows run 35785619912 then passes the fixture
      with pinned MSVC, Clang, and DMD; all runtime-lane compilation ratios
      meet 1.25x. Large-function compile medians of
      0.687/0.432/0.738/0.274 seconds leave 1.590x MSVC and 2.507x DMD
      deficits. The measured next target is the 358-millisecond large
      lowering/emission phase, followed by broader real-project corpus and
      incremental object-reuse work.
      A local, byte-exact x64 emitter optimization then removes a per-byte
      helper call and wins eight of eleven alternating large-corpus pairs,
      with -22 milliseconds median paired wall time and -31 milliseconds
      native-emission time. It passes 25/25 x64 substrate and 278/278 native
      conformance checks. Clean production-comparator run 35790749519 passes
      all correctness and memory gates, but large-function ratios still miss
      at 1.831x MSVC and 2.681x DMD. Because cross-run host conditions differ,
      a same-host baseline/candidate pair was required for attribution;
      broader real-project and incremental object-reuse work remain open.
      Clean paired run 35791958727 then rebuilds both revisions from the
      retained seed, verifies byte-exact fixed points, and alternates eleven
      identical large-corpus builds. The candidate wins ten, ties one, and
      improves median paired wall time by 12 milliseconds with identical
      executable hashes and flat RAM. Large MSVC/DMD deficits remain the
      primary performance target.
      A fourth generated comparator lane now covers branches, local variables,
      loops, and arithmetic in equivalent OpenC/C/D programs. Clean Windows
      run 35794199084 passes pinned comparators, exact output, RAM guards, and
      byte-exact bootstrap closure. Its control-flow compiler medians are
      0.553/0.562/0.637/0.211 seconds for OpenC/MSVC/Clang/DMD: MSVC and Clang
      pass the 1.25x gate, while DMD remains 2.621x faster. Assignment
      validation accounts for about 141 milliseconds and is the next measured
      frontend target. Large MSVC/DMD deficits also remain.
      Clean run 35797651687 retains every correctness, fixed-point, and RAM
      pass but measures large OpenC/MSVC/Clang/DMD medians of
      0.890/0.498/1.033/0.313 seconds (1.787x MSVC, 2.843x DMD); control
      flow is 2.806x DMD. The new 256 MiB disk-headroom guard also passes.
      Multiple byte-exact, memory-bounded local trials of lookup shortcuts,
      syntax-node indexing, record-address code generation, and binary-first
      validation failed to remove material whole-compiler time; none was
      promoted. Next: eliminate repeated first-time semantic work across
      validation and lowering by fusing checks into first-time expression
      resolution and reusing the existing per-node type cache. Prove unchanged
      diagnostics and three-stage fixed points, then demand a same-host paired
      wall-time gain on both large and control-flow cases. Clean paired runs
      35800708154 and 35800761353 reject a scope-safe name-cache shortcut:
      -12 ms large-function median but +9 ms control-flow median; the
      candidate remains isolated and accepted compiler behavior is unchanged.
      Follow with real-project and incremental-build comparators;
      Linux and freestanding remain optional future work.
      Two byte-exact local prototypes that fused only simple numeric binary
      checks into the existing type cache did not improve both workloads;
      one was flat on large functions and the other lost 19 ms on control
      flow. The next implementation must remove a full semantic traversal or
      add genuinely native, bounded per-source concurrency. The latter needs
      thread-safe native allocator/type state and deterministic chunk merging;
      the existing hosted-C worker runtime cannot serve as a native shortcut.
      Large MSVC/DMD and broad C/D parity remain explicitly open.
      A pinned LDC 1.43.0 lane now shares the D source and runtime oracle with
      DMD. Clean Windows run 35802679817 passes all five compiler-version,
      fixed-point, execution, output, and memory checks. OpenC/LDC large and
      control-flow ratios are 0.807x and 0.740x; the same-run OpenC/DMD ratios
      remain 3.071x and 2.611x, and large MSVC remains 1.830x faster.
      LDC comparison is complete for the bounded corpus, but SH-27 is not:
      the next compiler tranche must remove a material semantic traversal or
      implement bounded native source concurrency, then prove same-host gains
      on both large and control-flow workloads. Real-project and incremental
      reuse evidence remain open. Linux/freestanding remain optional.
      The SH-27 sampler now measures and limits the whole Windows Job process
      tree as well as the parent process, so external linker children can no
      longer be omitted from private-memory evidence. Local OpenC/DMD and
      clean five-compiler run 35803835781 pass the new guard; large DMD's
      parent/Job peak is 92/157 MiB. A same-host eleven-pair DMD run
      35804273006 finds no median timing difference between old and new
      samplers (0.153 seconds each). This safety/evidence change is not a
      compiler speedup, and its cross-run timing shift is not treated as one.
      Full SH-27 throughput parity still requires substantive compiler work.
      A direct packed-record helper implementation on isolated branch
      `codex/sh27-record-helper-collapse` reaches exact compiler fixed points
      and output hashes, but eleven-pair local evidence rejects it: large
      compilation regresses 12 ms at the paired median (3 wins, 8 losses),
      while control flow is flat. It is not promoted. The next throughput
      change must remove a substantial semantic traversal or deliver safe
      native per-source parallelism, not another wrapper-level shortcut.
      Indexed expression-feature discovery also reaches a byte-exact fixed
      point and 278/278 conformance but is rejected after two guarded
      eleven-pair workloads: -2 ms large, +1 ms control flow at the paired
      medians. The accepted compiler remains unchanged; SH-27 remains open.
      A four-byte-only x64 encoder fast path then passes an exact compiler
      fixed point, 25/25 substrate checks, 278/278 conformance, and identical
      output hashes. Local guarded eleven-pair large and two control-flow
      runs improve by 59, 27, and 11 ms at their paired medians. This is an
      incremental local gain pending clean-runner confirmation; broad C/D
      throughput parity and native parallelism are still open.
      Automatic five-compiler Windows run 35814722551 then passes its
      correctness, fixed-point, and memory gates at the accepted revision;
      the report remains `EVIDENCE_COMPLETE_DEFICIT`, so SH-27 remains active.
      The isolated `codex/sh27-native-chunk-proof` branch first proved ordered
      private source chunks, atomic native allocation accounting, and
      right-sized per-chunk streams. A preliminary thread launch was discarded
      after an access violation; investigation then found an invalid absolute
      callback relocation and a temporary-copy at the launch boundary. The
      corrected opt-in `artifact --source-chunks=4` path now runs three native
      Windows worker threads plus the caller, then merges byte-identical
      outputs. A semantic-error build replays diagnostics serially after
      worker arenas are released; the two-source error fixture passes five
      repetitions. The compiler reaches a byte-exact Stage 2/Stage 3 fixed
      point and passes 278/278 conformance and 25/25 x64 substrate checks.
      Eleven same-command local pairs each on control-flow, large-functions,
      and the compiler self-build show 11/11 parallel wins and median times
      of 0.931 to 0.548, 1.397 to 0.900, and 9.471 to 5.761 seconds,
      respectively. The largest parallel Job private peak is 306.1 MiB,
      below the 512 MiB guard but a material RAM cost. Clean Windows worker
      workflow run 35823166323 passes all correctness, RAM, and majority-speed
      gates at `e5a4daa`; `openc build` stays serial. Clean-runner C/D
      comparisons, two-worker/adaptive scheduling,
      expanded failure cases, incremental object reuse, and broader real-
      project parity are still required before SH-27 can close. The detail
      and commands are in `compiler/selfhost/SH27_NATIVE_CHUNK_PROOF.md`.
      The opt-in production comparator harness also passes a local three-run
      OpenC/DMD64 2.112.0 correctness, execution, and RAM pass, but four-chunk
      OpenC still measures 2.421x DMD on large functions and 2.275x on control
      flow. Clean pinned C/D comparator workflow run 35824022202 passes all
      tool-presence, correctness, execution, output, and RAM checks and retains
      JSON evidence as artifact 10734212162. Workflow success is not a parity
      claim; the throughput deficit remains real and explicitly open.
      An opt-in two-worker mode then passes byte-exact five-workload output,
      repeated multi-error diagnostics, 278/278 conformance, 25/25 x64,
      and a byte-exact compiler fixed point. Eleven local pairs win 11/11
      control-flow, 10/11 large-functions, and 11/11 self-build comparisons,
      while peak private memory is 97.4, 191.7, and 223.0 MiB. It is slower
      than four workers and remains 2.917x/2.726x DMD on the local large and
      control corpora. Clean Windows run 35826688929 passes both worker-count
      proofs, speed gates, RAM trade-off, and pinned C/D corpus at `51bcb47`;
      JSON artifact 10735084414 retains the evidence. Adaptive scheduling
      and substantive semantic-pass reduction remain next.
      Native artifact builds now expose an optional compiler-owned timing
      record separate from artifact metadata. Parallel acceptance timings are
      explicitly labeled summed worker elapsed and are no longer subtracted
      from wall-clock phases. Local byte/diagnostic/RAM proofs pass for two
      and four workers with the corrected accounting, and the phase evidence
      still identifies serial self-build flow work and fused source processing
      as material costs. This is measurement integrity, not throughput parity;
      adaptive scheduling, semantic-pass reduction, incremental reuse, and
      real-project parity remain SH-27 work.
      Clean Windows run 35829019593 passes fixed-point, conformance,
      substrate, both worker proofs, RAM and paired-speed gates, and pinned
      C/D comparison with the timing correction at `9d37ca2`; artifact
      10735889275 retains the JSON evidence. No C/D parity is inferred from
      that workflow success.
      An opt-in `--source-chunks=auto` prototype now chooses serial for tiny
      inputs, two workers for mid-sized projects, and four for bounded larger
      projects; the chosen mode is reported. Five byte-exact workload proofs,
      repeated diagnostics, 278/278 conformance, 25/25 x64 substrate, and
      three eleven-pair local speed gates pass under the 512 MiB Job guard.
      A partial local DMD comparison still shows 2.263x large and 2.788x
      control-flow deficits. The policy remains experimental until clean
      pinned-comparator and broader real-project evidence is complete.
      Clean Windows run 35831483331 passes the adaptive proof, all nine
      eleven-pair worker-speed gates, and both pinned C/D comparator lanes
      at `89eecff`; artifact 10737339417 retains the evidence. This closes
      the clean-runner evidence gap, not C/D throughput parity, arbitrary-
      project memory safety, or the incremental-reuse/real-project gates.
      A same-compiler RAM trade-off gate now requires at least 32 MiB of
      two-worker savings on control flow, large functions, and self-build;
      local savings are 64.4, 114.4, and 60.3 MiB. The expanded commit/manual
      workflow also passes this gate on a clean host.
      An additional opt-in native flow-validation tranche divides
      source-independent flow checks over private error buffers and merges
      diagnostics in source order. The capped policy uses two flow workers
      on the control-flow and large-function corpora and four on compiler
      self-build. Its local byte-exact fixed point, five output/diagnostic/RAM
      proofs, 278 conformance cases, 25 x64 checks, and a pre-flow-compiler
      fallback proof pass. Eleven local revision-paired comparisons improve
      control flow by 0.068 s and self-build by 2.601 s paired median;
      large functions are effectively flat (6/11 wins), so the clean
      workflow guards that workload against over 5% regression rather than
      claiming a gain. Clean Windows run 35837859544 passes fixed-point,
      conformance, substrate, fallback, revision-paired flow, RAM, and
      pinned C/D comparator gates at `5038e34`; artifact 10740382922
      retains the machine-readable evidence. This is a proof-gate pass,
      not broad C/D throughput parity.
      A partial DMD comparison still finds 2.657x large and 2.579x control
      deficits. Full SH-27 remains open on broad C/D-class throughput,
      arbitrary-project RAM behavior, representative project coverage,
      and incremental reuse. A separate native aggregate defect was still
      present at this point in the proof history.
      The aggregate defect has since been minimized: a ref-to-value field
      initializer copied the reference address instead of its pointee.
      Aggregate IR now emits the explicit load, and a pinned pre-fix versus
      corrected executable proof passes under the RAM guard. Local fixed
      point, 278 conformance cases, 25 x64 checks, adaptive byte/diagnostic/
      RAM proof, and structure validation pass. Eleven paired local runs
      against the pre-fix flow compiler remain within 5% on control flow,
      large functions, and self-build; self-build is close to the boundary
      at +307 ms paired median. Clean Windows run 35841915276 passes the
      aggregate executable regression, both pinned baseline rebuilds, all
      three direct speed guards, correctness/RAM/fixed-point gates, and both
      pinned C/D comparator lanes at `f068167`; artifact 10741544122 retains
      the machine-readable evidence. SH-27 throughput parity remains open.

      The current SH-27 execution contract is
      `compiler/selfhost/SH27_EXECUTION_PLAN.md`: measured semantic-to-lowering
      and, if needed, backend redesign precede real incremental COFF reuse,
      representative projects, and two clean final-source parity runs. The
      scalar-source flow cut at `738bea3` passes local fixed point, 278
      conformance cases, strict 20-generation RAM, exact worker/diagnostic
      checks, and eleven-pair local speed comparisons (-93 ms large functions,
      -42 ms control flow, flat self-build). Its first clean Windows
      [run 35928451776](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/35928451776)
      passes all pre-parity gates but fails normal-default DMD ratios on large
      functions (0.451/0.315 s, 1.4317x) and control flow (0.272/0.211 s,
      1.2891x); the other 18 pinned ratios pass. The same-run 1.25x deficits
      are 57.25/8.25 ms. SH-27 is not complete, and neither a local gain nor
      the earlier green run on a different compiler source changes that.

      Later opt-in source-partition caching now has clean hosted fixed-point,
      strict-memory, and exact no-op/edit proof. Its unchanged compiler build
      skips semantic validation, but at that checkpoint cold and edited COFF
      builds remained slower than the direct PE default. A further
      shared-identity cut eliminates redundant full-project symbol
      preparation from every COFF
      partition: 11 guarded local pairs on identical 228-source input passed
      exact object/PE output with 11 wins and cold 32-object medians of
      31.382/16.794 s. See
      [`SH27_SHARED_COFF_IDENTITY_EVIDENCE.md`](../SH27_SHARED_COFF_IDENTITY_EVIDENCE.md).
      Clean hosted fixed-point/cache/representative/strict proof of that
      source passed, but its strict working-set margin was only 425,984
      bytes and the separate default-path speed batch found no gain above
      noise. The clean hosted 11-pair COFF-speed repeat passed with exact
      objects/PE, 11 wins, and 23.731/12.245 s median baseline/candidate
      cold builds. Final normal-default C/D parity and stronger RAM headroom
      are still open; no opt-in result closes SH-27.

      A subsequent selective semantic cache cut authenticates partition hits
      before flow and acceptance, then validates only changed source groups.
      Eleven guarded, order-alternated real compiler body edits improved the
      opt-in median from 4.952 to 2.872 s, 11/11 exact-output wins. Strict
      20/20 self-build, 278 conformance fixtures, 2/8/32 COFF, exact worker
      diagnostics, and three representative workloads passed locally. See
      [`SH27_SELECTIVE_SEMANTIC_CACHE_EVIDENCE.md`](../SH27_SELECTIVE_SEMANTIC_CACHE_EVIDENCE.md).
      Clean hosted module/COFF and identity proofs, a fresh clean-profile
      editor/44-check audit, and public 15-asset integrity subsequently
      passed. Cold/default economics, retained-project breadth, and two
      final-source pinned C/D parity runs remain open.

      The next [cold object policy batch](../SH27_COLD_OBJECT_POLICY_EVIDENCE.md)
      locally replaces the stale two-worker full-miss fallback with four
      bounded native workers (10/11 guarded paired cold wins; -1.502 s
      paired median), and routes uncached COFF through the existing verified
      accelerated digest path. The combined source has a local fixed point
      and focused COFF proof; hosted RAM/representative certification and
      the remaining post-worker cold gap still block default promotion.

ARM64 begins only after the Windows x64 backend and independent release loop
are stable. Linux, freestanding, Native, and Native-provider target records
remain optional future work and begin only when those targets become active
priorities.

Future language changes continue through the proposal and accepted-change
process. Provisional concurrency remains outside the Core 1.0 blocking path.
