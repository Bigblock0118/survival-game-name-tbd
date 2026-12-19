# Quicker crafting choices (asked for by Block, 2026-12-19)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block asked how to make choosing what to craft less cumbersome and more intuitive, and asked for six ideas to be built on their own branch, separate from the in-world knapping work (2026-12-19):

1. What you hold plus what you aim at sets the choices: a flake aimed at a stick offers carving, a hammerstone aimed at chert offers knapping.
2. Things you can make right now come first; recipes you're missing parts for drop to the bottom, greyed out, with what's missing shown.
3. It remembers your last pick for each material, so making five spear shafts in a row takes one choice.
4. Long lists get grouped (a stick has over 20 recipes), under headings like tools, building and fire, or with a few typed letters to filter.
5. Assembly from your two hands: hold the head, put the haft in your off-hand, then hold to haft, with no list at all.
6. Hints point at the next item: the crosshair names the likely next craft, so you rarely open the list.

## Status

- **Built (first draft, branch `claude/project-thread-pxqg6j`):** all six.
  - `CraftChoices` (`scripts/gameplay/craft_choices.gd`) orders, groups, narrows and filters what a workpiece offers, and remembers the last pick per stock item in the player (saved with the player).
    It is UI-free so every list that picks a recipe uses it.
  - The crafting panel's list uses it (main), with a filter box on long lists and a row to show what the held tool doesn't start.
  - Laying the same stock again chooses last time's recipe straight away; E still changes it before work starts.
  - `HandAssembly` (`scripts/gameplay/hand_assembly.gd`) joins a part in each hand when R is held (`request_hand_work`).
  - The crosshair box names the likely craft for stock in hand at a spot to lay it and for an unchosen workpiece; the hint box says "Hold R" when the two hands hold parts that join.
- **Waiting on:** the in-world knapping and carving branch (`claude/project-thread-0m92i6`, thread "Move knapping and carving into the world") replaces the panel's list with a pick list by the crosshair, `CraftInWorld.rows`.
  Agreed between the two threads: once that merges, `CraftInWorld.rows` takes its order, headings, greyed rows and remembered pick from `CraftChoices.entries` and `visible_entries`, so the logic lives in one place.
  Next step: merge main into this branch after that pull request lands and switch `CraftInWorld.rows` over (heading rows `{"id": "", "heading": true}`, skipped by the picker's selection).
- Open questions 830 to 836 are in `docs/questions/q830-crafting-choices.md`.
