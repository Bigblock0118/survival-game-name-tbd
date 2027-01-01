# Questions 135601 to 135699

Raised by automation slice 7, the water lifter (Block, questions 100807, 101906, 101907 and 101914, and the card of 2027-01-01: "Build it as planned"; pull request 1356, `docs/roadmap/automation.md`, `docs/design/noria.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

135601. **How much power the water lifter takes:** `min_w` and `max_w` in `data/survival.json` `machines.noria`.
      Built at 80 W to turn the loaded wheel at all and up to 300 W, so a walked treadwheel (90 W) works it slowly and it stays inside a wooden run.
      **As built until a playtest (Block's rule, 2026-12-24).**
135602. **How fast it lifts:** `kj_per_m3` in `machines.noria`.
      Built at 1,080 kJ a cubic metre: about 1,000 litres a game hour at 300 W, as the spec said, and 300 at a treadwheel.
      **As built until a playtest (Block's rule, 2026-12-24).**
135603. **How high and how far it lifts:** `lift_m` and `spout_blocks` in `machines.noria`.
      Built at 2 m over the intake's water, to a spout two blocks out from the wheel along its axle.
      **As built until a playtest (Block's rule, 2026-12-24).**
135604. **Where it can stand:** `dip_m` and `rise_m` in `machines.noria`.
      Built with the water no more than 1.25 m and at least half a block under the banks, and 2.3 m of open air over the banks for the wheel.
      **As built until a playtest (Block's rule, 2026-12-24).**
135605. **How big a pit it drains or fills:** `drain_cells`, `layer_cells` and `fall_cells` in `machines.noria`.
      Built at 512 cells: water joined to more than that in its top layer counts as never running dry, and a spout layer wider than that is too wide to fill; water from the spout falls at most 12 cells to the dug ground under it.
      **As built until a playtest (Block's rule, 2026-12-24).**
135606. **How much work putting it up takes:** the marks of its group in `data/hand_moves/machines.json` and the recipe's parts.
      Built at 26 marks over 5 stages, with a hewn beam, 6 poles, 8 planks, a bronze drive shaft, copper rivets, 12 fired clay pots and 2 cordage.
      **As built until a playtest (Block's rule, 2026-12-24).**
