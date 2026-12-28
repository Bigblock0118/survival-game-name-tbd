# Features taken from Vintage Story mods (chosen by Block, 2026-12-27)

Part of the plan in `ROADMAP.md`.
Block asked for research on popular Vintage Story mods and for features the game may want (2026-12-27); the research is in `docs/report/2026-12-27-vintage-story-mod-ideas.md`.
Ideas only come from what the mods do for players, not from their code or art, and no Vintage Story files are used.
Block picked five of the seven ideas, and has answered some of their questions, on 2026-12-27 ("1. Marker on your dropped items ... 5. Dogs ...").
Picking an idea puts it in the plan.
Block then asked for all five to be built (2026-12-27), each in its own pull request; their progress is in those pull requests, not here.
The designs below are proposals: each choice is a question in `docs/questions/q95500-mod-inspired-features.md` (numbers 95501 to 95509, named under each idea) and stays open until Block or Kyle answers it; all nine but 95507 (a tuning number, as built until a playtest) are now answered.

## Not picked (ideas only)

- **Land claims and nearby voice chat for servers.** Claims would stop griefing on a shared server; voice chat would probably need a plugin, which is allowed only with Block's or Kyle's approval (see "Engine and code" in `CLAUDE.md`).
  Both wait for the co-op and servers phase.
- **A compact status line, and an easier knapping option.** The clock and meters already show most of it; revisit after a playtest if players ask.

Already covered or ruled out, so not suggested: expanded foods, thirst and summer heat, bed respawn (camps), classes, bees, butchering, fish weirs and traps (all built); XP skill perks (skills grow by practice, and Block ruled out generic XP levels); chisel copy and paste (Block decided there are no blueprints, 2026-12-16).

## Suggested build order

Each is its own pull request, one system per branch.
Block decides the order; this is only a suggestion.

1. **Marker on your dropped things.** Smallest, helps every player, no world generation change.
2. **Prospecting finds on the map.** Small, reuses the map's auto signs.
3. **Carrying a full container.** Independent of the others; touches placed storage and the load rules.
4. **Dogs, step one** (a tamed dog follows you and warns of danger). Touches animals, husbandry and co-op sync.
5. **Stone Age ruins.** Changes what the seed generates, so it bumps the save version and rewrites the generation golden file; it should wait until the open world pull requests that edit the generator (deep sea, pull request 952, and the far-land memory work) have merged.
6. **Dogs, step two** (hunting help), after step one has been played.

## 1. Marker on your dropped things

**What is there:** dying drops every carried stack as a loose item where you fell (`PlayerSurvival.die`), and your map in the map slot gets the "Where I fell" sign (`Maps.mark_auto`).
Food lying on the ground is raided (`Raiders.step_ground`).
What is missing: close up, loose stacks in a 0.5 m ring are easy to miss in forest, at night or under snow; and a player without a map has nothing to follow.

**Proposal (from Player Corpse, a popular mod that leaves a body holding the player's things):**
- Your remains: a body lying at the spot you died, drawn from your own look, with your gear heaped beside it as one pile rather than a ring of stacks.
  It is a world marker you can see from a distance and aim at, not a UI beam or arrow.
- The pile is the existing pile entity (`GroundSpots`), so picking up, one or all, works as it does now.
- The map keeps its "Where I fell" sign; walking within sight of the remains in co-op shows them to everyone.
- The remains fade away after a long time with the pile's contents left lying, so nothing piles up in a world.
- One life only worlds: the remains are where a ended player's things lie, and the others can still collect them (as now).

**Decided (Block, 2026-12-27, question 95501 (a)):** the form is a body lying where you fell with your gear heaped beside it as one pile.
**Decided (Block, 2026-12-27, question 95502 (a)):** anyone may take your things in co-op, as now.
**Built (first draft on main (pull request 956); `docs/design/remains.md`):** your body lies where you fell with your gear heaped at its side as one pile, held by the remains entity itself (`Remains`) rather than ground piles, since a `GroundSpots` pile holds only one kind of thing.
E takes the next stack, hold E all that fits, and the body goes with the last of it; the owner is told who took what.
The body fades after 30 game days with the gear left lying loose (a tuning number, question 95601).

**Touches:** `player_survival.gd`, `GroundSpots`, a new small helper for the marker and its view, `docs/design/survival.md`, `docs/design/inventory.md`.
**Save version:** none expected (entities carry a type and a position); check on build.
**Co-op:** a host-made entity like any other; it needs no new forwarded call.

## 2. Prospecting finds saved to the map, and shared in co-op

**What is there:** panning tells you what showed in the pan, and a map you carry marks old work sites by itself (`Maps.mark_place`, signs with `auto_only`, not counted against the page's sign cap).
Nothing records where you found ore; you remember it or mark a sign by hand.

**Proposal (from ProspectTogether and Auto Map Markers, both popular map helpers):**
- A good find marks itself on the maps you carry: a panning with a green streak or a nugget, and an outcrop you studied as copper or tin ore, each as an auto sign with a small label ("Copper streak in the pan, rich").
- Signs fade on bark with the page like the other auto signs and can be scraped off.
- Co-op sharing: a companion within the teaching range (6 m) gets your finds written on their map once, the way teaching works, so nobody hands maps around.
  The sign keeps whose find it was.
- A tin find matters most, since tin moors are rare far out (Q91004).

**Decided (Block, 2026-12-27, question 95504 (a)):** a companion within the teaching range gets your finds once, with whose find it was.
**Decided (Block, 2026-12-27, question 95503 (a)):** a panning streak or nugget and an ore outcrop you studied each mark themselves.

**Touches:** `Panning`, rock and ore studying, `Maps` (a new `find` sign in `data/maps.json`), `docs/design/maps.md`, `docs/design/copper-working.md`.
**Save version:** none expected (one more entry in a page's `signs`, as for old sites).
**Co-op:** runs on the host in the survival step; the map travels with the inventory, so no new forwarded call.

## 3. Carrying a full basket or chest, slowly

**What is there:** hold E on a small placed container picks it up with its contents; a big one empties into your inventory and is picked up (`TakeUp`).
A hauler (travois, sledge) takes a lashed log, and the pack frame carries a back load.
Weight only slows you (`inventory.md`).
Moving a full chest means emptying it and refilling it at the new place.

**Proposal (from Carry On, a popular mod that lets players lift storage with its contents):**
- A placed basket, box or chest up to a weight limit can be lifted whole with a hold (hold E, then it rides in both hands), contents kept.
- Carried this way you walk slowly by the contents' weight, cannot sprint, climb, or swim (you set it down at the water's edge), and both hands are busy, like the log you drag.
- Set it down with right click where you aim, onto a hauler's bed, or into a canoe.
- Larger or heavier ones are not lifted: they need emptying or a hauler, so the travois and sledge keep their job.
- Dropping it (dying, falling in water) sets it down where you are; fragile contents (pots, greenware) take the same knock the fall table gives them.

**Decided (Block, 2026-12-27, question 95505 (a)):** build it: lifted whole up to a weight limit, heavier ones still need a hauler.
The weight limit is a tuning number, built as what a pack frame carries until a playtest.
First draft on main (pull request 960): Shift+E at a storage basket, plank box or storage jar lifts it whole up to 40 kg (`Lifting`), carried in both hands slower by its weight with no sprinting, climbing, swimming or hauling, and tools, E, eating and drinking waiting; right click sets it down where aimed, or onto a drag sled, sledge or boat as cargo (lifted off from its panel); deep water, a hurtful fall, a jump or dying set it down where you are.
Its questions are 96001 to 96004 (`docs/questions/q96000-carry-full-containers.md`): Block kept Shift+E as the key and nothing breaking when it is dropped (2026-12-27, on cards), and two tuning numbers are as built until a playtest.

**Touches:** `Storage`, `TakeUp`, `Hands`, `Haulers`, `FallDamage` for the knock, `docs/design/storage.md`, `docs/design/haulers.md`, `docs/design/inventory.md`.
**Save version:** possibly one, if a carried container is a new place in the player dict; check on build.
**Co-op:** needs a `ReplicaAuthority` override and an entry in `FORWARDED` for the lift and set-down requests.

## 4. Stone Age ruins to find

**What is there:** abandoned and decayed camps, four kinds of old work sites that teach a technique (`OldSites`) and rare cave camps with paintings (`CaveCamps`), all placed per region from the seed and kept out of the save.
The larger world gives little reason yet to walk far.

**Proposal (from Better Ruins and Ancient Dungeons, the most downloaded worldgen mods; here Stone Age, not medieval):**
- **Standing stones:** a small stone circle or a row of upright slabs on a ridge, set to line up with the midsummer or midwinter sunrise.
  Studying one writes the alignment in the journal and teaches reading the sun's rise to tell the season (a link to the finding-the-way pages).
- **Burial mound:** an earth mound over a stone cist with grave goods (a bone bead string, a flint blade, a pot, sometimes a copper bead on the later ages' ground).
  Opening it takes digging; the goods go in the journal as a find.
- **Hut ring:** a ring of post holes and hearth stones with a midden of bones, shells and potsherds that tells what the people ate.
- All rare, placed per region from the seed like `OldSites`, farther out than the first map so they give a reason to cross the larger world; each writes a journal line once and marks itself on a carried map like the old work sites.
- No tech unlock and no combat: the reward is knowledge, a find and a landmark.

**Decided (Block, 2026-12-27, question 95506 (a)):** all three kinds.
How rare is a tuning number (95507, as built until a playtest).
**Status:** first draft on main (pull request 957; design `docs/design/ruins.md`, questions 95701 to 95704), save version 103; Block said yes to merging it (2026-12-27).
Block answered 95701 to 95703 on cards (2026-12-28): hut rings get a ring of half-block post holes inside the stone footing (95701 (b), first draft on branch `claude/project-thread-j7wxtg`, its pull request after 957), only a player who has read the stones is told the season by the sunrise (95702 (a), as built), and taking grave goods has no consequence (95703 (a), as built).

**Touches:** a new helper beside `old_sites.gd` (a `Ruins` placer), `data/discovery.json`, `WorldGenerator._finish_job`, `Maps`, `Journal`, field guide pages, art for the finds.
**Save version:** yes: it changes what the seed generates, so bump `SaveSystem.VERSION` and rewrite `tests/golden/generation.txt` (`bump-save-version` skill).
**Co-op:** generated entities and blocks, so no new call.
**Order:** after the open world generator pull requests (deep sea, pull request 952) so the placement rules are written once.

## 5. Dogs: raise a wolf pup to hunt and guard

**What is there:** wolf pups spawn with their mother, E grabs one as a live item, and a fed wolf pup tames into a dog that keeps raiders off a hive or storage (`Husbandry`, `Husbandry.dog_near`).
A kept dog stays where it is set down and does nothing else.
A pup taken from the wild takes from the predator stock (`WildStocks`).
Pack animals (horses, cattle) are a later-age suggestion waiting on taming (question 2218, `later-ages.md`).

**Proposal (from Pet AI and its companion mods, a popular taming framework):**
- **Step one:** the grown dog follows you when you call it (a key or a right click with food), stays at the camp when told, and warns you: it growls and turns to face wolves, bears and raiders it senses before you do (a short message and a sound; no new meter).
  It needs meat now and then; a hungry dog wanders off to find its own and a starved one leaves for good.
- **Step two** (after step one has been played): it helps hunt: it tracks a wounded animal's blood trail and flushes small game, shown through the existing wound and track systems.
- A dog fights only to defend you, can be hurt, and can die; it is one kept animal in the save like the goat.
- Horses and cattle stay a later decision (question 2218), after dogs show how well following and commands work.

**Decided (Block, 2026-12-27, question 95508, "a and be for dogs", read as options (a) and (b) together):** the dog follows when called, warns of danger and later helps hunt, and can also be left at camp as a guard.
**Decided (Block, 2026-12-27, question 95509 (a)):** it fights only to defend you or the camp, can be hurt and can die.
**Step one:** first draft on main (pull request 961): E or the "Come here" and "Stop" gestures to follow or stay, growling at danger, going off hungry and leaving if starved, and fighting only to defend you or its camp (95509 (a)); design in `docs/design/husbandry.md`, questions 96101 (answered by Block: E on the dog, plus the Come here and Stop gestures) and 96102.

**Touches:** `Husbandry`, `Animals` (a follower step), `Senses`, `Wounds`/`Footprints` for step two, `data/animals.json`, `docs/design/husbandry.md`, `docs/design/animals-hunting-traps.md`.
**Save version:** probably (a kept animal gains follow and hunger state); check on build.
**Co-op:** a follower must be owned by one player and synced to others; needs a forwarded call for the commands, and the host-only step like other animals.
