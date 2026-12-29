# Baskets, nets, cords and other soft things by hand

First draft on main (pull request 1312), the soft half of the last small crafts in [hands-on crafting](../roadmap/hands-on-crafting.md).
Block picked "Build it as planned" on a card (2026-12-29).

## What the player does

The same as [hand moves](hand-moves.md): hold left click and go from mark to mark, on the ground or held up with R.
The thing grows under the hands, so each place done is a piece of basket, a stretch of net or a turn of cord.
Twining, knotting, sewing and twisting go in turn; a place skipped stays loose and lowers the quality a little.
Bedding, tinder, amadou, beads and the bark hive have no quality, so their places can be done in any order.
Each craft keeps its stages, strokes, uses and time.

## Which crafts (71)

- **`data/hand_moves/soft.json`, "soft" (40):** grass basket and pouch, winnowing and storage basket, bark hive, two fishing nets, beach seine, rope ladder, pit cover, five fish lines, three bowstrings, root lashing, bead necklace and string, halter, sling, four thatch bundles, grass brush, moss dressing, four beddings, five tinders, amadou, bladder flask.
- **The same file, bark and sheets (8):** bark bowl, basket and pouch (`VesselMoveModels`); map bark, paunch bag, bark rain cape, padded tunic and hide armour (`HideMoveModels`).
- **`data/hand_moves/hides.json` (19):** wolverine, marten and squirrel pelts and what is made from them, in the groups the older furs use.
- **`data/hand_moves/clay.json` (4):** the spear, dagger, halberd and sword moulds, laid like the other [clay moulds](clay-forming.md).

## How it is built

- `SoftMoveModels` is what `HandMoveModels` asks for every craft with a `"soft"`; its `"form"` picks the drawer.
  `BasketMoveModels` draws the twined and coiled baskets and the hive, `NetMoveModels` nets, ladder and cover, `LineMoveModels` lines, strings, beads, halter and sling, `BundleMoveModels` sheaves, beds, nests, fungus and flask.
  Each has `spots`, `size` and `build`, and takes its colours from the items' own ground models.
- A small thing (a hook, a gorge, a bowstring) is drawn larger than life, as the other small pieces are.
- `LayerMoveModels` holds the sheet looks that work in layers: a paunch cleaned, bark pressed flat, tiers sewn on, quilting, plates cut and laced.
  A group with `"spread"` lays its sheet out larger than the stock's own model, and a stage with a `"shape"` of its own cuts from the sheet that stage uses (the armour's rawhide).
- In the hands (`HandJoinView.place`) a skin, net, basket or bark vessel is sized by its widest side.
  Before this pull request those were drawn at about four times their size.
  They are also held higher than a haft and turned further toward the eye (`LIFT_ALL`, `TILT_ALL`), both hands with them, so the crosshair box doesn't cover them.

## Poor batches of cob, mortar, plaster and limewash

These have no quality, so rough mixing cost nothing although the game said it did.
They now make a poor batch, as pitch and paint do ([pitch and paint](pitch-and-paint.md)): the same marks and the same 10% or 20%.
It is lumpy, so each piece of it takes 0.5 or 1 second to work in before the next goes on (`PoorBatch.hold_up`; `lay_s` in `data/hand_moves/pitch.json`); bricks take that much longer each.
A good mix goes on as fast as before.
A poor one uses up no more than a good one, and the wall is as good as any other: bad work never costs material (Block, question 109103).
That it is paid in time is Claude's reading; Block can change it.

## Tests

`tests/smoke_soft_moves.gd`: all 71 listed, each of the 67 that are not clay made from its first place to its last through the authority, places skipped, every place reached in the hands, and what a poor batch costs.
`tests/smoke_hand_moves.gd` looks at and aims at every place of every craft on the ground, the clay moulds too.
