# Common runtime source

This directory contains the retained portable C ABI runtime used by earlier
bootstrap/generated-C paths. It is not the required runtime provider for normal
builds with the released Windows x86-64 native compiler. Current runtime emission
lives in [compiler/selfhost/source](../../compiler/selfhost/source/), including
[backend_native_runtime.p](../../compiler/selfhost/source/backend_native_runtime.p).

Use the [developer reference](../../docs/REFERENCE.md),
[capability map](../../docs/CAPABILITIES.md) and
[current qualification runbook](../../docs/SH28_QUALIFICATION.md) for current
product scope and reproduction. External Python verification tools may still be
used by CI; they are not child dependencies of a normal `openc build`.

## Historical bootstrap layers

```text
runtime/source/openc/runtime/*.d
    legacy D bootstrap/reference runtime

runtime/common/source/openc_runtime.[ch]
    retained C ABI runtime for historical generated-C/bootstrap paths
```

The C ABI layer and Windows provider were exercised by earlier standalone
compiler milestones. That historical role does not make them dependencies of
the later first-party x64/PE32+ backend. The D layer remains optional audit and
reproduction material. Neither layer defines OpenC semantics independently of
the [current Core standard](../../standard/core/OpenC_Core_Current.md).

See the [runtime overview](../README.md) for the distinction between current
emitted support and retained platform providers. No fresh C/D provider execution
or additional platform qualification is claimed by this documentation update.
