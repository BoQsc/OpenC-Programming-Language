# SH-38 — friendly scripting and automation foundations

Status: **accepted; standards-integrated; qualification pending**. The parent
integrated the selected Core/Hosted/Tooling contracts, recorded by
[OP-CHANGE-0002](../../changes/0002-friendly-scripting/CHANGE.md). Component
implementation and exact-binary qualification are not a release claim; this
packet remains `qualified: false` until the complete matrix establishes support.

- [Proposal and public behavior](proposal.md)
- [Rationale](rationale.md)
- [Compatibility](compatibility.md)
- [Security and failure boundaries](security.md)
- [Parallel implementation plan](implementation_plan.md)
- [Authored qualification obligations](qualification.json)
- [Fixtures and independent oracles](fixtures/README.md)
- [Exact-binary completion contract](../../docs/SH38_QUALIFICATION.md)

The canonical construction spelling is `text(...)`. Commas separate ordered
arguments; they are not a concatenation operator. Text `+`, `join(...)` and
`concat(...)` are not new SH-38 convenience spellings. Existing qualified APIs
remain compatible.

Core retains all 466 rule identities and 174 grammar productions. The former
`SH38-*` labels are proposal obligation IDs, not invented Core authority IDs.
Only a complete frozen-source qualification report establishes implementation
support. Scaffold unit tests alone do not establish networking capacity or
milestone completion.
