# 2026-12-21: flax follow-ups (linseed finish, more seed, seed cake feed)

Branch `claude/project-thread-h6ca0a`, building Block's answers to questions 1757 (c), 1758 (b) and 1759 (b) (`docs/questions/q1756-oil-seeds.md`).

- Linseed oil is a wood finish (`WoodFinish`): a container of it right-clicked at nothing oils the first wooden or hafted tool you carry (the off-hand first), which then wears 0.7 as much for half its full durability.
  It protects wooden tools only (Block, question 1880 (b)); weirs and buildings wait for a rot system.
- A flax plot gives 10 seed back at an average fit (was 2), so one plot presses into a lamp's worth of oil and leaves one seed to sow.
- Kept goats and sheep eat seed cake, a rich feed (0.5 of `fed` a cake).
- Fix found on the way: the press seeds step stops cranking once the pressing is done, so it passes when run alone with `--only`.
- Tests: new step `smoke_flax_uses` (`tests/smoke_flax_uses.gd`).
- Field guide: the juice press page and the seed cake entry say what the oil and cake are for.
