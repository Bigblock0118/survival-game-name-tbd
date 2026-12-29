# Big things put up piece by piece

First draft on main (racks and boats in pull request 1282, machines and mills in pull request 1304), part of [hands-on crafting](../roadmap/hands-on-crafting.md).
Block decided it on two cards: big things are "put up part by part on the spot" (question 109104, 2026-12-28) and "Build it as planned" (2026-12-28, evening).
This is an early draft that may change; a branch that changes it updates this file.
It covers 13 racks and boats: the drying, clothes and tool racks, three fish frames, the raised cache, the compost bin, the loom, the hide boat, the pole drag sled, the plank sledge and the cart.
It also covers 31 machines and mills put up where they will stand (both mills, the drive parts, grindstones, chutes, treadwheel, press and power machines, and the spinning wheel), and 9 small ones worked where their first piece lies (cart wheels, iron fan, sluice, both belts, both hand bellows, drive fence and pulley block).

## What the player does

1. Lay the first piece down and pick the thing, as for any craft.
   The piece comes back to the hand and the thing is remembered on the player (`build_plan`).
2. With that piece in hand, a see-through copy of the finished thing follows the aim: green where it can stand, red where it can't, with the reason in the crosshair box.
   Right click starts it there; Shift+right click lays the piece down for something else and forgets the thing.
3. The next part's place shows in gold; right click with that part in hand sets it.
   What comes later shows faintly.
4. Hold left click and go from mark to mark to lash, peg, bend in, weave or sew, with what that takes in the pack.
5. E takes the last part back, with the lashings that held it; hold E takes the whole thing apart.
   Either gives back exactly what went in.
6. When the last mark is done it stands there, facing the way its outline did.

- **Finish what you begin:** marks close together bind one joint.
  Leaving a joint half done for another, or jumping along a seam or a weave, leaves one place loose: the same small loss of quality as in other hand work (question 109103).
  Marks that would do that turn pale while a joint is open.
- **Where it can start:** level ground, at most about half a metre falling away and no step up under it (question 128202), nothing solid in its space, no tall grass or soft ground, and nothing placed there already.
- **Machines stand where their own system says:** the outline is red with that system's reason (no water beside the bank, no fire for the bellows, no room for a wheel) and turns the way the machine would, so a shaft lines up with the run it joins.
  The water mill's outline hangs its wheel where that bank's water is.
- **Either way round:** a layout whose site lists `flip` (the overshot wheel's house on its right or left) is switched with C while its outline follows the aim (`BuildFlip`); the other way is the same parts mirrored across x (layout `RECIPE|L`, `BuildParts.FLIPPED`), cut from its system's own mirrored model, faces kept turned out.
  A windmill goes up square on its cross-trees and swings round to the wind once it is done.
- **Stands:** a piece worked at its final height before what carries it is there rests on rough trestles, which are only drawn and are gone once it is carried.
- **Small ones** are not placed from an outline: picked, the piece stays where it was laid and turns to face the player, the parts are set and worked there, and the finished thing goes to the hands.
  Until a part is set or a mark worked, E opens the list again, so something else can be made of the piece.
- **Practice** lets one stroke cover two or three places (question 109102), going on along the same joint.
- **Together:** anyone can set parts and work marks on the same one at the same time.
- **Finished ones** are picked up and set down as before, and so are those bought or found.
  A half-made one from a save before this keeps the old way of working until it is done.

## How it is built

- A half-built thing is a workpiece with `"site": true` (`BuildSites`, `scripts/gameplay/build_sites.gd`), so quality, practice, wear, saves and co-op work as for every craft.
  New on it: `yaw`, `set` (parts in place this stage), `log` (what each was made of) and `logs` (the stages before, so they can be opened again).
- `BuildParts` (`scripts/entities/build_parts.gd`) knows where parts, joints and marks lie, what a look line hits and which parts a mark waits for.
- `BuildUndo` (`scripts/gameplay/build_undo.gd`) takes the last part or the last stage's work back out.
- `BuildSiteViews` (`scripts/entities/build_site_views.gd`) draws what is set, what is next and what comes later.
- `BuildPieces` (`scripts/entities/build_pieces.gd`) cuts up the finished thing's own model: every face goes to the part or joint it lies nearest.
  So what is set looks just as it will when it stands, and the outline is the same faces see-through.
  The cut runs on a worker thread once a recipe, its meshes are made over a few frames, and a stroke only makes nodes.
- `BuildPreview` draws the outline before it is started, where `PlaceGhost` says.
- `SiteHints` writes the crosshair box.
- Finished, it is set down through `PlaceUses.route` as the item would be.
- A machine's system tells where it would stand without setting it down (`Systems.plan_item`, each system's `plan_at`, which its `set_down` uses too).
  The site keeps `from`, where the player stood when it was started, so the finished machine is set down the same way round whoever drives the last peg.
- A layout can depend on the place: `layout` on the site is "recipe|height,distance" of the water wheel's hub, and `BuildParts.craft` moves everything marked `hub` there.
- No request is new: starting and setting go through `request_place`, strokes through `request_swing`, E through `request_interact`.

## Adding one

Add a group to `data/hand_moves/big.json`, or for a machine `machines.json`: `recipes`, `site` (`size` as a box round it, `turn` in degrees if its front isn't its +z side) and one entry per stage of the recipe with a `look` and as many `marks` as the stage has `hits`.
`set` lists what is set by hand: `item`, `n`, and `rods` (`[x, y, z, x, y, z, radius]`) or `boxes`; one part in the whole thing is `first`, the piece it is started with.
`ties` are the lashings, pegs or weave that show as the marks near them are worked; `rest` takes every face nothing else claims, `of` names the model's nodes it may take, and `draw` draws a part the finished model hides.
For a machine, `site.as` is the entity its system draws the finished model from; `site.bench` marks a small one worked where it lies, drawn from its item model (`copies` when the recipe makes more than one).
`site.props` are the stands, each with `until`, the last stage they are there; a drawn part can have `until` too, when it waits beside the thing until it goes in.
`hub` on a stage, part or tie moves it with a water wheel.
Give `of` only to parts that turn: once any part names a node, only the parts naming it get its faces.
Coordinates are the finished model's own, in metres.
`BuildParts.validate` stops the game at startup when a stage's parts and its recipe disagree.
Tests: `tests/smoke_build_sites.gd` builds every rack and boat from start to finish, `tests/smoke_build_machines.gd` every machine.
