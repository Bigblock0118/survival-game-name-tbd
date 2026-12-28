# Stone, bone, antler, shell and tusk by hand (pull request NNNN)

The first half of slice 4 of hands-on crafting, built to the short plan Block approved on a card ("Build it as planned", 2026-12-28).
It carries on the [pitch and paint crafts](2026-12-28-pitch-moves.md); the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/stone-and-bone.md`](../design/stone-and-bone.md).

## What changed

- 71 crafts are worked place by place instead of by holding a button: the 15 stone moulds, querns, crushing stones, anvils, millstones, whetstones, slates, stone blocks, the fat lamp, the maul, ground axe and adze heads, flakes, points and scrapers, the re-edging of stone tools, and everything made of bone, antler, shell and tusk.
- High spots stand up until they are struck, hollows open along their outline, bone is cut to its shape, points thin along the edge, beads and slates come apart.
- Striking a flat place again warns, then leaves a dent; a place left out of a hollow, a rubbed face or an edge stays rough and costs a little quality.
- Re-edging a stone tool costs a little more quality for each place left uneven, on top of what it always cost.
- The field guide's page on working by hand covers them, and the first stone slab and the first bone each give a tip.

## Measured

TIMES

## Different from the plan

- Nothing dents on the fat lamp, the stone blocks and the shell beads: they carry no quality to lower.
- Dents only happen where high spots are knocked down, not while a hollow or a dish is chipped.

## Tests

`tests/smoke_stone_moves.gd`: all 71 are listed, a dent warned about and made, a mould with a place skipped, a bone tool, an edge renewed evenly and unevenly, and the stone blocks.
`tests/smoke_hand_moves.gd`: every place of all 71 can be aimed at and changes what is seen.
No save version change: only looks and the order of places changed, and a piece begun before keeps its progress.
