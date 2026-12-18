# Questions 25 to 37, 39

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the hunting and tool research (numbered 25 to 31 after the tall grass questions; see "Hunting, trapping, fishing and butchering" and "Tool heads, materials and hafting" under "Tool stages"; suggestions, not decisions):

25. **Fire-hardening and brittleness:** answered by Block (2026-12-16): fire-hardening stays a straight upgrade (harder, longer-lasting), with no brittleness trade-off.
26. **New wood species:** answered by Block (2026-12-16): add whichever species fit each need, when the item that needs them is built (for example hazel and willow for withies, traps and shafts, yew and elm for bow staves, ash or dogwood where they fit).
27. **Bone and antler as materials:** answered by Block (2026-12-16): red deer are in M4.1 (see "Wild animals" under M4.1), so bone and antler both arrive there.
28. **Trap catches:** answered by Block (2026-12-16): a chance per game hour first, real animals walking in through the AI later (see M4.1).
29. **When to split tool form from material:** answered by Block (2026-12-16): whichever makes coding both aspects better.
    Chosen: split before M4.1's new heads (points, knife blades, hooks) are built, so they use it from the start and metal reuses it at M8.
30. **Bow staves:** answered by Block (2026-12-16): staves are a pattern recipe with flaws (knots), like chert nodules.
31. **Spear-thrower:** answered by Block (2026-12-16): add it.
    A carved spear-thrower (atlatl) and light darts come before the bow, throwing further and harder than a hand-thrown spear; built in M4.1 batch 4 with the bow.
32. **World size for phase 1:** answered by Block (2026-12-17): **1024 × 1024 m now**, four times the built 512 × 512 m area, still generated whole at startup until chunk streaming exists.
    Loading time and memory on the minimum spec (RTX 2060, 16 GB) need checking when it is built.
    Built (first draft) on `claude/project-thread-6pfnuw` as world generation phase 2, step 1; measurements are under "World generation, phase 2".
    Kyle hasn't weighed in.
33. **Water in phase 1:** answered by Block (2026-12-16): simple moving water and swimming, plus water filling dug holes, drowning and floating items (see "Moving water and swimming" under world generation phase 1).
    Full fluid simulation (water levels dropping, draining) is not planned.
34. **Later world generation phases:** answered by Block (2026-12-17): **chunk streaming right after M5, with world generation phase 2** (seasons, a bigger map), and **caves with M8 mining**, using the lighting built in M5.
    The block storage rework and block shapes it depended on are already on main.
35. **Block gravity:** answered by Block (2026-12-16): **placed building parts only** need a support path within each material's span and fall when it is cut; natural terrain stays put until M8 cave-ins (see "Block gravity" under M5).
36. **Procedural world scope:** map size answered by Block (2026-12-17): **an endless map** that keeps generating as players travel, built on chunk streaming (question 34), so rivers, regions and latitude climates have to be generated piece by piece rather than planned for the whole map.
    Geology answered by Block (2026-12-17): **rock layers and ore bodies, with faults and folding**, so layers bend and break and ores and rock types show up in believable places on hillsides; erosion is left out.
    Faults and folds have to join seamlessly from chunk to chunk.
37. **Unsafe water:** answered by Block (2026-12-16): a small chance per sip of still pond water to feel unwell for a few hours (health, water and energy drop); springs, the river, streams and boiled water are safe (see "World details" under world generation phase 1).
39. **Spear shafts:** answered by Block (2026-12-16): add poles (straight young trees or saplings cut for spear shafts and other long pieces); the spear is made from a pole once they exist.
