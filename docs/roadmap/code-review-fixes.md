# Fixes from the outside code review (2026-12-28)

Block had the code on GitHub reviewed by Gemini and asked for its findings to be checked, then fixed (Block, 2026-12-28).
Each finding was checked against `main` first; the ones that held up are fixed here in eight pull requests, one after the other, and the choices they raised follow in a second pass.

## Decisions (all by Block, 2026-12-28)

- The save version may be bumped wherever that gives a cleaner fix.
- The block prank stays for development and playtests, and stops ticking while it is off.
- Stacking: identical empty things with a stack limit of 1 may pile up to 4 on a ground spot; nothing with contents, liquid, metal, wear, burnt hours, dryness or map marks piles.
  Part-done stacks average their timers, and stacks whose flags differ (plies, limed, fired soft or hard) stay apart.
- People refuse a filled jar or vessel in trade instead of its contents being lost.
- Eating: hold right click for about half a second, with a short bite cue, anywhere; a tap of right click lays all the food recipes on a surface without Shift.
- The crafting list: goal tiles stay after the first craft with a pinned "Last" pick on top, a search box shows with more than 10 recipes, recipes sort by progression with Ready badges, and a held tool brings its recipes to the top instead of hiding the rest.
- Optional glue and pitch stages stop and ask (right click to apply for higher quality, or hold left click to skip), and never skip by themselves.

## First pass: the bugs

1. Items copied or destroyed: stacking, containers, spoiling out of sight, trade ([stack-state](../design/stack-state.md)). First draft on main (pull request 1141).
2. Stations destroyed or stuck: the wooden spade, stations round one another, cracked cores, small blooms, coke ([fire](../design/fire.md), [bloomery](../design/bloomery.md)). First draft on main ([report](../report/2026-12-28-fire-stations.md)).
3. Co-op, loading and saving ([co-op](../design/coop.md), [saving](../design/saving.md)). First draft on main (report `docs/report/2026-12-28-coop-and-loading.md`).
4. Land filled in twice while the world is made ([regions](../design/regions-on-demand.md)). First draft on main (report `docs/report/2026-12-28-fill-once.md`).
5. Right click, holding to eat ([inventory](../design/inventory.md)), keys and menus. First draft on main (report `docs/report/2026-12-28-hold-to-eat.md`).
6. The crafting list, optional stages and joining by hand ([crafting](../design/crafting.md), [the plan](crafting-choices.md)). First draft on main (the pull request that changed this line).
7. The controller: button names in the prompts, working with the left stick held, dropping one ([controller](../design/controller.md)). First draft on main.
8. Smaller fixes and double-checks. First draft on main.

## Second pass (decided by Block, 2026-12-28; after the first)

- Crafting takes materials from piles on ground spots within about 2.5 m, never from chests or baskets. First draft on main.
- Working a piece on the ground swaps the best matching tool from the hotbar or belt into the main hand, shown in the hand. First draft on main (the same report).
- A finished workpiece offers "Craft another", with a key (R). First draft on main (the same report).
- Traders value a thing by the wear it has left and by how fresh food is, and a band's own stores spoil. First draft on main.
- `data/recipes.json` is split into a file for each goal in `data/recipes/` (`DataParts`), with one shared check of what a recipe needs (`RecipeRequirements`). First draft on main.
- Older hold-to-work recipes move to the hand moves of [hands-on crafting](hands-on-crafting.md), agreed with that work.

## Third pass: two more audits (approved by Block, 2026-12-28)

Block shared a second audit from Gemini and one from Codex the same day; each finding was checked against the game, and Block approved seven small fixes, most serious first.
They go in as one pull request, each its own commit.

1. Spinning after a restart, and what a load and leaving leave behind ([saving](../design/saving.md), [co-op](../design/coop.md)). The timers are cleared when a friend comes back as well as on loading (asked for by Block). First draft on main.
2. Forging can't be skipped ([forge](../design/forge.md), [crafting](../design/crafting.md)): what is made at an anvil can't be joined in the hands, and hammered, burnt or cracked metal comes back as it is, never as a fresh bar. First draft on main.
3. Items keep what is in and on them ([what stacks together](../design/stack-state.md)): belts with tools, filled vessels, loose and twined cord, and the parts of a removed recipe. First draft on main.
4. Shift+right click always lays craft stock ([inventory](../design/inventory.md)), a hewn beam, a slab and a copper spear too, on grass and soft ground too. First draft on main.
5. The material you use is the one that counts ([crafting](../design/crafting.md)): copper wire for cordage and any hide on a shield, on the ground and in the hands. First draft on main.
6. Tools on the belt count everywhere ([inventory](../design/inventory.md)). First draft on main.
7. Small clean-up ([crafting](../design/crafting.md), [forge](../design/forge.md), [inventory](../design/inventory.md), [keys](../design/key-binds.md)): the list says when a craft needs a fire, iron burns by the hours in the coals, and wrong or missing messages. The two for left-behind sawdust and a joined player's recipe tip were asked for by Block. First draft on main.

## One right-click list (approved by Block, 2026-12-30)

Block picked "Build both" on a card for the two short specs of the audit's crafting cleanups.
This one puts every right-click use in one ordered list ([right-click table](../design/right-click-table.md)); every click does what it did.
Words under the crosshair for the five uses that had none (sealing a leak, hollowing a log, mending, lashing, warping) are the second pull request; first draft on main once Block has seen them.
First draft on main.
