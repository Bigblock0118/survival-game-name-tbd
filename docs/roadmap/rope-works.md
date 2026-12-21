# Rope works: ladders, bridges and hoist pulleys

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

## Where it comes from

- **Decided (Block, question 1560, 2026-12-21):** rope gets haulers, pulleys, bridges and ladders.
  Haulers were already built (rope lashes longer logs onto a travois or sledge, `docs/roadmap/cordage.md`); this file plans the other three.
- Asked for with it (Block, through the open question cards, 2026-12-21): voxel-style art shown as a preview before it goes in; every item with its icon, placed model and ground item; co-op kept working through the authority; small pull requests, each with the smoke test passing.
- The belt pulleys of the mechanical power thread (`DriveTrain`, `belt_pulley`) carry turning power; the hoist pulley here lifts loads, and is its own item and system.

## The three parts, in build order

1. **Rope ladders.**
   **Built (first draft, branch `claude/project-thread-6oha0z`):** a rope ladder (two ropes, ten stick rungs, 4 m) pegged on firm ground at an edge and let down over it; walk into it to climb, W and S up and down, Space lets go, up past the top steps you onto the ledge; E at the top rolls it up.
   You can't climb carrying more than 25 kg or with a hauler hitched (question 1741).
   Design: `docs/design/rope-works.md`; smoke step `smoke_rope_ladders`; preview `/mnt/project-files/previews/rope-works/rope_ladder_v1.png`.
   **Next:** Block's OK of the ladder preview.
2. **Rope bridges.**
   Not started.
   The plan: a deck of slats on ropes strung between two anchors across a gap, walkable, sagging in the middle; how it is anchored and built is in questions 1742 and 1743.
3. **Hoist pulleys.**
   Not started.
   How the pulley works is open: question 1740, on a card to Block (recommended: a pulley on a beam, branch or pole tripod lifts a hook with a log, a basket or goods; a second pulley lifts twice the weight, slower; ladders take light loads only).

## Open questions

Questions 1740 to 1749: [q1740-rope-works](../questions/q1740-rope-works.md).
