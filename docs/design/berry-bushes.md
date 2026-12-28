# Berry bushes (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change (asked for by Block, 2026-12-21: "Add berry bushes"; planned under "More wild plants" in `docs/roadmap/m4-fire-and-foraging.md`). When a branch changes this system, it updates this file in the same pull request.

- Three wild species in the plant framework (`data/plants.json`, patch entities like nettle or hazel; see [plants-and-trails.md](plants-and-trails.md)):
  **raspberry** canes (`where: forest`, grass within 4 m of trees: forest edges and glades, 1.4 m), **blackberry** brambles (`valley`, damp ground by the stream, 1 m high and wide arches) and the **elder** shrub (`bank`, stream banks, 2.5 m).
  Each has the stages young, mature, flowering, fruiting and dormant (bare in winter), a voxel model with two looks for each (`tools/plants/plants_voxel.py`, `plant.<species>_<stage>_<n>`), and the far sprites drawn from them (`tools/plants/far_sprites.py`).
  They are bee forage (`bee_forage`), spread slowly (`spread`), and can be pulled up with a digging stick (`uproot`, nothing comes of it).
- Fruit follows the seasons (`months` in `data/plants.json`; month 0 is early spring): raspberry flowers in late spring and early summer and fruits in mid and late summer (months 4 and 5), blackberry flowers in early and mid summer and fruits from late summer into early autumn (5 to 7), elder flowers in early and mid summer and fruits in early and mid autumn (6 and 7); all are bare from late autumn or winter.
- E takes fruit only in the fruiting stage (`gives_stage`, `PlantGrowth.fruit_ready`, checked in `Gathering.gather_plant`): out of season the refusal and the target box name the months (`PlantGrowth.unripe_text`, `PlantHints`), and a young bush says how long it needs to grow.
  A plant with its own `unripe` words (seabird nests: "no eggs now. The birds lay in %s.") uses them in place of the fruit sentence.
  A pick gives 5 to 6 handfuls (`gives`), and the bush ripens again after `regrow_days` (3 or 4) while its season lasts.
  A picked bush keeps its size and shows the leafy, fruitless stage while it regrows (`picked_keeps`, `PlantGrowth.look_growth`), instead of shrinking to a seedling as other picked plants do.
- Items (`data/items.json`): `raspberries`, `blackberries`, `elderberries` (fresh: they spoil in about 36 to 48 game hours, then rot in 36), `berries_dried` (raspberries and blackberries dried on a rack in 36 game hours; keeps 90 game days), `elderberries_dried` and `elderberries_boiled`.
  Food groups are greens and starch (there is no fruit group); the numbers are a starting guess.
  Elderberries are mildly poisonous raw (`raw_risk`, as raw shellfish): boiling them (`boils_into`) makes them safe, and dried elderberries still need boiling.
- Art: voxel icons and ground models for the six items (`tools/items/berries_art.py`, from the art generator's renderer); previews in the project files `previews/berries/`.
- Field guide: a "Berry bushes" paragraph in "Wild plants", source lines for each item, and inspect thoughts (`berry_bush`, `elder_raw`).
- First draft on main: bilberry (pull request 535), crab apple (pull request 554), berry jam and paint (pull request 400), crab apple and cherry jam (pull request 1016), juice (pull request 372) and cloth dye (pull request 399).
- Not built (open questions 1460 to 1466, `docs/questions/q1460-berry-bushes.md`): thorn scratches, animals eating berries, more fruits (strawberry, rosehip, sloe), elderflower, replanting bushes.
- Berries are also pounded in the mortar into mash and strained into juice (`docs/design/juicing.md`).
