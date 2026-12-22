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
   **Built (first draft, on main):** a rope ladder (two ropes, ten stick rungs, 4 m) pegged on firm ground at an edge and let down over it; walk into it to climb, W and S up and down, Space lets go, up past the top steps you onto the ledge; E at the top rolls it up.
   You can't climb with a hauler hitched.
   **Decided (Block, questions 1741, 1744 and 1745, 2026-12-21):** any load climbs, only slower the heavier it is; climbing tires you like sprinting; other players see a climbing pose, hands on the rungs.
   Built and merged in PR 419 (preview `/mnt/project-files/previews/rope-works/climb_pose_v1.png`).
   Block OK'd the look (2026-12-21: "those look good").
   Design: `docs/design/rope-works.md`; smoke step `smoke_rope_ladders`; preview `/mnt/project-files/previews/rope-works/rope_ladder_v1.png`.
   Merged in PR 398 (2026-12-21).
2. **Rope bridges.**
   **Built (first draft, on main; merged in PR 412, 2026-12-21):** set two posts or trees side by side at each end of a gap and right-click a rope onto one at each end: a bridge of planks or poles on two ropes with hand ropes, up to 12 m, sagging a little, is strung between them from the rope and slats you carry (about a rope and two slats a metre); you walk across it; E at either end takes it down for the parts.
   **Decided (Block, questions 1742 and 1743, 2026-12-21):** posts or trees at the ends, built in place from carried rope and slats; two side by side at each end with the deck between them, after Block's preview markup showed one post in the way.
   Design: `docs/design/rope-works.md`; smoke step `smoke_rope_bridges`; preview `/mnt/project-files/previews/rope-works/rope_bridge_v2.png`.
   Block OK'd the look (v2 preview, 2026-12-21: "That looks much better").
3. **Hoist pulleys.**
   **Built (first draft, on main; merged in PR 412, 2026-12-21):** a pulley block hung under a beam or ledge with a rope down to a hook; goods or a log on the hook, hauled up by holding the left mouse button (sneak to let down); a second pulley makes a block and tackle that lifts twice the weight at half the speed.
   Design: `docs/design/rope-works.md`; smoke step `smoke_hoists`; preview `/mnt/project-files/previews/rope-works/hoist_v1.png`.
   Block OK'd the look (hoist preview, 2026-12-21: "That looks good").
   **Decided (Block, questions 1746 and 1747, 2026-12-21):** a pole tripod you set up anywhere (three poles and a lashing; over open ground, a pit or a well); hauling tires you like sprinting.
   Built and merged in PR 419 (preview `/mnt/project-files/previews/rope-works/hoist_tripod_v1.png`).
   Block OK'd the look (2026-12-21: "those look good").
   **Decided (Block, question 1740, 2026-12-21):** a hoist with a hook: a pulley hung from a beam, branch or pole tripod lifts a hook with a log, a basket or goods; a second pulley (block and tackle) lifts twice the weight, slower; ladders take light loads only (Block changed that with question 1741: any load climbs, only slower).

## Open questions

Questions 1740 to 1749: [q1740-rope-works](../questions/q1740-rope-works.md).
