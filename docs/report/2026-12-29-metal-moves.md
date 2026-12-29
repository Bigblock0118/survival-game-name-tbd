# Copper and bronze by hand (pull request NNNN)

The second half of slice 4 of hands-on crafting, built to the short plan Block approved on a card ("Build it as planned", 2026-12-28).
It carries on the [stone and bone crafts](2026-12-28-stone-moves.md); the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/copper-by-hand.md`](../design/copper-by-hand.md).

## What changed

- 37 crafts are worked place by place instead of by holding a button: the 13 hafted copper and bronze tools, the chisel, awls, fish hooks, beads, the small blade, nails, rivets, wire, hinge straps, the pot, and all re-edging.
- A cast edge is hammered thin and rubbed bright from one end to the other; a lump or a bar grows longer or flatter under each blow.
- Heads are slotted, seated, glued and bound in the hands with the mouse, as stone axes are, and keep the bright edge made on the ground.
- A place left out stays blunt, dull or thick and costs a little quality; copper grows brittle by blows as before.
- Copper pieces being worked are the colour of the finished copper tools, and bronze ones are bronze.
- The field guide's page on working by hand covers them, and the first casting, nugget or bar gives a tip.

## Measured

All 37 were played from start to end in the real game with mouse events, by a beginner, against the held button before.

| Craft | By hand | Held button before |
|---|---|---|
| Copper awl | 11.0 s | 10.2 s |
| Copper fish hooks | 9.0 s | 9.4 s |
| Small copper blade | 10.8 s | 11.2 s |
| Copper nails | 10.1 s | 10.4 s |
| Copper wire | 10.5 s | 10.8 s |
| Copper chisel | 6.7 s | 7.2 s |
| Copper axe re-edged | 2.9 s | 2.4 s |
| Bronze sword re-edged | 4.3 s | 4.8 s |
| Riveted copper pot | 14.8 s | 14.0 s |

The hafted tools take two parts: on the ground the copper axe 8.6 s and the bronze sword 15.3 s, then 11 to 13 s in the hands with the pitch and cordage changed over, about the 21 to 25 s the held button counted for both.

## Tests

`tests/smoke_metal_moves.gd`: all 37 are listed, a bar grows under the hammer and hardens as before, an edge with a place skipped, the axe from casting to finished tool with the pitch left out, a re-edged axe, and the metals' colours.
`tests/smoke_hand_moves.gd`: every place of all 37 can be aimed at and changes what is seen.
No save version change: only looks and the order of places changed, and a piece begun before keeps its progress.
