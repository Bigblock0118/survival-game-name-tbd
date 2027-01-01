# Stone, bone, antler, shell and tusk: worked by hand

First draft on main (pull request 1196), part of [hands-on crafting](../roadmap/hands-on-crafting.md).
The plan was approved by Block on a card ("Build it as planned", 2026-12-28).
This is an early draft that may change; a branch that changes it updates this file.
It covers 74 crafts, listed in `data/hand_moves/stone.json`.
Knapping a stone to its outline (`docs/design/ground-stone.md`, the knapping grid) stays as it is and can still break; this covers the steps after it.

## What the player does

They are worked like [hand moves](hand-moves.md): hold left click and go from mark to mark.

| Work | Crafts | What the player sees | What can come out worse |
|---|---|---|---|
| Knock high spots down | crushing stones, anvils, rubbing stone, axe and adze heads | each spot stands up from the face, then lies flat and pale | striking a flat place again dents it |
| Chip a hollow along its outline | the 15 moulds, the millstone's eye | a dark outline; the hollow opens behind the gold mark | a skipped place stays shallow |
| Chip a dish | querns, mortar, fat lamp | the face sinks, deepest in the middle | nothing |
| Rub | moulds, querns, anvils, whetstones, bone points, ground heads | rough stone turns even and smooth, the axe head shines | a skipped place stays rough or dull |
| Strike, whittle, snap or grind to shape | points, scraper, bone and antler tools, hooks, beads, slates | the part that has to go is dark, and falls away mark by mark | nothing |
| Flake or grind an edge | points, scraper, flakes, re-edged tools, ground heads, tusk scraper | the blunt dark edge turns thin and pale | a skipped place stays uneven |
| Score, split, drill | whetstones, bone, tusk, hooks, needles, beads | a line cut from mark to mark; the halves part | nothing |
| Strike blades off, prise splinters out, lay stones, twist rods on | flakes, antler blanks, stone blocks, the maul's handle | whole parts come off or go on, one a mark | a skipped rod sits loose |

- **Dents:** the first stroke on a flat place only warns; the next dents it, once a place (`HandMoves.wear`).
- **Re-edging** a stone tool costs the quality the recipe says, and a little more for each place left uneven (`Crafting.repair_loss`); the preview shows it.
- **No quality, nothing to spoil:** the fat lamp, the four stone blocks and the shell beads carry no quality, so none of their steps goes in order or dents.
- Marks have a dark line round them here, or they are lost on bone and pale stone.

## How it is built

- `PieceForms` (`scripts/entities/piece_forms.gd`): outlines seen from above, in centimetres, as ovals, boxes, polygons and lines, turned into small columns.
  They live in the data file's `forms`.
- `PieceMoveModels` (`scripts/entities/piece_move_models.gd`): what each stage starts from, where its marks lie and which columns belong to each; worked out once a stage and kept.
  `LOOKS` says which way each look changes the piece, `NEEDS` what a stage has to name for it.
- `PiecePlaces` (`scripts/entities/piece_places.gd`): the ways marks are laid out: round a rim, over the pieces, or as far apart as they fit when a cut is too short for them.
- `PieceWork` (`scripts/entities/piece_work.gd`): what a place worked does to its columns.
- The colours are the stock's own, so a granite quern is granite and a flint point is flint.
- Looks only: the steps, times, tools, uses and what comes out are the recipe's, and saves are unchanged.

## Adding one

A line in `groups` of `data/hand_moves/stone.json`: `recipes`, the `piece` it starts as, the column size `v` in cm when it isn't 1.25, and a look for each stage with the `form` it is worked to or the lines `at` which it is worked.
A look can be given its own `hint` there.
`PieceForms.validate` refuses an entry that doesn't fit at startup.
A craft whose outcome has no quality takes no look with `order` or `wears` (`tests/smoke_stone_moves.gd` checks it).
Tests: `tests/smoke_stone_moves.gd` for the rules, `tests/smoke_hand_moves.gd` for aiming at every place.
