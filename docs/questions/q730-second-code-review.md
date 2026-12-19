# Questions 730 to 734

Raised by the second code review (pasted by Block, 2026-12-18; Block chose to build all of its recommendations, file splits last).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

730. **Predators now sense prey at their full range:** `EntityManager.near()` used to look only 8 m around a spot, so wolves (sense 45 m) and foxes (25 m) really found prey only 8 to 16 m away, scavengers and animals walking into traps or food stores looked 8 to 16 m instead of 30 m, and a guard dog covered about 8 m of its 12 m.
     The lookup is fixed (a bug: the numbers in `data/animals.json` say what was meant), so wolves and foxes now hunt, scavenge and raid from much further off than in any playtest so far.
     Options: (a) **keep the numbers in `data/animals.json` and see how it plays** (recommended: they were chosen for this); (b) lower `sense_m` and `look_m` towards what playtests had (about 12 m).
     **Answered by Block (2026-12-19): (b), lower them toward what playtests had (about 12 m)** Built on branch `claude/review-answers`: the fox's prey `sense_m` is 12 m and the wolf's 16 m (just past its 12 m rush, so it still stalks first), `scavenge.look_m` and `walk_ins.look_m` are 12 m in `data/animals.json`; the guard dog's 12 m stays.

731. **What "a fire nearby" means:** systems used five different tests, now named stage sets in `Fires` (`docs/design/near-checks.md`): animals keep off anything glowing, embers included (`LIT`); resin, glue and smoking need kindling, fuel or embers, not a fire still on its tinder (`WORKING`); greenware dries fast only by open flames (`FLAMING`); drying racks, clothes racks, spoilage and players' warmth go by the fire's warmth (`warmth_near`); raiders and predators by its light (`light_within`).
     The review moved every one to the shared helpers without changing what it means.
     Options: (a) **keep these meanings** (recommended: each fits what the system needs); (b) one meaning everywhere (for example any glowing fire).
     **Answered by Block (2026-12-19): (a), keep these meanings.**

732. **A big grass fire costs a frame hitch:** each burning spot costs about 0.26 ms per game minute (measured on a 4-core 2.3 GHz cloud machine, after this branch made it a third cheaper), so at the cap of 300 burning spots (`max_burning`, Kyle) one game minute's step takes about 80 ms, every 2 real seconds, and more while sleeping speeds the clock.
     A fire of 60 to 80 spots (what a dry grass fire reached in a test) costs about 20 ms a game minute.
     Options: (a) lower `max_burning` to about 100 (fires stay smaller); (b) **spread each game minute's spread rolls over the next frames against a time budget, with the same outcome** (recommended: no change to how fire plays, but more code in Kyle's `FireSpread`); (c) leave it.
     Kyle made the cap, so (a) needs his agreement.
     **Answered by Block (2026-12-19): (b), spread each game minute's spread rolls over the next frames against a time budget, same outcome; Kyle's cap of 300 stays** Built on branch `claude/review-answers` (no branch of Kyle's touched `FireSpread`): each minute's rolls are a job rolled from the next frame on, `FireSpread.BUDGET_US` (1.5 ms) a frame, in the same order with the same seeded rolls; the next minute or a save finishes what is left first.
     A 300-spot fire now costs about 7 ms on the minute's frame and up to about 3 ms a frame over the next ~30 frames, where it was about 100 ms in one frame (4-core cloud machine; two more costs found and cut without changing what happens: a woodpile search beside every burning spot, and a rock search for fire-setting that burning grass never lasts long enough to need).

733. **Kept animals far from every player still step every frame:** about 27 µs each, so 50 kept animals cost about 1.5 ms a frame and 200 about 5.5 ms, wherever their pens are.
     Options: (a) **leave it until herds get large** (recommended: small now, and stepping them less often risks a long step carrying an animal through a thin pen hurdle); (b) step those more than 64 m from every player a few times a second instead, keeping each step short.
     **Answered by Block (2026-12-19): (b), step kept animals more than 64 m from every player a few times a second, keeping each step short**.
     Built on branch `claude/review-answers`: `Animals.step_all` banks a far kept animal's time and steps it 0.2 s at a time (`FAR_STEP_S`, never longer than a slow frame's step, so a pen hurdle holds it as before), five times a second instead of every frame, staggered by id.

734. **Saves during development:** the save version went from 19 to 37 in three days, mostly because world generation changed, and every bump makes older saves refuse to load.
     This branch made the message say which build made the save and what to do; co-op joiners on a different build are told so before the world is sent.
     Options: (a) **accept wipes while the world keeps changing, with the clearer message** (recommended for now); (b) keep player progress across a world change: an older save starts a fresh world from its seed and carries the players over (inventory, worn clothes, skills, journal, vitals), dropping the built world; (c) a migration step for each version bump (keeps everything, costs work in every branch that bumps).
     (b) could come before a wider playtest.
     **Answered by Block (2026-12-19): (a), accept wipes while the world keeps changing, with the clearer message.**
