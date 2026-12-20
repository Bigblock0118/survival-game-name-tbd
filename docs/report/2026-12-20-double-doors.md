# Double doors and paired shutters (2026-12-20)

Asked for by Block: "2 doors placed side by side create double doors that open and close together, same goes for shutters."
Branch `claude/project-thread-b3g8sq`.

- Doors and shutters gained a `hinge` property (left, right); a right-hinged piece swings open on the other side of its block, and its model is drawn mirrored (`ModelMeshes.MIRROR`).
- Two doors, or two shutters, side by side in the same wall line, facing the same way and set the same, pair up when the second is placed (or when a lone one is shut beside a lone shut one): hinged on their outer sides, they open and shut together with E on either leaf (`Doors.pair_of`, `pair_up`).
- A lone door works as before; a third leaf beside a pair hangs alone; taking one leaf down leaves the other alone.
- Saves keep the hinge by its block state name; older saves load every door hinged on the left, as before, so `SaveSystem.VERSION` is unchanged.
  Co-op needs nothing new: placing and E already go through the authority and the blocks sync.
- Gaps over doors and shutters (Block's markup on the first previews): the pack models' boards stop 2 to 5 cm short of their corner posts, so panels, doors and shutters are now fitted by their boards (`PieceModels.body`) and the post tips trimmed (`body_cut`); this closes the gaps above doors and shutters and the thin seams between side-by-side wattle and bark panels and paired shutters.
- Tests: `tests/smoke_double_doors.gd` (step `smoke_double_doors`); `test_walls` now expects 64 plank door states (the hinge doubled them).
- Field guide: the building page says how double doors pair.
- Open questions 1280 to 1282 (cellar door count, mixed materials, choosing a lone door's hinge).
