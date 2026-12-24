# Bronze step 6: the bronze hoe (2026-12-24)

Asked for by Block (2026-12-24: "begin all of those", when offered bronze step 6).
The bronze plan listed five steps, all built; step 6 takes the next unbuilt bronze lines in `docs/roadmap/later-ages.md`: better hoes, larger plots and faster clearing.

- A hoe cast in bronze from the copper hoe's mould now tills one block a stroke about half again faster than the copper hoe (till power 1.2 against 0.8) and takes 0.6 of the usual wear a stroke (Block, question 4260 (c)).
- It hoes weeds off a plot with the same power, faster than copper and wearing less (Block, question 4261 (a)).
- `HoeEdge` reads the held stack's till action with its metal's `by_material` override, as `Mining.profile` does for the bronze pick.
- No new item and no new art.
- No save version change: the numbers live in `data/items.json`.

Tested: `smoke_bronze_hoe` (new step; strokes to till, wear a stroke and weeds taken, copper against bronze, and only the aimed block tilled), with `smoke_smelting` and `smoke_bronze`, and the four CI shards.
