# Roadmap

This file holds the full plan: the vision, every milestone (done and planned), the features waiting for a milestone, and the decisions still open. `REPORT.md` covers only the current milestone. Rules already decided live in `CLAUDE.md`.

When a milestone ends or a decision is made, update this file in the same branch. `CLAUDE.md` tells every Claude Code session to plan from this file, to ask about the open questions instead of answering them, and to change the plan only in a reviewed pull request.

## Vision

A hardcore, realism-focused survival crafting game. You start with nothing in an early-spring wilderness and work your way from the Stone Age through copper, bronze and iron to early industry. It draws on Vintage Story, TerraFirmaCraft and Create.

Pillars:

- **A world you can take apart.** 1 m voxel blocks split into 2×2×2 cells of 0.5 m. Digging takes two steps: loosen or break the ground, then scoop it up. Loose material slumps. Trees are felled by technique.
- **Materials matter.** Every item has a material, a condition (green or seasoned, fresh or retted, sound or flawed) and a quality. Quality flows from the parts into what you make, and better tools work faster and last longer.
- **Survival is physical.** Cold, hunger, thirst and fatigue push you to build fire and shelter, and to plan ahead.
- **Progress through technology, not levels.** Each age unlocks through processes: firing, smelting, alloying, airflow and, later, mechanical power.
- **Solo first, co-op ready.** Every change goes through one authority, so co-op can be added without a rewrite.

Platform: Godot 4.8 stable, pure GDScript. Minimum spec: an RTX 2060 with 16 GB RAM.

## Status

| Milestone | What | Status |
|---|---|---|
| M0 – M0.2.1 | Voxel technical spike | ✅ Done |
| M1 – M1.2 | Data foundation, inventory, durability, HUD | ✅ Done |
| M2 | Gathering, crafting framework, tool stages, curing | ✅ Done (current) |
| M3 | Survival meters | Next (proposed) |
| M4 | Fire | Planned |
| M5 | Shelter | Planned |
| M6 | Stone Age playtest and tuning | Planned |
| M7 | Co-op | Planned (position not confirmed) |
| M8 | Copper bridge | Planned |
| Later | Bronze, iron, kinetics, industry | Not started |

Milestones M3 to M8 are a proposal: their order and grouping can still change.

## Done

- **M0, technical spike.** A custom sparse voxel world in GDScript (no voxel module): 256×64×256 blocks in 16³ chunks, threaded meshing, harvesting, trees as entities, saves and a benchmark. The go/no-go result was go.
- **M0.1, first playtest fixes.** 0.5 m cells (2×2×2 per block), per-cell hit damage with faster tool timings, placeholder swing, particles and sounds, technique tree felling (notch, then back cut), and a 1 m jump.
- **M0.2, two-step digging.** Loosen or break, then collect by hand or spade. Loose material slumps at about 45°. Digging cell by cell takes 1.05–1.13× as long as cutting the whole block. The worker threads no longer contend (static functions and packed arrays only).
- **M0.2.1, debugger finding.** The attached Godot debugger runs worker threads one at a time, so `run_without_debugger.bat` was added for real numbers.
- **M1, data foundation.** Materials, traits, conditions and roles in JSON. The quality rule: a weighted mean capped at the weakest part + 20, modifiers clamped to 0.6–1.1, stage ceilings 40 / 70 / 100, tiers Poor to Fine. Item definitions, a slot inventory, the inventory panel (I) and the debug spawn panel (F6).
- **M1.1, carrying.** Weight no longer caps what you carry; it only slows you. Container size is the main limit.
- **M1.2, hotbar and HUD.** A 6-slot hotbar plus a container worn on the back. Blocks stack to 16 and cells to 64. Tools wear with use, and durability scales with quality. A new, clearer HUD. `CLAUDE.md` and the smoke-test CI gate were added.
- **M2, gathering and crafting.** A new game starts empty-handed (the test kit is on F6).
  - Gathering: sticks under trees, hammerstones by streams, chert nodules on outcrops, nettle patches, birch bark, crown sticks from felled trees, and billets cut from logs.
  - Crafting: lay stock on a stone, wood or ground surface and pick a recipe. Pattern recipes are knapped or carved cell by cell to an outline, with mistakes and fracture risk. Assembly jobs are timed steps.
  - Recipes: digging sticks (3 stages), sharp flakes, a hand axe, an axe head, a haft, a wooden spade, cordage, a hafted stone axe and a bark basket.
  - Curing in game time: green wood seasons in 48 hours, and fibre rets in 24 hours lying on the ground.
- **M2.1, first playtest fixes.** E on a workpiece opens the craft panel again, laying stock down says what to do next, the inventory moved to Tab, and F6 opens a debug menu (items, test kit, time skips, fly, back to spawn, saves, graphics, benchmark).
- **M2.2, clearer HUD and a field guide.** The crosshair box lists each possible action with its key, including greyed-out ones that say what's missing. The held item shows how to use it. **G** opens a field guide: written chapters on getting started, crafting mechanics, working the land and survival, plus a page per recipe and per item, generated from the game data. Survival systems not built yet (climate, temperature, food, water, death, fatigue, fire, shelter) already have pages marked as planned.

## Planned

### M3: Survival meters

- **Ambient temperature** for early spring: about 12 °C by day and 1–2 °C at night.
- **Body temperature** with staged hypothermia effects.
- **Hydration.**
- **Nutrition based on food quality:** calories plus 3–4 nutrient groups. Cooking changes what food gives you.
- **Fatigue:** time awake lowers crafting quality. Sleep runs time at ×10 once every player is in bed.
- Open: whether wetness is part of this milestone.

### M4: Fire

- Ignition with a fire drill or bow drill. Tinder dryness matters.
- Fire stages: tinder → kindling → fuel.
- A fuel table by wood species and condition.
- Heat and light radius, which feeds body temperature.
- Basic cooking.
- Open: how rain affects fire. Fire spread is deferred.

### M5: Shelter

- Components with voxel fill: pole, log, bark slab, bough or thatch bundle, sod block, and leaf-litter bedding.
- A flood-fill check of enclosure, roof coverage, openings and insulation.
- Shelter classes: none / windbreak / lean-to / partial / enclosed. Each gives a temperature buffer.
- A support rule with maximum spans.

### M6: Stone Age playtest and tuning

- Success criteria: by night 3 a player can have a hafted tool, a fire that keeps going and an enclosed shelter. Night 1 is dangerous but fair.
- A friction budget: find the steps that are tedious rather than interesting, and cut or speed them up.

### M7: Co-op

Suggested to come before the copper bridge; not yet confirmed.

- 2–8 players. A listen server first, then a dedicated headless server.
- Chunk sync. Every edit goes through the authority, which is already in place.
- Autosave every 5 minutes.
- Any player can continue any workpiece.

### M8: Copper bridge

- Pottery and pit firing.
- Hide processing.
- A charcoal pit.
- Fireclay (clay plus grog).
- Bellows, which work in bursts. Lower quality means more frequent bursts are needed.
- Geological prospecting from surface signs. Panning, a sluice and a sieve.
- Smelting: a pit or bowl furnace, a crucible, then a simple furnace.
- First copper tools: edges on wooden hafts, full-block tools, tongs and hammers.

### Later ages

- **Bronze:** alloying.
- **Iron:** a bloomery, where the airflow has to be balanced.
- **Wooden blowers:** hand-cranked, then belt-driven.
- **Kinetics and automation** in the spirit of Create.
- **Industry** (19th–20th century).

## Stone Age slice features not yet placed in a milestone

- Foraging, with an early-spring food list: cattail roots, nettles, ramps, dandelion, fish, small game and leached acorns.
- Fishing.
- One small game animal.
- A wolf as pressure at night.
- Death and respawn.
- A fire-hardened spear.
- A hafted knife.
- A drying rack.
- Bedding.

## Deferred features (wanted, no milestone yet)

- **Maps:** physical maps, carved or painted, whose precision depends on the tool.
- **Agriculture:** soil, fertilizer and crop hydration.
- **Animal husbandry.**
- **Food preparation and cleanliness.**
- **Storage and preservation:** cellars and smoking.
- **Clothing.**
- **Full seasons and latitude-based climates.** These need a larger world with chunk streaming.
- **Weather.**

## Follow-ups from M2

- Move crafting from pattern-based to action-based once the core systems are fleshed out, as decided for M2.
- Nettle patches should regrow.
- Breaking chert in the ground may yield knappable nodules (see the open questions).
- A workpiece resting on a log stays where it is if the log is cut up underneath it.
- Knapping and carving have no animation yet.
- When a planned system is built, fill in its field guide page in `data/guide.json`: remove its `status`, and describe how it really works.

## Open questions

1. **Curing times:** 1 game day to ret and 2 to season. Right for playtesting, or shorter for now?
2. **Mistake tolerance:** each mistake costs ×0.92, and 2–3 are allowed per recipe. Too forgiving or too harsh?
3. **Bark drying:** should birch bark dry anywhere, like wood, rather than only on the ground?
4. **Chert from the ground:** should breaking chert cells with a hammerstone yield nodules?
5. **Weight display:** kg, or a load bar only?
6. **Placing from the basket:** should right-click fall back to the basket when the hotbar has none of the item?
7. **Broken tools:** should they leave parts behind (a haft to reuse, a head to re-haft)?
8. **Co-op position:** before the copper bridge (M7) or after?
9. **Field guide unlocks:** show every page from the start (as now), or unlock pages as things are found or made?
