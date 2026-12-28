# Pitch, paint, bark vessels and glued shafts by hand (pull request 1173)

The rest of slice 3 of hands-on crafting, built to the short plan Block approved on a card ("Build it as planned", 2026-12-28).
It carries on the [clay crafts](2026-12-28-clay-moves.md); the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/pitch-and-paint.md`](../design/pitch-and-paint.md).

## What changed

- 18 crafts are worked place by place instead of by holding a button: spruce, ochre and beeswax pitch, resin salve, birch tar, four paints, the bark box, container, tub and bucket, the log pail, the arrow, the dart, the sickle and the tooth chisel.
- Resin is pushed to the side of the stone the fire is on until it shines; working a shining lump again warns once, then scorches it.
- Picking a craft on the stone tells how a stone is worked, not how clay is.
- Bad work on pitch, tar, salve or paint gives a poor batch: less of the glue's bonus, less healing, a fainter mark.
- The field guide's page on working by hand covers them, and carrying resin for the first time gives a tip.

## Different from the plan

- The plan said bad work lowers the quality, but pitch, tar, salve and paint have none, so the poor batch was added.
  The project's coordinator (a Claude session) picked that way; Block can change it.
- The plan names "a bare spot in the glue" for arrows and darts: their glue is a single dab, so that can only happen on the sickle and the tooth chisel.
- Cob, mortar, plaster and limewash, on main since pull request 1133, have no quality either, so rough work on them costs nothing although the game says it does.
  Found here and not changed here.

## Tests

`tests/smoke_pitch_moves.gd`: melting with and without a fire, the warm side, warning and scorching, paint ground off the ring, tar scraped short, a bark container sealed and unsealed with a stitch skipped, an arrow in the hands, and what a poor batch costs as glue, salve and paint.
`tests/smoke_hand_moves.gd`: every place of all 18 can be aimed at and changes what is seen.
No save version change: a piece begun before keeps its progress, and a poor batch is one more optional key on a stack.
