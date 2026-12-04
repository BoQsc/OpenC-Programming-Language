# SH-29 qualification contract

SH-29 delivers reference-first discovery, complete language/library/tool lookup,
canonical runnable examples, a useful guided project, and generated offline
resources in the single executable. Publication is a separate action. A source
declaration inventory alone does not establish API execution qualification.

## One final candidate

Freeze all authored and generated inputs before the final build. Record their
fingerprint, the build snapshot, every build-stage hash, and the complete final
PE file's SHA-256 and size. Rebuild through at least three native generations
and require the last two executables to be byte-identical. All product gates
below must identify that same final hash. An implementation change invalidates
the corresponding old results and requires a new final candidate and gates.

## Required gates

| Area | Required result |
| --- | --- |
| Reference authority | All 21 Core chapters, grammar, precedence and diagnostics discoverable; normative language/ABI bodies unchanged by editorial work. |
| Public API contracts | Every exported library declaration inventoried; explanatory entries cover parameters/results/failure/ownership/encoding/unsafe/target/mode restrictions. Private runtime hooks are excluded from public promises. |
| Command and capability inventory | Dispatch/options/UI bindings agree with structured descriptors; target/mode/bundle/evidence boundaries remain explicit. |
| Generation | One refresh/check path; deterministic output, complete input identities and no stale/missing/orphaned outputs. Negative drift probes for API/command/diagnostic/example/bundled prose inputs must fail before regeneration. |
| Navigation | Repository links/headings, generated topic IDs and offline destinations resolve. Search reaches language, API, diagnostic, tool and example material. |
| Offline copied-alone CLI | Start with only `openc.exe`; list/read/search reference and export every example without repository paths, a package manager, Python, a browser or another runtime. Network isolation and its cleanup have explicit evidence. |
| Graphical workflow | F1 and a visible Reference button open a separate reader; read-only pages, search, topic selection and history work. Opening an example creates a new editable project copy and preserves existing editor text. No automatic source execution. |
| Terminal workflow | F1, `:docs TOPIC`, `:search TEXT` and `:example ID` expose the same reference/examples and preserve the current document. |
| Examples and learning | Every declared sample case executes on the final candidate with expected stdout/stderr/exit and generated-file assertions; the guide follows these exact source files. Include successful and recoverable-failure cases, Unicode, multi-module file processing, cleanup and Windows UI. |
| Regressions | Shared workbench model, host, diagnostics, TUI, session/project and first-run GUI workflows continue to pass on the same candidate. |
| Resource limits | Entire PE file at most 12 MiB, measured against the 10 MiB aim; packed/decoded/per-resource/count limits enforced by generator and runtime. |
| Source distribution | Generators, authored contracts, sample fixtures, structured metadata and generated resources are registered in source inventory/release plan and pass read-only checks. |

## Evidence and completion

Keep machine reports in an ignored evidence directory with exact commands,
return codes, candidate identities and actual failures. A blocked or failed gate
cannot be replaced by a source scan or a pass from another executable. Document
any unsupported platform/mode honestly rather than treating it as coverage.

Mark the milestone complete only when this complete set passes together.
GitHub checks must run on commits/pull requests and allow manual dispatch;
local checks do not imply that a hosted run or release has happened.

## Reproduce the complete gate

From `OpenC-1.0`, choose a fresh evidence directory and run:

```powershell
python scripts/refresh_reference.py --check
python compiler/selfhost/register_sh29_sources.py --check
python compiler/selfhost/verify_sh29_final.py --freeze-source --output build-output/z29/proof/freeze
python compiler/selfhost/bootstrap_sh28.py --generations 3 --output build-output/z29/proof/bootstrap
python compiler/selfhost/verify_sh29_final.py --compiler build-output/z29/proof/bootstrap/candidate/stage3/openc.exe --bootstrap-report build-output/z29/proof/bootstrap/bootstrap-result.json --source-freeze build-output/z29/proof/freeze/source-freeze.json --output build-output/z29/proof/matrix
```

The final runner has no subset/skip switches. Its machine result is
`build-output/z29/proof/matrix/final-matrix.json`; a nonzero exit or any failed
gate leaves qualification incomplete. Temporary exact-program Windows Firewall
rules require administrator rights on the qualification host. The hosted
Windows workflow runs that strict gate; ordinary product use requires no such
privilege. The isolation helper records creation, active verification and
cleanup without changing unrelated rules or network profiles.
