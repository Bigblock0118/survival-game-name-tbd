# Bronze step 3: the ingot mould, bronze stock, the sickle and the saw (2026-12-23)

Asked for by Block ("merge and star 3", 2026-12-23), following `docs/roadmap/later-ages.md` and his answers to questions 3467 to 3469.

## What was built

- An ingot mould (stone from a sandstone slab, or clay fired in a pit) that the crucible pours copper or bronze into: one 0.5 kg ingot.
- Bronze ingots, bars, sheet, wire, nails and rivets, named and drawn in bronze; forging keeps the metal.
- Bronze stock charged into a crucible melts back as bronze, one part tin in ten (`remelt_tin`), with no charcoal bed needed; lifted out unmelted it stays bronze.
- The bronze sickle: a blade cast in a sickle mould (bronze only), hammered, ground and hafted. It reaps up to 9 grain stands a stroke (the stone sickle 5) and 5 blocks of tall grass across (3), lasts far longer (1100 against 220) and is whetted on a whetstone.
- The bronze saw: a bronze sheet heated, beaten into a blade, toothed with a copper knife or chisel and riveted into a handle. It saws raw timber into 4 planks with no wedge; a copper sheet never offers it.
- Field guide page "Ingots, the bronze sickle and the saw"; icons and ground models for the seven new items (preview `previews/bronze/sickle_saw_v1.png` in the project files; Block: "looks good").

## Choices made in building

- Bronze stock doesn't remember the mix it was first cast from: it melts back at the one-to-nine bronze of question 3461.
  Keeping each piece's own share would split stacks of ingots by their exact mix.

## Tests

- New smoke step `smoke_bronze_stock` (24 checks).
