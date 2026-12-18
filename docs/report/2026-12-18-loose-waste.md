# Loose waste falls away in knapping and carving (2026-12-18)

Asked for by Kyle: when knapping or carving went right round the outline, a corner of stock that was no longer joined to the piece still had to be struck off, so the piece didn't finish.

- `Crafting.drop_loose` runs after every strike: stock not joined side to side to any outline cell falls away, and the strike's result carries `loose`.
- `Workpieces.strike` says "A loose piece of waste falls away." when that happens and the piece isn't finished yet.
- The field guide's crafting page says so.
- Smoke test: new step `test_loose_waste` checks knapping (hand axe) and carving (digging stick): the last strike finishes the piece, the cut-off waste falls, only the outline is left, and untouched stock loses nothing.
