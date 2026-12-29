# More wild animals

The eight Kyle picked on 2026-12-28 (`docs/roadmap/more-wild-animals.md`): raven, adder, wolverine, pine marten, mountain hare, red squirrel, white-tailed eagle and pond turtle.
They are ordinary animals (`Animals`, `data/animals.json`); this file holds only what is new about them.
Everything here runs on the host, and what clients must see is in the animal's entity.

## Birds that fly (`WildFliers`)

A flier has `flies` in its species and, in the air, `air` (`circle` or `land`), `ring` (the point it circles) and `foot` (the ground under it).
One killed in the air drops at `foot`, where its carcass and blood lie.
Ravens gather over a carcass at least 0.9 m long that has lain a while (`gather`, from the population pass), circle over it, and land to peck some of its `yield` away while nobody is near.
Once a game day for each player there is a chance that a part-eaten deer lies out of sight with ravens over it (`finds`, numbers in `raven_finds`).
Ravens over a carcass aren't counted against how many ravens may live near a player.
The eagle lives by the sea, lakes and the river (`by_water: "wide"`), takes a fish near the surface, carries it to the nearest shore and eats; driven off, it leaves that fish as a carcass.
The fish it takes is a live one that was already in the water, so nothing is made from nothing.

## Up trees and under water (`Climbers`, `Baskers`)

A scared squirrel or marten runs to a tree near it that isn't on your side, climbs, and keeps the trunk between you and it (`climbs`; state `climb`).
The pond turtle lives by still fresh water in the south (`by_water: "still"`, `lat_max`), lies on the bank and slips under when you come near, then comes back to the same spot (`slips_in`; state `dive`).

## The adder

Its bite is one of `SeaDangers`' stings (`survival.json`, `sea_stings.kinds.adder`), with `on_land`: treading on it bites, the foot hurts and slows you for about a day.
It hisses first (`warn_m`, `warns`); sneaking near makes it slide off, and shoes stop the bite.
It leaves no footprints (`no_prints`).

## The wolverine

It runs from you, but closer than `corner_m` it turns and bites (`Animals._step_charge`).
`Raiders` counts it among the raiders of food stores and food on the ground, only in the biomes it lives in (`_lives_at`).
`Raiders.rob_trap` rolls each game hour for a dead catch waiting in a land trap: the catch is gone, the trap's line says who took it, and the local wild stock loses the animal as if you had taken it.
Live traps, pits holding a driven animal and water traps are left alone.

## The mountain hare's winter coat

An animal that appears in its `winter_coat` months gets `white`, which its carcass keeps; `LandModels.look` draws the white model.
One already about when the season turns keeps the coat it has.

## Models, furs and other goods

Small-voxel models sculpted by `tools/animals/land_animals_voxel.py` into `assets/models/land/`, drawn by `SeaModels` through `LandModels`.
A flier always keeps its moving model, however far off, as it is seen against the sky.
Wolverine and marten pelts go through the usual scraping and brain tanning into cloaks, mitts, hoods and foot wraps; squirrel pelts make mitts and foot wraps.
`eagle_feathers` fletch arrows and darts a little better than other feathers, and a `turtle_shell` is a bowl as it comes.
