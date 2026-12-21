# Cordage (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Cordage comes in several realistic forms. Some need more tooling, and they serve different purposes.

- **One item for general binding.** "Cordage" stays one item, with a material part: nettle, inner bark, withy, grass, sinew or rawhide.
  Each is scored on the binding role by the existing material and quality rules, so recipes such as the hafted axe accept any cordage.
- **A separate item only where a use needs a specific kind,** for example a bowstring, a net, or root lashing for stitching bark.

The forms, by tool stage:

- **Stage 0, by hand:**
  - **Withies:** twisted green willow or hazel shoots. Heavy, stiff shelter lashing.
  - **Grass or cattail-leaf twine:** quick to make, weak, and rots fast.
- **Stage 1:**
  - **Nettle fibre** (as built: by hand, after retting): general binding, fishing line and nets.
  - **Inner-bark cord:** basswood (linden) or willow bark, stripped with a sharp flake, then soaked or retted. Strong rope and baskets.
  - **Spruce-root lashing:** dug up and split with a flake. Stitching bark containers.
- **With hunting and hide work:**
  - **Sinew** (Stage 2): needs butchery and a scraper; it shrinks tight as it dries. Hafting and bowstrings.
  - **Rawhide thong** (Stages 1–2): cut from a scraped and dried hide (see "Hide work" below). Heavy lashing and hafting.

- **Plant fibres added by Block:** dogbane or milkweed (Stages 1–2), the strongest plant cordage; wild flax (Stages 1–2), retted like nettle, which later gives linen (see "More wild plants" under M4).

Where they go: grass twine comes in M4 with tall grass (asked for by Block), withies and inner-bark cord in M4.1 (placed by Block, 2026-12-16).
Spruce-root lashing comes in M4, to stitch birch-bark water containers (decided by Block).
Sinew and rawhide go with fish and small game and their hide work, in M4.1.

## Twine, rope, new fibres and the great wheel (asked for by Block, 2026-12-21)

Block asked for "spinning wheel, and more advanced cordage and string" and chose how it works in questions 1490 to 1493 ([q1490](../questions/q1490-spinning-wheel-cordage.md)).

- **Decided (Block, question 1493):** cord is twisted by hand turn by turn, like weaving: left click twists, right click wraps over the next strand, and a wrong turn is a mistake that weakens the cord.
  Every hand cord recipe works this way, with the Spinning skill.
- **Decided (Block, question 1491):** plied **twine** (two threads) and laid **rope** (three cords) are their own items; cordage stays the general binding.
  Twine ties snares (they snap half as often), fishing nets, gorge lines and bowstrings; rope lashes logs half as long again onto a travois or sledge.
  Each cord's strength (what it holds) is shown on its details and follows its fibre and quality.
- **Decided (Block, question 1492):** wild flax, milkweed and elm bast are new fibres; flax and milkweed are new generated plants (milkweed even though it is American), elm bast comes from stripping an elm.
- **Decided (Block, question 1490):** the spinning wheel is a hand-turned **great wheel** that needs copper tools (its first step is hewn with a copper adze or axe, the mills' gate from question 1470).
  It spins thread in fewer turns than the drop spindle, and better, and plies two threads into twine.
- **Built (first draft, branch `claude/project-thread-pazmdo`, PR 368):** all of the above, with voxel art for the plants, the items and the wheel, and the smoke step `smoke_cordage`.
  Design: `docs/design/cordage.md`.
- **Built (question 1494, decided by Block, 2026-12-21): flax is sown and grown in plots for linen.**
  Wild flax gathered while seeding gives `flax_seed`, which is sown on a tilled plot like nettle seed (`crop` and `seeds` in its species; `docs/design/farming.md`).
  Branch `claude/project-thread-he3ce4`.
- **Decided (Block, question 1560, 2026-12-21):** rope gets haulers, pulleys (for hauling and building), rope bridges and rope ladders.
  The ladders, bridges and pulleys are planned in [rope-works](rope-works.md); rope ladders are built there.
- **Decided (Block, question 1561, 2026-12-21):** lime (linden) trees come later, in a tree pass.
- **Decided (Block, question 1562, 2026-12-21):** a treadle spinning wheel comes in the iron age (`docs/roadmap/later-ages.md`).
  It waits on iron: there is no iron to make its parts from yet.
- **Next:** rope's bridges and pulleys (question 1560, [rope-works](rope-works.md)).
