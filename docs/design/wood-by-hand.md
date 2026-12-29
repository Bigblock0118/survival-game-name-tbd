# Wood and tools by hand

First draft on main (pull request PRNUM), the second half of the last small crafts in [hands-on crafting](../roadmap/hands-on-crafting.md).
Block picked "Build it as planned" on a card (2026-12-29).

## What the player does

The same as [hand moves](hand-moves.md): hold left click and go from mark to mark, on the ground, or held up with R where the craft allows it.

| Work | Crafts | What the player sees | What can come out worse |
|---|---|---|---|
| Hew and shave | beam, post, rafter, wall log, map slabs, bow staves, mallet and club handles, shaft of the spindle | the round, dark timber turns flat and pale behind the gold mark | a skipped place stays rough or thick |
| Split and saw | split and sawn planks, wedges, bow staves | the wedge goes in, the split runs along, the halves part | nothing |
| Carve | mallet, club, tongs, yoke, shields, trough, hive, box trap, spout | the wood that has to go is dark, and falls away mark by mark | nothing |
| Lay, seat and peg | log and plank blocks, floor, stairs, ladder, framed walls, brush wall, bark panel | each board, log or rung goes where its mark is | nothing |
| Lash and wrap | door, shutter, box, pack frame, pack saddle, shields, harpoons, leister, club grip | the cord goes round in turn | a skipped place stays loose |
| Mend | three digging sticks re-pointed, the spade re-edged, a new flake in the stone knife | the worn part is cut off and the fresh one shows | a skipped place costs a little more quality |

- The log hive has no quality, so its places go in any order.
- Each craft keeps its stages, strokes, tools, uses and time.

## Which crafts (53)

`data/hand_moves/wood.json`, all with a `"piece"`: 48 made things and five mendings.
The plan's table says 51; this is the list as built.

## How it is built

- Drawn by `PieceMoveModels` from outlines in the data file's `forms`, as stone, bone and copper are ([stone and bone](stone-and-bone.md), "How it is built").
- `LOOKS` there gained the words for wood: `hew_down`, `shave_to`, `carve_to`, `cut_in`, `wedge_in`, `saw_along`, `slide_on`, `knock_on`, `lay_down`, `peg_in`, `bind_on`, `stretch_on`, `press_on`, `dress` and `rub_over`.
  Each uses a way of changing the piece that was there already.
- A part of a form with `"cut": true` sinks into what lies under it: the hollow of a trough, a mortise, a bored hole.
- A first board or log that is laid in place starts a little askew, so its own stroke shows.

## Tests

`tests/smoke_wood_moves.gd`: all of them listed, each made from its first place to its last through the authority, and places skipped.
`tests/smoke_hand_moves.gd` looks at and aims at every place of every craft.
