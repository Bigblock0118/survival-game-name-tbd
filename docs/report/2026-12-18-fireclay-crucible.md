# Fireclay and the crucible (2026-12-18)

Asked for by Block (the last part of question 244, with question 282's ratio), on branch `claude/project-thread-1l6fxd`.

## What the player sees

- A new recipe, **Fireclay (2 clay : 1 grog)**: lay a lump of clay with Shift+right-click, fold in 1 grog, knead in a second lump of clay, and get 2 lumps of fireclay.
- A new coil recipe, **Coiled crucible (1 fireclay)**: a small thick-walled cup with a heavy floor and a pouring lip, three coil rows.
  The grog is already in the fireclay, so no temper is kneaded in and the crucible counts as grog-tempered (it cracks less in the firing).
- The unfired crucible dries, can be burnished, slumps back into fireclay (not clay) when soaked or carried into deep water, and pit-fires like any greenware into a **fireclay crucible**, soft or hard by the fire's heat.
- The fired crucible does nothing yet: smelting and casting are M9 (Block, question 284).
- A field guide page, "Fireclay and the crucible", with a picture (`fireclay`), after the pottery page; grog's source line names fireclay.

## How it works

- Items `fireclay`, `unfired_crucible` (greenware, fires into `crucible`), `crucible` (with a `crucible` block, `holds_kg` 0.5 for M9) in `data/items.json`; recipes `fireclay` (steps, pottery skill, count 2) and `unfired_crucible` (coil, input `fireclay`) in `data/recipes.json`.
- `Pottery.PRE_TEMPERED` maps a coil body to the temper flag it already carries (`fireclay` gives `temper_grog`); `Pottery.knead_temper` adds that flag instead of taking temper from the inventory.
- `Pottery.body_of` gives what greenware slumps back into (its coil recipe's input), used by `Pottery.slumps` and `Pottery.slump_carried`; `Pottery.clay_of` counts the coil recipe's input and extras of that input.
- Art: a `crucible` box model in `PotModels.BOXES` (8 cm tall), drawn on the ground and in the firing pit (`EntityViews.SCATTER_SHAPES`), and voxel icons for the three items from `pottery_icons_voxel.py` (same boxes).

## Tested

- `tests/smoke_crucible.gd` (step `smoke_crucible`): the recipe's ratio and name, kneading fireclay by hand into 2 lumps, coiling a crucible with sand carried (left alone), grog temper from the fireclay, hard firing, fewer cracks than untempered clay, potsherds when cracked, slumping back into fireclay on the ground and when carried.
- The guide, item uses, hints and both pottery steps pass with it.

## Left

- Open questions 630 to 633: fireclay batch size by weight, how much a crucible holds, soft-fired crucibles, other fireclay pieces.
- Melting copper in the crucible, the furnace lining and tuyeres: M9.
