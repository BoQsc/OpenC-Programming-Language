# Compatibility

- Existing Core syntax, declaration rules, status proof, ownership and ordinary
  `build`/`run` entry behavior remain authoritative.
- `text(...)` is additive construction syntax; `text` remains a type. Existing
  qualified `text.*` library access is not removed or repurposed.
- Automatic facade bindings apply only to script entries. Ordinary Core code
  explicitly imports `system.script` and calls qualified exports. Prelude
  fallback must not override user declarations or relax local shadowing rules.
- Print/println/write multipart support uses typed compiler lowering or a
  properly specified typed argument-pack facility, not general untyped varargs.
  Argument evaluation order and failures are consistent in all execution modes.
- No default argument syntax, implicit number-to-text assignment, text addition,
  truthiness or hidden dynamic object protocol is added.
- Existing checked I/O APIs remain available. Direct-return convenience failure
  explicitly opts into a declared checked boundary; it is not recoverable status
  failure silently converted into a catchable exception.
- Native compilation of scripts is explicit `build --script`; it does not guess
  from source shape or replace the ordinary `main` ABI.
- Runtime faults invalidate affected sessions as in the earlier script contract.
  Previously committed external effects remain real; reset is not rollback.
- HTTPS may use the supported Windows provider. No new target, sidecar runtime,
  downloaded engine or weakened certificate policy follows from convenience.
- General callbacks/closures and async syntax, rich Office engines, arbitrary
  machine-code execution, server TLS, HTTP/2 and WebSockets are not implicit
  extensions of this packet.
- The 12 MiB executable limit and current-source compiler memory guards do not
  change. Source packages/reference resources must disclose exact supported
  modes, limits and failure/ownership contracts rather than infer them from names.

The parent explicitly integrated the selected contracts in the current Core,
Hosted and Tooling authorities. OP-CHANGE-0002 records the integration and its
remaining implementation/qualification obligations. No Core rule ID is added
or retired and no grammar production is added. Registry/authority/generated
resource consistency remains an exact-source matrix obligation, not a passing
claim inferred from acceptance metadata.
