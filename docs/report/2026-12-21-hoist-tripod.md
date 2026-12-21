# Hoist answers: a pole tripod, hauling tires you (2026-12-21)

Block answered the last two rope works questions on cards (1746, 1747), built on branch `claude/project-thread-6oha0z`.

- **A pole tripod (1746).** Right-click a pulley block onto the ground carrying three poles, a cordage lashing and a rope: the poles stand over the spot, lashed 2.6 m up, with the pulley hung from the lashing (`Hoists.plan_tripod`; settings `data/survival.json` "rope_works" "hoist" "tripod").
  Aimed at the edge of a pit or a well, the tripod stands over the hole with its legs on the ground round it, and the hook goes down to the floor.
  Taking the hoist down gives the poles and lashing back.
  `HoistVoxels` draws the three legs and the lashing; preview `/mnt/project-files/previews/rope-works/hoist_tripod_v1.png` (shot script `_shot_tripod.gd` beside it).
- **Hauling tires you (1747).** Each pull on the rope is now paced like a swing and counts as work for the meters, which is at least as tiring as sprinting.
  Pulls weren't paced or counted before.

Field guide: the rope works page gets a "Pole tripods" paragraph and says hauling tires you.
Tests: `smoke_hoists` checks the tripod (the poles refusal, the right-click line, the legs on the ground, the hook in the middle, hauling, the model, taking it down) and a tripod over a pit, and that a pull counts as work.
