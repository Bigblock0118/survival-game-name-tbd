# Steam store page text: Stone and Embers (draft)

Part of the pre-launch plan in [prelaunch-promotion](../roadmap/prelaunch-promotion.md); the Steam path there is "proposed, no date".
**Draft for Block and Kyle to edit.** Nothing here is approved, nothing has been entered into Steamworks, and no release mode (Early Access or full release), price, date or Next Fest slot is chosen.
Owner: Block.
Every claim below is checked against `main` (a62edbecc, 2026-12-24) through `CLAUDE.md`, `ROADMAP.md` and the design files it links; where a claim is a judgement call or needs a fresh look at the build, it is marked **(verify)**.
Wording rule from the promotion plan: say "in development", make no date, price or future-feature promises, and show only what the game does now.

## 1. What the game honestly has today

Use this table as the source for every sentence on the page. If it isn't here, don't claim it.

| Area | Built on main now | Not built, don't imply |
| --- | --- | --- |
| Start | A new game starts with nothing in an early-spring wilderness; first night, shelter and fire are the opening problem. | A scripted tutorial or story. |
| World | Voxel world in 1 m blocks split into 0.5 m cells; digging in two steps; endless map with rivers, lakes, caves, mountains, a sea and islands; seasons, weather, wind, storms and lightning. | Biomes beyond those in the roadmap (Kyle's biome work is in progress). |
| Crafting | Materials with conditions and quality (green or seasoned wood, flawed stone); knapping, hafting, cordage twisted turn by turn, weaving, pottery, hide work, tool forms; all worked in the world, no crafting window. | Generic XP levels (the design rejects them). |
| Survival | Cold, hunger, thirst, fatigue, wetness, summer heat, illness (mushrooms, spoiled food, bad water), sprains and falls; one-life worlds as an option. | A fixed difficulty ladder. |
| Food and farming | Foraging, fishing, hunting, traps, butchery, cooking and one-pot stews, drying, smoking, salting, cheese, bread in a clay oven, beekeeping, farming with soil nutrients and crop rotation, herding. | Hunting is shown only briefly in clips; keep graphic butchery out of the capsule shots. |
| Building | Freeform walls, doors, beams, rafters and roofs, brush, daub, cob, brick and dry stone, rooms with insulation, cellars, smokehouses. | A finished building system (M5 is in progress). |
| Metals | Copper: panning, smelting, casting, cold and hot working. Tin and bronze: alloying, moulds, bronze tools, bellows, tongs. | **Iron, steel and industry are not built.** The tagline "Stone, copper, bronze, iron, industry" is the plan, not the game. |
| Machines | Waterwheel and windmill mills, shafts, gears and rope belts driving a stamp mill, trip hammer, saw mill, threshing drum, rope walk. | Anything powered by steam or electricity. |
| Co-op | Minimal listen-server co-op for 2 to 4 players over the internet (host forwards a port, UPnP tried automatically); emotes and text chat. | Dedicated servers, Steam friends/invites and matchmaking (invites through the GodotSteam plugin are decided but not built). |
| Platform | A Windows build exists and runs on Block's PC. | macOS and Linux builds wait for Block's go-ahead, so list **Windows only** until then. |
| Hardware | Targets are Vintage Story's tiers: Minimum about 25 FPS on Low, Recommended about 30 FPS on Medium (`docs/roadmap/hardware-targets.md`). Measured on a few machines; the Minimum tier isn't measured. | Don't print a spec as "tested" until the numbers are in; see section 7. |
| Languages and input | English text only, keyboard and mouse. **(verify)** no localization or controller support was found on main. | Controller support: Block asked about it on 2026-12-24 and it is planned as its own piece of work, not built. Don't list the Controller tag or "controller support" on the page until it merges and has been played with a pad. Other languages. |
| Updates | An Update button copies the newest build. | Cross-version save compatibility: saves from older versions are refused when the format changes (`SaveSystem.VERSION`). Say so before any paid release. |

## 2. Short description (Steam allows up to 300 characters)

Option A (survival hook, 214 characters):

> Start with nothing in a wilderness of real seasons. Knap stone, raise a fire, build a shelter and survive the night, then smelt copper and cast bronze. A realistic survival crafting game, solo or with up to 3 friends.

Option B (process hook, 186 characters):

> A hardcore survival crafting game where every tool is made by hand, from knapped flint to cast bronze. Dig the ground apart, work real materials and earn every step. In development.

Pick one; A leads with the player's first hour, B with the craft. Both stay inside what main has.

## 3. Long description ("About this game")

Steam renders its own headings and bullet lists; the section titles below map to those.
Keep paragraphs short, and put the strongest GIF or screenshot under each heading.

**Start with nothing. Make what you need. Survive the night.**

You wake in an early-spring wilderness with empty hands.
There is no crafting menu and no skill tree: you find a stone, strike it, and learn from what breaks.
Stone and Embers is a realism-focused survival crafting game that takes you from the Stone Age toward the metal ages, one process at a time.
It is in development, and this page describes what is playable now.

**Make everything by hand**

- Knap chert and flint into edges, haft them with cord you twist yourself, and watch flaws in the material show up in the tool.
- Every item has a material, a condition and a quality. Green wood and seasoned wood behave differently; a tool is only as good as its weakest part, plus a little.
- Hidden values can always be read: moisture, dryness, quality and cleanliness have a way to be observed.
- Work happens in the world, at the fire, on the ground, at the loom, with your hands, not in a menu.

**A world you can take apart**

- A voxel world in 1 m blocks, each split into 0.5 m cells. Loosen the ground, then scoop it up; loose earth slumps.
- Fell trees by technique, with a notch and a back cut, and haul logs on a travois or sledge.
- Rivers, lakes, caves, mountains, a sea with islands, and weather that follows the seasons: spring thaw, summer heat, autumn colour, winter snow and ice.

**Survival is physical**

- Cold, hunger, thirst, fatigue and wet clothes push you to build a fire and a shelter before dark.
- Fire is a system: it needs fuel, burns down to embers you can bank, can be put out by rain, and can be started by lightning.
- Eat what you can safely find: berries, fish, game, mushrooms (some look alike, and some make you ill), and keep it by drying, smoking, salting or storing it in a cellar.
- Hurt yourself in a fall, sprain an ankle, catch a sickness from spoiled food; one-life worlds are an option for the brave.

**Build a camp, then a settlement**

- Walls of brush and daub, cob, brick and dry stone; doors, beams and roofs; rooms that keep the heat in.
- Pens, farms with crop rotation and soil that tires, bees, goats and sheep, a clay oven for sourdough bread, a kiln for pots, bricks and lime.
- Waterwheels and windmills grinding grain and driving shafts, belts and machines.

**From stone to copper to bronze**

- Pan for copper, build a charcoal mound and a furnace, smelt and cast.
- Find tin, alloy it near one part in nine, pour moulds, forge by hand on a stone anvil and whet bronze edges.
- Each age unlocks through processes (firing, smelting, alloying, airflow), not levels. Iron and later ages are planned and are not in the game yet.

**Together, if you want**

- Host a world and let up to 3 friends join over the internet, with shared fires, storage and building, emotes and text chat.
- Co-op is a first version made for the Stone Age playtest; expect rough edges.

**Made by two developers**

Stone and Embers is made by Block and Kyle, who both play it and both write about it in the devlog.
Updates, devlogs and playtests are posted as they happen.

*Replace "Made by two developers" with how you want to be named; no personal details beyond display names.*

## 4. Feature list (Steam "Key features" bullets)

- Start with nothing: no tutorial, no crafting menu, no XP levels.
- Real materials: wood conditions, stone flaws, quality that flows from every part.
- A voxel world you can dig, fell and build in, with seasons, weather and a day and night cycle.
- Fire, shelter, food and illness that matter from the first night.
- Stone Age tools through copper and bronze, with real smelting, casting and forging steps.
- Farming, husbandry, bees, pottery, kiln and clay oven.
- Water and wind power driving mills and machines.
- Solo or 2 to 4 player co-op.
- Metric or US units, text size and accessibility options.
- An in-game field guide that explains what you find. **(verify the field guide's coverage before leading with it)**

## 5. Tags and genres

Steam lets the developer choose up to 20 tags; the first ones matter most. Check the live tag list in Steamworks when you pick, since Valve renames tags.

- Genres: Indie, Simulation, Adventure. (Avoid Early Access as a genre until that decision is made; Valve sets it from the Early Access toggle.)
- Tags, in order of fit: Survival, Crafting, Open World Survival Craft, Realistic, Sandbox, Building, Base Building, Exploration, Voxel, Singleplayer, Co-op, Online Co-Op, Atmospheric, Resource Management, Farming Sim, Hardcore, Difficult, Procedural Generation, Historical, Immersive Sim.
- Tags the game should not take: Open World (it is endless but not authored), Multiplayer in the sense of large servers, Controller (until support is built), Mod support (no mods built), Horror, Colourful.
- Content descriptors: the questionnaire is answered by Block in Steamworks; animals can be hunted and butchered, so answer it truthfully and look at the "animal/blood" lines.

## 6. Capsule art and screenshot shot list

All art comes from the developers' own capture and art, not from anyone else's game.
The auto-capture tool in `tests/capture/` (pull request 614; `docs/design/capture-tool.md`) hides the HUD and flies scripted camera shots; its eight shots (`camp_rise`, `river_flyover`, `camp_dusk_orbit`, `camp_day_to_night`, `pond_autumn`, `cave_mouth_fire`, `storm_pan`, `forest_walk`) are a start for the first five screenshots and the capsule.
Steam rules to check against the current Steamworks page when uploading: screenshots at least 1920 x 1080 (at least five), a header capsule 920 x 430, small capsule 462 x 174, main capsule 1232 x 706, vertical capsule 748 x 896, library capsule 600 x 900, library hero 3840 x 1240 and a library logo with a transparent background. **(verify against Steamworks)**
Capsule art must show the game's own look; keep text to the logo, with no review quotes or awards. **(verify against Valve's capsule rules)**

### Screenshot shot list (minimum five, aim for eight; real HUD where it explains something)

| # | Shot | Why it sells | Source |
| --- | --- | --- | --- |
| 1 | Camp at dusk: fire, lean-to, smoke, stars coming out | The first-night hook. | `camp_dusk_orbit` |
| 2 | Hands knapping a stone beside a pile of flakes, HUD on | "Make everything by hand". | live capture |
| 3 | A river valley from a high bank with the forest around it | World scale and look. | `river_flyover` |
| 4 | Autumn pond, leaves and mist | Seasons. | `pond_autumn` |
| 5 | Cave mouth lit by a fire with a painted wall inside | Exploration, caves. | `cave_mouth_fire` |
| 6 | A furnace glowing with a clay crucible and bellows | Stone to bronze. | live capture, needs a verified chain |
| 7 | Waterwheel mill and shaft in a stream | Machines. | live capture |
| 8 | Two players at one camp, one emoting | Co-op. | needs a clean host and join run |

### Capsule direction

- Main and header capsule: the camp at dusk (shot 1) with the logo at left, large and readable at the small-capsule size.
- Vertical capsule: the fire in the foreground, a hand holding a hafted stone axe, and the title above it.
- Library hero: a wide river valley with no text; the logo goes in its own transparent PNG.
- The logo is not yet drawn: **needs Block's choice of wordmark** (open choice already in the promotion plan, "capsule art").

### Trailer

A 45 to 90 second gameplay-first trailer, 16:9, normal HUD, game sound, no voice, with the same end card as the TikTok clips.
Start from the 19-shot list Claude Code proposed (summarised in the promotion plan; the original is in Block and Kyle's shared notes); cut to the shortest version that shows the loop: knap, haft, fire, shelter, copper and bronze, a mill, co-op.
Valve's trailer guidance favours opening on gameplay rather than a logo, which matches the plan. **(verify against the current Steam trailer page)**

## 7. Before this can go in Steamworks

None of these is done; each is a decision or action for Block or Kyle.

1. Open the Steamworks partner account and pay the app fee (identity, tax and bank steps stay out of the repository).
2. Choose the release mode: Early Access or full release. The page copy above deliberately says only "in development".
3. Decide the price, release date and Next Fest slot, or leave all three blank on the Coming Soon page.
4. Agree supported platforms: Windows only until a macOS or Linux build is approved.
5. Fill in the system requirements from measured numbers only, and say how they were measured. The Recommended tier has been measured on a few machines; the Minimum tier has not.
6. Answer the AI content disclosure honestly. Say how the art, sounds and code were made; this repository's art tools are Python generator scripts and CC0 recordings (sources in `assets/sounds/*/SOURCES.md` and `assets/music/SOURCES.md`), and the project is written with AI coding agents. **(verify the exact form with Block before submitting; the form's wording changes)**
7. Add a privacy policy and support link if the page asks for them (there is no policy text in the repository, and no LICENSE file).
8. Decide who runs the community hub and the devlog posts.
9. Record the trailer and screenshots on a verified commit (capture tool plan: `docs/roadmap/trailer-capture.md`) and show them to Block before upload.

## 8. Open choices (recorded as questions only if Block or Kyle want them)

- Early Access or full release (the promotion plan already says to decide after the go/no-go gates).
- Short description A or B.
- Whether the page names Block and Kyle or only the studio name.
- Whether to take "Hardcore" and "Difficult" as tags, which will attract a different audience than "Relaxing"-style survival players.
- The logo and capsule style.
