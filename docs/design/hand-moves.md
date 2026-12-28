# Hand moves: working a piece place by place

First draft on main (slice 1: pull request 1091; slice 2, hides and clothes: pull request 1127; slice 3, clay: pull request SLICE3), part of [the plan](../roadmap/hands-on-crafting.md) (asked for by Block, 2026-12-28; questions 109101 to 109104).
This is an early draft that may change; a branch that changes it updates this file.

## What the player does

- A stage of a listed craft has one **work spot** for each of its hits, so it takes the same time as when the button was held.
- **On the ground:** hold left click and sweep from mark to mark.
  The next spot is gold, the later ones pale, the one aimed at white; each spot changes as it is worked.
  Between marks nothing swings and the hold goes on; after a second on no mark the player is told once where to aim.
- **In the hands:** while R is held the piece is held up before the camera in the left hand, and the mouse or the pad's right stick moves the right hand over it instead of turning the view.
- **Order:** winding, rolling, bending and leading a noose go in turn; a spot worked before an earlier one sits loose.
  Cutting, coating and fitting go in any order.
- **Loose places** lower the quality a little and never lose the piece (question 109103).
- **Hides:** the spots cover the whole skin in rows, in any order, and each patch takes the look of what it becomes.
  Staying on a patch that is clean already for 0.8 s warns once and then wears it thin (`wears` looks: scraping and dehairing); each thin patch costs what a loose place does, once, and sweeping over clean patches costs nothing.
- **Sewn things:** the pattern's outline is drawn on the skin and cut out, the rest falls away, then its seams are laced and sewn along the edge in turn.
- **Clay:** a heap is worked patch by patch until it is one colour; bricks and moulds are pressed to shape and hollows cut, in any order.
  Walls that go up (the furnace lining and shaft, brick and mud-brick blocks, the chimney's stones) go in turn, and a place built before the one under or before it is uneven.
- **Practice:** one stroke covers more spots as the skill grows (question 109102).

## Which crafts

`data/hand_moves.json`: stake, both snares, deadfall, the six torches, the fire drills, hafted stone and ground axe, stone adze, stone knife and stone-tipped spear.
`data/hand_moves/hides.json` (slice 2): 106 hide, leather and cloth crafts: scraping, dehairing, brain-tanning, cutting thongs, and the cloaks, wraps, mitts, hats, tunics, leggings, moccasins, waterskin, belt, pouches, sack, bedroll, liners and blanket.
`data/hand_moves/clay.json` (slice 3): 37 clay crafts: cob, daub, straw clay, mud bricks, fireclay and its bricks, lime mortar, plaster and chalk limewash, the eleven clay moulds and the clay cores, the furnace lining, shaft and tuyere, wattle and daub, mud-brick and brick blocks, the chimney, and breaking up a fired pot or bowl.
Coil pots were aimed at already and stay as they are ([pottery](pottery.md)); the framed walls' daub waits for the carpentry slice.
The leather drive belt and the bellows are left to the slice for machines.
Every other steps recipe still counts held swings.

- `recipes`: a **look** for each of the recipe's stages, the `rods` it is drawn as, and the `head` set on the end.
- `looks`: the move each belongs to (cut, tie, fit, mix ...), its hint in the crosshair box, and `order` when it goes in turn.
- `pace`, `rough_loss`, `rough_floor`: tuning numbers (questions 109105 to 109107).

A slice's own file in `data/hand_moves/` has `looks`, `shapes` (patterns as rows of letters: `#` the piece, `a` the laced edge, `b` the sewn seam) and `groups`, which give many recipes the same `stages` and `sheet` (`hide` for the skin itself, or a shape).

A clay craft names what it starts as (`clay`: lump, panel, pot, bowl or brick) instead of rods or a sheet, and its stages can name `as` (whose colours the mix takes), `shape` (`o` a hollow, `p` a peg hole), `h`, `set` (the bricks or stones laid, from `sets`: x, z, width, depth in 2 cm columns, course), `bed`, and `r`, `tall` and `sides` for a wall in rings.

To move another recipe over, add its entry; a stage that needs a new look adds it to `looks`, `HandMoveModels.LOOKS` and `HandMoveModels._apply`.
`HandMoves.validate` refuses an entry that doesn't match its recipe at startup.

## How it is built

- `HandMoves` (`scripts/gameplay/hand_moves.gd`): which spots are done, what a stroke does, how many it covers, loose places and their quality line.
  The spots done are a list of indexes in the order worked, kept beside the hits: `spots` on the workpiece, or in the hands' job (`HandAssembly`); it is cleared when the stage ends, and `rough` counts the loose places for the whole piece.
- `HandMoveModels` (`scripts/entities/hand_move_models.gd`): where the spots lie, which one an aim line is on (`aim`, forgiving by `snap`), the marks, and the piece's mesh as it is now, one shared-material mesh a piece.
- `HideMoveModels` (`scripts/entities/hide_move_models.gd`): the same for a craft with a `sheet`: the skin's squares come from its own ground model, so every animal's hide keeps its shape and colours; the squares, spots and which spot owns which square are worked out once a stage and kept.
- `ClayMoveModels` (`scripts/entities/clay_move_models.gd`): the same for a craft with `clay`: the piece is a field of columns with a colour and a height each; a stage has the field it starts from and the one it ends in, and each patch switches over when its spot is done, while bricks and rings add up one on the other.
  A stage's stuff (sand, more clay) shows in the heap from its first stroke on, when it is taken from the player.
- `HandJoinView` (`scripts/player/hand_join_view.gd`): the piece held up in the hands and the moving hand.
- The spot travels with the swing: `request_swing`'s target has `spot`, and `request_hand_work(pid, spot)`.
  The authority refuses a spot that is done or doesn't exist (reason `spot`, no message, tried again at once).
  A swing whose target also has `over` is a stroke on a clean patch (`HandMoves.wear`).
  A swing with no spot (a trip hammer, a test) works the next one.
- Tool wear and practice count each spot worked, so a practised stroke costs and teaches what its spots did before.
- Saves: a piece begun before this keeps its hits, counted from the first spot on, so the save version is unchanged.
- Co-op: spots live on the workpiece, so everyone sees each place change; a stroke at a spot a friend just did is refused and the sweep goes on.

- The crosshair box is short and sits just above the hotbar while a piece is worked (`HandMoveHints`, `HUD.target_bottom`), beside the messages on a small window, so it never covers the piece.
  It names the stage, what to do, and how many places are loose so far.

## Measured

Played in the real game with mouse and key events turning at most 3 radians a second, against the time the held button took: stake 3.3 s (3.5), snare 4.2 s (4.4), fire drill from two sticks 7.3 s (7.7), pitch torch 7.7 s (7.0).

## Tests

`tests/smoke_hand_moves.gd`: the rules, that every listed recipe has its spots and marks and changes with every stroke, a torch on the ground, a hare pelt scraped and worn thin, mud bricks and a furnace lining, and an axe in the hands.
