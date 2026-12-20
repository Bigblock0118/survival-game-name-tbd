# Inventory, off-hand and carrying (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Picking up set-down things (asked for by Block after the 2026-12-19 playtest; Block chose hold E on a card): **hold E** (`TakeUp.HOLD_S`, 0.4 s) on a placed thing picks it up whole with what is in or on it (`request_take_up`, `TakeUp`).
  It works on laid workpieces, unlit fires (their tinder and wood), woodpiles, placed storage, drying racks, tubs, mortars, compost bins, traps, empty hives, sluices and set-down lights.
  What is inside comes into the inventory first, as far as it fits, and the thing itself last, so nothing is dropped: a big basket is emptied into your slots and then picked up, a small one comes up full, a rack's bark comes off and then the rack.
  It never takes a burning fire, a charcoal mound, a hive with bees, a hitched hauler or an animal, and never throws away a half-knapped or half-carved workpiece (that stays a choice in its panel).
  On these, a tap of E acts when E comes up (so the hold can be told apart); looking away cancels; the HUD's work bar fills while E is held, and the target box shows "Hold E".
- Inventory:
  - A 6-slot hotbar, a container worn on the back, eight wear slots for clothing (see HUD below), and an off-hand slot (`offhand:0`, `Hands`; asked for by Block): F swaps the held item into it.
    It holds any item not marked `two_handed` in `data/items.json`, and while it is full, two-handed work (swinging, throwing or shooting a two-handed tool, knapping, hewing, wedges, weaving, felling and splitting, marking or touching up a map) is refused: blocked rather than slowed (decided by Block).
    Carving with a flake or knife and other one-handed work stay open.
    It is not in `Inventory.AREAS`, so crafting and counting skip it; it still weighs and drops on death.
  - Full blocks stack to 16, partial blocks (cells) to 64, tools to 1.
  - Stacks merge when the item, quality tier and every part's material and condition match (`Inventory.same_kind`).
  - Bundles (Block, question 820, after the 2026-12-19 playtest): an item marked `"bundle": true` in `data/items.json` (sticks, firewood, kindling and wood scraps; Block, question 821) stacks across trees and quality tiers when its wood is as dry: one stack each for green, dry (dead or seasoned, `Fires.wood_dry`) and punky.
    The stack keeps a tally of its pieces by tree and state (`"mix"`, only while it holds more than one kind) and its one part is always a real piece from the tally (the front one), so fire, drills and crafting read a real tree and state; its quality is the pieces' average (`Bundles`).
    Pieces leave in a fixed order (the front kind, then the most common), and laying a stick down to carve brings the best one for carving to the front (`Bundles.best_for_crafting`).
    A fire or a woodpile first brings the worst one for carving to the front (`Bundles.worst_to_front`, the lowest `craft_values`; decided by Kyle, question 822), so the good wood is kept for crafting.
    A bundle seasoning in a woodpile turns every piece in it seasoned.
  - Container size is the main carrying limit.
    Weight only slows you down.
    The HUD's load bar shows the exact weight against the heaviest load (`HUD.load_text`; Block, Q2).
