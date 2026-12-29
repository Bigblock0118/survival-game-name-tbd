# Materials you can see and hear

Asked for by Block, 2026-12-28.
Looks and sounds only: nothing here changes game state, and nothing is saved.

## Looks

- `MaterialLook.tint` gives one colour per stack, used by the near models, the far shapes and the things held in the hands.
  Its alpha is how matte the thing is (`voxel_pixel.gdshader` reads it as gloss).
- Green wood (`condition` "green") is greener, punky wood darker.
- Unfired clay goes from dark and glossy to pale and matte with `Pottery.dryness`, in 8 steps; rain soaked into it (`soak`) darkens it again.
- A fire at 1000 °C or more draws a bed of coals over the pack's embers, orange, then bright yellow (about 1150 °C), then near white (`fire_flame.gdshader` kind 2).
- `GlueBead` draws a glossy bead where glue or pitch was worked into a piece: dark for pitch and tar, amber for hide glue.

## Sounds

- Every action sound is a recording from `assets/sounds/materials/` (sources in `SOURCES.md` there), built by `tools/audio/make_materials.py`.
  `MaterialSounds` loads them and `ActionFeedback.play` plays them by name.
- Every axe stroke on wood chops and throws chips: a standing tree, a felled log cut into raw timber, raw timber split or made into kindling, and hewing on a piece (Block, 2026-12-29).
  The stroke that finishes adds its own sound: the tree crashing, the cut length dropping, the split timber parting.
- Menus have quiet sounds (`UiSounds`): leather as the inventory opens, a page turn in the field guide, a wooden click on a slot.
- `MaterialCues` picks what an authority result sounds like, so the player who acted, a co-op client and the others watching hear the same.
  - Soft stone (chalk, limestone, shale, sandstone, coal, ochre) thuds and puffs pale dust; hard stone (granite, chert, flint, basalt, obsidian, quartz, slate) rings, with sparks under a stone or metal tool.
  - Dry wood snaps as it goes on a fire; green or punky wood hisses with white steam, also while drilling.
  - A drill's smoke darkens with its progress.
  - A pot lifted from a kiln or firing pit rings (higher when hard fired), thuds (soft fired) or cracks.
  - A place worked in turn on a piece sounds clean, one out of turn dull.

## Co-op

The feed and drill results carry `dry` and `damp`, and the workpiece results `tidy` or `untidy`, so clients and watchers get the same sounds.
