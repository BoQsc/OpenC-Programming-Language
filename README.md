# OpenC

OpenC is a safe-by-default systems programming language with a self-hosted compiler, standard library, and executable conformance suite.

1. [Full developer reference](OpenC-1.0/docs/REFERENCE.md) — language, libraries,
   tools, [Foundations](OpenC-1.0/docs/FOUNDATIONS.md) and
   [Engineering practices](OpenC-1.0/docs/ENGINEERING_PRACTICES.md).
2. [Practical guide](OpenC-1.0/docs/PRACTICAL_GUIDE.md) — runnable native, script
   and eval tasks through all eight canonical examples.

Use the [capability map](OpenC-1.0/docs/CAPABILITIES.md) for the supported target,
bundled interfaces and execution-mode boundaries.

The canonical development tree is [`OpenC-1.0/`](OpenC-1.0/). The compiler and
tooling release is [1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0), completing SH-29;
the Core language level remains 1.0. The release includes the offline developer
reference and desktop/Explorer integration. See the [exact qualification record](OpenC-1.0/VERIFICATION_STATUS.md)
for source and binary identity; later documentation edits do not inherit it.
The qualified binary deliberately retains `--version` text `OpenC 1.1.0` and
an embedded publication page with the old 1.1.0 snapshot; use the release hash
for identity.

Source code uses the `.p` extension. See the [license policy](OpenC-1.0/LICENSE_POLICY.md) for the 0BSD software, CC0 documentation, and separately licensed third-party material.
