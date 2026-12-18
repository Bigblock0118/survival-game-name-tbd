# Inventory, off-hand and carrying (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Inventory:
  - A 6-slot hotbar, a container worn on the back, eight wear slots for clothing (see HUD below), and an off-hand slot (`offhand:0`, `Hands`; asked for by Block): F swaps the held item into it.
    It holds any item not marked `two_handed` in `data/items.json`, and while it is full, two-handed work (swinging, throwing or shooting a two-handed tool, knapping, hewing, wedges, weaving, felling and splitting, marking or touching up a map) is refused: blocked rather than slowed (decided by Block).
    Carving with a flake or knife and other one-handed work stay open.
    It is not in `Inventory.AREAS`, so crafting and counting skip it; it still weighs and drops on death.
  - Full blocks stack to 16, partial blocks (cells) to 64, tools to 1.
  - Container size is the main carrying limit.
    Weight only slows you down.
    The HUD's load bar shows the exact weight against the heaviest load (`HUD.load_text`; Block, Q2).
