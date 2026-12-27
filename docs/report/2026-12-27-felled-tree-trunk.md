# Felled tree: no second falling log

Block saw, in the promo footage, a second log texture that kept falling apart from the real log after a tree was felled (2026-12-27).

- Cause: a felled birch or oak is drawn going over from its art-pack model. The model's trunk bark and its leaves were one mesh, so after the real log showed, the whole mesh, trunk included, sank into the ground as the crown faded. The trunk looked like a second log falling through the real one. Trees built from parts (no pack model) already dropped their trunk when the log showed.
- Fix: `EntityViews._model_above_cut` splits the model into a trunk mesh (surfaces reaching down to the ground) and a crown mesh. The trunk is removed when the log shows, like the built trees' trunk.
- Test: `tests/smoke_felling_model_trunk.gd`.
- No save version change.
