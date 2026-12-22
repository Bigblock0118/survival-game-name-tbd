# Questions 1650 to 1651

Raised by the system registry (question 1603; Block, 2026-12-21; design `docs/design/system-registry.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1650. **Move the older placed systems into the registry too?** The mills, shafts, machines and juice press go through `Systems` now; the sluice, compost bin, threshing floor and crushing stone still have their own lines in about ten shared files, and the core placed things (fire, woodpile, storage, rack, mortar, vessel, trap, beehive, light) have lines with more special cases (a fire's furnaces and crucible, a woodpile's charcoal mound, a loom on storage).
      Options: (a) **the sluice, compost bin, threshing floor and crushing stone next, as one small pull request; each core type only when a branch next changes it** (recommended: the core types' lines change rarely, and moving them all at once would conflict with every open branch); (b) all of them now; (c) only new systems from here on.
      **Answered by Block (2026-12-21, on a card): (a), the sluice, compost bin, threshing floor and crushing stone next, as one small pull request; each core type only when a branch next changes it; the four are built (`docs/design/system-registry.md`).**

1651. **One shared "something there already" check for placed things?** Each placed system lists its own neighbours that block it (a mill is blocked by a beehive or a sluice, a mortar by neither; a juice press by a mill, a mill not by a press), so what can stand next to what is uneven.
      The registry could give one list, every registered type plus the core placed things, used by every system.
      Options: (a) **one shared list, as its own small change after question 1650** (recommended; it changes where some things can be set down, so it is a play change); (b) leave each system its own list.
      **Answered by Block (2026-12-21, on a card): (a), one shared list, as its own small change after question 1650; built (`PlacedThings`, `docs/design/near-checks.md`).**
