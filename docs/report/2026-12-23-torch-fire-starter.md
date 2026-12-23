# 2026-12-23: lighting a torch with a fire starter

Asked for by Block: "should be able to light it with a firestarter".

- A torch or lamp pushed into the ground (or set in a cairn or marker stick) lights from a fire drill, bow drill or pyrite nodule: hold LMB on it while carrying tinder (`TorchLighting`, `scripts/gameplay/torch_lighting.gd`).
- It takes the strokes that tinder would take on a fire, pyrite keeps its striker and dry tinder rules, one tinder is used up, and rain in the open refuses it.
- The crosshair box on a torch or lamp set down shows the hold-LMB line with strokes and seconds, or why not; the hold ring fills as you drill.
- The snuff messages and the field guide's "Torches and lamps" page say how.
- Test: `tests/smoke_torch_lighting.gd` (step `smoke_torch_lighting`).
- Question 3160 answered by Block: the torch is set in the ground first (as built).
