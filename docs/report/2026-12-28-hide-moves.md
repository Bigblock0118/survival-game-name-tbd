# Hand moves, slice 2: hides and clothes (pull request 1127)

Carries on [slice 1](2026-12-28-hand-moves.md) to Block's answers to questions 109101 to 109103; the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/hand-moves.md`](../design/hand-moves.md).

## What changed

- 106 crafts are worked place by place instead of by holding a button: scraping, dehairing, brain-tanning and cutting strips for every animal's skin, and the fur, leather and cloth clothes, bags, waterskin, bedroll, liners and blanket.
- A skin lies on the ground in its own shape and colours, and each patch changes as it is worked: red flesh to clean skin, hair to bare hide, wet with brains, then soft.
- Sewn things are cut out along a dark line and the rest of the skin falls away, then the seams are laced and sewn along the edge.
- Staying on a clean patch while scraping or dehairing warns once and then wears it thin, which costs what a loose wrap does (question 109103).
- One more skin or garment is a line in `data/hand_moves/hides.json`.

## Choices that are mine, not Block's

- Scraping, rubbing, stretching and cutting out go in any order; cutting a strip, lacing and sewing go in turn.
- How long the scraper may rest on a clean patch, and how near a mark counts on a big hide: questions 112701 and 112702, as built until a playtest.
- The leather drive belt and the leather bellows still count swings; they belong to the slice for machines.

## Tests

`tests/smoke_hand_moves.gd`: every listed craft has its places and changes with each stroke, and a hare pelt is scraped, warned about and worn thin.
No save version change: a piece begun before keeps its progress.
