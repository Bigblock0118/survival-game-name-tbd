# Item renames: plainer names (2026-12-21)

Block asked for a check of uncommon item names (report: `2026-12-21-item-name-check.md`, questions 1780 to 1793 in `docs/questions/q1780-item-names.md`).
This build renames what Block chose, as display names only.
Item, block and plant IDs are unchanged (`withies`, `travois`, `amadou`, `chinked_*`, `winnowing_basket` and the rest), so old saves load and `SaveSystem.VERSION` is unchanged.

## What changed

- Fish spear (was Leister), Willow rods (was Withies), Pole drag sled (was Pole travois).
- Copper ingot, Crushed pottery (grog), Hoof fungus and Fungus tinder.
- Einkorn wheat, Bog moss (sphagnum), Hazel thicket, Grey goose, Mallard duck, Wild leek (ramps), Plantain weed.
- Porridge, Stomach boiling bag, Comb with bee grubs, Bee glue (propolis), Beaver musk (scent lure), Soft feathers (down), Feather bedroll.
- Spinning wheel, Twine, Rope, inner bark, "soaked and dried (retted)".
- Drive shaft, Rope-making frame.
- Digging sticks (rough, fitted, refined), Rafter, Rotting.
- Rawhide strip, chipped, unfired clay, filler (for temper).
- Packed log wall, Moss-packed and Clay-packed dry stone, "Pack the gaps".
- Grain-tossing basket, toss, Tossed.
- Rough adze head.

## Where

- `data/*.json` names, recipe names, guide text and prompts, `scripts/` strings the player reads, and the name checks in `tests/`.
- `tests/golden/target_hints.txt` was written again (116 looks read differently, all from names).
- The design pages in `docs/design/` use the new words.

## Left alone on purpose

IDs, code comments, and names Block kept (Fireclay tuyere, Potsherd, Stone mortar, Fur mitts, Acorn grits, Cordage, Spindle whorl, Warp-weighted loom, the stone names, dehair, leach, smudge, riffles, burnish).
The art thread's moss and clay dry stone blocks (question 1403) should use the "Moss-packed" and "Clay-packed" names.
