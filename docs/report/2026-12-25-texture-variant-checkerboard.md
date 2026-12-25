# Sand and other two-look blocks no longer drawn as a checkerboard (2026-12-25)

Kyle saw the sea bed under shallow water drawn as a grey checkerboard.

- Cause: on `main`, `ChunkMesher._hash` multiplied x, y and z by three odd primes and XORed them, so its lowest bit was just the parity of x + y + z.
  `_layer` picks a material's look variant as `hash % count`, so any material with two variants (sand, grass top, dirt, granite) alternated them block by block.
  Main's `sand_1` and `sand_2` differ in tone (mean 189 against 206, `sand_2` paler and greyer), so flat sand showed a regular checkerboard; under the sea at night it read as grey squares.
- Fix: the hash's bits are folded and mixed (two multiply-xorshift rounds), so each block picks its variant at random; about half take each, and side by side blocks match half the time.
  Only the look changes: no save, generation or data change.
- Check: found smoke step `smoke_texture_variants` (the old hash fails its second check: no neighbours matched).
- Rendered on lavapipe at a shallow sea bed (seed's nearest shore), day and night: `main` shows the checkerboard; with this fix the two tones mix at random, a patchwork instead of a pattern.
  With Codex's sand art (pull request 628) on top, as in the all-PRs test copy, the sand is even.
- Codex's draft pull request 628 (Block's sand art) also evens out the two sand tones; the two fixes work together and don't touch the same files.
