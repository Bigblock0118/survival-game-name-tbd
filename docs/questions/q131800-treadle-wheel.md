# Questions 131800 to 131809: treadle spinning wheel

Follow-ups from building the iron-age treadle spinning wheel (Block, question 1562 (a), 2026-12-21; pull request 1178, carried as pull request 1318, which renumbered its questions 117801 and 117802 to 131801 and 131802; `docs/design/spinning-and-weaving.md`).
See "Open questions" in `ROADMAP.md` for the rules.

## Tuning numbers

- Iron working parts: **1 wrought iron bar** forged hot into 1 `iron_flyer` (`forge_iron_flyer`, smithing shape `[[1, 2], [1, 2], [1, 2], [2, 2, "hole"], [1, 2], [1, 2], [1, 2]]` with 1 bend).
- Frame recipe: **5 planks, 2 poles, 3 sticks, 1 `iron_flyer`, 1 cordage** (metal adze or axe hub gate, same as the great wheel).
- Speed: **`stroke_s` 0.30 s, `strokes` 3** (0.90 s per thread at quality 50, twice as fast as the great wheel's 4 turns at 0.45 s = 1.80 s).
- Plying twine: **`ply_strokes` 2** (0.60 s per twine, vs the great wheel's 3 turns at 0.45 s = 1.35 s).
- Quality multiplier: **`q_mult` 1.15** (vs the great wheel's 1.08).
- Reach: **`reach_m` 2.2 m** (same as the great wheel).
- Distaff capacity: **4 slots**, accepting the same fibres and thread as the great wheel.
- Wear: none on the wheel itself yet (matches the great wheel).

**As built until a playtest (Block's rule, 2026-12-24).**

## Open questions for Block

131801. **Should the treadle wheel keep its separate forged part (`iron_flyer`), or use existing iron stock (wire/nails/bar) straight in the wheel recipe?** Built: a dedicated `iron_flyer` forged hot from 1 wrought iron bar on an anvil (`forge_iron_flyer`), refusing copper and bronze bars, so the player visits the forge and shapes the crank/flyer before building the wheel.
        Options: (a) **keep the forged `iron_flyer` part** (recommended: gives the treadle wheel a distinct iron-age forging step and reuses the smithing minigame); (b) forge the iron crank/flyer inside a stage of the wheel recipe itself; (c) take plain iron bar/wire directly with no dedicated forging recipe.
131802. **What should "both hands free to draft the fibre" let the player do while the treadle wheel runs?** Built: the plainest reading reusing `SpinningWheels` directly — standing at the wheel with an empty hand and holding right click spins faster and finer than the great wheel, with no extra off-hand or multitasking rule yet.
        Options: (a) **keep holding right click with an empty hand** (recommended until a playtest asks for more: simple, matches the great wheel, zero extra input); (b) let the player spin while holding an item in the off-hand (unlike the drop spindle and great wheel, which need both hands); (c) let the player tap to start a hands-free run for a single thread while standing beside it.
