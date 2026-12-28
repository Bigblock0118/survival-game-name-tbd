# Herding goats and sheep with drive fences (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Asked for by Block (question 421, 2026-12-18): grown goats and sheep can be driven with drive fences into a pit or a hurdle pen and kept.
  First draft, branch `claude/project-thread-d7t0ds`; numbers in `data/animals.json` "drive_fences"; code in `Herding` (host only).
- **Aurochs too** (Block, question 1323 (c); pull request 1064): everything below holds for grown aurochs as well, whose pits must lie in the wildwood instead of on hill ground (`docs/design/cattle.md`).
- **Fences turn them.** `goat` and `sheep` are in `turns`, so a drive fence stops them like deer and boar (`Animals.fenced_off`): they slide along it, so two arms in a V funnel a frightened herd.
- **Over an edge.** A herd running in panic with its hunter close behind runs straight over a cliff that lies that way, and the rest of the herd follow the first ones down (Block, question 3293; `AnimalFalls`, `docs/design/falls.md`): fence arms leading to the edge keep it from turning aside.
- **Pits.** `pit_cover` can catch goats and sheep, but `only_driven` species are caught only when two fence arms meet at the pit (`Traps.driven_catch`, and then 4 times as often like deer).
  They only fall into a pit on hill ground (`Traps.lives_here`, habitat `hills`).
  A species in `live` comes out alive: E on the pit hauls it up as a kept animal beside the pit (`Herding.haul_out`), loose until penned (it runs off after `escape_h`, like any kept animal).
  A pit holds one or two of them (`pit_take` [1, 2], fixed by the pit's id and the hour it caught: `Herding.pit_count`), never a whole herd, and all come out together (Block, question 1324, 2026-12-21); the pit's line says "caught 2 wild goats, alive".
- **Pens.** A wild grown goat or sheep is checked every `check_s` seconds when a fence, hurdle or wall piece lies within `ray_m` on at least `rays_min` of the four compass lines from it (`Herding.fenced_round`, a cheap test so open ground never flood-fills).
  If `Husbandry.pen_of` says it is shut in a closed pen of at least `pen_min_cells` cells bounded by at least `min_barriers` pieces (`Herding.barriers_of`: a hollow with no fence round it never counts), it and every wild grown goat and sheep in that pen become kept animals of the nearest player within `owner_m` (`Herding.keep`: `fed` 0.4, health 80, adult).
  Young ones aren't driven: they are grabbed by hand.
- Co-op: runs on the host's animal step; the pit uses the ordinary E on a trap, so no new `request_*`.
- Questions 1320 to 1324 are all answered (`docs/questions/q1320-herding-drive-fences.md`).
