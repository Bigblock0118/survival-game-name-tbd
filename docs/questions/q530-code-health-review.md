# Questions 480, 530 and 531

Unanswered questions here are open as issue #1263: answer there.

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the code health review (2026-12-18):

530. **Other players' things in co-op:** any player in reach can work, finish or take apart another player's workpiece (the finished item goes to whoever finishes it), take another's trap catch, open their placed storage, and hunt or butcher their kept animals (kept animals have an `owner`, but only messages and the dog read it).
     Options: (a) keep everything shared, like one camp; (b) the owner's things only for the owner (and players they name); (c) shared, but the owner is told when someone else takes or kills something of theirs.
     Recommended: (a) with (c)'s messages.
     **Answered by Block (2026-12-18): (a) with (c)'s messages, everything shared and the owner told; taking apart someone else's piece gives every part to whoever takes it apart ("if Kyle starts a pot and I remove pieces they should go into my inventory").**
     Built (branch `claude/project-thread-170jz1`): `Ownership` helper, owners told at once or when they next join; this replaces the earlier first draft that gave each part back to whoever put it in.
     Design in "Others' things" in `docs/design/coop.md`.

531. **Splitting the biggest files (code health review, Block chose to do it after the open pull requests that touch them merge, 2026-12-18):** `entity_views.gd` (about 2,900 lines) and the right-click chains in `GameAuthority.request_place` and `request_interact` (each new system adds a `wants`/`use` pair) are the files that grow fastest.
     Plan: move the right-click chain into a small router helper the authority forwards to, keeping the same order, and move the trap, hive, rack, clamp and other placed-piece meshes out of `entity_views.gd` into their own view helpers.
     **Built (first draft, branch `claude/project-thread-170jz1`, after the blocking pull requests merged; Block asked to start, 2026-12-18):** the right-click chain is `PlaceUses.route` and the E chain is `Interactions.route` (same order, unchanged behaviour; `request_place` and `request_interact` only find the stack and forward), and the trap, beehive, compost bin, mortar, pit liner, bucket, trough and food store meshes moved to `PieceMeshes` (`entity_views.gd` 3,205 to 2,552 lines; `game_authority.gd` 1,157 to 954).
     A new right-click use goes in `PlaceUses`, a new E use in `Interactions`, a new placed piece's mesh in `PieceMeshes` or its own helper.

480. **Shadows from torches and lamps set in the ground:** held lights now cast shadows (asked for by Block, 2026-12-18), but a torch pushed into the ground or a lamp set down still lights without shadows.
     Options: (a) **they cast shadows too, sharing the cap of 2 nearest shadowed lights with held ones** (recommended: a torch-lit room looks right, and the cap keeps the cost the same); (b) they cast shadows with their own cap, like fires (looks best, costs more with many torches); (c) leave them shadowless.
     Also open: whether 2 shadowed held lights at once is the right cap (more costs frame time on the RTX 2060 target).
     **Answered by Block (2026-12-18): (a), they cast shadows too, sharing the cap of 2 nearest shadowed lights with held ones.** First draft on main (pull request 1188, carried from 1110); Block OK'd the look on 2026-12-28.
     The cap of 2 itself stays as built.
