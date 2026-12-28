# Craft cues: showing how a craft starts

First draft on branch `claude/project-thread-64t4ic` (pull request 1144), part of [the plan](../roadmap/craft-cues.md) (asked for by Block, 2026-12-28; questions 114401 and 114402).
This is an early draft that may change; a branch that changes it updates this file.

## What the player sees

- **Join cue:** with one part of a two-handed join in hand, the off-hand free and the other part carried, the crosshair says "Hold R: Join with ...".
  With an unfinished piece in hand it names the next join instead ("Bind the head tight with cordage").
  It is a quiet line under the crosshair when nothing else is there, and a line in the crosshair box when one is up.
  It follows Options, "Next-step hints".
- **R takes the part:** pressing R moves the carried part into the off-hand, and the held R joins the two (question 114401).
  When the join can't be made yet (no tool to carve the socket), nothing moves and the reason is said.
  F and the off-hand work as before.
- **Faint part:** with Tip help on, a piece lying on the ground whose current stage uses a part shows that part, faint, resting on it.
  Clay formed by hand is left out, since it shows its next piece in gold itself (`ClayForm.applies`).
- **Rock spot:** with Tip help on and a hard cobble in hand, the solid rock under the crosshair takes a gold square where the blow lands.

Tip help is Options, Gameplay, off by default; the faint part and the rock spot follow it (Block, question 114402).

Only joins made part by part in the hands (`in_hands: joins`: hafted tools, the spear, arrows, darts) and unfinished pieces give the join cue.
Every other recipe can also be laid down and picked from a list, and a cue for each would be up almost all the time with a stick or cordage in hand.

## How it is built

- `JoinPartner` (`scripts/gameplay/join_partner.gd`): the carried part that would join, and the move into the off-hand.
  It runs inside `request_hand_work`, so co-op needs no new request.
- `JoinCue` (`scripts/ui/join_cue.gd`): the quiet line; `InteractionHints` puts the same words in the box.
- `GhostPart` (`scripts/entities/ghost_part.gd`): the faint part, from the item's ground model with one shared material.
- `RockMark` (`scripts/ui/rock_mark.gd`): the gold square, drawn with the aim highlight.

## Tests

`tests/smoke_craft_cues.gd`.
