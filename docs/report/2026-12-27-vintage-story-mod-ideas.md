# Vintage Story mods: feature ideas for Stone and Embers (report)

Researched 2026-12-27. Ideas only, nothing built. No mod code or art is used or needed.
Mod popularity comes from hosting-company blog lists (BisectHosting, HostHavoc, LOW.MS) and the mod database's top page. Those are secondhand, so treat the ranking as rough.
Checked against ROADMAP.md, docs/roadmap and docs/design on main d875b980.

## Already covered or decided (no action)
- Primitive Survival (fishing, traps, weirs, smokers): built (weirs, traps, fish frames, seines, smokehouses).
- Expanded Foods and A Culinary Artillery: stews, clay oven and bread, cheese, drying, smoking, salting built. Still open from Q2213: butter, sauerkraut, sausage.
- Hydrate or Diedrate: thirst, summer heat and overheating built.
- Butchering: built. From Golden Combs (bees): kept hives, honey, mead, raiders built.
- BedSpawn: camp respawn on your bed built.
- Specialized Classes: ten classes built.
- XSkills: skills already grow by practice and teaching. Block ruled out generic XP levels, so skip perks and ability points.
- Chisel Tools copy and paste: Block decided there are no blueprints (2026-12-16). Our 2x2x2 cells already do the chisel's job.
- Rivers, Terra Prety, Stone Quarry: rivers, quarter-block terrain and chert/rock breaking exist.
- Eternal Seraph backpacks: pack frame and baskets built.
- Medieval Expansion, Firearms: wrong era.

## Suggested features, best fit first

1. **Gravemarker for your dropped things (from Player Corpse, a top-10 mod).**
   Today death drops everything where you fell and the map marks the spot. The mod adds a visible body and a waypoint.
   Idea: a body or cairn-like marker holding the pile, shown on the compass or map, so a long run back is findable. Check first whether dropped piles can despawn, because that is the real fear in the mod.
   Fit: small, uses existing map marks and the one-life rules.

2. **Prospecting readings saved on the map (from ProspectTogether and Auto Map Markers).**
   Panning already tells you what showed in the pan. Idea: a finding (a green streak, a copper outcrop you studied) can be marked on your bark or slab map as a sign, and in co-op shared with companions.
   Fit: extends `MapSigns` and panning, helps the copper and tin hunt (open question 91004, tin moors far out).

3. **Carry a full container, slowly (from Carry On, number 4).**
   Pick up a placed basket or chest with its contents and carry it in your hands or on your back, with a speed and stamina cost by weight.
   Fit: realism and hauling. Overlaps travois, sledge and the pack frame, so check storage-and-carrying.md for the lashed-load plan first.

4. **Ruins of earlier people (from Better Ruins and Ancient Dungeons, number 2).**
   Not medieval villages. Stone Age equivalents: standing stones, a burial mound, an old earthwork or deserted hut ring, found by exploring, with loot and a lesson in the journal.
   Fit: extends old work sites and cave camps, and gives long-range exploration a reason in the huge world.

5. **Dogs first, then other taming (from Pet AI and its companion mods, number 7).**
   Pet AI is a framework for taming wolves, foxes, horses, bears. Our plan already says pack animals wait for tamed animals, and kept dogs already keep raiders off hives.
   Idea: a wolf pup raised into a hunting and guard dog first, horses and cattle (tamed aurochs) later.
   Fit: ties hunting, husbandry and the later pack animal decision (Q2218). Needs a design question, so ask before building.

6. **Server tools: land claims and proximity voice (C&N Claims, RP Voice Chat, Vinconomy).**
   Claims were the fifth most downloaded mod. You said servers matter, and claims stop griefing on a shared server. Voice chat would likely need a plugin, which the plugin rule allows only with your approval.
   Fit: co-op and servers phase, not now.

7. **Small quality-of-life items (Status HUD Continued is the most downloaded mod on the site).**
   Players want temperature, time and body status readable at a glance. We have a clock and meters, so this may only need an option for a compact status line. Knapster (easier knapping with the mouse) hints at the same: an accessibility choice for the knapping and clay minigames.

8. **Mill brakes and better rotors (Millwright).**
   Mechanical power exists with clutches. Brakes and a second windmill type are cheap extras for the machine age.

## Worth knowing
- Mods that stay popular fill gaps in the base game: carrying, death recovery, map notes, taming, ruins. Of those, ruins and taming are the biggest content wins for us.
- Mods that add levels or perks are popular with players, but Block's rule rules them out here.

## Sources
- <https://www.bisecthosting.com/blog/vintage-story-mods-popular-most-download-2025>
- <https://hosthavoc.com/blog/best-mods-for-vintage-story>
- <https://low.ms/blog/best-vintage-story-server-mods>
- <https://mods.vintagestory.at/list/mod?sort=downloads>
