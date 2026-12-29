# Stone, bone, antler, shell and tusk by hand (pull request 1196)

The first half of slice 4 of hands-on crafting, built to the short plan Block approved on a card ("Build it as planned", 2026-12-28).
It carries on the [pitch and paint crafts](2026-12-28-pitch-moves.md); the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/stone-and-bone.md`](../design/stone-and-bone.md).

## What changed

- 71 crafts are worked place by place instead of by holding a button: the 15 stone moulds, querns, crushing stones, anvils, millstones, whetstones, slates, stone blocks, the fat lamp, the maul, ground axe and adze heads, flakes, points and scrapers, the re-edging of stone tools, and everything made of bone, antler, shell and tusk.
- High spots stand up until they are struck, hollows open along their outline, bone is cut to its shape, points thin along the edge, beads and slates come apart.
- Striking a flat place again warns, then leaves a dent; a place left out of a hollow, a rubbed face or an edge stays rough and costs a little quality.
- Re-edging a stone tool costs a little more quality for each place left uneven, on top of what it always cost.
- The field guide's page on working by hand covers them, and the first stone slab and the first bone each give a tip.

## Measured

All 71 were played from start to end in the real game with mouse events, by a beginner, against the held button before.
Each took within 1 s of what it took before, except the arrowhead, spear point, scraper, burin and flakes, which were made without the optional pressure flaking and so were shorter.

| Craft | By hand | Held button before |
|---|---|---|
| Axe mould | 14.8 s | 14.0 s |
| Socketed axe mould | 26.3 s | 26.0 s |
| Crushing stone (sandstone) | 12.0 s | 12.6 s |
| Saddle quern (sandstone) | 17.5 s | 18.0 s |
| Millstones | 28.3 s | 28.0 s |
| Grooved stone maul | 15.3 s | 15.8 s |
| Ground axe head | 67.4 s | 68.0 s |
| Ground adze head | 56.3 s | 57.0 s |
| Hafted axe re-edged | 3.4 s | 4.0 s |
| Bone awl | 5.6 s | 6.1 s |
| Bone needle | 11.1 s | 11.2 s |
| Antler pick | 8.3 s | 8.8 s |
| Antler fish hooks | 7.9 s | 8.3 s |
| Shell beads | 14.6 s | 15.5 s |

## Different from the plan

- Nothing dents on the fat lamp, the stone blocks and the shell beads: they carry no quality to lower.
- Dents only happen where high spots are knocked down, not while a hollow or a dish is chipped.

## Tests

`tests/smoke_stone_moves.gd`: all 71 are listed, a dent warned about and made, a mould with a place skipped, a bone tool, an edge renewed evenly and unevenly, and the stone blocks.
`tests/smoke_hand_moves.gd`: every place of all 71 can be aimed at and changes what is seen.
No save version change: only looks and the order of places changed, and a piece begun before keeps its progress.
