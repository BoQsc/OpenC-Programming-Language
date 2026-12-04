# OpenC artwork

Original artwork and icon assets in this directory are dedicated under
CC0-1.0, following the repository LICENSE_POLICY.md. Software that generates
or loads assets follows the repository's 0BSD software license.

`design-v1/source/` preserves the transparent PNG masters regenerated from
the owner's supplied workbench design using the built-in image generator.
`design-v1/prompts.json` records every final prompt. `reference.png` preserves
the supplied design. No third-party icon pack is included.

The build derives compact premultiplied pixel resources from these masters;
the executable loads them from its own image, without sidecar icon files.
Run `python scripts/generate_workbench_icons.py --check` to reject stale data.
Install the authoring-only dependency with
`python -m pip install -r scripts/requirements-workbench.txt`.
The runtime has no Python or Pillow dependency. `scripts/refresh_reference.py`
also generates/checks the icons, and source releases include the PNG masters.
