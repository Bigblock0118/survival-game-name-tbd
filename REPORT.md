# Build report: Stone Age (M3 to M6, with M8 started)

This file started as the Milestone 3 report (survival meters, below) and has grown an "Also in this build" section for each system added since. Since 2026-12-18 (asked for by Block), new reports are separate files in `docs/report/` instead, so parallel pull requests don't conflict here. Where things stand overall, milestone by milestone, is in the status table in `ROADMAP.md`: M4 and M4.1 are built, M5 (building) and M6 (playtest and co-op) are in progress, and M8's copper bridge has started with pottery, panning and the charcoal clamp.

**Engine:** Godot 4.8 stable, GDScript only. Older reports are in `docs/` (M2 is `docs/REPORT_M2.md`).
**Tests:**
- Smoke test, 2026-12-21 (the bug check branch on main `2b268edd`): **0 failed** in all four CI shards (1,878, 191, 1,568 and 1,436 checks passed; each shard repeats the shared setup's checks, so the sum counts some twice). On 2026-12-18 (`caf036b1`) the shards counted 575, 858, 1,138 and 417; the last count from one run was 1,356 (2026-12-17). The counts in the sections below are from when each part was built. (Up to M4's cattail roots it was 597: 228 before M3; 58 new checks for climate, body heat, wetness, water, food, sleep, death and saving; 10 for patch 2.1; 26 for patch 2.2; 8 for wetness by depth; 43 for M3.1 crafting depth; 7 for the units setting; 3 for raw timber; 42 for M4 fire; 10 for the review fixes; 34 for M4 firewood and woodpiles; 9 for the fire pit and ash; 12 for water containers; 14 for boiling; 27 for hot stones; 13 for the drying rack; 11 for fire-hardening; 11 for spruce resin glue; 12 for the stone knife; 10 for wild plants; 8 for cattail roots).
- The boot test drives the real scene: it reads the new HUD meters, eats with right-click, sleeps and wakes with Z, and dies and respawns through the normal game loop. Since patch 2.1 it presses the real keys (right-click, E, Tab, F6, Esc, G) and exits with an error if a check fails; patch 2.2 adds the HUD prompts and the field guide.

**Repository review fixes (2026-12-18, asked for by Block):** game trails no longer freeze the game when you reach new ground (1.3 s at the start of a new game, 0.4 s per 64 m of new ground) or mark untouched chunks as yours (a new game's first save was 133 KB of trail chunks; now none); the 5-second curing pass is spread over frames instead of a 20 ms stutter; saves are swapped in whole, so a crash while saving can't break the last save; cold, empty fire pits are no longer stepped; co-op animal updates stay under the packet limit. Checks in `tests/smoke_review_fixes.gd`. The full review is in the PR.

**Saves:** the save format is now version 42 (2026-12-21). Each version from 20 to 42 is listed beside `SaveSystem.VERSION` in `scripts/save/save_system.gd` (the newest: 42, no generated plant on a tree's block or under a fallen log; 41, volcanic fields and the new knapping stones; 40, the 0.5 m shallow ring at every water's edge; 39, plunge pools under waterfalls). Earlier versions: (version 19, co-op: players who left are kept aside; version 18, trails; version 17, the off-hand slot and maps; version 16, wear slots; version 15, plant growth stages; version 14, storage: the M4 food stores became grid storage entities; version 13, M4.1 coppice shifts generated entity ids; version 12, world details: springs, fords and marsh plants change the generated entity ids; version 11, moving water, saves pending water flow, floating items' step and breath; version 10, block storage rework, saves chunk palettes as block names; version 9, world generation phase 1, saves generated entities as changes only; version 5 added each player's meters; version 6, M3.1, added workpiece flaws, outline placement and stages, and each player's crafting skills; version 7, M4 fire, adds fires; version 8, M4 firewood, adds woodpiles, and wood now seasons only in them). Older saves are refused; start a new game.

## Decisions made for this milestone

These weren't covered by the roadmap, so they were asked and answered in the review thread:

| Question | Answer | What it does now |
|---|---|---|
| Can the meters kill you? | **Yes: die, respawn, drop items** | Hypothermia, thirst or starvation kills you. You start again at the spawn point with fresh meters. Everything you carried lies where you fell, and your basket keeps what was in it. |
| Where does food come from before foraging? | **Food items, F6 only** | Nine early-spring foods exist as items with calories and nutrients, and you can eat them. You get them from the F6 panel for now. Foraging is planned for M4, alongside fire. |
| Is wetness part of M3? (roadmap open question) | **Yes: wading and swimming soak you** | Standing in the stream wets you, more the deeper it is. Wet clothes make you feel the cold much more. You dry slowly in the air. |

## What the player sees

A new panel sits under the clock (top left). Each meter has a bar, its value and the stage it's in:

```
Day 1  08:00
Air 3 °C   need 10 °C
Body     [#########] 37.0 °C  Warm
Water    [#######  ] 85%  Hydrated
Food     [######   ] 2400 kcal  Fed
Rest     [######## ] 2 h awake  Rested
Clothes  [#########] Dry
Diet: Protein 50  Fat 50  Starch 50  Greens 50
```

- The second line shows the air temperature and the temperature you need to be comfortable. "Need" goes up when you're wet, lean or asleep. Once warmth sources exist, it also shows what each one adds ("feels 14 °C (+10 fire)").
- Bars turn amber when a stage starts and red once it stops you sprinting.
- A message appears whenever a meter changes stage ("Body: Mild hypothermia.", "Lean (low fat): you feel the cold sooner.").
- Inspecting food shows its calories, what it gives, how much of your stomach it fills, and what it becomes when cooked.
- The craft panel's "If finished now" preview includes your state, and says why: "Your state (very tired) costs x0.85 quality."

The design doc asks that every hidden variable can be observed. That's why the meters show numbers and not just a vague feeling. If you'd rather the player read only stage names (no °C, no kcal), that's a small HUD change.

## How each meter works

Everything is tuned in `data/survival.json`. Rates are per **game hour** (2 real minutes).

### Air temperature
Early spring follows the time of day: **1.5 °C at 05:30**, **12 °C at 14:30**, with a smooth curve between them. Evenings cool slowly and mornings warm faster.

### Body temperature
- Below the comfortable temperature (**10 °C** in your starting clothes), you lose heat in proportion to how much colder it is.
- Working (swinging a tool) and walking make heat. Shivering starts below 36 °C: it makes some heat, but it burns food and tires you faster.
- Above the comfortable temperature, you warm back up to 37 °C.

| Stage | Below | Effect |
|---|---|---|
| Cold, shivering | 36 °C | warning only (shivering costs food and rest) |
| Mild hypothermia | 35 °C | speed x0.92, crafting x0.93 |
| Moderate hypothermia | 33 °C | speed x0.75, crafting x0.8, no sprint |
| Severe hypothermia | 30 °C | speed x0.5, crafting x0.65, no sprint |
| Death | 28 °C | |

**Hooks for fire and shelter.** `GameAuthority.warmth_sources` is a list of named warmth providers, each adding degrees to the air you feel. Fire (M4) and shelter (M5) plug in there, and nothing else in the meter code needs to change. Until then, F6 has a **"Warmth stand-in"** that goes through the same hook, so nights can be tested.

### Wetness
- Standing in water wets you **in proportion to how deep it is** (changed after the first playtest). Water at your feet is measured up to its surface. It reaches **100** at 1.3 m (chest height) or deeper, so ankle-deep (0.25 m) gives about 19, knee-deep (0.5 m) about 38 and waist-deep (1 m) about 77. You reach that level within about a game minute. Stepping from deep water into shallow water lets you dry back down to the shallow level, but no further while you stand in it.
- Out of the water you dry by 6 points per game hour, plus 0.8 for every °C of felt warmth. Wet legs dry in about 3 hours on a spring afternoon. A soaking at night takes most of the night to dry.
- Wet clothes raise the temperature you need, by up to **+10 °C** when soaked.
- Stages: Damp (> 5), Wet (> 35), Soaked (> 70).

### Water
- 0–100, starting at 85. It drops by 1.6 an hour, by up to 1.2 more while working, and more slowly while asleep.
- **Drink:** look at water and hold **E**. Each sip gives +10, about one sip a second.
- Thirsty below 60. Dehydrated below 35 (speed x0.9, you tire faster). Severely dehydrated below 15 (speed x0.75, crafting x0.85, no sprint).
- At 0 you have **12 game hours** before dying of thirst.

### Food
- **Energy:** 2400 kcal at the start (3000 at most). You burn 80 kcal an hour at rest, up to 70 more while working, and 40 more while shivering. That is about 2000 a day.
- **Nutrients:** protein, fat, starch and greens, each from 0 to 100. Each fades slowly and food refills it. When one is below 25, it has its own effect:
  - low protein: crafting x0.95
  - low fat: you need 2 °C more warmth
  - low starch: you tire 25% faster
  - few greens: speed x0.95
- **Stomach:** each food fills part of it, and it empties at 15% an hour. So you can't eat a day's food in one go.
- Hungry below 1500 kcal. Very hungry below 500 (crafting x0.95, tire faster). Starving at 0 (speed x0.85, crafting x0.9, no sprint, need 2 °C more warmth).
- After **72 game hours** starving, you die.
- **Eat:** select food on the hotbar and right-click.

| Food | kcal | Gives | Cooked |
|---|---|---|---|
| Cattail root | 60 | starch | roasted: 95 |
| Ramps | 12 | greens | |
| Dandelion greens | 10 | greens | |
| Raw fish | 70 | protein, fat | cooked: 110 |
| Raw meat | 80 | protein, fat | cooked: 135 |
| Acorn meal (leached) | 160 | fat, starch | |

Cooked versions exist as items already. Cooking itself comes with fire in M4.

### Rest (fatigue)
- Counted as **hours awake**. Work, thirst, hunger, low starch and shivering make it build faster.
- Tired after 16 h (crafting x0.95). Very tired after 24 h (crafting x0.85, speed x0.9). Exhausted after 36 h (crafting x0.72, speed x0.8, no sprint). At 48 h you collapse asleep where you stand.
- **Sleep:** press **Z** to lie down anywhere, and Z again to get up. The screen dims, and time runs **x10** while every player is asleep. Each hour asleep removes 2 hours of tiredness, and you wake on your own when rested.
- You can't sleep in water, when you're not tired (under 4 h awake), or when your body is below 35 °C. You wake up shivering if it drops below 34.5 °C while you sleep.
- Bedding isn't built yet, so you sleep on the ground. Lying on the ground raises the temperature you need by 3 °C.

### Death and respawn
When a meter kills you:
- everything you carried (hotbar and basket) is dropped where you fell;
- you start again at your spawn point with full body heat and rest, 80% water, 1500 kcal and nutrients at 40;
- the message names the cause and where your things are.

## Night 1, as tuned

These come from the smoke test, which simulates whole nights:

| From 18:00 to 07:00 in the open, no fire or shelter | Body at dawn |
|---|---|
| Standing still all night | **31.2 °C**: moderate hypothermia, close to severe; alive |
| Walking all night | **34.1 °C**: mild hypothermia |
| With +10 °C of warmth (what a fire or shelter will give) | **37.0 °C**: fine |
| Soaked at 20:00 and standing still | **dies around 04:00** |

So night 1 is dangerous but not lethal for a dry player, which fits "lethal only if fire and shelter are ignored". You also can't sleep out in the cold, so tiredness builds up until there's warmth. Fire and shelter will provide that warmth. Final tuning is M6's job.

## Co-op readiness

- The meters are stored per player in `GameAuthority.players[id]["vitals"]` and saved with the player.
- They are stepped by the authority in fixed **1-game-minute steps**, so the numbers depend only on game time and what the player did. The smoke test checks that ten half-hour updates give exactly the same result as one five-hour update.
- How hard you are working is read by the authority from your requests (each accepted swing) and from how far you moved. A client never reports it.
- Eating, drinking, sleeping and waking are `request_*` calls on the authority, like everything else.
- "Time runs x10" only when **every** player is asleep.

## Controls added

| Key | Action |
|---|---|
| Hold E looking at water | Drink |
| Right mouse with food selected | Eat one portion |
| Z | Sleep / get up |
| F6 → Refill meters / Freeze meters / Warmth stand-in | Debug |

## Files

- `data/survival.json` (new): every survival number.
- `scripts/gameplay/survival.gd` (new): the meter rules as pure static functions.
- `game_authority.gd`: vitals per player, warmth hooks, and speed, sprint and crafting effects. Stepping the meters, eat, drink, sleep, wake, death and respawn moved to `player_survival.gd` when the authority was split (see below).
- `data/items.json`: nine food items.
- `game_data.gd`: loads and validates `survival.json` and the food items.
- HUD, player, main, craft panel, spawn panel: the meters, keys and debug tools.

## Known limits (left for later, not built)

- There is no rain, so wetness only comes from water. Weather is deferred.
- There's no clothing, so everyone has the same comfortable temperature.
- Stream water is always safe to drink.
- You can't eat or drink from the inventory panel, only from the hotbar.
- There is no overheating. Early spring never gets warm enough for it.

## Also in this build: spinning and weaving cloth (first draft)

Block answered question 332 "soon" and chose how it plays (questions 570-573). A drop spindle (a carved stick with a fired clay whorl) spins carried fibre into thread while you hold right click, a turn at a time, and you can walk while spinning: retted nettle stalks, withies (willow bast) or raw wool. The clay whorl and loom weight recipes are back (question 447). The warp-weighted loom (3 poles, 4 cordage, 8 loom weights) is set down facing you; right-click thread onto it and weave a length of cloth in rows of over and under, and the cloth grows on the loom as you go. Cloth keeps its fibre and is sewn with thread and a needle or awl into a tunic, leggings, a cloak, a blanket (bedding), a belt pouch and a sack worn on the back. Wool is warmest and keeps most warmth wet; willow bast is the coolest. Voxel icons, player-model garments and the sack in three fibre colours, a loom model and a held spindle. New smoke step `smoke_spinning`. No save version change: the new blanket block is added at the end of `data/blocks.json`, and spinning progress isn't kept across a reload.

## Also in this build: co-op emotes (first draft)

Asked for by Block (2026-12-18), on `claude/project-thread-pw1qj8`: hold B for a wheel of eight gestures (wave, come here, yes, look there, cheer, stop, no, shrug); point and let go, or press its number. Other players see your body make the gesture and read what you do under your name ("waves"). Goes through the host like any other action; nothing is saved. Open questions 560-562 (key, which emotes, seeing your own).

## Also in this build: compost, manure, carried animals, wild goats and sheep (first draft)

Block's answers to questions 128, 138, 139 and 333 (2026-12-18). A compost bin turns green waste into compost over game days; kept animals drop manure and leave the pen ground richer for tilling; manure and compost feed a plot more slowly-fading than ash. A live animal carried keeps its needs and struggles free after a few hours. Wild goats and wild sheep herd on the hills: their kids and lambs are caught by hand, kept ones that have bred give milk, and moulting sheep give raw wool, which stuffs clothing. Goat hide tans to leather and sheepskin to a warm tanned fleece for a cloak, foot wraps, mitts and a hat. Checks in `tests/smoke_husbandry_answers.gd`.

## Also in this build: rain gear (first draft)

Block's question 204, on `claude/project-thread-u1gq4v-rain-gear`: three ways to stay dry, early to later. The woven grass rain cape (twined from cut grass or reeds on a weaving pattern) sheds 60% of the rain; the birch bark rain cape (six bark sheets stitched with spruce-root lashing) sheds 80% and lasts twice as long; deer or boar leather clothes rubbed with tallow or beeswax become oiled leather (55% tunic, 45% leggings, 35% moccasins). Capes go in the jacket slot (question 410 asks whether they should go over the fur cloak), with icons and a tiered look on the player model. Tests: `tests/smoke_rain_gear.gd`.

## Also in this build: animal AI pass (first draft)

Asked for by Isabelle in the project thread. Animals steer round walls, steps and fences instead of freezing, and flee along the most direct reachable way (toward trees for forest animals). Prey notice you by how you move and what's between you (`AnimalSenses`): stand still and you get about twice as close, sprint and they bolt from half as far again; walls, trunks and tall grass hide you, and an animal that half-notices you stops and watches first. Deer, boar, ducks, geese and wolves come in groups (`AnimalGroups`): a herd bolts together, and a wolf pack takes turns to lunge while the rest circle, leaving when its leader is beaten off. A wound that doesn't kill bleeds (`Wounds`): the animal slows, leaves a trail of blood drops, and either clots or drops dead where it is. Smoke checks in `tests/smoke_animal_ai.gd`. Open: questions 216 to 220 in ROADMAP.

## Also in this build: the rest of the animal AI pass (first draft)

Block's answers to questions 216-220, built on `claude/project-thread-d12qny`. Hold **Ctrl** to sneak: a third of the walking pace, eye lowered, and prey take you for nearly still; co-op players see you crouch. Animals go by sight and motion, not scent. Wolves come one at a time for the first four nights, then in packs. Outside their hours hares, grouse, deer, boar and foxes bed down in cover (tall grass for hares, trees for the rest), lie still and let you come close, then burst away (`AnimalBeds`). Foxes hunt hares, grouse and ducks, and wolves hunt deer and hares when no one is near: they creep up and rush, most rushes fail, and a kill is left part eaten while the hunter feeds, yours to scavenge once you drive it off (`Predators`). Animals you can see now walk into set traps, and foxes and wolves walk up to food left out and take some, alongside the hourly rolls (`WalkIns`). Running tires animals out and bleeding slows them more (Block). Animals no longer get stuck at blocks: goals are only as far as they can really walk, flight checks its path, and an animal that makes no headway gives up its goal. Blood drops use a decal texture (preview pending Block's OK). With no prey about, foxes and wolves also walk to a carcass or meat left on the ground with no one near and eat some (Block, question 430). Walk-ins stay on top of the hourly rolls until a playtest (Block, question 431). Checks in `tests/smoke_animal_ai2.gd`.

## Also in this build: autumn colour and the winter look (first draft)

Block's question 202 ("new art now", previews OK'd 2026-12-18) and question 411. Built on `claude/project-thread-u1gq4v`; rules in `SeasonLook`, numbers in `data/climate.json` "season_look".

- Birch, oak and elm leaves turn in autumn (birch yellow first, oak orange-brown last) and fall a few at a time, near and far; bare through winter, back over early spring; pines and spruces stay green. The north turns sooner.
- Grass dries toward straw from late summer and greens up in spring.
- Nettles, cattails, reeds, rushes, hazel and willow have winter sprites (generator `plants_winter.py`). A winter nettle gives only retted stalks, nothing to eat.
- Look only: nothing saved, and tests in a fixed climate see summer. Checks in `tests/smoke_season_look.gd`.

## Also in this build: lying snow and frozen ponds (first draft)

Block's question 200 ("snow lies and water freezes"), with frozen fish traps (question 126) and the sledge on snow (question 150). Built on `claude/project-thread-u1gq4v`; rules in `Snow` and `Ice`, numbers in `data/climate.json` "winter".

- Snow builds up where nothing covers overhead when it snows below freezing, and melts in a thaw or in rain. It slows walking, shows white on open block tops, and Tab's Surroundings says how deep it lies. The north gets far more of it than the start, the south almost none.
- Still water cools over some days of frost, then freezes from the top and thickens night by night; running water freezes thinner and the middle of a stream or the river stays open. Ice from 5 cm holds you, so you can walk across a frozen pond. Drinking or filling through the ice needs a carried tool.
- A fish trap left in frozen water catches nothing and comes out worn (lower quality) when you take it up. A sledge drags much more easily on snow, ice and frozen ground.
- Snow depth and ice are worked out from the weather and the clock, so nothing is saved: no save version change, and co-op clients agree with the host.
- Tests: `tests/smoke_winter.gd`.

## Also in this build: seasons and weather (first draft)

Block's question 52: 28-day seasons of three months, with weather. Built on `claude/project-thread-obp08i`; numbers in `data/climate.json`, rules in `Calendar`, `Climate` and `Weather`.

- The year runs spring, summer, autumn, winter, 28 game days each (three months of about 9 days). The game starts in early spring. Days are about 12½ hours long at the start, 16 at midsummer and 8 at midwinter.
- Temperatures follow the year (about 7 °C at the start, 20 °C in summer, 0 °C in winter, with cold snaps and hot days) and the weather: cloud narrows the day's swing. Latitude from world generation makes the north colder (about 15 °C at its limit) and the south warmer; Tab's Surroundings names the region by latitude.
- Weather comes from the world seed and the clock: clear, cloudy, showers and wet spells, snow below freezing, and wind. Nothing is saved, so the save version doesn't change and co-op clients see the same weather.
- Rain soaks you slowly in the open, wind chills you (a Wind badge), rain puts out fires and torches with nothing overhead, and stops woodpiles, racks and cut grass drying. Plants and crops don't grow in winter, wild plants flower and seed in their months, cellars follow the ground's temperature through the year, and closed shelters even out the inside air (cooler on hot afternoons).
- Rain and snow fall around the camera; a generated rain loop plays, wind gets louder in windy weather and birds go quiet in rain and winter. Tab's Surroundings panel shows the date, month, weather, sunrise and sunset; the field guide's climate page covers it.
- Tests: the smoke test runs in a fixed climate (the first day, no weather); `tests/smoke_weather.gd` (81 checks) turns seasons on. Open questions 200 to 205.

## Also in this build: wind and better weather effects (first draft)

Block asked (2026-12-18) for better weather effects, visual, physical and audible, and a wind system for future windmills. Built on `claude/project-thread-obp08i`; numbers in `data/climate.json` "wind" and "storms" and `data/sound.json`.

- Wind (`Wind`) blows from a prevailing west-southwest, veering, from calm to gale with short gusts, stronger high up and over water. Tab's Surroundings shows it ("Fresh breeze from the west, 9 m/s"). Windmills will read `Wind.sail_power_w` (watts).
- Physical: a cross wind carries throws and, less, arrows; wind fans fires, dries things faster and slows you walking into a gale.
- Thunderstorms in warm heavy rain: lightning flashes and thunder after its distance over the speed of sound (look and sound only).
- Visual: slanted rain streaks with splashes, blown snow, drifting clouds, lightning, plants and grass swaying downwind, wet ground after rain, waves and rain rings on water, smoke leaning downwind.
- Sound: heavy rain, rain on a roof, gusting wind, rustling leaves, near and far thunder (generated by `tools/audio/make_ambient.py`).
- A wet player looks wet: darker, glossy skin and clothes and dripping, on other players, the Tab view and your own hands (asked for by Block).
- Tests: `tests/smoke_wind.gd`. Open questions 350 to 354.

## Also in this build: local weather (first draft)

Block's question 203 ("yes, with latitude climates"): the weather now differs from place to place. Fronts travel across the map with the prevailing west-southwest wind (2 km a game hour), showers fall in bands across them, the hills get rain more often and harder, and the warm south is drier and the cool north wetter. Soaking, fires and torches going out, drying, the wind, the sky and the sounds around the camera, and Tab's Surroundings all read the weather where they are; with no place it is the start's weather, as before. Still map-wide: the temperature anomaly and the river current's rain. Nothing is saved. Tests: `tests/smoke_local_weather.gd`.

The wind is local too (Block, question 354): hilltops and ridges catch more of it, hollows, valley floors and the lee of a hill less, a valley running with the wind funnels it, and woods shelter the ground under them (`Wind.local_mult` from the ground 40 m round, in `Weather.place`). Wind chill, walking into the wind, drying, fires, shots and the wind's look and sound all follow it; a windmill's sample keeps woods to its forest roughness.

## Also in this build: winter grains and frost (first draft)

Block's question 205, on `claude/project-thread-u1gq4v-winter-grain`: einkorn and barley sown in autumn grow to a green tuft (40%), wait through the winter and ripen early the next summer. Every other crop (nettles, dandelions, ramps) dies in the first frost below -1 °C at its plot. A crop's reading says when it is waiting for spring. Tests: `tests/smoke_winter_grain.gd`.

## Also in this build: rock carvings and world clues (first draft)

Block's progression aids 3 and 5, the last two of the six. Bare limestone faces at the outcrops carry drawings in ochre or pecked into the rock (a hunt, a fish trap, a fire drill, a thatched shelter); standing in front of one copies its sketch into the journal with a link to the page it hints at (`Carvings`, `WorldClues`). Chert nodules near water twinkle, stumps keep the notch and back cut they were felled with, logs show where they split, and holding part of what a building piece takes shows its outline on the ground with what is still missing (`WorldClues`, `PlaceClues`). Tests: `tests/smoke_carvings_clues.gd`.

## Also in this build: teaching in co-op (first draft)

Block's progression aid 6. Practising a skill beside another player who is at least 10 levels ahead in it (within 6 m, awake) makes it grow faster, up to half as much again for a big lead; the learner is told once who they are learning from (`Teaching`, `data/discovery.json` "teaching"). Runs on the host; no new request. The teacher gains a fifth of the learner's practice in that skill (Block, question 171). Tests: `tests/smoke_teaching.gd`; smoke 1,962 passed, 0 failed (main through PR 132).

## Also in this build: the journal (first draft)

Block's progression aid 4. The field guide has "Your journal" at the top: the first time you make, find, light a fire, bring down an animal, stand in a closed shelter or come upon an old camp, it is written down with the day ("First fire, day 1"), newest first. Above the list, a next step from your own history ("Stone axe head could become a hafted stone axe.", linking the recipe), or the next-step hint. Saved with the player (`Journal`, `data/discovery.json` "journal"). Tests: `tests/smoke_journal.gd`; smoke 1,962 passed, 0 failed with teaching and main through PR 132; boot test passes.

## Also in this build: abandoned camps (first draft)

Block's progression aid 2. World generation places five old campsites per 512 m region, 20 on the 1024 m map (`Camps`, `data/discovery.json` "camps"); the first lies 30 to 70 m from the spawn area. Each has a cold fire pit with a worn fire drill, dry firewood and birch bark beside it, plus some of: a half-built lean-to (two posts and a wattle panel standing, seasoned poles, withies and cord lying by them), a knapping spot (flakes, a core, a botched worn axe head, a hammerstone) and a snare set toward water. All of it is ordinary loot and pieces. Save version 23. Tests: `tests/smoke_camps.gd`; smoke 1,912 passed, 0 failed (main through PR 129 merged in); boot test passes.

## Also in this build: inspect thoughts (first draft)

The first of Block's six immersive progression aids (2026-12-17; the rest are planned in ROADMAP M6, "Immersive progression aids").

- I (Inspect, its own key; Block, question 141) at a tree, log, stump, block, plant, fire, carcass or water, or at nothing with an item in hand, lets the character remark on it in their own words. Hovering an item in Tab shows the same remark under its details. A remark appears only once the other parts it involves are carried (an axe head with a haft and lashing: "Socket the haft, seat the head, bind it hard...").
- About 50 thoughts for the first days live in `data/discovery.json` (`Thoughts`, validated by `GameData`). E keeps its jobs. F1 help has an Inspect line.
- Tests: `tests/smoke_discovery.gd` (data, picking the most specific remark, subjects from targets, the I key). Smoke 1,881 passed, 0 failed (main through PR 126 merged in); boot test passes.

## Also in this build: action animations (first draft)

Every player action now moves (asked for by Block). In first person the held tool chops overhead with an axe, jabs and levers with a digging stick, taps twice with a hammerstone, draws toward you with a flake or knife, spins a fire drill or saws a bow drill, thrusts a spear, winds up and throws, draws a bow, comes up to your mouth to eat or drink, sets things down and scribbles on a map. Co-op players see the same motions on your body: the arms swing, the torso leans and twists, and you crouch at the fire drill. Eating and drinking now show to other players too. The 18 motions are keyframes in `data/motions.json` (`ActionMotions` picks and samples them), each stretched to how long its swing takes. Tests: new smoke checks in `tests/smoke_motions.gd` (full smoke test 2,039 passed, 0 failed; boot test passes), and the co-op check now confirms the other player's swing plays the dig motion. Follow-up (Block's answers to questions 176 and 177): co-op players now walk, run, swim, breathe standing still, sit down by a burning fire and crouch while they work a workpiece (`PlayerRig`), with action motions playing over the stance; your own strikes in the crafting panel play the held tool's motion behind the panel. Then Block's answer to question 175: your own hands now show in first person (`FpHands`), a fist and forearm round the held tool and the left hand up the shaft of two-handed tools, in skin or worn fur mitts, moving with every motion (smoke test 2,121 passed, 0 failed; boot test passes). Then Block's motion pack v03 (2026-12-18): his six authored clips (axe chop, digging stick, knapping, fire drill, spear throw, eat) are baked onto the game's own body and first-person hands by `tools/animation/bake_motion_pack.gd` into `data/motion_pack.json`, replacing those six hand-made motions in first and third person; in first person the tool follows the pack's framing and the forearms and left fist follow the pack's arms. New checks in `tests/smoke_motion_pack.gd` (smoke test 2,586 passed, 0 failed after merging main; boot test passes).

## Also in this build: options menu and ambient sound (first draft)

From Block's playtest notes (2026-12-17, item 5). **Esc → Options...** opens a centred panel with four tabs: Graphics (Low/Medium/High preset or Custom, view and shadow distance, shadows, anti-aliasing, render scale, ambient occlusion, field of view, window mode, V-Sync, frame limit), Sound (master, effects, ambient, mute in the background), Accessibility (mouse sensitivity, invert Y, sound captions, message time, and units and HUD size, moved here from the Esc menu) and Gameplay (autosave interval, first-day tips). Settings live in `user://settings.cfg` (`GameSettings`), never in the save.

Ambient sound (`Ambience`, `data/sound.json`): wind (louder on hills and at night, quieter in shelter), running water and pond lapping by distance, birdsong by day among trees with a dawn chorus, owls at night, and crackling at nearby fires. All sounds are generated by `tools/audio/make_ambient.py`; `assets/sounds/ambient/SOURCES.md` lists them. Swings and hits now play on an Effects bus. Tests: 49 new smoke checks in `tests/smoke_options_sound.gd`; the boot test passes. Open: questions 120 (generated or recorded sounds) and 121 (gameplay options that change the rules).

## Also in this build: M4.1 batch 5 part 1, marrow, rendered fat and fur treatment (first draft)

- Cracking a bone into splinters also gives its marrow (new recipe key `also`, byproducts given on finishing; the splinter recipe now works on the ground too).
- Animal fat, marrow and bones render into tallow by boiling (`boils_into`; bones take 3 hours). Tallow keeps for months.
- Fur treatment (Block, question 9): tallow or beeswax right-clicked into the open air treats the first untreated fur garment worn or carried (`Clothing.treat`); right-clicking food elsewhere still eats it, and wax on a hive still baits it.
- 2 icons, guide source lines; 10 new smoke checks. Smoke 1252 / 0, boot test clean.

## Also in this build: M4.1 batch 5 part 2, raiders and the raised food cache (first draft)

- Block decided animals raid stored food, and that raised caches and sealed or covered pits protect it. `Raiders` rolls each game hour for placed storage that holds food while no player is within 12 m: an active raider (the wolf on its night hours; the fox once built) takes 1 to 3 portions, and the storage's lines say so.
- The chance per hour scales with each container's new `raid_mult` (`sealed_raid_mult`, and a pit lining's `raid_mult`): an open basket 1, a plank box 0.5, a bark box 0.6 (0.15 sealed), a grass-lined pit 0.5, a bark-lined pit 0.35. A burning fire within 8 m cuts it to 0.4x. Numbers in `data/animals.json` "raiders", validated by `GameData`.
- New item: the raised food cache (3 poles, 8 withies, 4 cordage), a pole tripod with a withy platform hung high: out of reach, a 3 x 3 grid, placed only. Icon and its own model (poles, platform, a bundle while food is in it).
- 13 new smoke checks (`_test_m41_raiders`). Smoke 1265 / 0 before merging main, 1301 / 0 after; boot test clean. No save version change (new entity keys `raid_h` and `raided` are optional).

## Also in this build: M4.1 batch 5 part 3, the other species (first draft)

Block's species list for M4.1 (ROADMAP, "Wild animals"), on main (PR 93):

- **Ten species, each with a model** (`AnimalModels`: `_fish`, `_bird`, `_beaver`, `_quad`; existing fur, feather and skin layers tinted per species): pike and perch (ponds and the river only, `wide_water`), eel (night), mallard and greylag goose (shore), beaver (shore, night), red and roe deer (forest, wary and fast), wild boar and red fox.
- **New behaviour:** the `shore` habitat (dry land within 4 m of water); the boar charges (`charge`): a player who hurts it or comes within 5 m is gored until 3 hits drive it off; deaths name the animal.
- **Butchery and hides:** each has a carcass. 23 new items with icons: beaver and fox fur chains (pelt, scraped, brain-tanned, fur, rawhide), red deer, roe deer and boar hide chains (hide, scraped, dehaired, rawhide) and the red deer antler; scrape, dehair, brain-tan and thong recipes; 4 new hide materials.
- **Traps:** fish traps, nets and gorge lines catch the new fish; snares and deadfalls sometimes a fox; pit traps deer and boar. The fox raids food stores at night.
- **Checks changed on purpose:** the fish-trap and pit-trap checks accept any species the trap can catch, and the raider check accepts the fox. 16 new smoke checks (`_test_m41_species`). Smoke 1345 / 0, boot test clean. No save version change.

## Also in this build: M4.1 leftovers (first draft)

Block chose (2026-12-17) to build every proposed leftover but beaver dams, which wait for world generation phase 2. Details in ROADMAP, "Where M4.1 stands".

- **Clothing from the new furs and leather:** fur cloak, mitts and foot wraps from beaver or fox fur; a fur hat; a leather tunic, leggings and moccasins from deer or boar leather, each drawn in its own material's colour.
- **Antler, tusks, castoreum, down:** an antler soft hammer (fewer knapping fractures), an antler-tipped pressure flaker, a barbed harpoon, a tusk scraper, castoreum as a scent lure on snares and deadfalls, and down as a warmer clothing stuffing.
- **Woven reed mat** (warmer bedding) and **withy pack basket** (worn, 8 slots).
- **Wet fur and leather:** garments keep their own wetness and dry fastest on a rack by a fire.
- **Hide-lined boiling pit** (20 l, pegged into a dug pit, filled by pouring) and **drive fences** (deer and boar won't cross; two arms meeting at a pit trap catch them 4x as often).
- No save version change (new stack and entity keys are optional). New smoke checks in `_test_m41_clothes`, `_test_m41_antler_and_more` and `_test_m41_camp_and_drive`.

## Also in this build: the last small M4.1 items (first draft)

Asked for by Block (2026-12-17): hide glue (from fish skin, hooves and hide scraps, boiled; a hafting glue after birch tar and ochre pitch), a bladder flask and a paunch boiling bag, a beaver incisor chisel, eggs laid by live ducks, geese and grouse, and a down bedroll. 11 new items with icons, a bedroll block texture and an incisor chisel held model. Check changed on purpose: a rotten trout now guts into 2 rotten food (flesh and skin). New smoke checks in `_test_m41_last_bits`. No save version change.

## Also in this build: co-op for the M6 playtest (first draft)

Asked for by Block (2026-12-16): a minimal listen-server co-op for 2–4 players. The host opens Esc → Co-op... → "Host this game" (port 7777); others enter the host's address and their name and press "Join", which restarts into the host's world. Command line: `godot --path . -- --host`, or `-- --join=192.168.1.20 --name=Kyle`.

- The host runs the real authority; clients mirror it (`ReplicaAuthority`) and send every action to the host, which checks it against an allow-list and runs it as their player. Results come back about a tenth of a second later.
- Joining sends the host's save data; after that the host sends changes ten times a second (entities by id, edited chunks, players, work in progress, tall grass, trails) and positions, animals and the clock fifteen times a second.
- Other players appear as their player model in their clothes, with their name in their map colour.
- Each name keeps its player id: leave and rejoin and you get your character back. A player who left is kept aside in the save.
- Only the host saves (the autosave every 5 minutes includes everyone). Online, your own Esc menu doesn't pause the world, but the host's Esc menu has "Pause for everyone" (Block, question 88): the world stops for all, and the others see who paused it.
- Other players hold their tool in their right hand; when they swing, scoop, place or work a workpiece, their arm swings and you hear and see the hit.
- Tests: 33 smoke checks run a host and a client over real ENet on loopback in one process. Not yet tried with several real machines; that is the next step (see ROADMAP M6).

## Also in this build: Stone Age maps and the off-hand (first draft)

Asked for by Block (his features document, his four Stone Age tiers and his concept art). The plan and every number still open are in `ROADMAP.md` under "Maps" (questions 50 and 70 to 74).

- **Off-hand slot:** F swaps the held hotbar item into the off-hand (`Hands`). It shows right of the hotbar and on the Tab screen beside the Back slot. Two-handed items can't go there, and while it holds something, two-handed work (two-handed tools, knapping, carving, hewing, wedges, weaving, felling and splitting, marking a map) is refused with a message saying to put it away.
- **Four maps:** crude stone (from a fieldstone and a hammerstone), birch bark, a thin wooden slab with a cord (optional ochre), and a bound book of four wooden leaves on a pole spine (optional ochre).
- **Marking:** hold R with a map in hand. After a few strokes it marks what's within sight onto the page (water, bare rock, hills; forest from bark up; your fires, storage and traps on the wooden maps) and your arrow in your colour. A page is laid out where you first mark it; quality sets how much it covers. Bark marks fade after 20 game days.
- **Reading:** M opens the map. The wooden slab in the off-hand is a live minimap at the top right: it marks as you walk and your arrow moves with you. The bound map's four pages turn by hand and can be named.
- **Art:** icons, held models (main hand and off-hand) and a look per tier on the map screen. Preview: `previews/maps/maps_preview_v1.png` in the project files.
- **Tests:** 39 new smoke checks (`_test_offhand_and_maps`; 1164 pass in all). Save version 17 (the off-hand slot in every inventory, maps on their stacks).
- **Block's answers (questions 50, 70, 71, 73, 74), branch `claude/maps-answers`:** carving with a flake or knife now works with the off-hand full (one-handed); the bow joins the two-handed tools, and throwing a spear or shooting a bow with the off-hand full is refused like swinging them. Sight and strokes scale with tier (stone 24 m in 8 strokes, bark 32 m in 6, slab 48 m in 5, bound 64 m in 4). Stone and bark maps lose quality with age (blurred marks, pits, cracks on the map screen) and Shift+R touches them up; the slab and bound maps don't age but lose 15 quality for good when you die carrying them. 18 new smoke checks (`_test_map_answers`; 1256 pass in all). No save version change: the new stack fields (`worn_h`, `q_made`) are optional.
- **Worn trails on maps (Block, question 72):** the slab and bound maps draw worn trails: dashed lines where the ground in a map square has been walked bare, heavier where it is packed earth. Marking redraws the squares in sight, so a trail that grows over drops off; the live slab draws them on the minimap. 5 new smoke checks. No save version change: pages get their trail layer (`tr`) when next marked.

## Also in this build: world details (first draft)

Asked for by Block (2026-12-16). Smoke test 861 / 861 after merging main (20 new checks), boot test done.

- **Cold water:** standing or swimming in water cools your core by `cool_per_c_hour` for every degree `skin_c` (33) is above `water_c` (8), scaled by depth (full at chest height). An hour chest-deep at 15 °C air takes you from 37 to about 33 °C (moderate hypothermia); the same hour on land doesn't cool you. `Survival.water_chill_per_hour`.
- **Fords:** three knee-deep crossings of the river (`gen_stats.ford_z`), gravel bed, dry gravel bars on both banks, 8 cobbles each.
- **Springs:** each stream starts at a spring pool up in the hills (`VoxelWorld.springs`).
- **Marsh edges:** reeds, rushes and sphagnum (new items, icons and plant sprites, `where: "marsh"` in `data/plants.json`) ring every pond and spring pool on low grass or clay; cattails also grow in pond shallows.
- `water_dist` now counts every pond at any distance (it stopped at twice a pond's radius before, so it read far too high beside small pools).
- **Unsafe water** (Block chose the rule, open question 37): `UnsafeWater`. A pond column is one with no flowing water within 4 blocks and no spring within 5. Each sip from it, or from a container filled there (the stack carries `unsafe`), has a 3% chance (seeded by the player's sip count, so it is decided by the authority) of an upset stomach for 6 game hours: 5 health, 3 water and 60 kcal an hour, and no health recovery meanwhile. A pot or tub reaching the boil clears it; containers show "pond water (boil it)". Death by illness now reads just "illness".

## Also in this build: moving water and swimming (first draft)

Asked for by Block. Numbers in the `water` section of `data/survival.json`.

- **Currents:** the generator stores a current per column (`VoxelWorld.water_flow`, about 0.9 m/s mid-river and 0.6 m/s in streams, slower near the banks; ponds still). Water surfaces get a new shader (`scripts/world/water.gdshader`) whose ripples drift downstream, fed a 512 × 512 flow map built once by `ChunkRenderer.refresh_flow()`.
- **Swimming** (`scripts/player/swimming.gd`): float with your chest at the surface, swim at 2 m/s (walking is 4.3), Space up, Ctrl down, carried by the current; Space against a bank pulls you out, from swimming or wading. Wading, you feel 35% of the current.
- **Water fills holes** (`scripts/gameplay/water_flow.gd`): every world edit is logged (`VoxelWorld.edit_log`, on once the authority is set up); an empty block beside or under water fills half a game minute later, and the new water spreads on. Only ground opened by the player (at or below the generator's surface) fills, so water never climbs banks or floods the falls between river reaches. Pending fills are saved.
- **Breath and drowning:** a new `breath` meter (100 = full) drains over 20 game minutes with your eyes under water and refills in 3; at 0 for 4 game minutes you drown. A warning appears at 30%, and a Breath bar shows on the HUD while breath is short.
- **Floating items** (`scripts/gameplay/floating_items.gd`): items whose parts are all wood or fibre rise to the surface and drift with the current in fixed game-time steps until a bank or the map edge stops them; stone, earth and food sink.
- **Tests:** 33 new checks (currents, floating, diving, swim speed, pulling out at a bank, wading drift, filling and spreading, never rising, air over natural water never filling, breath, drowning, recovery, wood floats and drifts, stone sinks).
- Not built: water draining or levels dropping, water spreading over open ground, and items floating in still ponds being blown by wind.

## Also in this build: storage containers on a slot grid (first draft)

Asked for by Block: proper item storage, early backpacks and placed containers, made the way each era made them. Design: [proposal](https://claude.ai/artifact/YTaR1eESKiYwuouYjUdsjq); the plan by era is in `ROADMAP.md` ("Storage and carrying containers").

| What | How it works now |
|---|---|
| Slot grids (decided by Block) | Every container is a grid of slots, like Minecraft and Vintage Story: bark and grass baskets 3 x 2, the storage basket 4 x 4. Its shape is data (`container.grid`). |
| Setting storage down | Right-click a basket onto the ground. It keeps what is in it. E opens it: its grid shows above your basket and hotbar. Drag, Ctrl+drag, right-click split and shift-click all work between the two. Walking away closes it. |
| Putting things in quickly | Right-click a held stack onto placed storage. |
| Picking it up | "Pick it up" in the panel. A basket comes back with its contents; the storage basket has to be emptied first. An empty basket can be stored inside another; a full one can't. |
| Woven grass basket | Twined from 10 cut grass and 3 grass twine (steps recipe). Worn on the back, 6 slots, half the bark basket's weight. |
| Coiled grass storage basket | 24 cut grass and 6 grass twine, the coils pierced with a flake. 16 slots; too big to wear. |
| Art | Icons for both new baskets, and woven, coiled and birch-bark surfaces wrapped round placed baskets (`assets/textures/storage/`; generators `storage_tex.py` and `icons_storage.py` in the project's texture folder). |

Code: `Storage` (new helper) holds the rules; the authority only gained `inventory_view`, `request_store_close` and `request_store_take_up` and forwards E and right-click. `Inventory` understands a `store:N` area that exists only in `Storage.view`, so open storage is never saved into the player. Saves: folding the M4 food stores into grid storage changed the entity format, so `SaveSystem.VERSION` is now 14 and older saves are refused.

**Woodworking for the bigger containers** (brought forward from M5 because Block asked for the containers and the systems to craft them):

| What | How it works now |
|---|---|
| Wooden wedges | Carve raw timber into 4 wedges (steps recipe, cutting tool). |
| Wooden mallet | Carve raw timber into a mallet: a tool with a new "drive" crafting action and its own Splitting skill. |
| Split planks | Raw timber on the ground, recipe "Split planks": tap a wedge in with the mallet (the wedge is used up), drive it down the length, hew the faces: 2 planks of the timber's species and condition. Green planks season in a woodpile. |
| Split-plank box | 6 planks and 4 cordage. 5 x 4 slots; placed only, emptied before it is picked up. |
| Pack frame | A bent stick, 2 planks and 6 cordage, like Ötzi's. Worn on the back: 4 x 3 slots. |

One existing check changed on purpose: "one pattern recipe: the message names it" used raw timber, which now has several recipes, so it passes the spade recipe alone.

Not built yet: container wear, the belt pouch, hide bags, withy baskets and chests (see the roadmap, open questions 44 to 46). **Food stores folded in:** the lidded bark box and the lined storage pit from M4 are now grid storage too (`Storage`; `FoodStores` is gone). The box is a 3 x 2 grid, the pit 4 x 3; E opens both, and any item can go in, not only food. Each keeps its spoil rate (box 0.8x, sealed 0.5x, pit by its lining and 6 °C cooler), set by `container.spoil_mult` and `sealed_mult`; the plank box is 0.9x, and open baskets spoil food at the shade rate. Food left in any set-down container now spoils, and placed storage can't share a spot with fires, racks, woodpiles, tubs or mortars. Saves: version 14, because the old `store` entities changed shape.

Tests: 34 new smoke-test checks (10 for the woodworking chain) (crafting both baskets, setting down, opening, moving, splitting, shift-click, right-click deposit, picking up full and empty, walking away). The boot test still passes.

## Also in this build: M5 husbandry (M5 leftovers, first draft)

Fourth of the M5 leftovers in Block's "best order". Block chose how animals are caught: both young by hand and live traps (question 55 set the species: young wild boar and small game, dogs, fowl for eggs).

- **Young by hand:** about half of wild sows, a quarter of she-wolves and 4 in 10 ducks and geese spawn with young beside them. Young keep close to their mother and run from you, slower. E on one grabs it (piglet, wolf pup, duckling, gosling); the sow charges, the she-wolf comes for you.
- **Box trap:** 5 planks, 3 sticks and a cordage. Set on the ground it catches hares, grouse and now and then a young boar, alive: E takes the live animal and the trap is set again.
- **Pens and needs:** right-click a live animal onto the ground to let it out, kept. A pen is the ground it can reach inside pen hurdles, drive fences or wall pieces. Outside a closed pen it runs off in 6 game hours. It needs food (right-click what it eats onto it), water (in or beside the pen, or a filled vessel inside) and does better with a covered spot; neglected, it sickens and dies. Young grow up, fed pairs breed in a roomy pen, and kept ducks, geese and grouse lay eggs only when fed. E picks small kept animals back up.
- **Dogs:** a wolf pup fed meat, fish or bones grows tame into a dog that follows you, never bites, and keeps foxes and wolves off placed storage nearby.
- **Art:** icons for the box trap and the six live animals (generator `m5_husbandry.py`, preview `previews/m5_husbandry_preview.png`); the placed box trap is modelled (door up when set, shut when it holds something); young animals use their species model, scaled down.

No save change (new fields only). Not built yet: manure (question 138), needs while carried (question 139), goats, sheep and cattle (later Stone Age). Tests: 25 new smoke checks in `tests/smoke_m5_husbandry.gd`; 1871 passed, 0 failed with main (farming) merged in; boot test passes.

## Also in this build: M5 Stone Age farming (M5 leftovers, first draft)

Third of the M5 leftovers in Block's "best order". Block chose the crops: wild plants plus wild cereals.

- **Tilling:** right-click grass or dirt with a digging stick (4 or so strokes) or the new **wooden hoe** (carved from raw timber, about twice as fast). Hard ground takes more strokes. It becomes **tilled soil**.
- **Plots:** each plot has its own moisture and fertility, read with E or in the target panel. Pour water from a container to wet it (dries over a day or two); work wood ash in to feed it (fades over weeks). Every harvest takes some nutrients.
- **Sowing:** nettle seed (from flowering nettles), dandelion seed (from seeding dandelions), a ramp bulb, or 2 einkorn or barley grains. Crops grow faster on a plot that suits them (each crop has its own water need) and ripen in a few game days.
- **Wild cereals:** wild einkorn and wild barley grow in thin stands on the meadows. Their ears pound into grain in the stone mortar; grain is sown, or ground into **grain flour** for flatbread or gruel.
- **Harvest:** E takes the whole ripe stand, 0.5x to 1.5x a wild patch's yield by how well it grew, with seed back for nettles and dandelions.
- **Art:** tilled soil, wild einkorn and barley sprites (young, mature, ripe) and 10 icons (generator `m5_farming.py`, preview `previews/m5_farming_preview.png`). **Replaced by Block's farming art pack** (follow-up branch `claude/m5-farming-art`): his crop models (young, mature, ripe, two clumps each, full detail within 14 m, lighter meshes to 40 m, sprites beyond), ground models for the nine farming items, his held wooden hoe, and his tilled soil and icons scaled to 64 px. Models are named in `data/textures.json` "models" (`BlockTextures.model`, `ModelMeshes`). Preview `previews/m5_farming_pack_preview.png`; 5 smoke checks in `tests/smoke_farming_art.gd` (1851 passed, 0 failed; boot test passes).

Save version 21: the new wild cereals shift generated entity ids. Not built yet: compost (question 128), manure (husbandry), weeds, rain and seasons. Tests: 23 new smoke checks in `tests/smoke_m5_farming.gd`; 1846 passed, 0 failed with main merged in; boot test passes.
## Also in this build: M5 wattle fish weir (M5 leftovers, first draft)

Second of the M5 leftovers in Block's "best order", after stakes.

- **Hurdles in water:** with a mallet carried, right-click a pen hurdle onto the water's surface and it is driven into the bed below. Wall panels and other pieces still won't stand in water.
- **Weir arms:** hurdles within 6 m of a basket fish trap or fishing net are grouped by direction into arms (2 hurdles each, like drive fences). One arm raises the trap's catch 1.5 times, two arms meeting in a V 2.5 times. It works only where the water runs (stream or river current within 2 m), not in still ponds.
- **Art:** no new items; the hurdle reuses its wattle look.

Not built yet: upkeep (question 125) and taking traps out for winter (question 126, needs seasons). A hurdle replaces the water in its block, so its spot shows as a small gap in the surface. Tests: 8 new smoke checks in `tests/smoke_m5_weir.gd`; 1702 passed, 0 failed (with main merged in). No save version bump.

## Also in this build: M5 stakes and pen hurdles (M5 leftovers, first draft)

Block asked for the remaining M5 work "in the best order"; stakes come first because the fish weir and animal pens need them.

- **Stakes:** a pole is cut in two and pointed (2 stakes).
- **Pen hurdle:** 8 withies woven on 3 stakes; placed like a wall panel, but only with a wooden mallet carried to drive the stakes in. No land animal gets through one (hares included), unlike the drive fence, which only turns deer and boar. It doesn't seal a room.
- **Mallet and wedge:** swing the wooden mallet at lying raw timber with a wooden wedge carried to split it at a 0.9 firewood share, better than either axe. The wedge isn't used up.
- **Art:** icons for the stake and pen hurdle (generator `m5_stakes.py`); the hurdle's faces reuse the wattle texture.

Tests: 11 new smoke checks in their own file, `tests/smoke_m5_stakes.gd`; 1632 passed, 0 failed. No save version bump.

## Also in this build: M5 lighting, torches and fat lamps (M5 PR 6, first draft)

Built to Block's answers on torches (question 15) and the fat lamp he placed in M5.

- **Three torches, weak to strong:** a rolled birch bark torch (1 game hour), a pitch torch (bark or nettle fibre with spruce pitch, 2 hours) and a tallow torch (nettle fibre soaked in tallow, 3 hours).
- **Use:** right-click a torch onto a burning fire to light it; hold it or put it in the off-hand to see by. C snuffs it and keeps the rest for later. Right-click the ground to push it in; E takes it back. A lit torch lights laid tinder. Under water every carried light goes out.
- **Fat lamp:** pecked from limestone rubble, with a nettle wick. Set it down, fill it with tallow, fat or beeswax (1.5 hours each, up to 3), light it from a fire or a torch. A small steady light.
- **Fix from PR 5:** clay placed as cells again on a plain right-click; Shift+right-click lays clay or limestone rubble down to craft (the chimney, the lamp).
- **Art:** icons for the four items (generator `m5_lights.py`); held and set-down torches and the lamp are modelled in code with a flame and a flickering light.

Not built yet: the mullein torch (needs the mullein plant), rain putting lights out (needs weather). Tests: 29 new smoke-test checks in their own file, `tests/smoke_lights.gd`; 1532 passed, 0 failed. Boot test passes. No save version bump (new stack keys and entity type only).

## Also in this build: M5 cellars, smokehouses and the chimney (M5 PR 5, first draft)

Built to Block's criteria (question 51); neither is a special block, both are rooms that meet criteria.

- **Cellar:** a closed room with its floor 5+ blocks below the ground around, no open gaps or windows, at most 3 doors. Food in storage inside keeps near the deep ground's temperature (6 °C for early spring), closer the better the cellar is insulated. Tab's Surroundings panel says whether you stand in one, or what it still needs.
- **Chimney block:** 4 granite or limestone rubble bedded in 2 clay, a hollow stone flue that seals and covers (material decided by Block, question 108). New art: `chimney_stone` block face and icon (generator `m5_chimney.py`).
- **Smokehouse:** a closed room 4 to 12 across (ceiling up to 8) with a firebox (up to 3 × 3, 4 high, holding a fire) joined by one 1-block opening, and a chimney on the far side. Racks inside smoke from the firebox 1.6 × as fast as at a campfire, scaled by the setup; the room holds 2 pieces per floor block before smoking slows.
- **Cords hung from beams:** right-click cordage on a beam or ridge cap; 4 pieces hang on it and smoke 1.25 × faster again in a smokehouse. A cord falls when its beam goes.

- **Indoor smoke (Block, question 107):** a fire burning in a closed room with no chimney fills it with smoke; anyone inside loses 3 health per game hour and sees a "Smoky" badge.

Block answered question 107 (indoor smoke, yes) and 108 (chimney: stones laid in clay). Tests: 23 new smoke-test checks; all pass. Boot test passes. No save version bump (new entity keys only).

## Also in this build: M5 walls follow-up (Block's answers to questions 81, 82 and 90)

- A gap of up to 2 open blocks is one opening; a bigger gap counts once per 2 blocks.
- C with a wall panel, door or shutter in hand switches between placing it across the middle of the block and flush against its far side (lines up with a full-block wall). Older saves load their pieces across the middle.
- Walls two blocks thick keep more heat in: the outer block adds half its insulation. A stone hut with thick walls becomes a solid shelter.

Tests: 7 new smoke-test checks; 1444 passed, 0 failed. Boot test passes.

## Also in this build: M5 roofs (M5 PR 4, first draft)

Roofs on the rafters from PR 3, built to Block's design (questions 10 and 11).

- **Sloped faces:** shapes can list `slopes` (a slab rising along its facing); the mesher draws them instead of the stepped boxes, which stay for collision. Rafters now look smooth.
- **Coverings:** thatch bundles (reeds and rushes, or cut grass and cordage), bark shingles (from birch bark) and sod over bark. Two items cover one block.
- **Laying:** right-click a covering on a rafter piece to cover it (it stays part of the rafter's run), on the side of a covered piece to fill the next block across the slope (held by a rafter within 1 m), or on a beam for a ridge cap. Sod goes on bark only.
- **Taking off and gravity:** a swing takes the top layer off and gives it back; a covering falls with its rafter, and one with no rafter in reach falls as its items.
- **Rooms:** coverings and caps seal and cover, so a room under a finished roof closes (thatch 0.7, bark 0.35, sod 0.75 insulation).
- **Textures:** thatch courses and cut reed ends, icons for both new items (generator `m5_roofs.py`, preview `previews/m5_roofs_preview.png`); bark and sod roofs reuse the bark panel, grass and dirt.
- **Saves:** no format change (new block states are saved by name).
- **Not yet:** corner, hip and ridge pieces picked from the neighbours, and leaks by pitch once weather exists. Open: questions 105 (covering amounts) and 106 (grass thatch).

Smoke test 1,432 passed, 0 failed: 16 new checks (slope tables, a covered rafter seals and stays in its run, one bundle isn't enough, covering a rafter piece, the gap beside it, the 1 m reach, no laying up the slope, bark then sod over it, sod refused on thatch, taking the sod then the bark off, a ridge cap on a beam, the covered rafter and the gap piece falling when the footing goes). Boot test passes.

## Also in this build: M5 beams and rafters (M5 PR 3, first draft)

Block's beams on the grid (questions 10 and 11), placed the way he answered questions 95 to 98.

- **Two clicks:** right-click where a run starts, then where it ends. Between the clicks the player draws a preview of the run, green when it can go and red (with the reason in the message feed) when it can't. Every timber it needs comes out of the inventory, the held stack first; aiming at nothing on the second click cancels.
- **Hewn beam** (hewn square from raw timber with an axe, 1 m each): ended level with its start, it is a beam along x or z, low, middle or high in the block by where the first click hits the face.
- **Rafters:** a hewn beam or a rafter pole (a trimmed coppice pole, 2 m each) ended higher up is a rafter at 1:2, 1:1 or 2:1. The pitch is automatic, the one that lines the foot up with where you aim; C cycles a fixed pitch so two rafters can lean together with no ridge. A short rafter (up to 60% of its span) stands on its foot alone.
- **One piece:** `Beams` keeps a record per run in the authority's `beams` (start, direction, length, span, species and condition of the weakest timber, quality, the stacks used) and the id on every block. A swing at any block takes the whole run down and gives the timbers back.
- **Spans:** up to 8 m (Block), by the wood's new "beam" role score and condition, scaled by quality (`data/materials.json` "beams"): seasoned oak about 6 m, spruce 3.8 m, punky oak 2.7 m.
- **Gravity:** a run that no longer bears falls whole as its items. Posts and panels can stand on beams. `Settling.disturb` now also queues shapes diagonally below a changed cell, because a rafter's top can rest on a block diagonally above it.
- **Block data:** `blocks.json` gained the properties `axis`, `level`, `pitch` and `part`, and `shape_by` (a shape per property value).
- **Textures:** hewn timber block face with the grain along the length, icons for both items (generator `m5_beams.py`). Rafters are stepped boxes until the roof PR adds sloped faces.
- **Saves and co-op:** no format change (old saves load with no beams); beam records are saved with the authority and sent to clients with the shared state. The second click's start, level and pitch travel in the `request_place` target, so clients need no new request.
- **Help:** F1's wood page explains the two clicks and the C key.

Smoke test 1,416 passed, 0 failed with main merged in: 26 checks for beams (states and shapes, spans by species and condition, the first click placing nothing, the preview plan, spruce refused over 4 m, timbers from two stacks, the record naming the weakest timber, saving, a post on a beam, whole-run take-down, falling when a pier goes, rafters at 1:1 and 1:2 from where you aim, a hewn beam as a rafter, falling when the footing goes, a fixed-pitch leaning pair with no ridge, a long free rafter refused). Boot test passes.

## Also in this build: M5 rooms and shelter classes (M5 PR 2, first draft)

Block's shelter classes and limits (question 51), built as the room check the HUD's display-only scan was waiting for.

- **Room check** (`Shelters.room_at`): a flood fill of the air around you through blocks that don't seal, at most 24 blocks across and 12 high. Spots open to the sky stop it; each gap to the sky is an opening (a doorway is one; a gap bigger than 2 blocks counts once per 2 blocks).
- **Classes:** open air, covered (roof), partial (roof and 3+ walls), shelter (a closed room with at most 3 openings), solid shelter (walls and roof keeping heat in at least 55%). A shut door or shutter closes its gap; an open one is an opening.
- **Insulation:** each block type has an `insulation` value in `data/blocks.json` (earth and sod high, stone middling, wattle low); placed pieces scale by quality and lose some when made of green wood; each opening costs 10%.
- **Warmth:** a new `shelter` warmth source. Covered +0.5 °C, partial +2 °C, shelter up to +6 °C, solid shelter up to +9 °C (by insulation). A fire inside a closed room adds more, less in a room bigger than 8 × 8. The room warms up over about half a game hour (longer when big) and cools in a quarter hour.
- **HUD and Surroundings:** same result keys as before, plus the room's size, openings and insulation; the panel says what is missing (open gaps, too big, better insulation).
- **Speed:** the result is cached until any block changes (`VoxelWorld.edit_count`), so the HUD's half-second refresh and the per-minute survival steps don't refill the room.
- **Saves:** no format change (the room's warmth is kept on the player).
- **Open:** questions 89 (warmth numbers) and 90 (material insulation).

Smoke test 1,333 passed, 0 failed, with main merged in: 9 new checks (a closed earth hut is a solid shelter, a doorway is one opening, four gaps drop it to partial, a door and shutters close it, an open shutter is an opening, a stone hut is a shelter, warmth builds up, a fire inside adds warmth, outside is open air).

## Also in this build: M5 walls and openings (M5 PR 1, first draft)

Block asked to begin implementing M5. It is split into six small pull requests (see "How M5 is built" under M5 in `ROADMAP.md`); this is the first. Door and shutter materials were decided by Block: a wattle hurdle door, a split-plank door and plank shutters.

- **Facing:** block types in `data/blocks.json` can have a `facing` property. Shape boxes are written facing north and turned a quarter at a time for east, south and west. A piece is placed facing away from you, so a panel spans across your view.
- **Doors:** a `half` property makes a two-block piece. Both halves are placed together (2 m of clear height needed), a swing at either half takes the whole door down and gives it back once, and a door with the ground dug from under it falls as one item. The item is kept on the lower half.
- **Opening and shutting:** E on a door or shutter swings it open or shut (`Doors`). Open, it stands at the hinge side and you can walk through the middle; it won't shut on someone in the doorway. Its item and quality are kept across the swap.
- **Room-check flags:** every block state has `seals` (stops air and heat at its block) and `covers` (keeps rain off). Full solid blocks do both; wall panels and shut doors and shutters seal; open ones don't. The room check in the next PR reads these.
- **New pieces:** the wattle panel (woven, 12 withies and 3 poles), the bark wall panel (4 birch bark, 2 poles, 2 cordage), the hurdle door (woven, 22 withies, 4 poles, 2 cordage), the plank door (6 planks, 2 sticks, 4 cordage) and the plank shutter (2 planks, 1 stick, 2 cordage). Panels and doors carry what is placed on them, so walls stack.
- **Textures:** icons for all five, and block faces for wattle, the tighter hurdle weave, lapped birch bark and split planks (generator `m5_walls.py`, with the others).
- **Saves:** no format change; facing and open state are part of the block name.
- **Open:** questions 81 (what counts as an opening) and 82 (panel in the middle of its block or flush with a face).

Smoke test 1,285 with main merged in (17 new checks). Boot test clean.

## Also in this build: block shapes, posts and bedding (step 2 of M5's groundwork)

Decided by Block: shapes before chunk streaming; gravity for placed building parts only (question 35); posts hewn from raw timber and leaf litter gathered under trees.

- **Shapes** are block states with a `shape` in `data/blocks.json`: boxes in 1/16 m inside a 1 m block. The mesher draws them in their own pass (a box face on the block edge is hidden by an opaque neighbour). The mover collides with the boxes, so you can stand beside a post in its block. The raycast hits the boxes, not the whole block. A shape is never solid and doesn't hide the faces next to it.
- **Placing and taking down** (`Shapes`): right-click places a shape item into the block in front of the aimed face, if that block is empty and something holds it up. The item (species, condition, quality) is kept in the block's per-block data. A swing, by hand or with any tool, takes it down whole and gives the same item back.
- **Gravity** (Block's rule): a placed part rests on a solid block top (any solid cell of the top layer) or on a post. When that goes, the part falls and lands as its item, checked in the same waves as slumping, so a stack of posts comes down one after another. Natural ground never falls this way.
- **Wooden post:** hewn from raw timber with a hand axe or a hafted axe (a two-step recipe; new `chop` craft tool and a Hewing skill). It is 25 cm square and 1 m tall, and posts stack.
- **Leaf litter:** E on open ground within 4 m of an oak or birch gathers an armful (tall grass there is pulled first). That spot gives none for 3 game days (per-block data). Laid on the ground it is bedding, 12.5 cm deep: sleeping on it needs no extra warmth (the bare ground costs 3 °C).
- **Textures:** icons for both items, and block faces for the post (hewn side, end-grain top) and the bedding (two leaf-litter variants), made with the same generator as the rest. On the ground, the post uses the wood detail texture from PR 51 and the litter its soft detail, each tinted with the item's colour.
- **Performance:** a worst-case built-up chunk, with 1,024 posts and beds in every other block of its upper half, meshes in 11.4 ms on one thread (12,288 triangles). That is about the same as the worst-case dug chunk. The other mesh and edit numbers are unchanged.
- **Saves:** no format change. New block types are saved by name, and the post's item is in per-block data, which is already saved.
- **Not yet:** facing (oriented shapes), sloped faces for roofs, panels, fences, beams and their spans, and a support check sideways (beams). These come with the next M5 steps.

Smoke test 822 with main merged in (17 new checks). Boot test clean.

## Also in this build: block storage rework (step 1 of M5's groundwork)

Decided by Block (open question 13, phasing in "Code structure" in `ROADMAP.md`). Nothing changes in play; this makes room for the many block types M5 building brings.

- **Blocks come from `data/blocks.json`.** Each block type lists its properties there (solid, how it is dug, what it breaks into, toughness, what it yields, slumping, colour, the cells it splits into). `BlockRegistry` expands each type into numbered **block states**, one per combination of its properties (facing, species and so on, none used yet), up to 65,536. State 255 is kept free as the "subdivided" marker. Today's 20 blocks are states 0-19 in their old order, so the `VoxelDefs` constants stay; `GameData` checks this. The fixed arrays in `VoxelDefs` (`SOLID`, `HARVEST_CLASS`, `TOUGHNESS` and the rest) became functions (`VoxelDefs.solid(m)`, `harvest_class(m)`, `toughness(m)`, ...).
- **Chunk palettes.** Chunks still store one byte per block and per cell, now an index into the chunk's own palette of up to 255 states. Every chunk starts with the shared identity palette (the first 64 states), so the world generator still writes state ids as raw bytes. A new state gets a palette entry when first placed, and entries nothing uses are dropped when the palette fills.
- **Uniform chunks share one array.** Generated chunks that are all air (or all one block) share a single block array; a chunk copies it before its first edit. In the 512 m world that is 5,165 of 8,192 chunks, which brings static memory down from 205 MB to 188 MB.
- **Per-block data.** A sparse layer per chunk for values that change with game time but not the look (moisture, fertility, crop growth, a beam's ID): each value is kept with the game time it was set. Replacing a block clears its data, and replacing a cell clears that cell's. Nothing uses it yet; farming and beams will.
- **Saves.** Chunk palettes are saved as block names, so adding, removing or reordering block types never breaks a save again: a block the game no longer knows loads as an "unknown" placeholder and the load reports it. The save format is now **version 10** (world generation phase 1 took 9); older saves are refused.
- **The mesher** translates each chunk's palette (and its neighbours') into states when it pads the chunk, so it draws any state. Its block tables (solid, colours, side faces) come with the snapshot.
- **Performance** (measured on the old 256 m map against main at the time) is unchanged within noise: full mesh 1.98 ms per chunk (1.95 before), worst-case remesh 10.8 ms (10.6), world generation 212 ms (211), static memory 91.8 MB (92.6). Applying 5,000 random dig edits takes 132 ms (117 before).
- **Next:** world generation phase 2 (chunk streaming) builds on this; then block shapes (posts, bedding, beams, roofs); then M5 content.

Smoke test 687 / 687 with world generation phase 1 merged in (23 new checks: the registry and its order, state expansion past 255, shared uniform chunks, a reordered palette reading and meshing the same, states past the identity palette placed, meshed, saved and loaded, a full palette, compaction, unknown blocks on load, per-block data and its save). Boot test clean.

## Also in this build: world generation phase 1 (first draft)

Built to Block's plan (see "World generation, phase 1" in `ROADMAP.md`).

- **A bigger map:** 512 × 128 × 512 blocks (was 256 × 64 × 256), still generated whole at startup.
- **Biomes:** lowland forest (oak and birch), open plains with a few lone trees, and hills up to about 66 blocks with thinner soil, bare rock on the highest ridges, and mostly pine and spruce. Four limestone outcrops with chert nodules; the original one is unchanged.
- **Water:** a river crosses the map from north to south and drops a block every 128 m. Three streams run in from the map edges and join it, rising upstream a block at a time where the ground allows. Seven ponds lie in low hollows with clay or sand beds. Every reach and pond has its own still level (13 on the test seed); the steps between them are small falls. Valleys keep the banks at least a block above the water, so still water never stands beside open air.
- **Placement:** hammerstones along the river and every stream, cattails in any water a block deep, and the plant rules measure distance to the nearest water of any kind (`VoxelWorld.water_dist`).
- **Saves:** generated entities get ids 1..N from the generator; a save keeps only those the player changed or removed (`GeneratedEntities`, save version 9). The smoke-test save went from 88 KB to 6.5 KB even though the world has 3 times as many entities.
- **Cost (4-thread test machine, headless):** generation 1.2 s (was 0.19 s), meshing every chunk at startup 1.1 s (was 0.32 s), static memory 205 MB (was 92 MB), 5,072 generated entities (was 1,635). Fine for the RTX 2060 / 16 GB target; bigger maps need chunk streaming (phase 2).
- **Tests:** 10 new checks (map size, streams and ponds, water levels, no spills, hill height, conifers on the hills, entity ids and copies, untouched worlds save no generated entities, only changed ones saved, removals saved). Two checks were updated for the new map: the water-column finder no longer assumes one water level, and the water-container test puts its workpieces on flat ground of their own.

## Also in this build: `game_authority.gd` split into helpers

Done before the rest of M4 (planned by Block, agreed by Kyle). Nothing changes in play: it is the same code, moved. `game_authority.gd` went from 1,152 to about 700 lines and keeps only the `request_*` gateway, the shared checks (reach, swing rate, room, wear) and the wiring. The rules moved into four new static helpers, each given the authority so every change still goes through it:

- `digging.gd` (`Digging`): swings at cells, spade cuts, placing blocks and cells.
- `felling.gd` (`Felling`): chopping and felling trees.
- `settling.gd` (`Settling`): granular slumping and items settling.
- `player_survival.gd` (`PlayerSurvival`): stepping the meters and fires, warmth, water depth, death and respawn, eating, drinking and sleeping.

Every public function and `request_*` call kept its name, so callers didn't change. The one test change: a slumping check now reads the wave length from `Settling.WAVE_SECONDS`. Smoke test 435 / 435, boot test clean.

## Also in this build: M4.1 batch 4 step 4, the fishing net and pit trap (first draft)

- Fishing net (12 cordage, bark floats, stone sinkers): a water trap that catches twice as often as the basket trap and brings in 1 to 3 trout per catch (new trap `count`).
- Pit trap: a pit cover (sticks and leaf litter) laid over the floor of a pit at least 1.5 m deep and a block wide (`Traps.pit_refuse`) lies level with the ground and catches wolves or hares for now; deer join with batch 5.
- The bow and stone-tipped spear are now two-handed (off-hand rule).
- 2 icons; 11 new smoke checks. Smoke 1252 / 0, boot test clean. Batch 4 is complete.

## Also in this build: M4.1 batch 4 step 3, bows, arrows and the spear-thrower (first draft)

- Elm and yew trees (Block, question 26): placed by a separate hash so every other tree keeps its place; bark, crown, leaf-card and end-grain art (generator `trees_m41.py`), their own crown shapes, wood traits and tinder rows. The world-gen check now expects every species in `TreeLogic.SPECIES` (intended change).
- Bow staves split with a wedge; the bow is carved on a stave blank with 1 to 3 knots (`flaws` on the recipe, Block's question 30), then nocked and strung with a bowstring (sinew or cordage). New wood roles `bow_limb` and `shaft`.
- New `ammo` category: arrows and darts stack and average quality. Arrowheads (chert or bone, new head form). Arrows and darts: withy shaft, arrowhead, optional glue, feathers and sinew.
- `Hunting.shoot`: right click with a bow (45 m) or spear-thrower (32 m) shoots one carried arrow or dart; it lands or breaks. Throws and shots share one flight helper (`_fly`).
- A sharp flake now offers a spear point or an arrowhead; its check was updated (intended change).
- 8 icons; 17 new smoke checks. Smoke 1093 / 0, boot test clean.

## Also in this build: M4.1 batch 4 step 2, bone working (first draft)

- Bone is now a material (`edge_retention` 35, half of chert). A role can list `also` categories (`GameData.role_takes`): `cutting_edge` takes bone, so a spear point ground from a bone splinter is the same item in bone, with half the durability.
- New items: bone splinter (a hammerstone cracks a bone into 3), bone awl, eyed bone needle (both `stitch` tools; the needle is faster) and pressure flaker (`flake`). Bone is ground on a stone surface.
- The spear point and scraper recipes are now steps, with an optional "pressure-flake the edges" step (x1.08) when a flaker is carried. The fur cloak, foot wraps and mitts have an optional "stitch the seams" step (x1.1) when an awl or needle is carried.
- 4 icons (generator `icons_m41.py bone`); 9 new smoke checks. Smoke 1041 / 0, boot test clean.

## Also in this build: M4.1 batch 4 step 1, tool forms, stone-tipped spear and birch tar (first draft)

- `data/tool_forms.json` (new, loaded and validated by `GameData`): every tool and head names a `form`. `ToolDefs.tool_data` merges the form's actions under the item's own, and `ToolDefs.edge_mult` scales durability by the edge material's new `edge_retention` trait (chert 70 = x1.0).
- New items: spear point (knapped from a sharp flake), stone-tipped spear (pole, point, optional glue, cordage; hits harder than the wooden spear and throws further), birch tar (8 dry birch bark burned against a stone beside a fire). Birch tar is the first glue every hafting step tries (x1.15).
- A sharp flake can now be laid down, to knap a spear point; re-edging still needs a worn one. Its smoke check was updated.
- Spear-thrower: Block answered question 31 (add it); it comes with the bow.
- 3 icons; 11 new smoke checks.

## Also in this build: M4.1 weaving (first draft)

- A new recipe kind, `weave` (`Weaving`), built the way Block chose: the withies are laid as a workpiece, and in the crafting panel you work the grid row by row. Left click passes the weft over a crossing and right click passes it under, to match the pattern. A wrong crossing is a mistake, like in knapping. Past `max_mistakes` the weave is unpicked: you get the stock back and nothing else is used. The `extras` are used when the weave is finished. Weaving is its own skill.
- The basket fish trap is now woven (6 rows of 8, plain weave). Its old steps are gone, and its inputs and outputs are the same.
- Guide: the recipe page and the pattern-work entry explain weaving. 9 new smoke checks.

## Also in this build: M4.1 batch 3, hide work, fur clothing and grass uses (first draft)

- Hides are a new material category (`hide`: hare skin and wolf hide, with a `warmth` trait; conditions fresh, scraped, rawhide, tanned, rotten) and pelts now have parts. Fresh pelts spoil into a rotten hide (`spoil.rots_into`, any item can name what it rots into).
- New craft action `scrape` (the stone scraper; skill "Hide work"): lay a fresh pelt down and flesh it. An optional last step brushes the fur clean with a **grass brush** (a new `brush` tool) for a little more quality: optional steps can now need a carried tool instead of items, and can add a named quality bonus or set a flag on what they make.
- A scraped pelt hung on a drying rack dries stiff into **rawhide**; rawhide cuts into **rawhide thong** (cordage, material `rawhide`; the snare's least-breaking cord after sinew). Wolf rawhide laces into a **rawhide boiling bag** (a 5 l vessel for hot-stone boiling, leaks less than a bark tub).
- Brains (from jointing a hare or wolf) work into a scraped pelt (**brain tanning**); hung on a rack beside a fire the smoke sets the tan in 6 to 10 game hours, giving **tanned fur**. A wolf pelt can be dehaired first, which smokes into **leather**. Racks now take anything that smokes, dries or spoils, one piece at a time, and a dried or smoked piece keeps its material and takes its new condition (`ItemDefs.retype`).
- **Smudge** (`Smudge`): fresh green cut grass right-clicked onto a burning fire smoulders for half a game hour per bundle (up to 4); racks in its smoke smoke 1.5 times as fast at clean-smoke quality. Biting insects don't exist yet.
- **Fur clothing** (category `clothing`, slot in `wear`, numbers in `clothing`): fur cloak (wolf fur, jacket slot), fur foot wraps (2 hare furs, shoes) and fur mitts (2 hare furs, gloves), laced with cordage, the wraps and mitts optionally stuffed with grass for more warmth. `Clothing.comfort_shift(worn, wet)` lowers `Survival.comfort_c` by quality, stuffing and wetness (soaked untreated fur keeps 30 to 40% of its warmth). The worn slots and equipment screen come from the HUD thread, which calls it; until then clothing can be made but not worn.
- No save version change: the new stack and fire keys are additive.
- 18 new icons (generator `icons_m41.py hides`); 22 new smoke checks.

## Also in this build: M4.1 batch 2, coppice, traps and cords (first draft)

- Hazel coppice (forest) and willow shoots (banks only, new `where: "bank"`) are wild plants cut with an axe or a sharp flake (`dig.with: "cut"` in `data/plants.json`, handled by `Gathering`): green hazel or willow poles and withies; they regrow. New wood materials hazel and willow, fibre materials willow bast and sinew, role `withy`.
- The wooden spear is carved from a pole (Block's answer to question 39).
- Traps (`Traps`, entity type `trap`, numbers under `traps` in `data/animals.json`): snare, deadfall (needs a heavy stone), basket fish trap and baited gorge line. A chance per game hour per species living there and active then; E takes the catch as a carcass, then the trap. Snare cords snap by material.
- Leister (fish spear, `fish_mult`), inner-bark cord from withies (a recipe part can now set its own material) and sinew cord.
- Save version 13: the new coppice plants shift generated entity ids.
- Icons for poles, withies, the four traps and the leister; plant sprites for hazel and willow. Traps are drawn as simple flat-coloured shapes. 23 new smoke checks.

## Also in this build: M4.1 batch 1, animals, hunting and butchery (first draft)

- Block put M4.1 next once M4 landed; it is built in five batches (see ROADMAP). Batch 1 adds the first animals: hares, grouse, brown trout and wolves (`Animals`, numbers in `data/animals.json`, entity type `animal`). Animals are spawned out of sight near each player to each species' limit, in its habitat, and removed when every player is far off. Movement uses the frame's real time (capped); every timer uses game time.
- Hunting (`Hunting`): left click strikes with a club, throwing stick or wooden spear; right click throws a throwing stick or spear (`request_throw`), which lands on the ground to pick up. Damage scales with tool quality; throws are sure close in and chancier far off or at a running animal.
- Wolves come on some nights from day 2, bite (health), wake a sleeper, keep out of firelight, and run after two hits or half their health; they leave by morning.
- Butchery (`Butchery`, entity type `carcass`): hold left click with a sharp flake, stone knife, scraper or hand axe to skin (or pluck), gut and joint; outputs are pelts, feathers, raw meat or fish, bone, sinew and animal fat. Carcasses spoil like raw meat and pass their freshness on.
- New items with icons: club, throwing stick, wooden spear (fire-hardenable), stone scraper (knapped from a nodule), hare and wolf pelts, feathers, sinew, bone, animal fat. Raw fish and meat now have real sources.
- Animals are drawn as simple flat-coloured shapes until the textures thread's models land. Smoke tests turn wildlife off except in the new animal test (22 new checks).

## Also in this build: M4 bowls and food storage (first draft)

- Block chose "mix of both": bowls are carried; food stores are set down.
- Bowls (`Bowls`): a wooden bowl (carving pattern on raw timber) or a folded birch-bark bowl (steps recipe). A bowl anywhere in the inventory is needed to put flour or meal on the fire as flatbread (`dough` key) and to eat gruel (`eat_from_bowl`).
- Food stores (`FoodStores`, entity type `store`): a lidded bark box (steps recipe: fold, pierce, stitch, fit a lid, optional pitch seal) set down holds 6 portions; food in it spoils at 0.8x, or 0.5x sealed, out of the sun. A storage pit is lined on the floor of a hole at least one cell deep, walled in on all sides: 4 birch bark (0.5x) or 8 cut grass (0.65x); it holds 12 and the ground is 6 °C cooler. Right-click food in, E takes it out, then the box or the lining back.
- Change: raw timber now has two pattern recipes (spade and bowl), so the "one pattern recipe names it" check passes the spade on its own, and a new check covers the choice. 15 new smoke checks.
- The storage thread plans a general `Storage` system with the same entity type; whichever lands second folds into the other, keeping the per-store spoil rates.

## Also in this build: M4 smoking food (first draft)

- A new `Smoking` helper. A drying rack within 1.6 m of a fire that is burning or glowing (kindling, fuel or embers) is in its smoke. Raw fish and raw meat (`smokes_into`, `smoke_h`) hanging there smoke instead of drying: 16 and 24 game hours of smoke, against 30 and 36 to dry. Other rack food still dries, faster by the fire as before.
- Smoked fish and smoked meat keep about two months (dried: one). In smoke, food spoils at 0.15x.
- Suitable fuel: the fire remembers the last wood it burned (`wood`). Hardwood smoke gives quality 100; resinous softwood (spruce, pine) gives 75, which lowers the food value. Food already spoiling stays spoiled.
- Rack HUD hint says "to smoke" beside a fire; rack inspect shows smoking progress; field guide sources; `GameData` validates `smokes_into`. 8 new smoke checks.

## Also in this build: M4 heat-treating chert (first draft)

- A new `HeatTreating` helper. Right-click a chert nodule or core onto a bare fire pit (out, or laid with nothing on it) to bury it (up to 4, in the fire's `buried` list). A fire burning over it (kindling or fuel) for 3 game hours treats it, embers at half rate. After 8 game hours with no fire the pit is cool, and E on the bare pit digs the stones out; digging hot is refused.
- Treated stone gets a new stone condition, `heat_treated` (fracture x1.1, toughness x0.9, flaws 0–1): fewer accidental fractures while knapping and a better cutting edge. 10% craze in the heat and come out flawed.
- Change: a chert nodule right-clicked onto a bare pit is now buried; on a laid or burning fire it still heats as a hot stone. Ash can't be cleared while stones are buried. HUD hint, field guide paragraph, `heat_treat` numbers in `data/fire.json`. 9 new smoke checks.

## Also in this build: M4 flint and pyrite sparks (first draft)

- Pyrite nodules are a dug plant species (`pyrite_nodules`) at `outcrop_edge`, rarer than ochre (density 0.15): a digging stick gets 1 nodule, and the spot shows another in 30 game days. `pyrite` is a new stone material.
- A pyrite nodule is an improvised tool with an `ignite` block that has a new `spark` key. Held on the hotbar, it lights laid tinder through the same hold-LMB path as the drills, in a new `Sparks` helper.
- It needs a flint or chert striker carried (sharp flake, chert nodule, chert core or hand axe). Without amadou the tinder must be at least 90% dry (dried birch bark or grass), and dry bark takes 11 strikes (about 4 s, against 12 s for a fire drill). Carrying amadou, the sparks are caught on it first: any tinder, half the strikes, and one amadou is used. Lighting never fails by chance.
- The fire HUD shows strikes, or why the sparks won't catch. The field guide's Fire page has a Sparks paragraph. `GameData` validates the `spark` key. 9 new smoke checks.

## Also in this build: M4 ochre in hafting glue (first draft)

- Red ochre seams are a dug plant species (`ochre_seam`) at a new place, `outcrop_edge`: the grassy foot of the limestone hill. A digging stick gets 2 lumps, and the seam renews in 20 game days.
- Red ochre grinds in the mortar to ochre powder. Ochre pitch is a steps recipe beside a fire: warm resin, stir in powder, and it makes 2.
- Glue steps get alternatives. A new stage key, `alt: [{uses, glue}]`, makes the hafted axe and stone knife glue steps use ochre pitch first (x1.12), otherwise spruce pitch (x1.08), and they are skipped with neither. The quality breakdown names the glue used. `GameData` validates `alt`.
- Smoke test: 6 new checks (665 passed, 0 failed).

## Also in this build: M4 mortar and pestle (first draft)

- A new `Mortars` helper and `mortar` entity. A stone mortar is a steps recipe on a hammerstone: peck a hollow with another hammerstone (10 strikes), then grind it smooth. Right-click it onto the ground to set it down.
- Up to 4 portions of one grindable food go in the hollow (`grinds_into`, `grind_work` in `data/items.json`). Hold LMB with a hammerstone, which is the pestle and wears, to pound. Acorns grind into ground acorns, which leach in 12 game hours in the stream or 30 minutes of boiling. Dried cattail roots grind into cattail flour, which keeps about three months.
- What flour and meal are for, after Block's list: cattail flour and acorn meal bake into flatbread on a fire (`cooks_into`) and boil into gruel (`boils_into`). Mixing dough with water waits for bowls.
- E takes the ground food out first, then whatever is left unground, then the mortar. Food in a mortar keeps spoiling like food left out. The HUD and field guide are updated, and the rack hint now names the foods that dry.
- Smoke test: 14 new checks (658 passed, 0 failed). Boot test clean. No save change.

## Also in this build: M4 acorns and leaching (first draft)

- Acorns lie on the ground under oaks (`oak_acorns` in `data/plants.json`, a new `under_oak` place). E gathers 6; they come back after 10 game days. Raw acorns are refused: too bitter with tannin.
- Leaching in the stream (decided by Block): right-click stream water with a full bark tub to set it on the bed in the shallows (at most about 1 m deep). Acorns put in it become acorn meal after 36 game hours (`leach_h`). A tub in the stream takes nothing else; E takes the meal out, then the tub.
- Boiling leaches them faster (decided by Block): acorns `boils_into` acorn meal after 60 game minutes of boiling (new per-item `boil_minutes`, used by both the bark pot and the hot-stone tub).
- Field-guide sources for acorns and acorn meal (acorn meal was still marked F6-only).
- Smoke test: 13 new checks (640 passed, 0 failed). No save change.

## Also in this build: M4 food drying on the rack (first draft)

- The drying rack now dries food as well as bark (decided by Block: food drying comes with spoilage). Food with `dries_into` and `dry_h` in `data/items.json` hangs one portion at a time: raw fish (30 game hours), raw meat (36), cattail roots (48) and nettle tops (12) become dried fish, dried meat, dried cattail root and dried nettle.
- Drying runs 1.5x faster in daylight under open sky and 1.5x within a fire's warmth (`rack_food_*` in `data/fire.json`). While drying, food spoils at 0.35x the usual rate, and sun on a rack dries rather than spoils it. Fresh food comes off fresh; food that had started spoiling stays spoiled.
- Dried foods keep a month (fish, meat), two months (nettle) or three (cattail root), weigh less, fill less and give no water. Each boils into its boiled version. Dried nettle has lost its sting.
- The rack's inspect text shows each portion's drying progress. Field-guide source lines for the four dried foods.
- Smoke test: 9 new checks (627 passed, 0 failed). Boot test clean. No save change.

## Also in this build: M4 spoilage and the health meter (first draft)

Built to Block's decisions in ROADMAP "Spoilage and preservation". The numbers are first-draft tuning in `data/survival.json` (`spoilage`, `health`) and `data/items.json` (`spoil` on each food).

- **Spoilage** (`Spoilage`): every food has `keeps_h` (fresh life) and `rots_h` (time to spoil completely), in game hours at 10 °C. A stack's `spoil` is a fraction of its life: 0 to 1 fresh, 1 to 2 spoiling, and at 2 it becomes **rotten food** (a new "waste" item; compost later). Raw fish keeps 18 h, greens 36 h, cattail roots a week, leached acorn meal a month.
- **Rate:** doubles every 10 degrees above 10 and halves below (clamped 0.1x to 8x), almost stops at 0 or below. Carried food feels the air plus the fire you stand by. Food lying in the world feels the air plus nearby fires, and spoils 1.5x faster in daylight under open sky. It steps with the curing pass (every 5 real seconds) in slices of at most 15 game minutes.
- **Display:** fresh food shows "Raw fish x2 (fresh, 18 h)". Once it starts spoiling it shows "Spoiled raw fish x2, 58%". The inspect panel says how long it keeps.
- **Stacks:** food merges on its own only within 0.15 of a fresh life; very different stacks stay apart, and dragging one onto another always merges them, averaging.
- **Eating spoiling food unboiled:** you get less of its food value, lose up to 150 kcal, and lose up to 40 health (both at 100% spoiled).
- **Boiling** a spoiling portion (pot or tub) gives fresh boiled food at lower quality (100 minus up to 60), and quality scales its food value. Roasting doesn't save it. Food on a fire or in a pot keeps its freshness.
- **Health:** a new meter, 0 to 100, at the top of the HUD. It recovers 1.5 an hour while you're fed, watered, warm and rested, and at 0 you die ("illness"). Stages Unwell (below 70), Sick (40) and Gravely ill (15) slow crafting and, lower down, movement. Old saves have no health and start at 100. No save version bump: both new fields default when missing.
- Field guide: a "Spoilage and health" page, and the food page no longer says foraging is missing.
- Test changes on purpose: the ramps regrowth check now counts only what the second picking adds, because the first ramps can spoil over those 3 days.
- Smoke test: 21 new checks (618 passed, 0 failed). Boot test clean.

## Also in this build: M4 foraging, part 2: cattail roots (first draft)

- Cattail stands grow in the shallows at the stream's edge (`where: stream_edge` in `data/plants.json`, placed on the stream bed under a block of water), so you wade in and get wet under the M3 rules.
- They're dug, not picked: a species with `"dig": {"work": N}` refuses E; hold LMB with a tool that loosens (digging sticks) and each swing adds its loosen damage. Cattails give 2 roots (4 swings with an improvised stick) and grow back in 5 game days.
- One existing check made robust: the hot-stone cracking check now looks for the cracked stone itself instead of counting stones (other stones in the same fire can crack too, and new world entities changed the seeds).
- Smoke test: 8 new checks. No save change.

## Also in this build: M4 foraging, part 1: wild plants and regrowth (first draft)

Built to the roadmap's Foraging list ("Plants gathered with E" and "Regrowth").

- Wild plants are now data: `data/plants.json` gets a `species` section (name, where, density, regrow days, gives, colour), read with `GameData.plants_cfg("species")` / `GameData.plant()`. The tall grass branch (#19) adds its own `tall_grass` section to the same file. The world generator scatters each species by where it grows (valley, meadow, stream edge or forest); nettles keep their old placement.
- **Ramps** grow among the nettles in the damp valley (E gives 3), **dandelions** in the open meadows (3 greens). **Nettle patches** now also give 2 **nettle tops**, which sting raw and must be boiled (new item key `eat_refuse`).
- **Regrowth:** a picked patch stays, low and dull, and grows back after its regrow days (nettle 4, ramps 3, dandelion 2), checked with curing. Anything that didn't fit in the pack stays on the plant.
- Mechanic change, check updated on purpose: E on a nettle patch no longer removes it; the M2 gathering check now expects 4 stalks, 2 tops and a picked patch.
- Old saves: plant entities load as before (a leftover "stalks" count is honoured). No save version change.
- Smoke test: 10 new checks.

## Also in this build: M4 stone knife (first draft)

Built to Block's design (a flake with a handle: slot, seat, optional glue, bind; better and longer-lasting than a bare flake; retouch or swap the flake), placed in M4 after the resin glue by Block.

- New tool **stone knife**, a steps recipe on a stick: carve a short handle and cut a slot (with a cutting tool), seat a sharp flake, glue it with spruce pitch (optional), bind with cordage.
- The blade keeps the flake's quality. It carves 1.3× as fast as a bare flake, peels bark in 2 swings (flake 3), shaves kindling in 3 (flake 4), and has 150 uses at quality 50 (flake 60).
- A worn knife has two repairs: **retouch** the flake with a hammerstone (-10% quality, like a flake), or **swap in a new flake** (new `replace_part` repair key, `Crafting.replaced`): the blade takes the new flake's quality and durability is full; the old glue is lost.
- No save change. Smoke test: 12 new checks.

## Also in this build: M4 spruce resin hafting glue (first draft)

Built to Block's decisions (spruce resin first; gluing is an optional hafting step that raises quality; resin is warmed with wood ash on embers into pitch). Scraping lives in a new helper, `Resin` (`scripts/gameplay/resin.gd`); the rest is recipe data with two new stage flags.

- Hold LMB with a sharp flake on a standing spruce to scrape **spruce resin**: 4 swings a lump, 3 lumps a tree, and a scraped tree weeps one more every 48 game hours.
- **Spruce pitch** (a steps recipe on the resin): warm 2 resin by the embers, then stir in 1 wood ash. Both steps need a burning fire or embers within 2 m of the workpiece (stage flag `fire`). Makes 2 pitch.
- The hafted stone axe gains an **optional** step between seating the head and binding it: glue it with 1 pitch, a x1.08 quality modifier (stage flags `optional` and `glue`). Without pitch the step is skipped, so axes are made exactly as before.
- One existing check changed on purpose: the hafted axe guide page now lists 4 steps (binding is step 4), with the optional glue step.
- HUD prompts on spruces and workpieces, an F1 Resin line, field guide entries for resin and pitch, and the recipe page marks fire and optional steps.
- No save change.
- Smoke test: 11 new checks.

## Also in this build: M4 fire-hardening (first draft)

Built to Block's decisions (fire-hardening stays in M4 for digging sticks; lay the point on the embers and take it off in time, like cooking). Rules in a new helper, `FireHardening` (`scripts/gameplay/fire_hardening.gd`), which `Fires` forwards to; numbers in `data/fire.json`.

- Right-click a digging stick (any of the three) onto a fire's embers: its point goes in to harden. An open flame is refused; two fit at once.
- After **10 game minutes** it's hardened: +5 quality (up to its stage ceiling) and **1.5× durability** (`Durability.max_of` reads the stick's `hardened` flag). The label shows "[fire-hardened]".
- Past **25 minutes** it chars and loses a quarter of its quality. If wood makes the fire flare up, it heats 3× as fast.
- E takes it off; taking it off early keeps the progress on the stick. Re-edging carves the hardened wood away (`Crafting.repaired` clears the flag).
- The sticks show in the fire; the crosshair box, F1 help (Harden line) and a field guide page cover it.
- New stack fields (`hardened`, `harden_h`) and a fire field (`harden`) are optional, so old saves still load: no save version change.
- Smoke test: 11 new checks.

## Also in this build: M4 drying rack for bark (first draft)

Built to Block's decisions: bark dries only on a rack, the same rack that will dry food, and the rack comes now for bark with food drying added once spoilage exists ("Drying" under M4 Fire and "Spoilage and preservation" in `ROADMAP.md`). Rules in a new helper, `DryingRacks` (`scripts/gameplay/drying_racks.gd`); numbers in `data/fire.json`.

- New recipe: the **drying rack** (4 sticks, 2 root lashing). Right-click it onto the ground to set it up (it needs about a metre of clear space).
- Right-click birch bark onto it to hang it, up to 12 pieces. Bark dries in 24 game hours, only on a rack. It no longer rets on the ground or in the pack. Nettle still rets on the ground.
- `Curing` lets an item override its material's rule (`cure_where`, `cure_verb`, `cure_to_name` in `data/items.json`). That is how bark, which is a fibre, dries on a rack.
- E takes back the driest piece, then the empty rack. The rack shows the bark hanging on it; the crosshair box, F1 help (Rack line) and field guide cover it.
- A rack is a new entity (`rack`). Old saves have none, so they still load: no save version change. Bark that was half retted on the ground in an old save now waits for a rack.
- Smoke test: 13 new checks.

Not done yet: drying food on the rack (with spoilage).

## Also in this build: M4 hot-stone boiling in a bark tub (first draft)

Built to Block's decisions ("Boiling" under M4 Fire in `ROADMAP.md`, including his choice of a 3-litre bark tub that works with hot stones or on embers). Rules in a new helper, `HotStones` (`scripts/gameplay/hot_stones.gd`); `Fires` and the authority forward to it. Numbers in `data/fire.json`.

- Two new recipes: the **bark tub** (3 litres; 4 birch bark, 4 root lashing) and **wooden tongs** (from a stick).
- Right-click a hammerstone or chert nodule onto a burning or glowing fire: it's hot after 30 game minutes. Every heating can crack it, granite least and chert most, more often with each heating and for weathered or flawed stones. A cracked stone is lost.
- Right-click a filled tub onto the ground to set it down, then raw food into it. With tongs, hold left mouse on the fire to lift out a hot stone and on the tub to drop it in. A stone left in the tongs cools after 10 minutes.
- A litre needs 1.5 hot stones to boil; each stone after that keeps a litre boiling 10 minutes. Spent stones go back to the fire with the tongs. E takes out the boiled food, then the tub once it's empty of food and stones.
- The tub also works as a 6-portion pot on embers (the bark pot rules).
- A set-down tub is a new entity (`vessel`); stones lying in a fire are stored on the fire. Old saves have neither, so they still load: no save version change.
- Stones show in the fire (glowing when hot) and the tub shows its water (white when boiling). The crosshair box offers the actions; F1 help has a Stones line; the field guide has a "Boiling with hot stones" page.
- Smoke test: 27 new checks.

Not done yet: boiling partly spoiled food (with spoilage), and hide containers (with hide work).

## Also in this build: M4 boiling in a bark pot (first draft)

Built to Block's decisions ("Boiling" under M4 Fire in `ROADMAP.md`). Rules in a new helper, `Boiling` (`scripts/gameplay/boiling.gd`), which `Fires` forwards to; numbers in `data/fire.json`.

- Let a fire burn down to **embers**, then right-click a filled bark water container onto it: it sits on the coals as a pot. It's refused on a burning fire, because bark burns in an open flame.
- A litre comes to the boil in **20 game minutes**, only while the fire is embers. Raw food right-clicked onto a fire with a pot goes into the pot (2 portions per litre) and boils in **15 minutes**. About 0.6 litre steams away per game hour.
- If wood put on the embers makes the fire flare up, or the pot **boils dry**, the bark burns, with anything in it.
- E on the fire takes out the boiled food, then the pot with whatever water is left.
- Five new boiled foods: cattail root, ramps, dandelion greens, fish and meat. Each is about as filling as roasted, keeps more water, and greens lose a little.
- The fire shows the pot, its water and what's in it; the crosshair box offers the right actions; F1 help has a Boil line; the field guide has a "Boiling in a bark pot" page, and each food page says what it boils into.
- Smoke test: 14 new checks. No save change.

Hot-stone boiling followed (see above).

## Also in this build: M4 bark water containers and spruce-root lashing (first draft)

Built to Block's decisions (see "Water containers" and "Drinking from them" under M4 Fire, and "Spruce-root lashing" under Cordage, in `ROADMAP.md`). Rules in a new helper, `WaterContainers` (`scripts/gameplay/water_containers.gd`); root digging in `Gathering`.

- **Spruce roots:** loosen dirt or grass within 3 m of a standing spruce and a root turns up (up to 4 per tree).
- **Root lashing:** lay a spruce root down and pick "Root lashing": peel it, then split it with a flake. One root gives 2 lashing.
- **Bark water container:** lay birch bark down and pick "Bark water container": fold 2 sheets into a box, pierce stitch holes with a flake, stitch with 2 root lashing.
- **Use it:** right-click water with it to fill it (1 litre, which adds 1 kg). Right-click anywhere else to drink a sip: 0.25 litre for +10 water, the same as a sip at the stream, so a full container is 4 sips. The label and the crosshair box show what's left (litres or US quarts, through `Units.volume`, new).
- Field guide source lines for spruce root and root lashing; F1 help has a Container line.
- Smoke test: 12 new checks. No save change (a container's water is an optional key on its stack).

## Also in this build: M4 fire pit and ash (first draft)

Built to Block's decision (see "Fire pit and ash" under M4 Fire in `ROADMAP.md`). A burned-out fire now reads as a **fire pit**: lay new tinder in it to relight. Each piece that burns leaves ash (5% of its weight: a raw timber leaves 0.15 kg). At **2 kg** the fire is choked: new wood won't catch and the pit can't be lit. Once it's cold and empty, hold LMB on it with a **wooden spade**: each swing scoops out 0.25 kg as one **wood ash** (fertilizer once farming arrives), and a swing at a pit with no ash left fills it in. The crosshair box shows the ash and what the spade will do; the fire guide page has an Ash line. Numbers in `data/fire.json`. Smoke test: 9 new checks. No save change (older fires simply have no ash).

## Also in this build: M4 firewood, kindling and woodpiles (first draft)

Built to Block's M4 decisions (see "Firewood" and "Drying" under M4 Fire in `ROADMAP.md`). Rules in two new helpers, `Firewood` (`scripts/gameplay/firewood.gd`) and `Woodpiles` (`scripts/gameplay/woodpiles.gd`), reached through the authority; numbers in `data/fire.json` and the tools' `split` and `kindle` entries in `data/items.json`.

- **Splitting is a swing.** Drop raw timber (Q) and hold LMB on it with an axe. One raw timber is 8 pieces' worth of firewood by weight. The axe's yield sets how many come out as firewood: at average quality a **hand axe gives 5** (60%) and a **hafted axe 6** (80%), and tool quality moves the yield 5% either way. Every piece that isn't firewood comes out as one **kindling** and one **wood scraps** (the same weight), so the hand axe makes the most scraps. Hand axe: 3 swings, hafted axe: 2.
- **Kindling is a swing too.** An axe (splitting) or a sharp flake (shaving) on firewood or a stick lying on the ground gives one kindling and one wood scraps.
- Every piece keeps the wood's species, condition and seasoning progress, so splitting half-seasoned timber gives half-seasoned firewood.
- **Wood dries only in a woodpile.** Right-click firewood onto the ground to start a pile; right-click any wood onto it (raw timber, firewood, kindling, scraps, sticks), up to 36 kg. Raw timber and sticks season in 48 game hours there, **firewood in 24**, kindling and scraps in 12. Wood in your pack, lying loose, or still in a log doesn't season any more. E on a pile takes back the driest piece first. The crosshair box lists what's in the pile and how far each kind has dried.
- **Fire:** firewood is fuel (8 pieces burn as long as the raw timber they came from). Split kindling and scraps get the fuel going in 6 minutes; whole sticks still work but take 12. Dry scraps are tinder (pine catches best); green scraps won't take a spark. On a fire that already has tinder, scraps go on as kindling.
- The field guide has a new page, "Firewood and woodpiles", and the fire and seasoning pages follow the new rules. The controls help (F1) has Firewood and Woodpile lines.

Changed on purpose, with their checks: seasoning (the old checks seasoned sticks in the pack and logs lying out; they now check that both stay green and that a woodpile seasons them), and the fire's catch check (2 sticks now take 12 minutes to light the fuel, not 6). One fire check that compared a half-hour of fire against thirty one-minute steps restored its snapshot through text, which could lose the last bit of a number; it now restores a deep copy, so the check is unchanged but no longer flaky.

First-draft choices made while building, open to change (they're details the roadmap didn't cover): a pile is started with firewood (raw timber and sticks are craft stock, so right-click lays them as a workpiece), holds 36 kg and gives back the driest piece first; firewood seasons twice as fast as raw timber and kindling four times (the roadmap leaves that number to tuning); whole sticks count half as kindling.

Not done yet: **bark drying on a rack** (Block decided bark dries only on the same rack that dries food: it comes with the drying rack, under preservation; until then bark still rets lying on the ground), and rain on woodpiles (with weather).

## Also in this build: M4 fire (first draft)

Kyle built most of this and paused it as a draft pull request (#7); it was finished from where he stopped. What a player can do now:

- Make a **tinder bundle** from birch bark, a **fire drill** (a stick plus dry raw timber) or a **bow drill** (two sticks, raw timber and cordage). The drills need dry wood; dead fallen logs near trees give it on day 1.
- Lay the tinder on the ground (right-click), add sticks and raw timber, and hold LMB on it with a drill. Lighting never fails by chance; damp tinder, a poor drill or cold, tired hands only take more strokes.
- The fire goes tinder → kindling → fuel → embers → out. Oak burns longest and hottest; green wood catches only on a fire that's already burning, at half the heat. Embers last an hour and relight from dry wood.
- Stand close to warm up (up to +14 °C within 1.5 m, nothing past 5 m). Wet clothes dry faster. Right-click raw food onto the fire to roast it (12 game minutes); E takes it off.
- The fire page in the field guide (G) has the tinder, fuel and heat tables.

Kyle's decisions are now in `ROADMAP.md` under M4 Fire: the drills, lighting that never fails by chance, dry wood from dead fallen logs, and raw timber as fuel until firewood exists.

Finished from the draft:

- The failing smoke check: the second test fire was placed off the flat test site. With it moved onto the site, the remaining checks ran, and the night-fire check showed that only 4 pieces of raw timber went on (one stack). The test now reselects for each piece and checks that all 6 went on.
- Merged the newest branches (crafting depth, raw timber) and changed the fire text to say "raw timber" (the item ID stays `billet`).
- The boot test passes.

Fixed after a review of the whole repository:

- `GameData.reload()` is now `reload_data()`: `reload()` is a built-in Script method, which CLAUDE.md says not to reuse.
- `data/fire.json` can't set a heat radius past 8 m any more (`EntityManager.BUCKET`): players find fires through a lookup that only reaches that far, so a larger radius would silently lose the heat.
- E on a fire with a full inventory says there's no room, and the cooked food stays on the fire (before, it showed the fire's description).
- Inspecting a log names its condition ("Punky (rotting)", "Dead, sound") instead of the data key.
- The F6 warmth stand-in and the inventory's help text go through the units setting.
- The README, the F1 help and CLAUDE.md now cover fire; the roadmap's status table lists M3.2.
- Still open, for Block and Kyle: a poor drill makes each stroke slower but doesn't add strokes, while the roadmap says it "only adds strokes". Either the code or the wording should change.

Not done yet, still M4: boiling and the drying rack (firewood and woodpiles are now built; see above), rain on fires (with weather), fire-hardening, spruce-resin glue (birch tar comes later), spoilage and preservation, and foraging. Fire spread stays deferred.

## Also in this build: raw timber replaces the billet

Decided after M3.1 (see `ROADMAP.md`): felling still leaves a log, and cutting the log now gives **raw timber** instead of billets. Raw timber is used for everything billets were (the wooden spade, a work surface), and is later split into firewood (M4).

- Only the name the player reads changed: the item, the field guide pages and `data/guide.json`, the log's action prompt, the cutting messages and the F1 help.
- The item ID is still `billet`, so recipes, the F6 kit and saves keep working. The save version doesn't change.
- Smoke test: 3 new checks (the item's name and the cutting message, the F1 help, and no field guide page saying "billet").

## Also in this build: M3.1, crafting depth

Built on top of M3 and patch 2.2. You listed seven ideas and chose an option for four of them; all seven are in.

| You asked | What changed |
|---|---|
| 1. Make the stone matter: visible flaws, so where you strike is a choice | Nodules have **visible flaws**, drawn as dark cracks on the grid: sound chert 0-1, weathered 1-2, flawed 2-4. **Before the first strike you place the outline**: buttons above the grid move it a cell, turn it a quarter turn, or mirror it, as long as it still lies whole on the stock. A strike on or next to a flaw is **+40% likelier to fracture** per flaw, and the break runs into the flaw. Each flaw left **inside** the finished outline costs **x0.90** quality. Flaws are fixed per workpiece (seeded from its id), so a co-op host gets the same ones. |
| 2. Show the consequences before you strike | Every edge cell you could strike is **tinted by risk**: amber when a fracture there has at least a 5% chance of costing part of the outline, red at 20%. **Hovering a cell** says what it risks ("Fracture chance 44%; 22% that it takes part of the outline", "Part of the outline: striking it is a mistake", "A flaw inside the outline..."). The **"If finished now"** line now breaks the quality down: the stock's base, then each factor (surface, mistakes, flaws inside, tool quality, your skill, your state) and the total, with a note when the stage limit holds it back. |
| 3. Salvage instead of total loss | A ruined knap leaves **1 sharp flake per 8 cells struck off (up to 3), plus a chert core** if at least 16 cells of stone are left. A core is new stock: strike the last **2 sharp flakes** off it (3 hammerstone strikes). A ruined carving leaves nothing until fire arrives (M4). |
| 4. Give assembly substance: ordered hafting steps | Assembly recipes are now **ordered steps**, each with its own tool, swings and parts. **Hafted axe:** carve a socket in the haft (cutting tool, takes the haft), seat the head (hands), bind it with cordage (hands, takes the cordage). **Cordage:** split and strip the stalks, then twist. **Bark basket:** fold the bark, pierce stitch holes (cutting tool), stitch with cordage. Parts are taken when their step is done, and must be on you while you do it. The crosshair box shows "step 2 of 3" and what that step needs; E on the workpiece lists every step. Birch tar joins hafting with fire in M4. |
| 5. Repair and resharpening | Lay a **worn** tool on a surface (right-click) and hold left mouse on it: stone edges are re-edged with a hammerstone, wooden points re-cut with a sharp edge (the improvised stick by hand). It comes back at **full durability, with quality x0.90** each time (so fewer uses than before). A tool that's still sharp can't be laid down for this. Seven repair recipes: flake, hand axe, hafted axe, three digging sticks and the spade. |
| 6. Prepare for action-based crafting | Recipes still describe only the **target**: the outline in `recipes.json`, the steps by verb, tool, swings and parts. How a cell comes off (click today, a real strike later) is code, so the switch won't touch the recipe data. |
| 7. Skill from repetition | **Knapping, carving and assembly** are separate skills, 0-100. Each strike or swing gives 1 experience, a finished piece 6 (a ruined one 3). Level = 100 x xp / (xp + 200): 50 at 200 xp, 75 at 600. At 100: fractures x0.5, each mistake costs x0.6 as much, quality x1.05, never above the stage limit. Kept through death and saved. The craft panel shows your level and what it does; a message marks every 5 levels. |

**Where the numbers are:** `data/recipes.json` holds `flaw_fracture` and `flaw_penalty` (settings), `flaws` (per condition), `salvage`, `skill`, the stages and the repair recipes. The field guide reads them, so tuning keeps it correct.

**Field guide:** new pages for flaws, salvage, repair and skill; pattern work, fractures, timed jobs and wear rewritten. Recipe pages list each step with its tool and parts, and repair pages say what you lose. The sharp flake page says how to re-edge it.

**Files:** `scripts/gameplay/crafting.gd` (flaws, placement, risk, stages, repair, salvage, quality breakdown), `scripts/gameplay/skills.gd` (new), `scripts/gameplay/workpieces.gd`, `scripts/ui/craft_panel.gd`, `scripts/data/guide_book.gd`, `scripts/data/game_data.gd` (validation), small edits to `game_authority.gd` (`request_craft_orient`, `skill_level`) and `main.gd` (step prompts, re-edge prompt).

**Tests:**
- The smoke test has 43 new checks: flaw counts per condition, the same flaws for the same workpiece, outline moves that always fit and four turns that come back, fixed after the first strike, +40% fracture next to a flaw and the break running into it, the x0.90 flaw cost, the preview matching the finished piece, the skill curve and effects, the stage limit holding, salvage counts, a ruined knap leaving a core in the world, flakes from a core, repair (refused while sharp; quality 60 to 54, full durability), skills saved and kept through death, and the new guide pages. The M2 assembly checks now go through the hafted axe's three steps.
- The boot test has 4 new checks: the panel's quality breakdown and skill line, the outline buttons (Flip works, Turn greyed out where it wouldn't fit), and the hover text.

**Not seen yet:** the flaw marks, risk tints and outline buttons were only tested headless; their look on screen hasn't been checked.

## Also in this build: patch 2.2, clearer HUD and a field guide

Built on M2 alongside M3, then brought up to date with M3 after it merged.

| You asked | What changed |
|---|---|
| Make the HUD more intuitive | The box under the crosshair lists what you can do with the thing you're looking at, one row per key: a gold key badge (**E**, **Hold LMB**, **Hold E**, **RMB**) and what it does. Actions you can't do yet stay in the list, greyed out, and say what's missing, for example "Felling needs an axe (stone hand axe or hafted stone axe)" or "Peeling bark needs a sharp flake". The RMB row says whether the stock you hold can be laid down there, and if not, why. Looking at water shows **Hold E: drink**; holding food shows **RMB: eat** (or that you're full). Under the hotbar, the held item's name now stays visible, with a line on how to use it: "Hold LMB on soil to loosen it", "Craft stock: right-click it onto a surface, then E on it". |
| A crafting recipe guide, so crafting and progression aren't guesswork | **G** opens the **field guide** (below). |
| Sections for temperature, climate and so on | A **Survival** chapter covering M3 as built: climate and air temperature, body temperature and wetness, water, food and nutrition, sleep and fatigue, death and respawn, plus day and night. Fire (M4) and shelter (M5) have pages marked as planned. |

**The field guide**
- **Chapters:**
  - **Getting started:** your first day, how progression works, reading the HUD.
  - **How crafting works:** workpieces, pattern work, fracture, timed jobs, quality, curing, wear.
  - **Working the land:** digging, felling, carrying.
  - **Survival:** as above.
  - **Recipes:** one page per recipe.
  - **Materials and tools:** one page per item, food included.
- **Generated from the game data.** Recipe and item pages are built from the data files, not written by hand:
  - A recipe page gives the stock to start with, the tool, the best surfaces, where its quality comes from and what it leads to.
  - An item page says where to find it or how to make it, what it's used for, what it does as a tool and which materials make the best one.
  - New recipes and items get pages automatically, and numbers such as stage ceilings and curing times come straight from the data, so tuning keeps the guide correct.
- **Pattern recipes** show the outline to keep, drawn as on the craft grid.
- **Navigation:** blue links jump between pages, **< Back** returns, and the search box filters the chapter list (try "bark" or "wet").
- **From the craft panel:** the **"Field guide for this (G)"** button, or G, opens the page for the chosen recipe, or for the stock if nothing is chosen yet. Closing the guide returns you to the workpiece.
- **Survival numbers come from `data/survival.json`:** the hypothermia stages, wetness and drying, water and food stages, diet effects, sleep rules and what you respawn with. Retuning M3 updates the guide by itself.
- **Food:** every food has a page with what one portion gives, how much of the stomach it fills, and what it cooks into. The food page lists them all.
- **Pages for systems that aren't built yet** (fire, shelter) carry an orange "Not in the game yet" note and describe the plan. When one is built, its page is rewritten and the note goes.
- **Checked at startup:** every item must have a recipe or a "how to get it" line in `data/guide.json`, and every link must lead to a page. The guide can't quietly fall behind the data.

The written text is in `data/guide.json`. The generated pages are built by `scripts/data/guide_book.gd`, and the panel is `scripts/ui/guide_panel.gd`.

**Tests:**
- The smoke test has 26 new checks:
  - every recipe and item has a page, and every link in every page opens a page;
  - no page is empty or shows a raw `{token}`;
  - only planned pages (fire, shelter) carry the banner, and search finds pages;
  - the stage ceilings, the death temperature and the sip size come from the data, and pattern recipes have a preview;
  - every food has a page with its kcal and is listed on the food page;
  - every held item, food included, has a HUD line.
- The boot test has 15 new checks:
  - the HUD rows over a workpiece, the held-item line, the drink prompt at water and the eat prompt with food;
  - G opens the guide on "Your first day"; a link opens its page; Back; G closes;
  - the craft panel's button opens the chosen recipe; Esc and G both return to the workpiece.

**Not seen yet:** the new HUD rows and the guide panel were only tested headless. Their look on screen hasn't been checked.

## Also in this build: patch 2.1, first M2 playtest fixes

These were made on M2 alongside M3 and merged after it.

| You found / asked | What changed |
|---|---|
| E on a laid-down stick or stone did nothing | Fixed. E opened the craft panel, but the same key press then reached the panel, which closes on E, so it shut in the same frame. The player now marks E as used. |
| Nothing said what to do after laying stock down | Placing now says what it's on and what to press next, for example "Laid the stick on the ground. Press E on it to choose what to make." With only one possible recipe it names it, or says to hold left mouse for timed jobs. The craft panel also says to choose from the list until you have. |
| Inventory on Tab | **Tab** opens and closes the inventory. I no longer does. |
| A debug menu | **F6** opens it. Four pages: **Items** (spawn any item, the test kit, and M3's refill, freeze and warmth stand-in), **Time** (skip 1 h, 6 h, 1 or 2 days, or to the next dawn, noon, dusk or midnight; stop the clock), **Player** (fly, back to the spawn point) and **Game** (quicksave and quickload, graphics preset, performance overlay, controls, benchmark). The hotkeys still work on their own. |

Time skips only move forward, and everything cures for the skipped hours at once. Seasoning and retting stay correct.

Tests: the smoke test has 10 new checks for this. The boot test now presses the real keys (right-click, E, Tab, F6, Esc) through the game's input path, so this kind of bug would have shown up. It now also exits with an error if any of its checks fail.

## Open questions for you

1. **How exact should the HUD be?** Answered (Kyle): **exact numbers.** Clothes wetness now shows its % too.
2. **Morning cold:** Answered (Kyle): **keep the 08:00 start** at about 3 °C.
3. **Death penalty:** Answered (Kyle): **fine for now.**
4. **Field guide: everything at once, or by discovery?** It shows every recipe, item and topic from the start. Pages could instead unlock as you find or make things: more discovery, but less of a reference.
5. **Abandoning half-assembled work:** parts a finished step used (a haft with a socket carved, cordage already wound) are lost if you abandon the piece. Should abandoning give them back?
6. **Crafting-depth tuning:** a flaw next to a strike adds 40% fracture chance and one left inside costs x0.90; re-edging costs x0.90; skill reaches 50 after about 200 strikes. Too harsh, too soft?
7. **Still open from M2:** curing times, mistake tolerance, bark drying, chert from the ground, weight display, placing from the basket, and broken tools leaving parts (see `ROADMAP.md`). When co-op comes is decided: once the game works solo, after the M6 playtest.

## Also in this build: water carriers and liquids (first draft)

Asked for by Block (2026-12-17): buckets for carrying water and other liquid storage in Stone Age forms. Block chose carriers, a trough and pouring.
- **Birch-bark bucket** (8 l): bark, root lashing and a withy handle, sealed with pitch like the tub; it sets down, boils with hot stones and sits in a stream.
- **Deerskin waterskin** (12 l): 2 leather laced with cordage, an optional stitched seam and tallow seal; carried, not set down.
- **Hollowed log trough** (30 l): 2 raw timber hewn out with the adze or an axe; the camp's water store, filled and emptied with a bucket or skin, too heavy to lift while it holds anything.
- **Pouring (`Liquids`):** right-click a set-down tub, bucket, trough or pit liner with a container to pour in, or to draw out when yours is empty or it's full; Shift+right-click it always draws; Shift+right-click elsewhere pours out. Containers now record a liquid kind (stack `liquid`; no key is water) and different liquids never mix, ready for birch sap.
- **Art:** 3 icons (generator `icons_water.py`), set-down bucket and trough meshes. Guide: the Water page and three item notes.
- **Open:** questions 250 to 254. No save version change (new items and a stack key). Tests: new `tests/smoke_water_carriers.gd`.

## Also in this build: clay firing and pottery (M8, first draft)

Asked for by Block (2026-12-17). Block chose hands-on coiling rows for shaping a pot.
- **Coil building (`Coiling`, recipe kind `coil`):** lay clay with Shift+right-click and choose a coiled pot (3 clay), bowl (2) or storage jar (5). E opens a grid of the pot's wall seen from the side. Build from the base up: left click a cell in the lit row lays that coil out to it (mirrored), right click smooths it into the coil below. One mistake per cell off the outline, one more for a coil set more than a cell further out than the one under it (the wall sags); too many and the pot collapses back into clay. A coil never smoothed in is a weak seam. Its own skill, Pottery.
- **Temper and burnishing:** the first coil kneads in the best temper carried (grog, a mussel shell, sand, then 2 cut grass); none means untempered clay, which cracks twice as often. A hammerstone carried burnishes the finished pot, so it seeps a quarter as much once fired.
- **Drying (`Pottery`):** greenware dries over 20 to 40 game hours, carried or set down; beside a burning fire three times as fast but with drying stress. It pales as it dries.
- **Pit firing:** right-click dry greenware onto a bare fire pit (up to 4), pack it with 2 cut grass, lay and burn a fire over it for 2 game hours (embers count half), let the pit cool 2 hours, and E lifts it out: fired, or cracked into potsherds. The crack chance comes from temper, dampness, weak seams, drying stress, packing and the pot's quality. Sherds grind into grog in the mortar.
- **Fired pottery:** the clay pot (2 l) boils food straight over the flames as well as on embers and never burns; boiled dry, only the food is lost. It seeps slowly unless burnished or sealed with pitch. The clay bowl is a bowl; the clay storage jar is lidded placed storage (food x0.6, sealed x0.35, raiders x0.15).
- **Art:** 8 icons (generator `pottery_icons.py`), turned meshes for pots, bowls and jars on the ground, in the firing pit, on the fire and as the placed jar (`PotModels`). Guide page "Pottery and pit firing".
- **Open:** questions 240 to 244. No save version change (new items, stack keys and a fire entity key). Tests: new `tests/smoke_pottery.gd`.

## Also in this build: M5 roof corners and hips (M5 leftovers, first draft)

- A covering laid beside a roof piece, where a row rising the other way meets that block, comes out as a corner piece: an outer corner (the hip of a hip roof) or an inner corner (the valley of an L). At the end of a hip's ridge the two corners meet each other. Every covering (thatch, bark, sod over bark) at every pitch has both corners.
- Corner pieces are held by either straight row they join and fall as their items when both are gone.
- Shapes: `quads` in `data/blocks.json` (generated by `/mnt/project-files/textures/generator/m5_roof_corners.py`), turned with their facing by `BlockRegistry`, drawn by `ChunkMesher._quad_faces`. No new items or textures (corners reuse each covering's faces). No save bump (old roof state names load with `corner` none).
- Tests: `tests/smoke_m5_roof_corners.gd`. New open question: 210.

## Also in this build: early healing remedies (first draft)

- **Remedies only** (Block's choice): no new injuries; remedies give health back faster than resting, used with a right-click like food. Quick leaves heal a little in 1 to 2 seconds, dressings and salves more over 30 seconds to a minute (Block).
- **Yarrow** (meadow) and **broadleaf plantain** (damp grass near water) are new wild plants with their own stage sprites (generator `healing_herbs.py`); their leaves are quick poultices. A **moss dressing** (sphagnum and cordage) and a **resin salve** (spruce resin and fat by a fire) are the slow, stronger remedies. **Willow bark** comes with every willow cut and eases the Unwell and Sick penalties for a while. Boiled in a pot or tub it makes **willow bark tea**, which eases them twice as long and is a drink (Block). **Charcoal powder** settles an upset stomach.
- HUD badges "Mending" and "Aches eased", a "Remedies" group in the F6 list, and a "Healing remedies" field guide page.
- Save version 30 (new generated plants can shift generated entity ids). Tests: new `tests/smoke_remedies.gd`.

## Also in this build: the mullein torch (M5 leftovers, first draft)

- **Great mullein** is a new wild plant on open meadow, with its own sprites for each stage (generator `m5_mullein.py`). E takes its woolly leaves (tinder: 3 leaves make a tinder bundle); a stand gone to seed also gives a dried stalk.
- **Mullein torch:** the stalk dipped in fat or tallow, or in spruce pitch, burns 1.5 game hours with its own icon and held model, like the other torches.
- Save version 25 (new generated plants shift generated entity ids). Tests: new `tests/smoke_m5_mullein.gd`.

## Also in this build: M5 ground stone axes and adzes (M5 leftovers, first draft)

- **`GroundStone`:** a sandstone slab lies on the gravel bar at each ford. Carry it (9 kg), right-click it down (the low `sandstone_slab` shape), lay a knapped axe head or a roughed-out adze head on its top and hold the left mouse: peck the ridges with a hammerstone, grind the faces, grind the bit. Grinding recipes are worked only on the slab (the "sandstone" surface); a head laid on a slab picks its grinding recipe by itself.
- **Items:** `sandstone_slab`, `stone_adze_head` (knapped), `ground_axe_head`, `ground_adze_head`, `hafted_ground_axe` (durability 1100) and `hafted_stone_adze` (form `adze`), with icons and the slab's block face (generator `m5_ground_stone.py`), held models and a sandstone material.
- **Hewing:** posts, beams and rafters now take the `hew` tool action (skill still Hewing). Axes and hand axes hew as before; the adze hews 1.6 times as fast and can't fell. The "Leads to" line for an axe head now also names the ground axe head (smoke check updated).
- **Decided:** question 185, sandstone as slabs on the ford gravel bars. **Open:** questions 186 (grinding by game time) and 187 (more adze work). No save version change (new block type appended; generated slabs come last). Tests: new `tests/smoke_m5_ground_stone.gd`.

## Also in this build: M5 haulers, the travois and the plank sledge (M5 leftovers, first draft)

Block chose "both, one mechanic" (2026-12-17): a pole travois early and a plank sledge later, both dragged storage you hitch up.

- **`Haulers`:** set the hauler down, open it with E and press "Hitch up" in the storage panel (`request_hitch`, forwarded for co-op clients). It trails behind at its rope length, facing you, and wears the ground like a walker. Speed drops with the load and the ground under it (trail, open, tall grass, rough); "Unhitch", a long jump or deep water lets go. The target line shows the load and the ground.
- **Items:** `travois` (12 slots, 90 kg) and `plank_sledge` (24 slots, 220 kg), with recipes, icons (generator `m5_haulers.py`, preview `previews/m5_haulers_preview.png`), guide text and world models (poles and withy deck; runners, plank deck and cord traces), eased along like animals while dragged.
- **Open:** questions 150 (numbers, snow later) and 151 (logs and blocks lashed on). No save version change (new keys: the hauler entity's `hitched`, `yaw` and `moved_m`, the player's `hauling`). Tests: 27 new smoke checks in `tests/smoke_m5_haulers.gd`; 1909 passed, 0 failed; boot test passes.

## Also in this build: M5 pigments and painting (M5 leftovers, first draft)

Block chose painted marks on surfaces (2026-12-17).

- **Charcoal:** every piece of wood that burns leaves some charcoal in the ashes (`char_per_kg` in `data/fire.json`); E on the cold fire pit picks whole pieces out (`Paint.take_charcoal`).
- **Paint:** red ochre and charcoal grind in the mortar into powder; laid down and worked into animal fat or tallow, each makes 4 daubs of red ochre paint or charcoal paint (recipes `red_paint`, `black_paint`).
- **Painting:** right-click an uncovered face of a whole solid block with paint in hand to daub a mark (C picks: hand print, dots, lines, zigzag, deer, sun ring). Kept in the block's per-block data (`paint`), so it saves and reaches co-op clients with the chunk; it goes with the block. `PaintViews` draws marks near the camera from one tinted atlas.
- **Art:** 4 icons and the mark atlas (generator `m5_pigments.py`, preview `previews/m5_pigments_preview.png`). Guide page "Pigments and painting".
- **Open:** questions 155 (water paint) and 156 (more uses). No save version change. Tests: new smoke checks in `tests/smoke_m5_pigments.gd`.
