# Red ochre and pyrite on stone (2026-12-28)

Asked for by Kyle: the deposits should spawn on stone, with the new models from the art pack Kyle handed over.

- **On stone:** ochre seams and pyrite nodules came up on the grass round the limestone outcrops.
  They now come up only on the outcrops' bare rock (`where: outcrop` in `data/plants.json`, before `outcrop_edge`), never on a chert stone's block.
  An ochre seam in a cave no longer lies on a clay patch.
- **As many as before:** the bare rock is a smaller area than the ring of grass was, so the densities went from 0.5 to 0.8 (ochre) and 0.15 to 0.23 (pyrite).
  The smoke test's world has 468 seams and 129 nodules.
- **Models:** two voxel models each, with far sprites baked from them; before, both were flat crossed sprites at every distance.
  The models come out of `tools/plants/limestone_deposits_models.py` cell for cell as in the pack.
- **Dug out:** a deposit that has been dug lies low until it shows more, and its far sprite now does the same as its near model (sphagnum's too).
- **Save version:** what the seed generates changed, so the save version goes up when the pull request is made ready; older worlds won't load.
- **Checks:** `tests/smoke_ochre_pyrite.gd`.
