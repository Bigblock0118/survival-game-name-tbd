# Feature expansion direction and proposed priorities

Direction set by Block, 2026-12-22, following the Vintage Story feature comparison.

## Agreed design direction

- **Main focus:** a balanced combination of survival, crafting, building and exploration; no single pillar should overwhelm the others.
- **World simulation:** lightweight and believable. Simulate meaningful regional changes and player consequences without ticking every organism or physical process continuously.
- **Progression:** realism balanced with enjoyable gameplay. Preserve process- and technology-based progression; do not add generic XP levels as a substitute.
- **Core design test:** prefer features that connect at least two existing gameplay systems and create useful player choices. Avoid extra meters, busywork and isolated recipe inflation.
- **Player readability:** continue the existing rule that hidden values which affect outcomes must be inspectable.

This direction is approved. The feature ideas below are proposals for future consideration, not decisions about exact mechanics, numbers, milestone placement or implementation.

## Priority 0 — Finish and integrate the current game

Do this before starting broad new systems.

- Finish and playtest the active Stone Age, building, copper and co-op work already in the roadmap and open pull requests.
- Keep the existing systems integrated: gathering, hunting, fishing, fire, food, crafting, farming, husbandry, storage, shelter, mining and metallurgy.
- Validate the complete player loop from finding a resource through processing, crafting, using, maintaining and storing the result.
- Keep saves, authority ownership, multiplayer readiness, smoke tests and Low/High performance targets intact.
- Do not treat this as a new milestone or duplicate existing work; it is a release-quality and integration priority.

## Priority 1 — High-value extensions to existing systems

### Material use, byproducts and provenance

Build on the existing material-condition-quality and processing frameworks.

- Give processing chains useful secondary outputs where they naturally exist: bones, fat, sinew and hides from butchering; bark, chips and sawdust from woodworking; chaff and bran from grain processing; slag and tailings from ore processing.
- Reuse byproducts in existing or planned systems (compost, fuel, binding, tools, construction and further processing) rather than creating inventory clutter with no purpose.
- Consider an inspectable production history for important crafted goods, showing source materials and major processing stages. Keep this optional detail out of the normal inventory view unless useful.
- Preserve the current quality inheritance rules; provenance must explain quality, not replace or complicate it.

### Agriculture depth

Extend the existing farming-and-husbandry plan; do not create a second farming system.

- Implement the already-decided crop rotation and fallow choices.
- Consider weeds as a manageable consequence of neglected plots, with clear inspection and practical removal.
- Improve crop variety and seed selection only where they create meaningful regional or seasonal choices.
- Keep soil traits readable and the existing moisture, fertility, compost and manure model understandable.
- Irrigation remains in its already-planned later technology stage; do not move it forward without a decision.

### Food production, preservation and storage

Extend the existing spoilage-and-preservation, farming-and-husbandry, and M5 cellar/smokehouse plans.

- Connect threshing, winnowing, milling, flour, dough and baking into a coherent grain-to-food chain.
- Continue planned dairy and cheese work and the existing smoking, drying, boiling and spoilage systems.
- Make storage conditions matter through a small number of understandable container or room properties (coolness, dryness, exposure and cleanliness), not per-item environmental simulation.
- Add further preservation methods only when their ingredients, vessels and outputs connect to existing systems; soaking vessels are already suggested under later ages.
- Avoid duplicating cellars, smokehouses, food cleanliness or preservation features already in the roadmap.

### Exploration and knowledge

Extend the existing M6 progression aids and world-generation plans.

- Add abandoned work sites, old mines, kilns, quarries or workshops that reveal how a process was performed.
- Let selected discoveries teach or hint at practical techniques, recipes or material uses through inspection and the journal.
- Use authored or seeded site templates and lightweight placement rather than expensive persistent simulation.
- Make discoveries useful throughout progression, not only as loot containers.

## Priority 2 — Major gameplay expansions

### Regional ecology and renewable resources

- Consider regional population pressure for hunted game and fish, with local depletion and gradual recovery or migration.
- Consider tree and plant regeneration, grazing pressure and habitat changes as regional state.
- Make player actions produce visible, understandable consequences; avoid simulating individual distant animals continuously.
- Use periodic or event-driven regional updates and coarse population/resource bands where possible.
- Check existing trail, wildlife, tree-regrowth and beaver-dam plans before adding overlapping mechanics.

### Woodworking and construction craft

- Expand timber conversion and joinery: boards, beams, pegs, mortise-and-tenon joints, fitted parts, furniture, barrels and casks.
- Give wood species and condition practical trade-offs using existing material traits.
- Support building, storage, transport and machinery with the same components.
- Treat this as an extension of the existing building, material and mechanical-power plans, not a parallel construction framework.

### Transport and logistics

- Develop practical hauling from the existing carrying, storage and hauler work: hand carts, wheelbarrows, pack animals, wagons and sledges where they fit the technology stages.
- Let terrain and roads affect travel and load handling in a readable, low-cost way.
- Keep watercraft progression aligned with the existing dugout canoe decision and world-generation water bodies.
- Avoid building a complex vehicle physics simulation unless gameplay proves it necessary.

### Environmental engineering

- Extend existing water, dam, weir and water-power work with useful drainage, irrigation, wells, channels, reservoirs and bridges.
- Make engineering depend on terrain and water flow where those systems already support it.
- Prefer simple, stable rules and player-readable outcomes over full fluid simulation.
- Keep large-scale irrigation in its already-decided later progression.

### Animal husbandry depth

- Build on the existing goats, sheep, dairy, wool, pens, feed and manure plans.
- Consider selective breeding for a small number of visible, inherited traits only after the basic husbandry loop is enjoyable.
- Add further species or working animals when they support transport, farming or material production.
- Avoid an RPG stat sheet for livestock; traits should have practical, understandable effects.

## Priority 3 — Long-term world and industry expansions

### Mechanical power and manufacturing

- Continue the already-planned mills, shafts, gears, belts, clutches, stamp mill, threshing drum, rope walk, sawmill, bellows and trip hammer work.
- Later machinery should reuse the existing power network and processing framework.
- Add complexity through useful production choices, not a separate automation system.
- Do not create a new milestone duplicating mills, mechanical-power or later-ages plans.

### Settlements, NPCs and trade

- Consider small NPC communities, traders and specialized producers only after solo survival, crafting, logistics and industry are stable.
- Superseded for settlements by Block's later answers (2026-12-22): planning started now (question 2216), and building starts after the M8 copper bridge (question 2268); see `docs/roadmap/settlements-and-trade.md`.
- Potential gameplay includes settlement needs, exchange, professions, production and trade routes.
- Keep NPC simulation lightweight and focused on useful services and world context, not full autonomous city simulation.
- Full co-op remains in its existing late-plan position; do not move it as part of this proposal.

## Small immersion improvements — opportunistic, not standalone priorities

- Footprints and tracks in mud, sand and snow, extending existing tracking work.
- Falls, sprains and other physical injuries, following the existing health and healing direction.
- More useful clothing layers and weather protection, extending the existing clothing and equipment plans.
- Better lighting, furniture and workshop details when they improve building use.
- Sound and environmental feedback that communicates state without adding extra UI meters.

## Dependencies and suggested order

1. Stabilize and integrate the active milestones and open pull requests.
2. Finish the core resource-to-processing-to-use loops, including byproducts where they have immediate uses.
3. Complete the already-planned food, farming, husbandry and storage work; then add crop rotation and weeds as focused extensions.
4. Add exploration sites that teach useful techniques and point players toward resources.
5. Add regional resource and wildlife changes once the existing wildlife and world-generation systems are stable.
6. Expand woodworking and transport to support larger homesteads and industry.
7. Extend environmental engineering and animal husbandry where they support those loops.
8. Continue the existing mechanical-power and later-age progression.
9. Consider NPC settlements and trade last (superseded: Block put the first step after the M8 copper bridge, question 2268).

The order is a planning recommendation, not a fixed milestone schedule. Exact mechanics, scope, numbers and milestone placement remain open until Block or Kyle decides them.

## Technical guardrails

- Use existing GameAuthority request gateways and focused system helpers; preserve stable IDs and save authority.
- Keep simulation deterministic where it affects saves or multiplayer.
- Prefer regional/event-driven updates and catch-up on return over constant distant ticking.
- Respect the Low hardware target and the existing walk/frame-time CI checks.
- Make player-visible causes and important hidden values inspectable.
- Reuse existing JSON data definitions and processing conventions; validate duplicate keys and IDs.
- Keep every feature co-op ready, even though full co-op remains late in the roadmap.
- Add focused smoke tests and update save compatibility when persistent state changes.
