# Maintained OpenC programs

The authored acceptance targets are:

```text
A_COMPUTATION       Core values, modules, aggregates, enum switch, checked arithmetic
B_FLOW_OWNERSHIP    status/out, resources, ownership movement, scope cleanup
C_UNSAFE_BOUNDARY   typed storage, raw pointers, unsafe, safe wrapper
D_HOSTED_CLI        minimum Hosted console and process-argument behavior
E_NATIVE_OUT_POINTER Native out-pointer boundary example
```

Each original A–E directory contains canonical `.p` source, an `openc.project.json`, and an expected-result record.

The first five project directories are retained. The historical four-program
qualification covered A through D; E is the additional Native-boundary example.
Execution claims belong to the recorded release/test revision, not this directory
list. Each project includes its own expected-result record.

## SH-37 everyday programs

- [Streaming text filter](SH37_TEXT_FILTER/README.md): byte-preserving stdin/stdout, optional ASCII uppercase.
- [Recursive folder search](SH37_FOLDER_SEARCH/README.md): bounded UTF-8 file search with reparse-point avoidance.
- [Supervised task runner](SH37_TASK_RUNNER/README.md): explicit executable/arguments, timeout, separate bounded output and child exit code.

These three projects use public libraries only. Their shared native/script
success and failure scenarios are in `compiler/selfhost/verify_sh37_programs.py`.
See [SH-37 qualification](../docs/SH37_QUALIFICATION.md) for the complete
same-binary gate; a component report alone is not milestone completion.

`tests/run_maintained.py` verifies expected exit codes and Hosted output. Check
the target in each project manifest before building: retained Linux target
context does not establish a qualified Linux backend. Start from the
[reference](../docs/REFERENCE.md) and [capability map](../docs/CAPABILITIES.md)
to choose a supported workflow.
