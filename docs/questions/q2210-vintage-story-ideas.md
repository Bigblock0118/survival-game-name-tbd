# Questions 2210 to 2218

Raised by checking an outside comparison with Vintage Story against the plan (shared by Block, 2026-12-22; report `docs/report/2026-12-22-vintage-story-ideas-check.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2210. **Game and fish that thin out where they are hunted?** `Animals` keeps each species at a set number near every player, so a valley hunted every day stays as full as one never visited, and a weir can be emptied every hour without the stream running low.
      Realism and Vintage Story's Primitive Survival mod both say a place gives less the more it is taken from, then recovers.
      Options: (a) **each region keeps a stock per kind (deer, boar, small game, fish per stretch of water), taken down by kills, catches and trap takes and growing back over game weeks; spawns and catch chances near a player follow the local stock, and the field guide and inspect thoughts hint at it ("few tracks here lately")** (recommended: on the host only, a few numbers per region in the save, no new art); (b) the same for fish only; (c) leave the numbers as they are.
      **Answered by Block (2026-12-22, on a card): (a), game and fish both.** Recorded in `docs/roadmap/hunting-trapping-fishing-butchering.md`. Both stocks are on main (`WildStocks`, PR 493).

2211. **How should crop rotation and weeds work?** Block decided that fallow and rotating crops are real choices, and weeds are listed as not built, but a plot has one nutrient number that every crop draws on.
      Vintage Story splits soil nutrients into three, each crop drawing mostly on one and fallow restoring all three.
      Options: (a) **three soil nutrients after Vintage Story, each crop drawing mostly on one, fallow and manure restoring them, and peas or other legumes restoring one when they come; weeds sprout on a sown plot over days, slow the crop until pulled by hand or hoed, and seed from wild ground nearby** (recommended); (b) keep one nutrient and add only weeds; (c) wait until domestic crops arrive.
      **Answered by Block (2026-12-22, on a card): (a), three nutrients plus weeds.** Recorded in `docs/roadmap/farming-and-husbandry.md`; first draft built in PR 494 (`SoilNutrients`, `Weeds`; follow-up questions 2240 to 2245).

2212. **Old work sites that teach a technique?** Decayed camps, carvings and clues already teach the first steps.
      The comparison suggests places left by earlier people that show a later technique: finding one writes it in the journal and unlocks its hint.
      Options: (a) **a few kinds placed by world generation like the decayed camps, each teaching the step it shows: a collapsed charcoal mound (charcoal), an old fire-set adit with a broken antler pick (mining), a slag heap with crucible sherds (smelting), a ring of kiln bricks (the updraft kiln)** (recommended: they make exploring pay and teach the copper path without a crafting window); (b) only the charcoal mound and the adit; (c) no.
      **Answered by Block (2026-12-22, on a card): (a), all four kinds.** Recorded in `docs/roadmap/m6-progression-aids.md`. All four sites are on main (`OldSites`, `tests/smoke_old_sites.gd`).

2213. **More food processing?** Grain, dairy, salting, pickling, smoking and stews are built.
      What is missing from the comparison's food list: a clay oven and raised bread, butter churned from cream, vegetables soured in brine (sauerkraut-like), and sausages in gut casings.
      Options: (a) **a clay bread oven (domed, fired by burning wood inside, then baking on the hot floor) and sourdough bread that keeps longer than flatbread, first** (recommended: Vintage Story's clay oven is one of its best-liked food steps, and a Neolithic oven is well attested); (b) all four in one branch; (c) butter and soured vegetables only; (d) none for now.
      **Answered by Block (2026-12-22, on a card): (a), the clay oven and bread first.** Recorded in `docs/roadmap/bowls-and-food-storage.md`; built in PR 496 (`docs/design/clay-oven-and-bread.md`, questions 2250 to 2257).

2214. **Animal tracks to follow?** Sand and clay take player tracks, and Block's decision for snow footprints (question 78) is built on main (pull request 657).
      The comparison suggests tracks as a hunting aid.
      Options: (a) **build snow footprints for players and animals together, and let animals leave tracks in snow, mud and sand that fade over hours, readable by the crosshair as "deer tracks, a few hours old"** (recommended); (b) player snow footprints only, as decided; (c) no.
      **Answered by Block (2026-12-22, on a card): (a), players and animals.** Recorded in `docs/roadmap/hunting-trapping-fishing-butchering.md`; first draft on main (pull request 657).

2215. **Wild crops domesticated over generations?** Wild einkorn and barley shatter (a quarter of the ears fall) and domestic crops such as emmer "come later" with no path decided.
      Options: (a) **seed kept from the best-grown plots carries a line value that rises a little each sowing; as it rises the ears shatter less and yield more, and past a threshold the seed becomes the domestic crop (einkorn to emmer, wild barley to barley)** (recommended: the real history, and it rewards keeping the same field); (b) domestic crops found or bought later instead; (c) later.
      **Answered by Block (2026-12-22, on a card): (a), over generations.** Recorded in `docs/roadmap/farming-and-husbandry.md`; first draft on main (pull request 1024; `Domestication`).

2216. **Settlements, NPC people and trade?** The comparison suggests villages with farmers, smiths and traders as a long-term goal.
      There are no other people in the game; co-op players are the others.
      Options: (a) **not now: keep the world to players and wildlife, and revisit after the iron age** (recommended: a large system that pulls away from the realism and co-op focus); (b) add it to the plan for after industry; (c) start planning it now.
      **Answered by Block (2026-12-22, on a card): (c), start planning it now.** Recorded in `docs/roadmap/settlements-and-trade.md`; planning only, nothing built.

2217. **Keep each item's whole production history?** Quality already comes from the parts (`docs/design/crafting.md`), and some items keep their material (cloth keeps its fibre, tools their stone).
      The comparison suggests keeping the full chain (ore, smelt, forging) on every finished item.
      Options: (a) **no: keep only what changes how the item works, as now** (recommended: a history on every stack makes saves and co-op messages larger and stops items stacking); (b) a short "made from" line on tools only.
      **Answered by Block (2026-12-22, on a card): (b), a short "made from" line on tools only.** First draft on main (pull request 639; `docs/roadmap/tool-heads-materials-hafting.md`): tool materials displayed from the saved parts, without inventing unrecorded ore origins.

2218. **Later-age engineering from the comparison?** Carts and wheelbarrows, pack animals, wells, and keeping deep mines aired and drained are not in the plan.
      Options: (a) **list them as suggestions under later ages (wheels with bronze tools, pack animals with tamed animals, wells and mine air and water with iron), not decided** (recommended); (b) leave them out.
      **Answered by Block (2026-12-22, on a card): (a), list them as later-age suggestions.** Recorded in `docs/roadmap/later-ages.md`.
      Since then Block has decided on cattle that carry and pull and on bronze age carts pulled by oxen (2026-12-28; `docs/roadmap/farming-and-husbandry.md`); wheelbarrows stay a suggestion.
