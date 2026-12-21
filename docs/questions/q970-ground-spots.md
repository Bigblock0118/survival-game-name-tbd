# Questions 970 to 979

Raised by setting things down and keeping them on the ground (asked for by Block, 2026-12-20: "being able to place/store items on the ground").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

970. **How much one pile on the ground holds:** built as 4 inventory stacks of a thing (32 bones, 256 chert, 4 hides of one kind), then the rest starts a pile on the next free spot of the block (`pile_stacks` in `data/ground_spots.json`).
     Options: (a) **4 stacks** (recommended: a block top then holds 16 stacks, a good camp store without a container); (b) one stack, like a slot; (c) more, so the ground holds more than a basket.
     **Answered by Block (2026-12-21): (a), 4 stacks to a pile.**
971. **Food left in piles on the ground:** built as now: raiders only take from placed storage, so food on the ground is safe from them, and it spoils at the open-air rate.
     Options: (a) **raiders and scavengers take from food on the ground first** (recommended: a reason to build storage); (b) leave it safe, as built.
     **Answered by Block (2026-12-21): (a), raiders and scavengers take from food on the ground first. NEEDS CODE (Raiders; co-op host only).**
     **Built (2026-12-21, branch `claude/project-thread-3k891c`): `Raiders.step_ground`, `ground_food_near` and `WalkIns` "raid_ground".**
972. **Rain on piles on the ground:** built as now: things on the ground don't get wet.
     Options: (a) **leave it** (recommended for now: wetness is only tracked for the player and wood); (b) rain wets things lying in the open, so firewood and hides on the ground get damp.
     **Answered by Block (2026-12-21): (a), leave it: things on the ground don't get wet.**
