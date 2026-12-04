# Maintained OpenC programs

The authored acceptance targets are:

```text
A_COMPUTATION       Core values, modules, aggregates, enum switch, checked arithmetic
B_FLOW_OWNERSHIP    status/out, resources, ownership movement, scope cleanup
C_UNSAFE_BOUNDARY   typed storage, raw pointers, unsafe, safe wrapper
D_HOSTED_CLI        minimum Hosted console and process-argument behavior
E_NATIVE_OUT_POINTER Native out-pointer boundary example
```

Each directory contains canonical `.p` source, an `openc.project.json`, and an expected-result record.

There are five project directories in this tree. The historical four-program
qualification covered A through D; E is the additional Native-boundary example.
Execution claims belong to the recorded release/test revision, not this directory
list. Each project includes its own expected-result record.

`tests/run_maintained.py` verifies expected exit codes and Hosted output. Check
the target in each project manifest before building: retained Linux target
context does not establish a qualified Linux backend. Start from the
[reference](../docs/REFERENCE.md) and [capability map](../docs/CAPABILITIES.md)
to choose a supported workflow.
