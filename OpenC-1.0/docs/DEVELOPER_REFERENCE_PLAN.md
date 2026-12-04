# SH-29 — developer reference and capability discovery

Status: **SH-29 complete and published in [1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0)**.
All ten single-candidate gates in [SH29_QUALIFICATION](SH29_QUALIFICATION.md),
including strict offline execution, passed in [run 47318807845](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/47318807845)
on qualified source `3b1f3f4`, tree-identical to merge/release `6138b56`.
The [qualification record](../VERIFICATION_STATUS.md) identifies the exact binary
and retained 1.1.0 labels. Later documentation edits do not inherit qualification.
The work order and maintenance requirements below remain applicable.

SH-30 extends these requirements with [two reading paths](SH30_QUALIFICATION.md):
[Full Reference](REFERENCE.md) first and [Practical Guide](PRACTICAL_GUIDE.md)
beside it. The generated guides share canonical sources/results with the
Foundations and Engineering Practices reference. The priorities below describe
the SH-29 work order; SH-30's navigation order is Full Reference, then Practical
Guide, with capability boundaries available from both.

## Priority and entry points

The first audience includes proficient developers deciding what OpenC can do
and looking up exact behavior. The primary navigation order is:

1. **Capabilities and availability** — supported features, public interfaces,
   target/mode restrictions, missing facilities and preview/release boundaries.
2. **Complete reference** — language, library and tool contracts, indexed for
   direct lookup. Learning chapters are not a prerequisite.
3. **Practical recipes and complete examples** — solve specific tasks using
   reference entries, with expected output and failure paths.
4. **Progressive learning** — guided projects and beginner explanations.

Current entry points are [REFERENCE](REFERENCE.md),
[CAPABILITIES](CAPABILITIES.md), and the generated
[API catalog](reference/API_CATALOG.md).

## Reference work

- Index all Core chapters, grammar, operators, diagnostic IDs and target rules.
- Cover every supported public module, function overload, type, field and
  constant. Preserve exact `own`, `ref`, `out`, `unsafe` and result contracts.
- Explain parameter meaning, return values, failure behavior, encoding,
  ownership/lifetime, target restrictions and relevant execution modes.
- Keep compiler-private runtime hooks and raw metadata distinct from public
  library contracts.
- Document compiler/project commands, evaluation/session limits, generated
  artifacts, errors and deployment behavior.
- Link declarations and rules to maintained examples and actual evidence.

The generated declaration catalog is an inventory baseline. It is not, by
itself, completion of all explanatory API documentation or execution coverage.

## Generated resources and freshness

Generation and drift detection are completion requirements, not later cleanup.
Store each fact once in its authoritative source and derive repeated reference
tables, indexes and packaged resources from it. Keep explanations, design
rationale and examples authored and reviewed; generation must not invent
behavior, support guarantees or missing contracts.

| Resource | Authority and generation requirement | Current state |
| --- | --- | --- |
| Public API declarations | Library project registration and exported source declarations; preserve overloads, parameter modes, public fields and source links. | Generator and `--check` available. |
| Language and diagnostic lookup | Core rulebook, grammar and rule/diagnostic metadata; derive navigation and validate identities and cross-references without rewriting normative rules. | All 21 chapters, grammar and 466 rule/diagnostic identities are generated and validated. |
| Commands, flags and shortcuts | Shared structured descriptors consumed by command/help interfaces and reference generation; validate dispatch and UI bindings against them. | Canonical command descriptors produce runtime help; parser/dispatch/UI drift is rejected. Practical tool contracts remain authored. |
| Capability and availability tables | Explicit target, mode, bundle-membership and qualification records; join declarations to evidence for the same source revision. Missing evidence stays unqualified. | Capability records and module/bundle membership are derived from maintained authorities; source presence does not confer qualification. |
| Examples and recipes | Canonical executable sample files plus expected-result fixtures; include source rather than maintaining copied snippets, and capture verified output from the documented candidate. | Eight canonical examples, 20 declared cases, generated inclusion/export manifests and candidate execution checks are implemented. |
| Navigation and search | Maintained topic metadata and authored reference pages; generate contents, stable topic/API/diagnostic IDs, search index and link maps. | Topic/alias/search indexes and related-topic links are generated; API/diagnostic aliases carry UTF-8 section offsets. |
| Embedded reference and templates | Allowlisted canonical content and generated indexes; generate compressed resources and their origin/hash/size manifest from the same inputs used outside the binary. | The SH-29 reference and example files are integrated into the bounded content bundle; no external runtime dependency. |
| Version and publication summaries | Versioned qualification/publication records and asset manifests; generate repeated factual summaries without overwriting immutable release history. | Generated publication metadata consumes the verified canonical publication record; historical release prose remains immutable history. |

Every generator must declare its inputs and outputs, have a documented refresh
command, and provide a read-only `--check` mode. Output must be deterministic
with defined UTF-8/LF normalization, stable ordering and no timestamps,
machine-specific paths or network-dependent content. Track input identities,
generator/schema versions and content hashes where resources are packaged.
Reject missing, duplicate, orphaned or unexpected entries instead of silently
dropping them. Generated files identify their producer and are not hand edited.

Use one generation pipeline for repository, web and offline presentations.
Build the offline resources before compiling the candidate; check the same
candidate's decoded content, topic links, examples and search behavior. Enforce
decoded/packed resource bounds and the **12 MiB complete executable limit**.
Additional authoring tools must not become runtime dependencies of the binary.

CI must fail on stale committed outputs and incomplete coverage. It must not
silently regenerate them into a passing state. Trigger freshness checks when
authoritative inputs, generators or manifests change, and retain manual
dispatch. Before completion, demonstrate that changing an exported API, command,
diagnostic, sample or bundled page makes its corresponding check fail, and that
regeneration restores a clean check. Verify repeat generation is identical.

## Correct existing documentation

Replace outdated current-facing claims in place. In particular, normal native
builds no longer depend on D, generated C or TinyCC; SH-27 and the published
SH-28 and SH-29 releases are completed milestones. Workbench refinements in
1.2.0 are released; keep later unpublished refinements labelled as previews. Do not silently promote old candidate metadata or alter
immutable publication evidence. Preserve useful historical records under
explicit historical context and link current records from their entry points.

Correct links, examples and status summaries together so readers do not receive
contradictory answers from the README, library docs, roadmap and release pages.

## Search and offline access

The same maintained sources feed repository navigation and the integrated
offline reader. The reader provides an index, search, topic/API links,
diagnostic lookup and examples that open in a separate editor. GUI F1 and a
visible Reference button preserve the existing editor. The terminal reference
view scrolls complete pages and returns to the unchanged source with Escape.
`openc docs` exposes direct CLI lookup and example export/open commands.

Decompression/resource bounds are explicit: at most 128 resources, 256 KiB
decoded per resource, 2 MiB decoded in total and 512 KiB packed in total. The
complete resulting executable retains the **12 MiB hard limit** and 10 MiB aim.

## Examples and learning, after the reference foundation

Build complete programs for argument handling, Unicode text, file processing,
report output, multi-module projects, resource cleanup and small Windows
applications. Use real available APIs; missing operations become explicit
implementation work, not invented sample syntax. Introduce script/evaluator
conveniences with their own mode boundaries alongside native equivalents.

## Completion gates

- Every supported capability has a discoverable reference and evidence link;
  unsupported or experimental areas are explicit.
- Every public declaration has generated inventory coverage, and every
  supported API entry has explanatory contract coverage.
- All mechanically derivable reference resources have authoritative inputs,
  deterministic generators and read-only drift checks. CI detects changed
  declarations, commands, diagnostics, examples and bundled pages; local links,
  anchors, coverage and diagnostic references are checked.
- Complete executable examples build and run with expected results against the
  same candidate they document. Illustrative fragments are labelled.
- An experienced user can locate features and precise rules without entering
  a beginner course; a newcomer can later finish a useful guided project.
- The offline reference/search/example workflow passes on a copied-alone
  candidate under 12 MiB before claiming single-binary documentation complete.

## Maintenance checks available now

From `OpenC-1.0`, run `python scripts/refresh_reference.py` to refresh the API
catalog, reference resources and compressed bundle. Use its read-only
`--check` mode in CI. After deliberately changing commands/options/UI bindings,
review and explicitly register descriptors with
`python scripts/generate_sh29_reference.py --refresh-commands`; normal
generation never silently accepts such changes.

`python scripts/check_reference_docs.py` validates maintained links/headings.
`python scripts/test_sh29_reference_generation.py` demonstrates deterministic
generation and negative drift probes in an isolated tree. Register new authored
and generated paths with `python compiler/selfhost/register_sh29_sources.py`,
then run its `--check` form before freezing the final candidate. Structural
checks do not confer runtime or release qualification.

The reference workflow in `.github/workflows/openc-docs.yml` runs on matching
pushes and pull requests and can be dispatched manually. It also checks the
existing embedded bundle with
`python compiler/selfhost/sh28_generate_content.py --check` from `OpenC-1.0`.
It also runs the complete reference pipeline and negative probes. The separate
`.github/workflows/openc-sh29.yml` bootstraps and runs the full qualification
contract against one frozen binary on matching pushes/pull requests or manual
dispatch. Neither workflow publishes a release. Local results do not imply a
hosted run has passed.
