# Quicker crafting choices (2026-12-19)

Asked for by Block (2026-12-19): "how can we make the crafting choices less cumbersome and more intuitive", then the six ideas, built on their own branch.
Branch `claude/project-thread-pxqg6j`.

## What the player sees

- The crafting list puts what you can make now first, under headings (Tools, Hunting and traps, Fire and light, Building and so on).
- What you lack parts, a tool, dry wood or the right surface for is greyed at the bottom under "Missing something", with what's missing on the line below.
- The tool in your hand narrows the list to what it starts, plus work by hand; "Show N more (other tools)" lists the rest.
- The pick list by the crosshair (from the in-world knapping work) shows the same rows, with the headings skipped as you scroll.
- The crafting window (now used for weaving and coil pots) has a box to type a few letters into on a long list ("dig st" finds the digging sticks); the pick list by the crosshair keeps the mouse and keys for picking, so it has none.
- The last thing you made from a stock is remembered: laying the same stock again sets it to that recipe at once, so a row of clubs takes one choice; E still changes it before the first strike.
- The crosshair box names the likely craft: "Lay the stick here to craft with it (likely: club)", and "Choose what to make (likely: ...)" on an unchosen workpiece.
- Hold one part and put the other in the off-hand (an axe head and a haft, a pole and a spear point, a stick and a flake), then hold R: the job is worked in your hands with no workpiece and no list.
  The hint box says so when your hands hold parts that join.

## How it works

- `CraftChoices` (`scripts/gameplay/craft_choices.gd`): UI-free ordering, grouping, narrowing, filtering, the remembered pick (`craft_last` in the player) and `likely`.
  The pick list by the crosshair gets it through `CraftInWorld.rows(e, authority, pid, show_all)`; the crafting window's list uses it directly.
- `HandAssembly` (`scripts/gameplay/hand_assembly.gd`) with `GameAuthority.request_hand_work`, forwarded for co-op clients.
- `data/recipes.json` "choices": the headings, their order, thresholds and a few overrides, validated by `GameData`.
- No save format change: `craft_last` and `hand_job` are new optional keys in the player, and saves without them load as before.
  `SaveSystem.VERSION` stays 37.
- Design notes: `docs/design/crafting.md`; plan: `docs/roadmap/crafting-choices.md`; open questions 830 to 836 in `docs/questions/q830-crafting-choices.md`.

## Tested

- New smoke step `smoke_craft_choices`: headings for every recipe, the stick's list and its order, narrowing by a hammerstone, the filter, the remembered pick and re-laying, the likely craft, and a hafted stone axe made in the hands (11 swings, parts taken at the end, the flake on the belt worn, the same quality as on the ground), with missing cordage refused and a hand swap dropping the job.
