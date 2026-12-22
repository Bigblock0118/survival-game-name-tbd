# 2026-12-22: mushrooms with look-alikes, and food poisoning

Chosen by Block from the Vintage Story comparison ranking (2026-12-22); Block answered questions 2020 to 2024 on cards the same day.
Branch `claude/project-thread-d1vndz`; design in `docs/design/mushrooms-and-poisoning.md`.

## What was built

- Eight mushrooms in four look-alike pairs (question 2020): field mushroom and death cap, chanterelle and false chanterelle, cep and fly agaric, morel and false morel.
  They are plant stands in `data/plants.json` that show only in their fruiting months and are invisible and out of reach the rest of the year (`hidden_stage`); a new `under_birch` place for ceps and fly agarics.
- Look names until known (question 2022): items and stands read as "Pale gilled mushroom", "Yellow funnel mushroom" and so on until the player studies a raw one in hand with I, or eats one (safe kinds at once, poisonous ones when the sickness starts); knowledge is per player and outlives death (`Mushrooms`, `request_study_mushroom`, forwarded in co-op).
- Cooking (question 2023): every kind roasts or boils into its cooked item; a cooked death cap is as deadly, fly agaric and false morel are milder, morels are safe only cooked.
- Food poisoning (questions 2021 and 2024, `FoodPoisoning`): courses of a kind with a delay and phases, for spoiled food, raw shellfish, snails and elderberries, pond water and the mushrooms.
  One death cap kills a fed, rested player over about four days, after a false recovery; charcoal powder swallowed before the sickness starts halves it and the player lives.
  Spoiled food and pond water cost what they did before, only later; the HUD shows the illness as a badge; health doesn't recover while it has symptoms.
- Art: voxel stands (8 kinds, 2 looks each) with far sprites, icons and ground models for the 16 items; previews in the project files `previews/mushrooms/`.
- Field guide: "Mushrooms" (with the look-alike picture `mushroom_lookalikes`) and "Food poisoning" pages, updated spoilage, remedies and water pages, source lines, inspect thoughts.
- `SaveSystem.VERSION` 45 (new generated species shift generated entity ids; an old `gut_h` carries on as a pond water course).

## Changed on purpose

- Spoiled food, raw shellfish, snails and elderberries no longer cost health the moment you eat them, and pond water no longer upsets you at the sip: each makes you ill some hours later (Block, question 2024).
  The smoke checks for spoiled fish, pond water and charcoal powder were updated to match.
- Charcoal powder is also swallowed (right-click) while the stomach has food in it, so it can be taken after a doubtful meal.

## Tests

- New smoke step `smoke_mushrooms` (data, world stands, seasons, picking, look names and studying, death cap course with and without charcoal, spoiled food, raw shellfish, pond water, old saves, eating).
