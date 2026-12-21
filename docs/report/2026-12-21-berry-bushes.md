# Berry bushes (2026-12-21)

Asked for by Block (2026-12-21: "Add berry bushes"); planned in `docs/roadmap/m4-fire-and-foraging.md` ("More wild plants", foraging food).
Branch `claude/project-thread-fi8lx6`.

- **Three bushes:** raspberry canes at forest edges, blackberry brambles on the damp valley ground and elder shrubs on the stream banks, as wild plant patches (`data/plants.json`) with five growth stages each: young, mature, flowering, fruiting and bare in winter.
- **Fruit by season:** a new species key `gives_stage` makes E take fruit only while the bush shows its fruiting stage (the months in the species' `months`); out of season the refusal and the crosshair box say when the fruit comes.
  A new key `picked_keeps` keeps a picked bush at its full size, leafy and fruitless, while its berries grow back (other plants start again as seedlings).
- **Six items:** raspberries, blackberries, elderberries, dried berries (from the first two), dried elderberries and boiled elderberries; raw and dried elderberries make you ill until boiled (`raw_risk`).
  Fresh berries spoil in a day and a half to two days; dried ones keep for months.
- **Art:** voxel models for every stage and two looks each (30 models), far sprites drawn from them (30 sprites plus three base sprites), icons and ground models for the items.
  Previews: `/mnt/project-files/previews/berries/`.
- **Field guide:** a "Berry bushes" paragraph, where-to-find lines, a source line for each item, and two inspect thoughts.
- **Save format:** three more generated species shift generated entity ids, so `SaveSystem.VERSION` is 43.
  No new `request_*`, so nothing changes for co-op.

Tests: `tests/smoke_berries.gd` (data, looks for every stage, bushes in the world, each stage in its months, ripe-only picking, a picked bush keeping its size and ripening again, a young bramble giving nothing); `tests/smoke_plant_looks.gd` now includes the three species.
Open questions 1460 to 1466 are in `docs/questions/q1460-berry-bushes.md`.
