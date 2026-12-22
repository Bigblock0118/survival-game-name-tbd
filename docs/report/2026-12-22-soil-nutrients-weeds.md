# Soil nutrients, crop rotation and weeds (2026-12-22)

Built from Block's answer to question 2211 (2026-12-22, on a card: "three nutrients plus weeds", after Vintage Story).
Branch `claude/project-thread-azk1da`.

## What changed

- A tilled plot keeps three nutrients, nitrogen, phosphorus and potassium, instead of one number (`SoilNutrients`, `data/soil.json` "nutrients").
  They start from the soil's nutrients, tilted by ground and varied across the land, so neighbouring plots are alike and distant ones differ.
- Each crop feeds mostly on one of them (`feeds` in its crop in `data/plants.json`): einkorn, barley and nettles on nitrogen, flax and dandelions on potassium, ramps on phosphorus.
  A harvest takes its draw from that one and a quarter as much from the others, so the same crop over and over runs its nutrient down, and a different crop next does well.
  Draws went up about half, since they now fall mostly on one nutrient.
- Nutrients creep back toward the soil's own level: half the loss in 20 game days while the plot lies fallow, a quarter as fast under a crop.
- Fertilizers feed the three in their own mix: wood ash mostly potassium, manure mostly nitrogen, bone meal phosphorus, compost a little of all three.
  Ash from a grass fire on tilled ground counts as wood ash.
- Weeds (`Weeds`, `data/soil.json` "weeds") come up on a sown plot over its growing days, faster with wild grass round it, and slow the crop (up to 60% at full weeds).
  E on a weedy growing crop or a weedy bare plot pulls some by hand; a till tool's right-click hoes them (a wooden hoe clears them in a stroke).
  Weeds left at the harvest stay on the plot for the next sowing.
- The plot reading and the crosshair box show the three nutrients, what the crop feeds on, the fertilizer that helps a low nutrient most, and the weeds; the crosshair offers pulling and hoeing.
- New field guide page "Fields and crops"; the compost page and the ash and manure lines say what each feeds.

## Saves

Plots saved before this read their one nutrient as all three and their one fertilizer number on all three, and old crops start with no weeds, so old saves load right: no `SaveSystem.VERSION` bump, and generation is unchanged.

## Tests

New smoke step `smoke_soil_nutrients` (20 checks); `smoke_m5_farming`, `smoke_flax_crop` and `smoke_husbandry_answers` now read the three nutrients (wood ash raises the mean fertility less, since it is mostly potassium).

## Open

Questions 2240 to 2245 (`docs/questions/q2240-soil-nutrients-weeds.md`).
