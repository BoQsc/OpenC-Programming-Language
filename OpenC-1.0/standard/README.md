
# OpenC component specifications

```text
core/          current normative Core development authority
hosted/        Hosted 1.0 work area; not yet normative-final
freestanding/  Freestanding 1.0 work area; not yet normative-final
native/        Native/ABI work area; separate from Core
tooling/       tooling/diagnostics component status
```

Core, Hosted, Native and Tooling each contain a current component document.
Read them through the [developer reference](../docs/REFERENCE.md) and use the
[capability map](../docs/CAPABILITIES.md) for implementation and target scope.
Core and Hosted have Windows reference execution evidence. Native boundary
implementation and internal Windows ABI audits exist, while independent ABI
review and other Native-provider targets are separate qualifications.
Freestanding remains outside the supported release target.

Historical candidate labels inside component documents identify their source
lineage; they are not current compiler publication status. See the
[publication record](../release/PUBLICATION_STATUS.md). Editorial reference
navigation does not change normative rules or the [authority order](../AUTHORITY.md).
