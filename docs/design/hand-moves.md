# Hand moves: working a piece place by place

First draft on branch `claude/project-thread-pldxbi` (pull request 1091), slice 1 of [the plan](../roadmap/hands-on-crafting.md) (asked for by Block, 2026-12-28; questions 109101 to 109104).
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
- **Practice:** one stroke covers more spots as the skill grows (question 109102).

## Which crafts

`data/hand_moves.json`: stake, both snares, deadfall, the six torches, the fire drills, hafted stone and ground axe, stone adze, stone knife and stone-tipped spear.
Every other steps recipe still counts held swings.

- `recipes`: a **look** for each of the recipe's stages, the `rods` it is drawn as, and the `head` set on the end.
- `looks`: the move each belongs to (cut, tie, fit, mix ...), its hint in the crosshair box, and `order` when it goes in turn.
- `pace`, `rough_loss`, `rough_floor`: tuning numbers (questions 109105 to 109107).

To move another recipe over, add its entry; a stage that needs a new look adds it to `looks`, `HandMoveModels.LOOKS` and `HandMoveModels._apply`.
`HandMoves.validate` refuses an entry that doesn't match its recipe at startup.

## How it is built

- `HandMoves` (`scripts/gameplay/hand_moves.gd`): which spots are done, what a stroke does, how many it covers, loose places and their quality line.
  The spots done are a list of indexes in the order worked, kept beside the hits: `spots` on the workpiece, or in the hands' job (`HandAssembly`); it is cleared when the stage ends, and `rough` counts the loose places for the whole piece.
- `HandMoveModels` (`scripts/entities/hand_move_models.gd`): where the spots lie, which one an aim line is on (`aim`, forgiving by `snap`), the marks, and the piece's mesh as it is now, one shared-material mesh a piece.
- `HandJoinView` (`scripts/player/hand_join_view.gd`): the piece held up in the hands and the moving hand.
- The spot travels with the swing: `request_swing`'s target has `spot`, and `request_hand_work(pid, spot)`.
  The authority refuses a spot that is done or doesn't exist (reason `spot`, no message, tried again at once).
  A swing with no spot (a trip hammer, a test) works the next one.
- Tool wear and practice count each spot worked, so a practised stroke costs and teaches what its spots did before.
- Saves: a piece begun before this keeps its hits, counted from the first spot on, so the save version is unchanged.
- Co-op: spots live on the workpiece, so everyone sees each place change; a stroke at a spot a friend just did is refused and the sweep goes on.

- The crosshair box is short and sits just above the hotbar while a piece is worked (`HandMoveHints`, `HUD.target_bottom`), beside the messages on a small window, so it never covers the piece.
  It names the stage, what to do, and how many places are loose so far.

## Measured

Played in the real game with mouse and key events turning at most 3 radians a second, against the time the held button took: stake 3.3 s (3.5), snare 4.2 s (4.4), fire drill from two sticks 7.3 s (7.7), pitch torch 7.7 s (7.0).

## Tests

`tests/smoke_hand_moves.gd`: the rules, that every listed recipe has its spots and marks and changes with every stroke, a stake on the ground and an axe in the hands.
