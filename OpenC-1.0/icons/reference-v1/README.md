# Reference Design v1 icons

Artwork: CC0-1.0. Integration software: 0BSD.

Each of the thirteen transparent PNG masters in `source/` was separately
regenerated with `image_gen.imagegen` using the supplied `reference.png`.
`prompts.json` retains the exact final prompts and source paths.
The blue book, app mark, arrows, search, open-example, topics, more, page, close,
related-link, ready and splitter-grip assets are all generated, not SVG substitutes.

Run `python scripts/generate_workbench_icons.py` from the project root.
It retains the masters unchanged, downsamples production icons, validates alpha,
premultiplies BGRA, verifies codec round trips and emits the embedded P resource.
`manifest.json` records source and pixel hashes and compressed byte counts.
Run the same command with `--check` to detect drift.

Night mode reuses the editor's alpha-preserving dark-stroke recoloring.
Blue and green semantic accents remain colored; there is no second stale icon set.
All production pixels are embedded in the single executable.
