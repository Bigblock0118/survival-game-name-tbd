# M5: Building (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **M5** (moved from the status table in `ROADMAP.md`, 2026-12-18): In progress: PRs 1 to 5 (walls and openings; rooms, shelter classes and warmth; beams and rafters; roofs; cellars, smokehouses and the chimney) and the walls follow-up (questions 81, 82, 90) are on main. PR 6, lighting (torches and fat lamps), and the leftovers (the mullein torch, farming, pens and stakes, the fish weir and its upkeep, haulers, pigments and water paint, ground stone axes and adzes, husbandry, and the compost bin, manure and carried animals' needs from PR 184) are on main as first drafts. Not built yet: food cleanliness (Block placed it in M5, question 53), round huts and pyramid tops (see "How M5 is built" under M5)
- **Building pieces join their neighbours (asked for by Block, 2026-12-18; first draft, branch `claude/project-thread-ff28v5`):** wall, door and fence models fill their block, wall panels are stretched to posts and crossing walls and narrowed at outside corners so their frames line up, wall copies fill the eave and gable gaps under roofs (also under the eave piece at a gable's corner, and up to a ridge cap's slab), and ridge caps set below the roof edges get a saddle that closes the ridge, closed at its ends. Visual only. Block's answers to questions 580 to 582 are built: a wall strip between a door and a post beside it, fills under hip and valley corners, and stacked fills under steep roofs (fills also close post tops under the eaves)
- **Roofs run on up to a bare ridge beam (asked for by Kyle, 2026-12-21; first draft):** the covering no longer stops a gap short of the beam, and two slopes that meet over it close the ridge without a cap (question 1810; `docs/design/beams-and-roofs.md`).
  Next (decided by Block, 2026-12-21, question 1810 (c); partly built on main, with the cap bonus still open): the bare ridge stays closed, and a ridge cap adds a little on top, such as a little more insulation or slower wear.
- **Simpler building (asked for by Block, 2026-12-22; Block chose option C on question 2100):** Block finds building "overly complicated compared to other voxel games": walls, roofs and beams "were very difficult to place well".
  He wants to "lean into Vintage Story inspiration while keeping our realism".
  The review is [building-simplification](building-simplification.md).
  Block chose option C (decided by Block, 2026-12-22, question 2100): previews with reasons before the click, wall pieces continuing their line, roofs placed directly like Vintage Story roofing with rafters kept for wide rooms and steep pitches, level beams in one click, and full-block wall materials; support, spans, materials and insulation stay.
  A wall piece continues the line it is placed beside, copying its neighbour's direction and middle or flush; where you stand decides only a lone first panel (decided by Block, 2026-12-22, question 2101).
  One weave makes 4 wattle panels from 32 willow rods and 8 poles (cut from 48 and 12 by Block, question 95103, 2026-12-27), the same materials a panel with a quarter of the clicks (decided by Block, 2026-12-22, question 2103; built).
  Wall pieces continuing their line is built as a first draft (pull request 474, `Shapes.line_from_neighbours`).
  A green or red outline of the piece where a right-click would put it, with the reason in the crosshair box before the click, is built as a first draft for wall pieces, doors, other placed shapes and roof coverings (pull request 474, `PlaceGhost`).
  A hewn beam with the pitch on automatic is laid level in one click to the next thing it can rest on; a pitch fixed by C makes it a two-click rafter (decided by Block, 2026-12-22, question 2107; pull request 482, `Beams.plan_level`).
  Roof pieces placed straight onto walls go on at any pitch, C picking it (decided by Block, 2026-12-22, question 2106), with corners by themselves where two rows meet (question 2102, Block and Kyle; first draft on main (pull request 642)) and the first corner at a hip's ridge end when the hip's end slope runs down from it (question 3540; the Shift+C key of question 2108 is gone); first draft on main (pull request 483; `Roofs.is_wall_top`, `Roofs.held`).
  Full-block wall materials (log, wattle-and-daub and mud-brick blocks, and sun-dried mud bricks) are a first draft on main (pull request 484), built as their own branch after the placement aids (decided by Block, question 2105, 2026-12-23).

## Plan

M5 is the building update, replacing "Shelter".
It is modelled on Vintage Story–style building and includes shelter, because shelter can't work without building.

- **Placing processed materials:** logs, cut timber, sod, packed earth and rough stone, placed as full blocks or as 0.5 m cells.
  Processed blocks are made by crafting; otherwise a placed cell stays the harvested form (loose dirt, rubble, cut sod), as it does now.
- **Shelter parts (decided by Block):** poles, bark slabs, bough or thatch bundles and leaf-litter bedding stay as building materials.
- **Wild plants for building (decided by Block):** reeds and rushes for thatch, mats and baskets; sphagnum moss to chink log walls; clubmoss and bracken as bedding and thatch; mullein-stalk torches and rush lights for lighting (see "More wild plants" under M4).
- **Uses of grass (decided by Block):** thatch bundles of cut grass for roofs; grass bedding beside leaf-litter bedding; woven grass mats for floors, doorways and windbreak panels; chopped grass as temper in mudbrick, cob and daub, so they crack less as they dry (see "Tall grass" under M4).
- **Oriented pieces:** slabs, stairs and logs, placed facing a chosen way.
- **New block types (decided by Block):** a good portion of the new block types come with the building mechanics, from Block's planned block list under "Blocks and materials".
  Which ones is decided while working on M4 and M5 (decided by Block), and the block storage has to grow for them (see "Block data" under "Open questions").
- **Lighting (decided by Block):** comes at the same time as building.
  Torches first, since they are the only light that fits the current mechanics and items.
  A lit torch can light fires.
  Kinds, burn time and what puts a torch out were answered by Block (2026-12-17): see question 15 under "Open questions".
- **Enclosure and room detection:** a flood-fill check of enclosure, roof coverage, openings and insulation.
  Each class warms players through `GameAuthority.warmth_sources` (built in M3).
  The classes are Block's (question 51, below).
- **Freeform building, evaluated (decided by Block, 2026-12-16, from his features document):** there are no blueprints and no large placeable building pieces.
  The player builds from individual components (logs, cut timber, sod, packed earth, rough stone and so on), cell by cell or block by block; oriented pieces (slabs, stairs, beams) are allowed, but the player designs the structure.
  The game evaluates what was built.
  - A room-detection pass (a flood fill with a size cap, like Vintage Story) checks enclosure (walls, roof, openings), the quality and condition of the components, and construction criteria (enough support, no major gaps, materials that suit the climate).
  - The result classifies the structure. The class and the material quality set how much it buffers temperature and keeps out wet.
- **Shelter classes (decided by Block, 2026-12-16; answers question 51):**
  - **None:** open air, no protection.
  - **Covered:** a roof only. Keeps rain off.
  - **Partial:** a roof and at least 3 walls. Rain and some wind protection.
  - **Shelter:** a roof and 4 walls, sealed. Full weather protection and temperature buffering.
  - **Solid shelter:** a shelter built of high-quality, well-conditioned materials. Stronger buffering over a wider temperature range.
  - Any material works for walls and roofs unless it breaks an existing material rule.
    Material quality and condition scale how well it insulates and the temperature range it protects against.
    A shelter's insulation also scales how well a fire inside it warms.
  - **Openings:** a doorway is sealed by a door and a window by shutters.
    Four or more unsealed openings drop the structure out of the Shelter classes' benefits.
    Doors and shutters are new crafted pieces.
  - **Size and heating:** a room up to 8 × 8 blocks heats normally; a bigger one needs extra fires and takes longer to warm.
    A sealed room is at most 24 × 24, with a ceiling at most 12 blocks high.
  - **Cellar:** at least 5 blocks below the average ground level within a 32-block radius, fully sealed (no windows, at most 3 doors).
    It cools stored food passively, by how well it is built and insulated (realistic factors).
  - **Smokehouse:** a room 4 × 4 to 12 × 12 with a ceiling at most 8 high.
    It needs an attached firebox (3 × 3 × 4, which can share a wall) with a 1-block opening into the smokehouse, and a chimney on the opposite side.
    The chimney is a crafted block, also used for indoor fires.
    Food smokes inside the room or on racks; the most efficient setup hangs it from ceiling beams with cordage.
    How many items it holds and how fast they smoke scale with the quality of the setup.
    This brings dedicated smokehouses into M5 (they were deferred).
  - **Player feedback:** a HUD indicator shows the current structure class.
    A tab in the inventory and equipment screen shows the weather, temperature, date, season, geographic region and structure status (weather, seasons and regions show once they exist), with what is still needed for the next class or to meet the cellar or smokehouse requirements.
    A first draft is built (HUD line and Tab's Surroundings panel, `Shelters` and `Surroundings`; see "HUD and equipment screen"): room evaluation should replace `Shelters.evaluate`.
  - **Several players in one shelter (asked for by Block, 2026-12-16, with the M6 co-op playtest):** room detection must work correctly with several players inside the same structure.
    Suggested: evaluate a structure once on the host, keyed by the room, and warm each player by whether they stand inside it.
  - A poor structure of green wood or loose material gives little or no benefit.
    A well-built one of seasoned timber or stone clearly cuts heat loss and keeps the inside drier.
  - Cellars, smokehouses and storage buildings are made the same way: build the space and meet its criteria. There is no special "cellar" block.
  - The evaluation reuses the warmth hook (`warmth_sources`) and must work correctly with body heat, wetness and fire.
    Keeping out wet matters once weather exists (deferred).
- **Support rule (decided by Block, kept from the shelter plan):** placed parts need support, and each material can only span so far.
  Beams can be that support, but they aren't required (see "Beams" below).
- **Block gravity (asked for by Block, 2026-12-16; question 35 answered by Block, 2026-12-16):** gravity is tied into the building system and its support rule, and covers **placed building parts only**.
  Placed blocks, shapes, beams and roofs need a support path to the ground within each material's span; when a cut breaks that path, the unsupported part falls.
  Natural terrain stays put (cave-ins come with M8 mining), and loose material keeps slumping as it does now (`Settling`).
- **Cellars** (moved here from "Deferred features"): player-built, earth-cooled cellars slow spoilage.
  They are rooms that meet a cellar's criteria, not a special block (see "Shelter classes" above for the criteria).
  Spoilage comes with food, before M5 (see "Spoilage and preservation" under "Tool stages").
- **Materials progress** from wood and earth to stone and metal.
- **Beams (decided by Block):** for looks and for roof building, where you set the roof's angle and peak.
  They can support structures, but they are never the only way to: other parts can carry a span too.
  Underground they are mining supports that prevent cave-ins (M8).
  Build them in M5 so they can work as mine supports later without being reworked: for example, each beam keeps its position, span, wood species and condition.
- **Beams and roofs on the grid (decided by Block, 2026-12-16; questions 10 and 11):** beams, roofs and thin pieces are block shapes drawn by the chunk mesher, not free entities, so room detection, rain cover, support and M8 cave-ins are all grid checks.
  - A beam item (hewn from raw timber) is placed as a run of `beam` blocks along x or z, high, middle or low in the block, or sloped at a roof pitch for rafters.
    The authority keeps one saved record per beam, keyed by beam ID: start, axis, length (span), species, condition and quality; each block of the run stores that ID in its per-block data.
    Breaking any block of the run takes down the whole beam and returns the item.
    Span limits come from the species and condition traits in `data/materials.json`.
  - Roofs are `roof` shapes in a covering material (thatch, bark, sod, later shingles) at three pitches that land on 0.5 m cells: 1:2 (about 27°), 1:1 (45°) and 2:1 (about 63°; it needs front-half and back-half pieces).
    The pitch is chosen when placing or taken from the rafter underneath; the piece (straight, outer corner, inner corner, ridge) is picked from the neighbours.
    Peaks: gable, hip and lean-to.
    Round huts get a hip roof on a square or octagonal plan.
  - Each shape state carries "seals" bits (which faces stop air and heat) and a "covers" bit (keeps rain off), for the enclosure flood fill and roof coverage.
  - Still open (suggested, not decided): a minimum pitch per covering before it leaks, once weather exists.
- **Moved in from the "not yet placed" list (placed by Block, 2026-12-16):**
  - **Stone Age farming** (Stages 1–2; see "Farming and husbandry" under "Tool stages"): tending and replanting wild patches, ground cleared with a digging stick or an early wooden hoe (Stage 2), crops that grow over game days, soil moisture and fertility, and simple pens of stakes and withies.
    Builds on M4's foraging and regrowth.
  - **Husbandry:** capturing and penning small animals, with M4.1's animal AI and the pens above.
    **How animals are caught (decided by Block, 2026-12-17): both** young caught by hand (piglets beside sows, wolf pups, ducklings and goslings; the mother may charge) **and** live-catch traps (a box trap that holds small game and young boar alive), carried to a pen.
    **First draft built on `claude/m5-husbandry`** (`Husbandry`, numbers in `data/animals.json` "husbandry"): some wild boar, wolves, ducks and geese spawn with young beside them (smaller, slower, keep close to their mother, run from you); E on a young one grabs it as a live item and a sow charges, a she-wolf comes for you.
    The **box trap** (5 planks, 3 sticks, 1 cordage) is a land trap with `live`: E takes its catch alive (a hare or grouse, a young boar as a piglet).
    A live item right-clicked onto the ground lets the animal out, **kept** (an animal entity with `kept`, `owner`, `fed`, `health`, `born_h`, `tame`).
    Its **pen** is the ground flood-filled from it, bounded by pen hurdles, drive fences and wall pieces (at most 400 cells); kept animals (but a dog) outside a closed pen run off after 6 game hours.
    **Needs** step hourly with curing: fed falls 0.02 an hour and right-clicking a food it eats adds 0.35; water within 1.5 m of the pen or a filled vessel in it; fed and watered it heals (twice as fast with a covered spot in the pen), else it loses health and at 0 dies as a carcass.
    Young grow up in 4 to 8 game days; two fed adults of a kind in a pen with 4 cells each breed every 5 to 10 days; kept fowl lay only when fed.
    A wolf pup fed meat, fish or bones grows tame and becomes a **dog**: it follows its owner, never bites, and keeps raiders off placed storage within 12 m.
    E picks a kept hare, grouse or young one back up (it keeps its needs).
    A young animal's carcass gives less (its `yield`).
    It also stays as small as the young one was and keeps its young look (striped piglet, pup, kid, lamb, duckling, gosling), not a grown animal's body (asked for by Kyle, 2026-12-20, after a killed piglet left a full-size boar carcass).
    Kept animals stay when every player is far off.
    Manure (question 138) and carrying needs (question 139) are built as a first draft, on main (PR 184): a live animal carried or left in placed storage keeps its needs (hunger, no water so it weakens, death drops its carcass) and struggles free after 3 to 6 game hours carried; one dropped on the ground wriggles free at once (`Husbandry.step_carried`, `step_stored`, `step_dropped`).
    Wild goats and sheep are kept the same way (question 333).
    Next step for whoever picks it up: the numbers (question 137); later cattle from aurochs (question 55).
  - **A wooden mallet and wedges** (Stage 2): drive stakes for building, and split raw timber into about 90% firewood.
    The mallet and wedges themselves are built already, for splitting planks (see "Storage and carrying containers" under "Tool stages"); M5 adds stakes and the firewood split.
    **First draft built on `claude/m5-stakes`:** a pole is cut and pointed into 2 **stakes**; a **pen hurdle** (8 withies woven on 3 stakes, a low hurdle placed like a wall panel) can only be set with a wooden mallet carried to drive its stakes in (`drive_in` on the item), and no land animal steps through one, hares included (`Animals.fenced_off`; drive fences still turn only deer and boar); it doesn't seal a room.
    A wooden mallet swung at lying raw timber, with a wooden wedge carried, splits it at a 0.9 firewood share (the axe 0.6 to 0.8; the mallet's `split.needs`).
    Pens that keep animals come with husbandry.
  - **A wattle fish weir,** built from the same stakes and wattle as building.
    - **Weir upkeep (decided by Block, 2026-12-18, question 125; first draft built on `claude/project-thread-izmrp6`, `Weirs`):** a hurdle driven into a running stream bed keeps the hour it was set or mended (per-block data `weir`); it loses condition over `life_days` (28, about a season), faster in a strong current and not at all in still water, and the curing pass washes worn-out ones out near players (they fall as their item, worn).
      Fresh withies (2) right-clicked onto a worn hurdle or the water over it mend it.
      Numbers in `data/animals.json` "weirs" "upkeep".
    - **Oak and alder stakes keep in water (decided by Block, 2026-12-24, question 3434; first draft on main (pull request 795)):** a hurdle woven on oak or alder stakes wears at half the rate in the same current (`wood_mult` in "upkeep", read from the stakes part of the stack the placed hurdle keeps, `Weirs.stake_wood`), and its target line and the field guide say so.
      Hurdles set before keep their stakes' wood already (hazel unless made otherwise), so no save change.
      Open: whether half is right, and whether felled alder sends up shoots for alder poles (questions 5100 and 5101).
  - **Bedding:** leaf-litter bedding (M3 sleep on the bare ground needs 3 °C more warmth).
  - **First shapes, posts and bedding (decided by Block, 2026-12-16):** a wooden post is hewn from raw timber with an axe (hand axe or hafted axe) and keeps its species, condition and quality; leaf litter is gathered with E on the ground under broadleaf trees and builds back up over game days.
    Bedding laid on the ground spares the bare-ground sleep penalty.
    First draft built with the shapes step.
  - **Fat lamps (placed by Block, 2026-12-16):** a carved stone bowl of fat with a wick.
    Steady light for over an hour, about as bright as a candle (about 3 m), with little smoke and no tending.
    In the same experiments, torches were about 5 times brighter but smoky, needed tending and lasted about 40 minutes ([Inside Science](https://www.aip.org/inside-science/scientists-recreate-stone-age-lamps-and-torches-to-see-how-ancient-artists-illuminated-caves)); that is data for open question 15 (torches), which stays open.
  - **Ground and polished stone axes and adzes** (late Stone Age): grind a roughed-out head on a sandstone slab over game hours for a tougher edge that lasts longer.
    Sandstone is already on the planned block list.
    A stone adze fills the gap before copper adzes.
    - **First draft built on `claude/m5-ground-stone`** (`GroundStone`).
      Sandstone slabs lie on the gravel bar at each ford (placed per chunk column with the other generated entities; question 185, answered: bank slabs).
      A slab is carried (9 kg) and right-clicked down as the low `sandstone_slab` shape; a head laid on its top lies on the new "sandstone" surface, the only surface the grinding recipes take.
      `grind_axe_head` and `grind_adze_head` are steps: peck the ridges down with a hammerstone, grind the faces, grind the bit (a "Ground and polished" quality bonus).
      The roughed-out adze head is knapped from a chert nodule.
      The ground head hafts into the ground stone axe (durability 1100 against the knapped axe's 600, a slightly quicker swing) or the ground stone adze.
      Hewing (posts, beams, rafters) is now its own `hew` tool action: axes keep it, and the adze hews 1.6 times as fast but can't fell.
      Next: question 186 (grinding by game time), 187 (more adze work), the dugout canoe with the adze.
- **Hauling (decided by Block, 2026-12-16):** the pack frame is built already (see "Storage and carrying containers" under "Tool stages"; brought forward at Block's request); a pack frame first (a bent hazel rod and two boards lashed with cordage, like Ötzi's, [South Tyrol Museum of Archaeology](https://www.iceman.it/en/oetzi/equipment)), for more carrying than the basket; then a sledge or travois, dragged, for logs, stone and other building materials.
  The travois and the plank sledge are built as dragged storage (first draft, see "Haulers" under M5); lashing logs and full blocks onto them is question 151 (answered by Block: one lashed log, no blocks; built as a first draft, `Haulers.lash`).
- **Pigments and painting (decided by Block, 2026-12-16):** ochre (and charcoal) ground in the mortar and mixed with fat or water, for marking and painting.
  Ochre in glue comes earlier, in M4.
  Marking also leads toward the deferred maps.
  - **Painted marks on surfaces (decided by Block, 2026-12-17).** **First draft built on `claude/m5-pigments`** (`Paint`, `PaintViews`).
    Charcoal is picked out of a cold fire pit with E (each burned piece leaves `char_per_kg` per kg of wood, `data/fire.json`); red ochre and charcoal grind in the mortar into powder, and a recipe works the powder into animal fat or tallow as 4 daubs of red ochre paint or charcoal paint.
    Paint right-clicked onto an uncovered face of a whole solid block daubs one mark there: a hand print, dots, lines, a zigzag, a deer or a sun ring, picked with C.
    The mark is kept in the block's per-block data (`paint`: face to mark and colour), so it saves and reaches co-op clients with the chunk and goes when the block is dug out; painting a face again replaces its mark.
    `PaintViews` draws the marks near the camera from one atlas (`assets/textures/paint/marks.png`, generator `m5_pigments.py`) tinted by the paint's colour.
    Open: questions 155 and 156.
    - **Block's 2026-12-18 answers (first draft built on `claude/project-thread-izmrp6`):** water paint (question 155): ochre or charcoal powder right-clicked at open water, or anywhere while carrying water, makes 4 daubs (`Paint.mix`, powder `water_paint`); its marks keep the hour painted (`[mark, colour, hours]`) and fade over `fade_days`, and rain on a face open to the sky washes them off (`Paint.strength`, worked out from the clock and weather; `PaintViews` draws them blended and drops them once gone).
      Paint uses (question 156, all three): paint marks any map as a marking tool, a daub per update or touch-up (`Maps.marking_tool`); paint right-clicked onto a tool, garment or hide lying on the ground tints it (stack `tint`, shown in its name, kept apart when stacking); a scraper or carving edge right-clicked on a painted face scrapes the mark off (`Paint.scrape`).
      First draft on main (pull request 694, Codex): the model shows the tint on clothing, tools and hides (Q452).
      Open: questions 452 and 454.

- **How M5 is built (proposed 2026-12-16 when Block asked to begin implementing M5; one small pull request each, to main, in this order because each later one needs the earlier ones):**
  1. **Walls and openings:** facing for placed pieces, the "seals" and "covers" flags the room check reads, wattle and bark wall panels, and doors and shutters that open and close.
     **Built, on main (PR 83)** (see "Walls and openings" below).
  2. **Rooms and shelter classes:** the flood-fill room check with Block's classes (see "Shelter classes" above), size limits, heating by fires inside and warmth through `warmth_sources`.
     **Built, on main (PR 87)** (see "Rooms and shelter classes" below).
     It replaced the display-only scan in `Shelters.evaluate` and kept its result keys.
  3. **Beams:** beam records, spans by species and condition, rafters.
     **First draft built on `claude/m5-beams`** (see "Beams and rafters" below).
     Next step for whoever picks it up: PR 4 lays roof covering on the rafters and can read a rafter's pitch from its record.
  4. **Roofs:** sloped faces at the three pitches in thatch, bark and sod, and thatch bundles.
     **Built, on main (PR 102)** (see "Roofs" below).
     Corner and hip pieces picked from the neighbours are built on `claude/m5-roof-corners` (see "Roofs" below).
  5. **Cellars, smokehouses and the chimney block.** **Built, on main (PR 109)** (see "Cellars, smokehouses and the chimney" below).
  6. **Lighting:** fat lamps; torches (question 15, answered by Block 2026-12-17).
     **On main (PR 114)** (see "Lighting" below).
     The mullein torch is on main (PR 150).
     A torch or lamp set in the ground can be lit straight from a fire starter and carried tinder, with no fire going (asked for by Block, 2026-12-23: "should be able to light it with a firestarter"); first draft on main (pull request 560); the torch is set in the ground first (decided by Block, question 3160).
  - After these: farming and pens, stakes, the wattle fish weir, the sledge, pigments and ground stone axes.
    **Order chosen for them (Block asked for "the best order", 2026-12-17):** stakes and pen hurdles first (the weir and pens need them), then the wattle fish weir, Stone Age farming, husbandry (needs pens and feed), the sledge, pigments, ground stone axes and adzes, then the mullein torch and roof corners.
    Stakes are on main (PR 117); the fish weir is on main (PR 121); farming is on main (PR 125); husbandry is on main (PR 133); the haulers are on main (PR 130); pigments are on main (PR 140); ground stone axes and adzes are on main (PR 147); the mullein torch is on main (PR 150); roof corners and hips are built on `claude/m5-roof-corners` (Isabelle asked for both, 2026-12-17).
  - **Haulers (decided by Block, 2026-12-17: "both, one mechanic"):** a pole travois early and a plank sledge later, both dragged storage.
    **First draft built on `claude/m5-haulers`** (`Haulers`).
    Each is placed storage whose item has a `haul` block under `container` in `data/items.json` (rope length, load limit, speed when empty, full and overloaded, and a factor per ground).
    Set it down, open it with E and press "Hitch up" (`request_hitch`); it then trails behind at its rope length, facing you, its contents riding along, and wears the ground like a walker.
    Your speed drops with the load (from `empty_mult` to `full_mult` at `max_kg`, `over_mult` beyond) and with the ground under it: worn trails pull easiest, tall grass and rough ground (stony, sandy or among trees) hardest, the sledge most of all.
    "Unhitch", a jump of 3 m or more (respawn, teleport) or wading into deep water lets go.
    The travois (3 poles, 2 sticks, 10 withies, 5 cordage) carries 12 slots up to 90 kg; the plank sledge (2 raw timber carved into runners, 5 planks, 8 cordage) carries 24 slots up to 220 kg.
    Open: questions 150 and 151.
- **Walls and openings (M5 PR 1; materials decided by Block, 2026-12-16: a wattle hurdle door, plus a split-plank door and plank shutters):** first draft built.
  - Block types can have a `facing` property (north, east, south, west); their shape boxes are written facing north and turned for the others.
    A piece is placed facing away from the player, so a wall panel spans across your view.
    A `half` property makes a two-block piece (doors): both halves are placed, taken down and fall together, and the item is kept on the lower half.
    An `open` property makes a piece that E opens and shuts (`Doors`); open, it uses its `open_shape` (swung to the hinge side) and you can walk through.
    A door won't shut on someone standing in it.
  - **Double doors and paired shutters (asked for by Block, 2026-12-20; first draft, branch `claude/project-thread-b3g8sq`):** two doors or two shutters placed side by side in the same wall line, facing the same way, pair up, hinged on their outer sides (a `hinge` property; the right leaf mirrored), and open and shut together; a lone door works alone and taking one leaf down leaves the other alone.
    Open: questions 1280 to 1282.
    Block answered question 1280 on 2026-12-21 (a double door is one doorway for the cellar's door limit); built on main.
  - Every block state has two room-check flags: **seals** (stops air and heat at its block; full solid blocks always, shut doors and shutters and wall panels too, open ones never) and **covers** (keeps rain off; full solid blocks for now, roofs later).
  - New pieces, each with its icon and block faces: the **wattle panel** (woven from withies on three hazel poles), the **bark wall panel** (dried birch bark lapped and lashed on a pole frame), the **hurdle door** (a taller woven hurdle with cordage hinge loops), the **plank door** (six split planks lashed to two battens) and the **plank shutter** (two planks on a batten).
    Panels and doors carry what is placed on them, so a wall can be stacked.
  - Questions 81 and 82 were answered by Block (2026-12-17): a big gap counts one opening per 2 blocks, and a key places panels mid-block or flush.
    Both are built, on main (PR 103).
- **Rooms and shelter classes (M5 PR 2; Block's classes and limits from question 51):** first draft built (`Shelters`, numbers in `data/survival.json` "shelter").
  - The room is the air around the player, flood-filled through blocks that don't seal, at most 24 blocks across and 12 high.
    A spot with nothing that covers within 12 blocks above it is open sky; the fill stops there, and each gap to the sky is an **opening** (up to 2 blocks counts once, a bigger gap once per 2 blocks, as Block answered question 81).
  - Classes: **none** (sky overhead), **covered** (a roof overhead), **partial** (a roof and walls on 3 or more sides), **shelter** (a closed room with at most 3 openings), **solid shelter** (a shelter whose walls and roof keep heat in at least 55%).
    A room too big or tall, or with 4 or more openings, falls back to covered or partial.
  - How well a room keeps heat in is the mean `insulation` (in `data/blocks.json`) of the blocks walling and roofing it, each placed piece scaled by its quality (0.6–1.1) and by 0.85 for green wood, less 10% per opening.
  - Warmth through `warmth_sources["shelter"]`: covered +0.5 °C, partial +2 °C, shelter up to +6 °C and solid shelter up to +9 °C scaled by that insulation.
    A burning fire inside a closed room adds 0.8 × its heat × the insulation, spread over the room (a room over 8 × 8 needs more fires).
    A room warms up over half a game hour (longer for a bigger room) and cools in a quarter hour.
    These numbers are question 89; the material values are question 90.
  - The HUD class and the Surroundings panel read the same result, and the panel says how many open gaps a partial shelter has or whether the space is too big to close in.
    In a closed room the panel says whether it is a cellar or a smokehouse, or what it still needs (PR 5).
- **Beams and rafters (M5 PR 3; Block's design from questions 10, 11 and 95 to 98):** first draft built (`Beams`, span numbers in `data/materials.json` "beams").
  - **Placing (decided by Block, 2026-12-17, question 95):** right-click where the run starts, then where it ends.
    Between the clicks a preview of the run follows the cursor (green when it can go, red with the reason when it can't), and every 1 m timber the run needs is pulled from the inventory, the held stack first.
    A hewn beam is hewn from one raw timber and makes 1 m; a rafter pole is a trimmed coppice pole and makes 2 m.
  - A **beam** is a hewn beam ended level with its start: a run of `beam` blocks along x or z, low, middle or high in the block by where on the face the first click aims.
    It needs a bearing at both ends: a block or carrying piece under its end blocks, or one just past either end.
  - A **rafter** is a hewn beam or a rafter pole ended higher up (both work as rafters, decided by Block, question 98): a sloped run of `rafter` blocks at 1:2, 1:1 or 2:1.
    The **pitch is automatic** (the one that lines the foot up with the block aimed at, or with the space in front of the face aimed at), and **C cycles a fixed pitch** (automatic, 1:2, 1:1, 2:1), so two rafters can lean together with no ridge beam (decided by Block, question 97).
    A rafter needs its foot on something and its top on a ridge, a wall or another rafter, except a short one (up to 60% of its span) that stands on its foot alone, so the first of a leaning pair can go up.
  - A run is **one piece**: the authority keeps one saved record per run in `beams`, keyed by beam ID (start, direction, length, span, the span its timbers allow, species and condition of its weakest timber, quality, the stacks it was built from), and each block stores that ID in its per-block data.
    A swing at any block takes the whole run down and gives the timbers back.
  - **Spans (decided by Block, 2026-12-17, question 96: longer spans, up to 8 m):** the longest stretch between bearings (a rafter: its sloped length) can't pass `span_min_m` + (`span_max_m` - `span_min_m`) x the weakest timber's "beam" role score (toughness 0.5, hardness 0.35, flexibility 0.15, after condition), times 0.9-1.1 by quality.
    With 1 m and 8 m, seasoned oak spans about 6 m, seasoned spruce 3.8 m and punky oak 2.7 m.
  - **Gravity** (question 35): a run checks itself in `Settling`'s waves when something near it changes, and falls whole, as its items, once it no longer bears.
    Beams and rafters carry: posts, panels and other runs can stand on them.
    They don't seal or cover (the roof covering does, PR 4).
  - Rafters are drawn as stepped boxes for now; the sloped faces come with the roof shapes (PR 4).
    `Beams.describe` gives a run's wood and span for a later look-at readout (nothing shows it yet).
- **Roofs (M5 PR 4; Block's design from questions 10 and 11):** first draft built (`Roofs`; each covering item's `roof_cover` in `data/items.json`).
  - **Sloped faces:** a shape can list `slopes` in `data/blocks.json` (a slab rising along its facing), which the mesher draws instead of its boxes; the boxes stay for collision and aiming.
    Rafters are now drawn as smooth slopes.
  - **Coverings:** thatch bundles (12 reeds tied with rushes, or 16 cut grass tied with cordage), bark shingles (birch bark flattened and trimmed, 2 from 3 bark) and sod, which goes only over bark (a sod roof needs bark under it to shed water).
    One block takes 2 items (`per_block`).
  - Right-click a covering on a rafter piece: it becomes a covered piece (`<roof>_roof`, `frame` rafter) that stays part of the rafter's run, so it falls with it.
    On the side of a covered piece, across the slope: the next block gets a covering with nothing under it (`frame` none), held by a rafter piece within `reach` (1 m), so rafters can stand every other block.
    On a beam: a ridge cap (`<roof>_cap`), so the ridge seals where the slopes meet.
    Sod right-clicked on bark turns it into sod over bark.
  - A swing takes the top covering off (sod first, then the bark or thatch) and gives the items back; the rafter or beam stays.
    A covering whose rafter goes falls as its items.
  - Coverings and caps seal and cover, so a room under a finished roof closes (Shelters); insulation thatch 0.7, bark 0.35, sod 0.75.
  - Textures: thatch (reed courses) with cut ends on the sides, bark roofs reuse the bark panel, sod roofs the grass top and dirt (generator `m5_roofs.py`).
  - **Corners and hips (first draft, built on `claude/m5-roof-corners`):** a covering laid beside a roof piece, where a roof row rising the other way meets that block, becomes a corner piece instead of a straight one (`corner` outer or inner on `<roof>_roof`, `frame` none; `Roofs.pick_corner`).
    Outer is the hip, where two slopes turn round the corner of a hip roof; inner is the valley, in the inside corner of an L-shaped roof.
    At the end of a hip's ridge the two corners meet each other: the first is picked from the opposite row running on beside it, the second from the first.
    A corner piece faces so it rises toward its facing and its left, in every covering and at every pitch and part; it is held by either straight row it joins and falls as its items when both are gone.
    Corner shapes are `quads` in `data/blocks.json` (a slab over a footprint raised by a height at each corner, split along its diagonal), drawn by the mesher like slopes, with stepped boxes for collision.
  - Not built yet: round huts on an octagonal plan, coverings for apexes without a ridge (a 2 by 2 pyramid top), corner rafters (corners are coverings held by the rows beside them), and wear or leaks by pitch once weather exists.
  - New open question: 210 (gable overhang against a hip end).
  - New open questions: 105 (how much covering a block takes and how far it reaches), 106 (grass thatch against reed).
- **Walls follow-up (Block's answers to questions 81, 82 and 90):** built, on main (PR 103).
  - Openings (81): a gap of up to 2 open blocks counts as one opening, a bigger one once per 2 blocks (`blocks_per_opening`); already how the room check counted, now with tests.
  - Middle or flush (82): wall panels, doors and shutters have an `inset` property (`middle`, `flush`; shape `panel_flush`).
    C with one in hand toggles it before placing; flush puts the panel against the far face of its block, so it lines up with a full-block wall.
    Pieces saved before `inset` existed load across the middle (`BlockRegistry.id_of_saved`), so no save version bump.
  - Thick walls (90): a wall two blocks thick adds `thick_share` (0.5) of the outer block's insulation, up to 1 (`Shelters.wall_insulation`); roofs are not counted twice.
    Daub raising wattle waits for daub.
- **Cellars, smokehouses and the chimney (M5 PR 5; Block's criteria from question 51):** first draft built (`Cellars`, `Smokehouses`; numbers in `data/survival.json` "shelter" "cellar" and "smokehouse").
  - **Cellar:** a closed room whose floor is at least 5 blocks below the average ground level within 32 blocks, with no open gaps, no windows (shutters) and at most 3 shut doors.
    Food in placed storage inside keeps cooler: its temperature moves from the air's toward the deep ground's (`earth_c`, 6 °C for early spring) by 50% to 95%, by the room's insulation.
    The Surroundings panel says whether a closed room is a cellar, or what it still needs.
  - **Chimney block:** a crafted piece (`chimney`, a hollow stone flue) of 4 granite or limestone rubble bedded in 2 clay; it seals and covers like a wall, and carries what's placed on it.
    Stones laid in clay (decided by Block, question 108).
  - **Smokehouse:** a closed room 4 to 12 blocks across with a ceiling at most 8, a firebox (a space up to 3 × 3, 4 high, holding a fire) joined to it by a single 1-block opening (it can share the wall), and a chimney block walling the room on the far side from the firebox.
    Food on drying racks inside smokes from the firebox fire while it burns, 1.6 × as fast as at a campfire times the setup (the chimney's quality times how well the room keeps heat in, against the solid-shelter mark).
  - **Hanging from beams (Block: the most efficient):** right-click cordage on a beam or ridge cap to hang a cord under it (a rack entity with `hung`), holding 4 pieces; in a smokehouse, hung food smokes 1.25 × faster again.
    A cord whose beam goes falls with what hangs on it.
  - **Capacity:** the room holds 2 pieces per floor block times the setup; with more, each smokes more slowly.
  - **Indoor smoke (decided by Block, question 107):** a fire burning in a closed room with no chimney block in its walls or roof fills it with smoke: anyone inside loses 3 health per game hour (outpacing the normal recovery) and the HUD shows a "Smoky" badge, until they leave, the fire dies or a chimney is built in.
  - Not built yet: wetness or rot in a cellar once weather exists.
  - **Built with seasons (first draft):** the deep ground follows the year, coldest in early spring (6 °C, the old fixed value) and warmest in early autumn, lagging the air by about three weeks (`Climate.ground_c`, `data/climate.json` "ground"), so a cellar keeps food coolest in spring.
- **Lighting (M5 PR 6; Block's answers to question 15 and the fat lamp note):** first draft built (`Lights`; numbers in each item's `light` block in `data/items.json`).
  - **Torches, weak to strong:** a rolled birch bark torch (2 bark pinched into a split stick; 1 game hour), a pitch torch (a stick wrapped in bark or nettle fibre and worked with 2 spruce pitch; 2 hours) and a tallow torch (nettle fibre soaked in 2 tallow; 3 hours).
    A torch reaches about 8 to 9 m.
  - **Lighting and carrying:** right-click a torch onto a burning or glowing fire (or onto a lit torch or lamp set down) to light it.
    It burns by game time held in the hand or the off-hand (F), and shines from either.
    C snuffs the held one and keeps what is left, to relight at a fire (Block).
    Right-clicking the ground pushes a torch in upright, still burning; E takes it back.
    A lit torch or lamp right-clicked onto laid tinder lights the fire (Block: a lit torch can light fires).
    A torch that burns down is gone.
  - **Going out:** going under water puts out every light you carry (Block).
    Rain or snow does too, on a light carried or set out with nothing overhead (built with weather, `Weather.rain_on_lights`, `Weather.puts_out_light`).
  - **Fat lamp:** pecked from limestone rubble with a hammerstone, with a nettle-fibre wick.
    Set it down and right-click tallow, animal fat or beeswax onto it (1.5 game hours each, up to 3), then light it from a fire or a torch.
    It gives a small steady light (about 3.5 m) with no flicker to speak of; run dry, it goes out and stays a lamp to refill.
  - **Laying clay and rubble to craft:** limestone rubble (the lamp) and clay (the chimney) also place as cells, so a plain right-click places them and Shift+right-click lays them down to craft with.
    PR 5 had made a plain right-click with clay start a chimney instead of placing a cell.
  - **Mullein torch (Block's fourth kind, question 15): first draft built on `claude/m5-mullein-torch`.** Great mullein is a wild plant on open meadow (`mullein` in `data/plants.json`, its own `place_salt`; rosettes when young and mature, a tall yellow spike flowering, a dry brown spike seeding).
    E takes its woolly leaves (3 leaves rub into a tinder bundle); at the seeding stage it also gives a dried stalk (`seeds`).
    The stalk dipped in 2 fat or tallow, or worked with 2 spruce pitch, is a mullein torch: 1.5 game hours, between the bark and pitch torches.
    Save version 25 (new generated plants shift generated entity ids).
  - Not built yet: rush lights, beeswax in lamps or candles beyond fuel, and torch smoke indoors. Rain putting lights out is built (`Weather.rain_on_lights`).
  - Held lights cast shadows (Block, 2026-12-18): see "World lighting".
- **Early building materials (asked for by Block, 2026-12-20: "early game building materials that you can build simple structures with"; Block chose all six on a card, log walls included):** first draft built on main (design in `docs/design/early-building.md`, open questions 1140 to 1149).
  - Boughs: E on a tree or felled log with a flake, knife or axe lops one (`Boughs`); they cover rafters as a bough roof and make a brush wall with stakes and sticks.
  - Pole uprights: a trimmed pole stands like a post and carries a light roof.
  - Tamping: swinging a pole, raw timber, a post or a wall log at loose dirt or clay rams it into packed earth (`Tamping`); the tamping rammer does it fastest.
  - Dry stone: C with rubble in hand fits it as a dry stone cell that doesn't slump (`DryStone`).
  - Daub on wattle (question 90; Block, question 330: daub first): 2 daub right-clicked onto a wattle panel make daubed wattle (`WallFinishes`).
  - Log walls: a wall log hewn from raw timber stands like a panel; 2 sphagnum or 1 daub chinks it.
    Decided by Block (2026-12-21, question 1772), previews approved and built on main: a moss look and a daub look for the filled seams (`moss_packed_log_wall`, `clay_packed_log_wall`), as for packed dry stone; Block asked for the moss to look aged (it loses its green once placed), so the moss-packed dry stone was aged to match.
  - Sand, gravel and obsidian (Block, 2026-12-20, "Yes add those" when told they had no building use): gravel tamps into a gravel path that walks like a packed trail; clay, sand and chopped grass make cob, placed as cells that stand; obsidian fragments fit as dry stone.
  - Tamping rammer (Block, 2026-12-21, answering question 1144): a purpose-built rammer (1 raw timber, 2 sticks, 2 cordage) packs loose dirt in 1 swing, clay and gravel in 2, and packs a 2 by 2 patch of loose cells a swing (decided by Block, 2026-12-21, questions 1360 to 1364: faster, keep 5 kg, no wear, keep the two lashed handles, 2 by 2 patch).
    Built on main (merged as pull request 348), then tuned in PR 353.
  - Block answered on 2026-12-21 and it is built on main: a pole upright carries only light roofs and walls, not hewn beams or sod (question 1143), and moss or daub pressed into a dry stone cell packs it (question 1145; one block each for moss and for daub since 2026-12-21, `moss_packed_dry_stone_<rock>` and `clay_packed_dry_stone_<rock>`, question 1403; Block dropped the word "chinked" from new names the same day and chose "packed"; numbers in questions 1402 and 1403).
  - Next: Block's answers to questions 1140 to 1149, then a field guide picture for the first shelters page.

**Suggested additions (Vintage Story and TerraFirmaCraft comparison, added as a suggestion at Block's request, 2026-12-18; not decided; question 330):**

- **Daub on wattle:** clay and cut grass smeared on a wattle panel raise its insulation and seal it.
  Question 90 already lets daub lift wattle, and clay now exists through pottery.
  Both games have wattle and daub.
  Built with the early building materials (2026-12-20, see above).
- **Flint sickle:** flint blades set in a wooden haft with pitch.
  It cuts grass and cereal stands faster and loses less seed (question 22's "a sickle later"; both games have sickles or scythes).
  **Chosen by Block (2026-12-22)** from the ranking of missing survival systems; first draft on main (pull request 450, branch `claude/project-thread-af2csy`), decided by Block (2026-12-22, questions 2040 to 2042): a sweep of stands a stroke, ripe ears that shatter by hand or flake and are kept by the sickle, three flakes set in pitch in a grooved stick (`Reaping`, `docs/design/farming.md`).
  Block approved the art preview (`previews/sickle/sickle_preview_v1.png`) on 2026-12-22 ("Go ahead"), and the pull request merged.
  Decided by Block (2026-12-22, on cards, questions 2043 to 2046): any knappable stone's flakes make a sickle, named and drawn by its stone, as built; the sickle also sweeps reeds and rushes (flax stays pulled) and a worn sickle's flakes are retouched in the haft with a pressure flaker or hammerstone, and the reaping page shows a picture of the haft, groove and flakes and a sweep across three stands (`assets/guide/sickle.png`, drawn by `tools/guide/guide_art11.py`; Block approved the preview, 2026-12-22): first draft on main (pull request 506).
- **Saddle quern:** a sandstone slab and a handstone grind grain and acorns faster than the mortar (both games have querns).
  Sandstone slabs already lie on the fords.
  Built with the threshing follow-ups (`Pounding`, Block, question 1488, 2026-12-21; see [threshing floors and crushing stones](../design/pounding.md)).
- **Trees coming back:** broadleaf stumps resprout into poles over a season (coppicing), and planted acorns or hazelnuts grow slow saplings.
  Today felled forest never returns (both games grow trees from saplings).
- **Dugout canoe:** first draft on main (pull request 658), paddled in deep water (Block, question 3531; see "Deferred features").
  A rider leaving a co-op game frees the seat (found by Codex's review of pull request 658): fixed on main (pull request 681).

Chiseling is a later goal, not part of M5 (see "Deferred features").
