# Questions 480, 530 and 531

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the code health review (2026-12-18):

530. **Other players' things in co-op:** any player in reach can work, finish or take apart another player's workpiece (the finished item goes to whoever finishes it), take another's trap catch, open their placed storage, and hunt or butcher their kept animals (kept animals have an `owner`, but only messages and the dog read it).
     Options: (a) keep everything shared, like one camp; (b) the owner's things only for the owner (and players they name); (c) shared, but the owner is told when someone else takes or kills something of theirs.
     Recommended: (a) with (c)'s messages.
     Taking apart already gives each part back to whoever put it in (built, see "Co-op for the playtest").

531. **Splitting the biggest files (code health review, Block chose to do it after the open pull requests that touch them merge, 2026-12-18):** `entity_views.gd` (about 2,900 lines) and the right-click chains in `GameAuthority.request_place` and `request_interact` (each new system adds a `wants`/`use` pair) are the files that grow fastest.
     Plan: move the right-click chain into a small router helper the authority forwards to, keeping the same order, and move the trap, hive, rack, clamp and other placed-piece meshes out of `entity_views.gd` into their own view helpers.
     Not started: five of the seven open pull requests on 2026-12-18 edit these files.

480. **Shadows from torches and lamps set in the ground:** held lights now cast shadows (asked for by Block, 2026-12-18), but a torch pushed into the ground or a lamp set down still lights without shadows.
     Options: (a) **they cast shadows too, sharing the cap of 2 nearest shadowed lights with held ones** (recommended: a torch-lit room looks right, and the cap keeps the cost the same); (b) they cast shadows with their own cap, like fires (looks best, costs more with many torches); (c) leave them shadowless.
     Also open: whether 2 shadowed held lights at once is the right cap (more costs frame time on the RTX 2060 target).
     **Answered by Block (2026-12-18): (a), they cast shadows too, sharing the cap of 2 nearest shadowed lights with held ones.** Not built yet (needs code).
     The cap of 2 itself stays as built.
