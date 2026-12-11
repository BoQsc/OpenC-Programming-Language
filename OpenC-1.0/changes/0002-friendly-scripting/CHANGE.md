# OP-CHANGE-0002 — friendly scripting and automation foundations

## Source proposal and status

Source: `OP-PROP-0002`, `proposals/0002-friendly-scripting/`.
Owner-selected scope accepted; the parent explicitly integrated the current
Core, Hosted and Tooling contract text. **Implementation qualification remains
pending**. No release, full-matrix pass or new target is claimed by this record.

## Compatibility and affected versions

Additive compiler/library/tooling work for `1.4.0-dev.SH38` and the current
development Core/Hosted/Native/Tooling contracts. Existing declarations,
shadowing, ownership, checked status/out and ordinary call arity remain intact.
Existing detailed APIs remain available. No dynamic second language, text `+`,
implicit ordinary text coercion or user-defined variadic syntax is introduced.

## Normative patch

- `OPENC-LEX-TYPEQUALIFIER-001`: explicit predeclared `text` construction use,
  without rebinding the type word.
- `OPENC-CALL-COUNT-001`: designated standard closed typed families remain tied
  to actual selected standard declarations, not name strings or arbitrary
  replacement modules.
- `OPENC-TEXT-CONVERT-001`: ordered primitive/text construction, 0–256 parts,
  1 MiB result, explicit formatting and failure/publication policy; Core needs
  no source-visible formatting-provider import.
- `standard/hosted/OpenC_Hosted_Current.md`, section 11: facade, checked failures,
  bounded data/network/task/document/binary facilities and evidence boundaries.
- `standard/tooling/OpenC_Tooling_Current.md`, section 10: entry forms, native
  scripts, diagnostic/source context and shared execution behavior.

These are rewrites/extensions of existing authority, not nine new `SH38-*`
Core rules. The latter labels remain proposal obligations. All **466** active
Core rule IDs and **174** grammar productions remain. Existing word plus
call-suffix grammar expresses the construction; proposal EBNF is explanatory
only. This decision avoids silently changing strict conformance cardinalities.

## Implementation and fixture patch

The parent owns compiler declaration/call lowering, native/VM providers,
SDK integration and version/resource generation. The scripting track supplies
native file routes, dependency closure and original-source mapping. Independent
library/network/task/document/binary tracks supply public bodies and verifiers.
The proposal's implementation plan defines ownership and integration boundaries.

Authored fixtures include ordinary declaration shadowing, trusted SDK versus
replacement module behavior, text arity/result/type limits, raw IEEE values,
minimal Core provider independence, compile failure without effects, failure
cleanup and native argv/streams/source mapping. Seven maintained programs and
all retained compiler/library/ABI/cache/bootstrap/resource/performance checks
remain mandatory. Component passes are not a full qualification record.

## Migration and review evidence

Scripts may use the automatic typed `system.script` facade; ordinary Core can
import it explicitly. An intentional six-empty-module legacy builtin-provider
profile retains qualified Core-style behavior and does not implicitly load
incompatible typed facade bodies. Real module replacements retain their
ordinary signatures and shadowing contracts.

The owner approved the complete expanded SH-38 scope and canonical `text(...)`
construction. The parent explicitly selected reuse of the existing three Core
IDs and existing 174-production grammar, with Hosted/Tooling section additions.
This accepted record documents that decision; it does not invent independent
external review or execution evidence.

## Integration checklist

- [x] Selected normative Core/Hosted/Tooling text explicitly integrated by parent.
- [x] No added/retired Core ID or new grammar production; compatibility recorded.
- [x] Proposal and accepted-change packet record the same authority decision.
- [ ] Registry, indexes, manifests and generated resources consistently refreshed.
- [ ] All implementation/failure/ownership behavior passes its complete suites.
- [ ] Seven acceptance programs and independent network load qualify.
- [ ] Pinned twenty generations/fixed point and full 72-group exact-binary matrix pass.
- [ ] Complete single binary remains under 12 MiB with unchanged compiler guards.

Only the exact-source qualification record defined in
`docs/SH38_QUALIFICATION.md` can close the remaining evidence obligations.
