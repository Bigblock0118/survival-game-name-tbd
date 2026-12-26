# Where the old docs went (2026-12-18)

On 2026-12-18 (asked for by Block) `ROADMAP.md` and the "Current design" section of `CLAUDE.md` were split into small files, so parallel pull requests stop editing the same lines.
Nothing was reworded: every paragraph moved as it was, only rewrapped to one sentence per line.
This file maps each old heading or bullet to its new home.

## Bringing a branch started before the split up to date

A branch that edited `ROADMAP.md` or `CLAUDE.md` before the split will conflict with it once. To catch up:

1. Merge `main` into the branch (`git fetch origin main && git merge origin/main`).
2. For `ROADMAP.md` and `CLAUDE.md`, take `main`'s version (`git checkout --theirs ROADMAP.md CLAUDE.md` during the merge, since `main` is being merged in).
3. Look at what the branch had changed in them (`git diff $(git merge-base HEAD origin/main) HEAD -- ROADMAP.md CLAUDE.md`, or the branch's pull request diff), and make the same changes in the new files listed below: a status line or decision in its `docs/roadmap/` file, a question in its `docs/questions/` file (a new group of questions is a new file), a design change in its `docs/design/` file, a new authority helper in `docs/design/authority-helpers.md`.
4. Rule changes in other sections of `CLAUDE.md` ("Engine and code", "Workflow" and so on) stay in `CLAUDE.md`; make them there again.
5. Commit the merge, run the smoke test as usual, and push.

## `ROADMAP.md` sections

| Old heading | New file |
|---|---|
| Tool stages | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Stage 0: Improvised (from the start, quality up to 40) | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Stage 1: Basic worked (first day or two, quality up to 70) | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Stage 2: Refined (late Stone Age, quality up to 100) | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Stage 3: Early copper (M8) | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Stage 4: Improved copper and early bronze (Later ages: Bronze) | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Stage 5: Iron and beyond (Later ages: Iron) | [docs/roadmap/tool-stages.md](roadmap/tool-stages.md) |
| Cordage (decided by Block) | [docs/roadmap/cordage.md](roadmap/cordage.md) |
| Farming and husbandry (decided by Block) | [docs/roadmap/farming-and-husbandry.md](roadmap/farming-and-husbandry.md) |
| Hide work (decided by Block) | [docs/roadmap/hide-work.md](roadmap/hide-work.md) |
| Hunting, trapping, fishing and butchering (decided by Block) | [docs/roadmap/hunting-trapping-fishing-butchering.md](roadmap/hunting-trapping-fishing-butchering.md) |
| Tool heads, materials and hafting (decided by Block) | [docs/roadmap/tool-heads-materials-hafting.md](roadmap/tool-heads-materials-hafting.md) |
| Spoilage and preservation (decided by Block) | [docs/roadmap/spoilage-and-preservation.md](roadmap/spoilage-and-preservation.md) |
| Bowls and food storage (decided by Block) | [docs/roadmap/bowls-and-food-storage.md](roadmap/bowls-and-food-storage.md) |
| Storage and carrying containers (asked for by Block, 2026-12-16) | [docs/roadmap/storage-and-carrying.md](roadmap/storage-and-carrying.md) |
| Water carriers and liquids (asked for by Block, 2026-12-17) | [docs/roadmap/water-carriers-and-liquids.md](roadmap/water-carriers-and-liquids.md) |
| Maps (decided by Block, 2026-12-16) | [docs/roadmap/maps.md](roadmap/maps.md) |
| Food cleanliness (decided by Block, 2026-12-16) | [docs/roadmap/food-cleanliness.md](roadmap/food-cleanliness.md) |
| Built so far (first drafts) | [docs/roadmap/built-so-far.md](roadmap/built-so-far.md) |
| M4: Fire and foraging | [docs/roadmap/m4-fire-and-foraging.md](roadmap/m4-fire-and-foraging.md) |
| World generation, phase 1 (decided by Block, 2026-12-16) | [docs/roadmap/world-gen-phase-1.md](roadmap/world-gen-phase-1.md) |
| World generation, phase 2 (Block, questions 32, 34, 36, 52; started 2026-12-17) | [docs/roadmap/world-gen-phase-2.md](roadmap/world-gen-phase-2.md) |
| Seasons and weather, built (first draft, `claude/project-thread-obp08i`; Block, question 52) | [docs/roadmap/seasons-and-weather.md](roadmap/seasons-and-weather.md) |
| Wind and better weather effects (asked for by Block, 2026-12-18) | [docs/roadmap/wind-and-weather-effects.md](roadmap/wind-and-weather-effects.md) |
| World lighting (asked for by Block, 2026-12-17) | [docs/roadmap/world-lighting.md](roadmap/world-lighting.md) |
| HUD and equipment screen (asked for by Block, 2026-12-16) | [docs/roadmap/hud-and-equipment.md](roadmap/hud-and-equipment.md) |
| M4.1: Fish and small game (decided by Block) | [docs/roadmap/m4-1-fish-and-small-game.md](roadmap/m4-1-fish-and-small-game.md) |
| M5: Building (decided by Block) | [docs/roadmap/m5-building.md](roadmap/m5-building.md) |
| Readable early progression (asked for by Block, 2026-12-17, from the M6 playtest) | [docs/roadmap/m6-readable-progression.md](roadmap/m6-readable-progression.md) |
| Immersive progression aids (decided by Block, 2026-12-17) | [docs/roadmap/m6-progression-aids.md](roadmap/m6-progression-aids.md) |
| Playtest fixes, first batch (Block's M6 playtest notes, 2026-12-17; branch `claude/project-thread-p86vz0`) | [docs/roadmap/m6-playtest-fixes.md](roadmap/m6-playtest-fixes.md) |
| Field guide update (asked for by Block, playtest notes 2026-12-17, item 3) | [docs/roadmap/m6-field-guide.md](roadmap/m6-field-guide.md) |
| UI look: leather HUD, parchment guide (decided by Block, 2026-12-17) | [docs/roadmap/m6-ui-look.md](roadmap/m6-ui-look.md) |
| Co-op for the playtest (asked for by Block, 2026-12-16) | [docs/roadmap/m6-coop-playtest.md](roadmap/m6-coop-playtest.md) |
| Quarter-block terrain (Block's playtest notes 2026-12-17, priority 6; branch `claude/project-thread-q81tpm`) | [docs/roadmap/m6-quarter-block-terrain.md](roadmap/m6-quarter-block-terrain.md) |
| Options menu and ambient sound (asked for by Block, playtest notes 2026-12-17, item 5) | [docs/roadmap/m6-options-and-sound.md](roadmap/m6-options-and-sound.md) |
| M6: Stone Age playtest and tuning | [docs/roadmap/m6-stone-age-playtest.md](roadmap/m6-stone-age-playtest.md) |
| M8: Copper bridge | [docs/roadmap/m8-copper-bridge.md](roadmap/m8-copper-bridge.md) |
| Later ages | [docs/roadmap/later-ages.md](roadmap/later-ages.md) |
| Co-op (moved to the end of the plan; decided by Block) | [docs/roadmap/coop-full.md](roadmap/coop-full.md) |
| Stone Age slice features not yet placed in a milestone | [docs/roadmap/unplaced-stone-age-features.md](roadmap/unplaced-stone-age-features.md) |
| Deferred features (wanted, no milestone yet) | [docs/roadmap/deferred-features.md](roadmap/deferred-features.md) |
| Blocks and materials | [docs/roadmap/blocks-and-materials.md](roadmap/blocks-and-materials.md) |
| Art and textures | [docs/roadmap/art-and-textures.md](roadmap/art-and-textures.md) |
| Code structure | [docs/roadmap/code-structure.md](roadmap/code-structure.md) |
| Follow-ups from M2 | [docs/roadmap/follow-ups.md](roadmap/follow-ups.md) |
| Follow-ups from M3.1 | [docs/roadmap/follow-ups.md](roadmap/follow-ups.md) |
| Follow-ups from M3 | [docs/roadmap/follow-ups.md](roadmap/follow-ups.md) |
| Status (the long status text of each row) | the "Status" heading at the top of each milestone's file |

## Open questions

| Old group | New file |
|---|---|
| Open questions 1-15 | [docs/questions/q001-general.md](questions/q001-general.md) |
| Raised by M3.1 (crafting depth) | [docs/questions/q016-m3-1.md](questions/q016-m3-1.md) |
| Raised by the texture work | [docs/questions/q018-texture-work.md](questions/q018-texture-work.md) |
| Raised by tall grass (asked for by Block; the first draft uses the provisional answer in brackets) | [docs/questions/q021-tall-grass.md](questions/q021-tall-grass.md) |
| Raised by the hunting and tool research (numbered 25 to 31 after the tall grass questions; see "Hunting, trapping, fishing and butchering" and "Tool heads, materials and hafting" under "Tool stages"; suggestions, not decisions) | [docs/questions/q025-hunting-and-tool-research.md](questions/q025-hunting-and-tool-research.md) |
| Raised by the HUD and equipment screen (asked for by Block; suggestions, not decisions) | [docs/questions/q040-hud-and-equipment-screen.md](questions/q040-hud-and-equipment-screen.md) |
| Raised by storage containers (see "Storage and carrying containers"; suggestions, not decisions) | [docs/questions/q044-storage-containers.md](questions/q044-storage-containers.md) |
| Raised by plant growth stages (asked for by Block; the first draft uses the provisional answer in brackets; numbered 66 and 67 because 47 was taken twice and 58 to 65 are in use on other branches) | [docs/questions/q066-plant-growth-stages.md](questions/q066-plant-growth-stages.md) |
| Raised by trails from packed ground (asked for by Block; the first draft uses the provisional answer in brackets) | [docs/questions/q075-trails-from-packed-ground.md](questions/q075-trails-from-packed-ground.md) |
| Raised by Block's features document (2026-12-16; the designs are decided, these details are not) | [docs/questions/q049-block-features-document.md](questions/q049-block-features-document.md) |
| Raised by M5 walls and openings (the first draft uses the provisional answer in brackets) | [docs/questions/q081-m5-walls-and-openings.md](questions/q081-m5-walls-and-openings.md) |
| Raised by M5 rooms and shelter classes (the first draft uses the provisional answer in brackets) | [docs/questions/q089-m5-rooms-and-shelter-classes.md](questions/q089-m5-rooms-and-shelter-classes.md) |
| Raised by the tree shape rework | [docs/questions/q091-tree-shape-rework.md](questions/q091-tree-shape-rework.md) |
| Raised by M5 beams and rafters | [docs/questions/q095-m5-beams-and-rafters.md](questions/q095-m5-beams-and-rafters.md) |
| Raised by M5 roofs | [docs/questions/q105-m5-roofs.md](questions/q105-m5-roofs.md) |
| Raised by the M6 progression hints | [docs/questions/q135-m6-progression-hints.md](questions/q135-m6-progression-hints.md) |
| Raised by the immersive progression aids | [docs/questions/q141-immersive-progression-aids.md](questions/q141-immersive-progression-aids.md) |
| Raised by quarter-block terrain | [docs/questions/q190-quarter-block-terrain.md](questions/q190-quarter-block-terrain.md) |
| Raised by M5 cellars and smokehouses | [docs/questions/q107-m5-cellars-and-smokehouses.md](questions/q107-m5-cellars-and-smokehouses.md) |
| Raised by building Block's 2026-12-18 liquids, sap, paint and weir answers (branch `claude/project-thread-izmrp6`) | [docs/questions/q450-building-block-2026-12-18-liquids.md](questions/q450-building-block-2026-12-18-liquids.md) |
| Raised by the M5 wattle fish weir | [docs/questions/q125-m5-wattle-fish-weir.md](questions/q125-m5-wattle-fish-weir.md) |
| Raised by M5 Stone Age farming | [docs/questions/q127-m5-stone-age-farming.md](questions/q127-m5-stone-age-farming.md) |
| Raised by action animations | [docs/questions/q175-action-animations.md](questions/q175-action-animations.md) |
| Raised by Block's motion pack v03 | [docs/questions/q470-block-motion-pack-v03.md](questions/q470-block-motion-pack-v03.md) |
| Raised by M5 husbandry | [docs/questions/q137-m5-husbandry.md](questions/q137-m5-husbandry.md) |
| Raised by M5 ground stone axes and adzes | [docs/questions/q185-m5-ground-stone-axes-and-adzes.md](questions/q185-m5-ground-stone-axes-and-adzes.md) |
| Raised by pottery and pit firing | [docs/questions/q240-pottery-and-pit-firing.md](questions/q240-pottery-and-pit-firing.md) |
| Raised by copper working (panning and charcoal, 2026-12-18) | [docs/questions/q280-copper-working.md](questions/q280-copper-working.md) |
| Raised by the pottery, charcoal and stone answers (2026-12-18; all answered by Block the same day) | [docs/questions/q440-pottery.md](questions/q440-pottery.md) |
| Raised by water carriers and liquids | [docs/questions/q250-water-carriers-and-liquids.md](questions/q250-water-carriers-and-liquids.md) |
| Raised by M5 roof corners and hips | [docs/questions/q210-m5-roof-corners-and-hips.md](questions/q210-m5-roof-corners-and-hips.md) |
| Raised by M5 haulers | [docs/questions/q150-m5-haulers.md](questions/q150-m5-haulers.md) |
| Raised by building the roof, ground and woodwork answers (branch `claude/project-thread-98aih8`; Claude's first-draft choices, open until someone agrees) | [docs/questions/q400-building-the-roof.md](questions/q400-building-the-roof.md) |
| Raised by M5 pigments and painting | [docs/questions/q155-m5-pigments-and-painting.md](questions/q155-m5-pigments-and-painting.md) |
| Raised by seasons and weather (`claude/project-thread-obp08i`) | [docs/questions/q200-seasons-and-weather.md](questions/q200-seasons-and-weather.md) |
| Raised by wind and better weather effects (`claude/project-thread-obp08i`, 2026-12-18) | [docs/questions/q350-wind-and-better-weather-effects.md](questions/q350-wind-and-better-weather-effects.md) |
| Raised by the farming art pack | [docs/questions/q140-farming-art-pack.md](questions/q140-farming-art-pack.md) |
| Raised by the tree and tool art packs | [docs/questions/q142-tree-and-tool-art-packs.md](questions/q142-tree-and-tool-art-packs.md) |
| Raised by the world lighting | [docs/questions/q152-world-lighting.md](questions/q152-world-lighting.md) |
| Raised by world generation phase 2, step 3 (the endless map) | [docs/questions/q160-world-generation-phase-2.md](questions/q160-world-generation-phase-2.md) |
| Raised by birch sap tapping | [docs/questions/q261-birch-sap-tapping.md](questions/q261-birch-sap-tapping.md) |
| Raised by the early healing remedies | [docs/questions/q270-early-healing-remedies.md](questions/q270-early-healing-remedies.md) |
| Raised by the animal AI pass (M4.1) | [docs/questions/q216-animal-ai-pass.md](questions/q216-animal-ai-pass.md) |
| Raised by the Vintage Story and TerraFirmaCraft comparison (2026-12-18) | [docs/questions/q330-vintage-story-and-terrafirmacraft-comparison.md](questions/q330-vintage-story-and-terrafirmacraft-comparison.md) |
| Raised by the frame hitches pass (2026-12-18) | [docs/questions/q540-frame-hitches-pass.md](questions/q540-frame-hitches-pass.md) |
| Raised by patchier tall grass (2026-12-18) | [docs/questions/q460-patchier-tall-grass.md](questions/q460-patchier-tall-grass.md) |
| Raised by the winter, snow, ice and rain gear build (2026-12-18) | [docs/questions/q410-winter.md](questions/q410-winter.md) |
| Raised by the fire spread build (2026-12-18) | [docs/questions/q520-fire-spread-build.md](questions/q520-fire-spread-build.md) |
| Raised by lightning strikes (2026-12-18) | [docs/questions/q550-lightning-strikes.md](questions/q550-lightning-strikes.md) |
| Raised by co-op emotes (2026-12-18), open | [docs/questions/q560-co-op-emotes.md](questions/q560-co-op-emotes.md) |
| Raised by the code health review (2026-12-18) | [docs/questions/q530-code-health-review.md](questions/q530-code-health-review.md) |
| Raised by the clothes rack and tool rack (2026-12-18), all answered by Block (2026-12-18) | [docs/questions/q490-clothes-rack-and-tool-rack.md](questions/q490-clothes-rack-and-tool-rack.md) |
| Raised by Block's item sheets 15 and 16 (2026-12-18) | [docs/questions/q500-block-item-sheets-15-and-16.md](questions/q500-block-item-sheets-15-and-16.md) |

## `CLAUDE.md` "Current design" bullets

Some long bullets held several systems; they were cut at the start of a sentence into the files listed after them.

| Old bullet began | New file |
|---|---|
| Quarter-block terrain | [docs/design/quarter-block-terrain.md](design/quarter-block-terrain.md) |
| Blocks are 16-bit | [docs/design/block-states.md](design/block-states.md) |
| Shapes (M5 step 2 | [docs/design/shapes.md](design/shapes.md) |
| Trees: oak | [docs/design/trees-and-felling.md](design/trees-and-felling.md) |
| Tree shapes | [docs/design/trees-and-felling.md](design/trees-and-felling.md) |
| Felling leaves a log | [docs/design/trees-and-felling.md](design/trees-and-felling.md) |
| Inventory: | [docs/design/inventory.md](design/inventory.md) |
| Crafting (M2 | [docs/design/crafting.md](design/crafting.md) |
| HUD (pass asked | [docs/design/hud-and-equipment.md](design/hud-and-equipment.md) |
| Progression hints | [docs/design/progression-hints.md](design/progression-hints.md) |
| Inspect thoughts | [docs/design/progression-aids.md](design/progression-aids.md) |
| Abandoned camps | [docs/design/progression-aids.md](design/progression-aids.md) |
| Journal (Block | [docs/design/progression-aids.md](design/progression-aids.md) |
| Teaching in co-op | [docs/design/progression-aids.md](design/progression-aids.md) |
| Rock carvings | [docs/design/progression-aids.md](design/progression-aids.md) |
| World clues | [docs/design/progression-aids.md](design/progression-aids.md) |
| Seasons and weather | [docs/design/seasons-and-weather.md](design/seasons-and-weather.md) |
| Survival (M3) | [docs/design/survival.md](design/survival.md) |
| Fire (M4 | [docs/design/fire.md](design/fire.md) |
| Water containers (M4) | [docs/design/water-and-liquids.md](design/water-and-liquids.md) |
| Spoilage and health | [docs/design/spoilage-and-health.md](design/spoilage-and-health.md) |
| Healing remedies | [docs/design/remedies.md](design/remedies.md) |
| Wild foods | [docs/design/wild-foods-and-bees.md](design/wild-foods-and-bees.md) |
| Animals (M4.1 | [docs/design/animals-hunting-traps.md](design/animals-hunting-traps.md) |
| Plant growth and spread | [docs/design/plants-and-trails.md](design/plants-and-trails.md) |
| Hide work and clothing | [docs/design/hide-work-and-clothing.md](design/hide-work-and-clothing.md) |
| Tall grass | [docs/design/tall-grass.md](design/tall-grass.md) |
| World (world generation | [docs/design/world.md](design/world.md) |
| Storage (asked | [docs/design/storage.md](design/storage.md) |
| Maps (asked | [docs/design/maps.md](design/maps.md) |
| Co-op for the M6 | [docs/design/coop.md](design/coop.md) |
| Textures: | [docs/design/textures-and-models.md](design/textures-and-models.md) |
| Action animations | [docs/design/action-animations.md](design/action-animations.md) |
| Options and ambient sound | [docs/design/options-and-sound.md](design/options-and-sound.md) |
| World lighting | [docs/design/world-lighting.md](design/world-lighting.md) |
| Pottery (asked | [docs/design/pottery.md](design/pottery.md) |
| Copper working | [docs/design/copper-working.md](design/copper-working.md) |
| Birch sap and syrup | [docs/design/sap-and-syrup.md](design/sap-and-syrup.md) |
| Drying and retting | [docs/design/drying-and-curing.md](design/drying-and-curing.md) |
| (part of a bullet) Walls and openings (M5 PR 1… | [docs/design/walls-and-openings.md](design/walls-and-openings.md) |
| (part of a bullet) Beams and rafters (M5 PR 3… | [docs/design/beams-and-roofs.md](design/beams-and-roofs.md) |
| (part of a bullet) The HUD shows the structure class… | [docs/design/shelters-cellars-smokehouses.md](design/shelters-cellars-smokehouses.md) |
| (part of a bullet) Lighting (M5 PR 6… | [docs/design/lights.md](design/lights.md) |
| (part of a bullet) Wind and better weather effects (asked… | [docs/design/wind-and-weather-effects.md](design/wind-and-weather-effects.md) |
| (part of a bullet) Lying snow and ice (Block… | [docs/design/snow-and-ice.md](design/snow-and-ice.md) |
| (part of a bullet) Husbandry (M5 leftovers… | [docs/design/husbandry.md](design/husbandry.md) |
| (part of a bullet) Ground stone axes and adzes… | [docs/design/ground-stone.md](design/ground-stone.md) |
| (part of a bullet) Pigments and painting (M5… | [docs/design/paint.md](design/paint.md) |
| (part of a bullet) Chunk streaming (phase 2… | [docs/design/chunk-streaming.md](design/chunk-streaming.md) |
| (part of a bullet) Moving water (first draft)… | [docs/design/water-in-the-world.md](design/water-in-the-world.md) |
| (part of a bullet) Water power (asked… | [docs/design/water-power-and-dams.md](design/water-power-and-dams.md) |
| (part of a bullet) World details (first draft)… | [docs/design/world-details.md](design/world-details.md) |
| (part of a bullet) Regions are built on demand… | [docs/design/regions-on-demand.md](design/regions-on-demand.md) |
| (part of a bullet) Rock (world generation… | [docs/design/rock-and-soil.md](design/rock-and-soil.md) |
| (part of a bullet) Farming (M5 leftovers… | [docs/design/farming.md](design/farming.md) |
| (part of a bullet) Planks are split from raw timber… | [docs/design/planks-stakes-weirs.md](design/planks-stakes-weirs.md) |
| (part of a bullet) Haulers (M5 leftovers… | [docs/design/haulers.md](design/haulers.md) |
| The list of authority helpers under "Leave alone" | [docs/design/authority-helpers.md](design/authority-helpers.md) |

The short rules (cells, digging, quality, tool wear, starting with nothing, saving) stay in `CLAUDE.md`.

## Rules moved out of `CLAUDE.md` into `.claude/rules/` (2026-12-24)

On 2026-12-24 (decided by Block) the long detail of some rules moved word for word into rule files that Claude Code loads only when a session works on matching files.
Each bullet keeps its first line in `CLAUDE.md` with a link, and the "Current design" list was not touched.

| Was in `CLAUDE.md` | Now in |
| --- | --- |
| "Engine and code": Worker threads; Keep every frame short; the debugger and worker threads | [.claude/rules/frame-time.md](../.claude/rules/frame-time.md) |
| "Engine and code": UI look; Share materials; Keep draw calls down; Mind video memory | [.claude/rules/rendering.md](../.claude/rules/rendering.md) |
| "Workflow", under "The smoke test is the gate": CI cancels outdated runs; Some jobs run on Block's PC; the walk job and its Low run; the lint | [.claude/rules/ci.md](../.claude/rules/ci.md) |

A branch that edited one of those bullets before the move conflicts once: take `main`'s `CLAUDE.md` for that bullet and make the same change in the rule file.
