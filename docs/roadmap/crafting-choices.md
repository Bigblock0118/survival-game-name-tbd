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
  - The crafting window's list used it, with a filter box on long lists; the window is gone since weaving and coil pots moved into the world (Block, question 782).
  - Laying the same stock again chooses last time's recipe straight away; E still changes it before work starts.
  - `HandAssembly` (`scripts/gameplay/hand_assembly.gd`) joins a part in each hand when R is held (`request_hand_work`).
  - The crosshair box names the likely craft for stock in hand at a spot to lay it and for an unchosen workpiece; the hint box says "Hold R" when the two hands hold parts that join.
  - The pick list by the crosshair (`CraftPicker`, from the in-world knapping work, PR 266) takes its rows from `CraftChoices` too, through `CraftInWorld.rows(e, authority, pid, show_all)`: headings (skipped when moving), greyed rows that can still be chosen, the remembered pick, and a "Show N more (other tools)" row.
    The picker keeps the mouse captured, so it has no typed filter (the crafting window's filter box went with the window, question 782).
- **Visual and in making order (asked for by Block, 2026-12-25: "the crafting choices should be visual and in order of when it can be made"):** first draft on main (pull request 873).
  Both runs of the pick list (can make now, missing something) are ordered by making steps from bare hands (`CraftOrder`), each row shows the icon of what it makes, and the highlighted one shows what it takes as icons with carried counts.
  It was built with two run headings; Block's order of 2026-12-28 (below) replaced them.
- **Goal first, then a short list (chosen by Block on a card, 2026-12-26, option A "Pick a goal first"; asked for after his playtest: the pick list "needs a more user friendly way to pick what to craft", since one order only suits one point in progression):** first draft on main (pull request 916).
  A long pick list (a stick's 20-odd recipes) first shows goal tiles, one per group that has rows (Tools, Hunting and traps, Fire and light, Building, Containers, ...) with "N ready, M later", then a short list inside the chosen goal, earliest first.
  Every tile and row shows the game's own item picture, never letters (Block, 2026-12-26); a tile uses the picture of the earliest thing the goal can make.
  Built: the tiles (`CraftChoices.goal_tiles`), a goal's list, back to the tiles, and tests; question 91601 (when the tiles show) is as built until a playtest.
  Next step: Block's look at it in the game; the drawn tech tree (pull request 917) sorts items into similar groups, so the goals could share its group rules once that merges.
- **Tools put together part by part in the hands (asked for by Block, 2026-12-26):** first draft on main (pull request 923).
  Block: "putting together an axe be two handed not ground placed you take the notched axe head (which should be part of knapping) in the off hand and the handle in the main hold the craft button, then have the cordage in the off hand or pitch and do the same".
  The axe head's knapping outline has a notch in each side of the butt, and the knapped item is the notched stone axe head.
  Its icon and ground model show the notches too (drawn by `tools/items/notched_axe_head_art.py`; Block, 2026-12-26, shown a before and after sheet: "it looks good").
  A recipe marked `"in_hands": "joins"` is joined one part at a time with hold R (the craft button is unchanged): the head and the haft make an unfinished piece (`hand_piece`), then each later part goes in the off-hand (`HandAssembly`; `docs/design/crafting.md`).
  The stone-age hafted tools are never worked on the ground; a metal tool's cast head is hammered and ground on a workpiece, which then hands it back ready to haft.
  Decided by Block (2026-12-27, questions 92302 and 92303): arrows and darts are joined in the hands too, and holding R with the piece in the off hand and the main hand empty takes an unfinished piece apart with every part back. Both are a first draft on main (pull request 979). Block kept that hand order and stacks (2026-12-29, question 97901).
  Next step: Block's try in the game.
- **Quick wins (asked for by Block, 2026-12-28, after the outside code review):** first draft on main (the pull request that added this line).
  The goal tiles stay after the first craft, with a "Last: <recipe>" tile before them; a list of more than ten recipes has a search box; one list earliest first with a Ready badge; what the held tool starts comes to the top on a gold ground and nothing is hidden.
  An optional step (glue, pitch, pressure flaking, stitching) stops and asks, on the ground and in the hands, and never passes by itself.
  Holding R makes arrows and darts one after another.

## Decisions

- **Decided (Block, 2026-12-28):** the four lines of "Quick wins" above.
  They replace question 835's "Show N more (other tools)" row and question 836's headings and its filter threshold (12, now 11).

- **Decided (Block, 2026-12-20, Q830):** laying the same stock again keeps last time's pick set straight away; E changes it before the first strike (as built).
- **Decided (Block, 2026-12-20, Q831):** greyed recipes missing parts, a tool, dry wood or a surface stay choosable (as built).
- **Decided (Block, 2026-12-20, Q832):** assembly in the hands takes the same swings as a workpiece and counts as the recipe's lowest work surface (as built).
- **Decided (Block, 2026-12-20, Q833):** a tool stage of work in the hands uses the best tool carried anywhere, belt, hotbar or back (as built).
- **Decided (Block, 2026-12-20, Q834):** any steps recipe whose stock is in one hand and a part it uses in the other can be joined in the hands, not only hafting (as built).
- **Decided (Block, 2026-12-20, Q835):** with a tool in hand, crafts other tools start stay behind the "Show N more (other tools)" row (as built).
- **Decided (Block, 2026-12-26, on a card, question 92301):** the hafted stone axe, ground stone axe and adze, stone knife, stone-tipped spear, flint sickle, harpoon and incisor chisel are put together part by part in the hands and not on the ground; the copper and bronze tools' cast heads are hammered and ground on the ground first, then hafted in the hands.
- **Decided (Block, 2026-12-20, Q836):** keep the group headings and their thresholds, headings from 8 rows and a filter box from 12 recipes (as built).
  The filter box was in the crafting window, which Block's answer to question 782 removed the same day; whether the pick list gets one instead is question 1003.

## Open questions

- Open questions 830 to 836 are in `docs/questions/q830-crafting-choices.md`.
- Question 91601 (when the goal tiles show) is in `docs/questions/q91600-craft-goals.md`.

## Ingredient groups (approved by Block, 2026-12-30)

Block picked "Build both" on a card for the two short specs of the audit's crafting cleanups.
This one names each repeated set of choices once ([ingredient groups](../design/ingredient-groups.md)); every recipe loads as before.
Rewriting every recipe into one new format was proposed against and isn't planned.
First draft on main.
