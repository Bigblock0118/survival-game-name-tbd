# Questions 3530 to 3539

Raised while building automatic roof corners (Block and Kyle, question 2102, 2026-12-23; branch `claude/project-thread-lrl53y`).
See "Open questions" in `ROADMAP.md` for the rules.
The design is in `docs/design/beams-and-roofs.md`.

3530. **The first piece at a hip's ridge end:** as built, a covering laid where two roof rows really meet becomes a hip or valley by itself, and a gable's overhang stays straight because only one row is beside it.
      The first corner at the end of a hip's ridge has only one row beside it (the other row runs on past the empty block where the second corner goes), so it cannot be told from a gable's overhang by the pieces alone.
      Options: (a) **Shift+C stays for that one piece**: it asks for a corner at a hip's ridge end, and nothing else needs a key (recommended: nothing is guessed, and a gable's overhang is never turned into a corner by surprise); (b) the first piece at a ridge end is always a corner when the opposite row runs on beside the empty block, and Shift+C goes (simpler, but an overhang laid there turns into a corner the player did not want); (c) lay the second corner first, and the first one comes from it, so no key is needed (a rule to learn, and it breaks building in the other order).
      Recommended: (a).
      **Open.**
