# Cheaper autosave (2026-12-21)

Fourth of the quick fixes Block picked from the efficiency audit (question 1600, `docs/report/2026-12-21-efficiency-audit.md`).
Branch `claude/autosave-cheaper`.

## What changed

- A save no longer takes in a background region's entities that are still joining (`GeneratedEntities.join_all`); their ids count as not in yet, not removed (`_still_joining`), and they keep joining over frames.
  That took up to about 75 ms of a save made while walking into new land.
- The autosave (`SaveSystem.save_game(..., quick)`, from `main._save`) compares only the generated entities of chunk columns where anything can have changed: every cell the curing pass has stepped (`authority.cell_cured`) and the cells near a player now, the columns the entity manager saw changed, moved or removed (`EntityManager.gen_touched`), and the columns of a loaded save's changes.
  Saves the player asks for (F5, the menu), the co-op snapshot and tests still compare every generated entity.
- The generator records each column's place in `world.generated_entities` (`VoxelWorld.generated_cols`), so the columns are found without a search.
- The non-generated entities are read from the manager's own index (`EntityManager.all_made_ids`), not by walking every id.
- Writing the file on a worker thread, the audit's other half, wasn't done: storing, compressing and writing took about 7 ms of the save, too little to be worth a second copy of the save data.

## Numbers

Headless on the 4-core cloud machine, High, a new game, walking east with time passing fast; seven saves, 84,000 to 143,000 generated entities:

- Generated entity part (`to_save`): 50-79 ms before, 7-11 ms after.
- Whole autosave snapshot: 52-88 ms before, 12-28 ms after.
- The quick save held exactly the same removed and changed entities as the full compare at every one of the seven saves.

## Tests

- `tests/smoke_quick_save.gd` (new step `smoke_quick_save`): the column ranges, a far entity changed and one removed through the manager, one changed in place on stepped land, quick and full saves equal, a load marking its changes' columns, a joining entity not saved removed.
- `smoke_lag_pass` changed on purpose: a save now leaves waiting entities joining (it used to take them all in), and still none reads as removed.
