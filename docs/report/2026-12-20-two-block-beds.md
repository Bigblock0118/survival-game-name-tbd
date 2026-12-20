# Every bed two blocks long (2026-12-20)

Asked for by Block: "Leaf litter beds should be 2 blocks long, same goes for any other bedding that is only rendering on a single block."
Branch `claude/project-thread-9nv8je`; answers question 1071.

- Leaf litter, the cloth blanket and the down bedroll are now laid like the reed mat: 1 m by 2 m, the foot where you aim and the head one block on, away from you.
  They need 2 m of clear, level ground, and taking up, burning or undermining either end takes the whole bed, as one item.
- Each end has its own shape so the two read as one piece: a mounded heap of leaves, a flat blanket with its top edge folded back, a bedroll with a rolled hood at the head (textures unchanged; they run across both blocks).
- E on either end lies you in the middle, at the same height; warmth and faster rest work from either end.
- Leaf litter lays a new block type, `leaf_bed`, added at the end of `data/blocks.json` so the early block states (the identity palette every chunk starts with) don't move.
  The old one-block `leaf_bedding` stays for old saves; no save version change (saves keep blocks by name).
  A bedroll or blanket from an older save loads as a lone foot, which still works as a one-block bed.
- New `Shapes.stamp_generated` and `Shapes.piece_parts` lay a whole placed piece from world generation (a bed's head too), for the camp lean-to's leaf bed (thread "Make spawned camps a lean-to", whose branch places that bed).
- Field guide: the bedding and leaf litter pages say beds are 2 m long.
- Preview: `/mnt/project-files/previews/long-beds/long_beds_v1.png` (reed mat, leaf bed, blanket, bedroll, and the old one-block leaf bedding).
- Tests: new step `smoke_long_beds` (`tests/smoke_long_beds.gd`), and `test_shapes` now expects a two-block leaf bed.
- Open: questions 1250 (litter per bed) and 1251 (growing old one-block beds).
