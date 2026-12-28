# Hand moves, slice 1: the first day's tools (pull request 1091)

Asked for by Block (2026-12-28): "work on ways to make all crafting an actual player process beyon just clicking".
Built to his answers to questions 109101 to 109103; the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/hand-moves.md`](../design/hand-moves.md).

## What changed

- 18 crafts are worked place by place instead of by holding a button until a count ends: stake, two snares, deadfall, six torches, three fire drills, stone and ground axes, stone adze, stone knife and stone-tipped spear.
- On the ground the piece is drawn as it is worked: points form, bark comes off, notches open, cord winds round wrap by wrap, pitch covers it.
- In the hands the piece is held up while R is held, and looking around moves the right hand over it.
- A wrap done out of turn sits loose and lowers the quality a little; no piece is ever lost by it.
- From skill 20 a stroke covers two places and from 55 three.

## Measured

Played through in the real game with mouse and key events: stake 3.3 s (3.5 s with the held button before), snare 4.2 (4.4), fire drill from two sticks 7.3 (7.7), pitch torch 7.7 (7.0).
That run also showed the crosshair box lying over the piece, so while a piece is worked the box is short and sits just above the hotbar.

## Choices that are mine, not Block's

- Which looks have to be done in order (winding, rolling, bending, the noose).
- The view stays still while R is held in the hands, so the same mouse movement can move the hand.
- The numbers in questions 109105 to 109107, as built until a playtest.
- The harpoon, sickle, leister and arrows still count swings; they come after Block has tried these.

## Tests

`tests/smoke_hand_moves.gd` (new).
No save version change: a piece begun before keeps its progress.
