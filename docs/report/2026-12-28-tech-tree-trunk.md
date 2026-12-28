# Report: the tech tree as a trunk (draft)

Asked for by Block, 2026-12-28, from his build 6 check sheet: "its too difficult to follow the tech tree through progression".
He chose "A, plus B's path on click" on a card from three mock-ups (`previews/tech-tree-follow/`).

## What changes

- Only tools, materials and stations are boxes (the trunk); finished goods are off by default and listed under the box that opens them.
- One line per real need: plain materials such as cordage are named in the box, and a tool gets a line only when it is the one thing a box has.
- Columns follow how many steps a box is from the start, so a column holds boxes of one depth, not 45 unrelated ones.
- Tapping a box lights its way back to what the player has, and the panel under the tree lists that way in doing order.
- This replaces Block's answers to questions 91701 (finished goods on by default) and 91702 (lines from every tool).

## Status

First draft on branch `claude/project-thread-e20aeo` (pull request 1031): the trunk tree, the era stripes and the way-there list are built, and the tech tree smoke step passes.
Waiting for Block's or Kyle's look at the drawing (it changes how the game is drawn).
Pictures made with the software renderer draw the box text blurred (the same on main), so the look of the text is judged on a real card.
