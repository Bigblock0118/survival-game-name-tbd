# Carrying a full basket or box (2026-12-27)

Built for Block (question 95505 (a), 2026-12-27; pull request 960; plan in `docs/roadmap/mod-inspired-features.md`, design in `docs/design/storage.md`).

- Shift+E at a placed storage basket, plank box or storage jar lifts it whole, with what is in it, up to 40 kg (`Lifting`, `carry.lift` in `data/items.json`).
- While it is carried both hands are busy: tools, E, eating and drinking wait, you walk slower by its weight, and sprinting, ladders, swimming, boarding a boat and hitching a hauler are refused.
- Right click sets it down where you aim, Shift+E just ahead; right click at a hauler or boat sets it on board as cargo (two on a plank sledge, one on the others), lifted off again from the open panel.
- Deep water, a big jump, a fall that hurts and dying set it down where you are, never lost; nothing inside breaks (question 96002).
- It is drawn in your arms in first person and on other players (`LiftViews`), and on haulers and boats as cargo.
- Fixed on the way: `Haulers.load_kg` counted a hauler's grid contents twice.
- Questions: 96001 (key, Shift+E kept) and 96002 (nothing breaks, kept) answered by Block on cards; 96003 and 96004 are tuning numbers as built until a playtest.
- No save version change: a lifted container is kept in the player's dictionary, which old saves simply lack.
- Tests: `tests/smoke_lifting.gd` (found step); `tests/golden/target_hints.txt` rewritten for the storage basket's new Shift+E line only.
