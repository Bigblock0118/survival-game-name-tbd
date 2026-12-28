# Red ochre and pyrite on stone (2026-12-28)

Asked for by Kyle: the deposits should spawn on stone, with the new models from the art pack Kyle handed over.

- **On stone:** ochre seams and pyrite nodules came up on the grass round the limestone outcrops.
  They now come up only on the outcrops' bare rock (`where: outcrop` in `data/plants.json`, before `outcrop_edge`), never on a chert stone's block.
  An ochre seam in a cave no longer lies on a clay patch.
- **As many as before:** the bare rock is a smaller area than the ring of grass was, so the densities went from 0.5 to 0.8 (ochre) and 0.15 to 0.23 (pyrite).
  The smoke test's world has 468 seams and 129 nodules.
- **Models:** two voxel models each, with far sprites baked from them; before, both were crossed sprites at every distance.
  The pack's models were mounds, and Kyle asked for them flatter to the rock.
  Ochre is now a thin red vein with an orange edge, pyrite a brown stain with flat brass cube faces in it, 3 cm high at most, in the pack's colours (`tools/plants/limestone_deposits_models.py`).
- **Dug out:** a dug deposit leaves a faint stain on the rock until it shows more (a `dug` stage with its own models).
  A picked sphagnum cushion's far sprite now lies as low as its near model.
- **Aiming:** the box a deposit is aimed at by covers the patch, 0.7 m across and 0.12 m high (`box_m` in `data/plants.json`).
- **Save version:** what the seed generates changed, so the save version goes up when the pull request is made ready; older worlds won't load.
- **Checks:** `tests/smoke_ochre_pyrite.gd`.
