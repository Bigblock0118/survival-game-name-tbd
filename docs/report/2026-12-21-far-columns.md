# Build report: far column data packed, empty chunk objects let go (2026-12-21)

Third step of question 1602 (memory given back as players explore; Block: "work on each of these"); plan in `docs/roadmap/memory-release.md`.

- The generator's data for every chunk column of every region made (heights, water distance, current, soil, water surface, half blocks, cave spans) was kept as arrays for the whole session, about 6 KB a column: 193 MB after walking 2 km, though nothing reads a column that far away.
  Each also had a chunk object per height for anything that had asked about it, sharing the air array: 44 MB.
- Now a column not filled, further than `keep_m` + 256 m from every player, that no region still to be made can read and that isn't round the region being made, is compressed in place (`VoxelWorld.pack_far`: zstd of `var_to_bytes`), a little each frame from the shared frame budget; its empty chunk objects are let go.
  Reading it again through `VoxelWorld.column` (which every reader now uses) unpacks it exactly as it was.
  The key stays in the dictionary, so it never grows under the fill workers, and fills unpack their columns before the workers start.
- Measured (headless, High, new game, walking 2 km east, with the placement caches and far nodes): 24,500 of 30,500 columns packed after 2 km; column data 193 to 59 MB, chunk objects 44 to 17 MB; about 50 columns were read again in a walk test.
  Packing costs 0.3 ms a frame on average while walking (its own line in the F10 report, "tick: far column data packed"), and nothing while standing still.
- With steps 1 and 2, against main `77c23c2`: 1,400 to 1,192 MB after boot and 2,735 to 1,888 MB after 2 km.
- Checks: `smoke_pack_columns` (new step): far columns are packed and near or filled ones aren't, a far column beside a region not made yet stays unpacked, standing still looks at nothing, a packed column reads the same through every reader and comes back exactly, a dam pool over a packed column keeps the generator's water beside it, and a packed column fills with the same blocks as one never packed.
