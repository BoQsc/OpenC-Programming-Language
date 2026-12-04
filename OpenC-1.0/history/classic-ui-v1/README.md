# Classic UI v1 snapshot

This is the historical workbench immediately before Design v1. The maintained
compiler uses the new design; the old presentation is not a second live backend.

- `openc.exe` is the exact prior single-file compiler, 9,893,376 bytes.
- `manifest.json` binds the executable and source archive by SHA-256.
- `source.zip` preserves the UI/backend/content sources and project membership,
  including the then-uncommitted combined status-bar work.

For source reconstruction, check out the manifest's `base_commit` in a separate
directory and overlay `source.zip` at the `OpenC-1.0` root. Build with the native
bootstrap procedure in `compiler/selfhost/build_sh28.py`. Other compiler inputs
come from that base commit. Do not overlay this archive onto active development.

Software remains 0BSD; original art remains CC0-1.0. This binary is a historical
development snapshot, not a newly published release or a current qualification.
