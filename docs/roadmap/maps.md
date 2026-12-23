# Maps (decided by Block, 2026-12-16)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Maps** (moved from the status table in `ROADMAP.md`, 2026-12-18): Four tiers (crude stone, birch bark, wooden slab, bound wooden map), marking with R, live slab minimap in the off-hand, hand-turned pages: first draft on main (PR 74). Block's answers to questions 50, 70, 71, 73 and 74 (sight scaling, wear and touch-ups, death damage, carving one-handed, bow two-handed) on main (PR 81); question 72 (worn trails on the better maps) answered and built (PR 97)

- **Map look, bark in the off hand, named signs** (asked for by Block, 2026-12-20): first draft on main (pull request 328, branch `claude/project-thread-vmqmav`).
  Built: the new page drawing in both looks (carved and chunky pixel), the bark map as a live off-hand minimap, and named signs marked from the map screen (13 signs, co-op forwarded, saved on the map item, fading on bark).
  Block picked the carved look (question 1240, 2026-12-20).
  Questions 1241 to 1244 are answered (`docs/questions/q1240-map-look-and-signs.md`).

- **Map slot** (asked for by Block, 2026-12-22): first draft on main (pull request 471): the `map:0` slot for bark and slab maps, kept on death (a slab still loses quality, question 2140), F and pick-ups putting minimap maps there, "Where I fell" and "My camp" marked on it, an old bark map at abandoned camps (new generated entities: save version 47) and a first-map hint.
  Decided by Block (2026-12-22, on cards): a new map fills the empty slot by itself (question 2141) and marks where you fell and your camp (2142), as built; the map in the slot hangs at the hip like a belt tool (2145; built on PR 471, `PlayerModel._hip_map`).

- **Maps that cover much more ground** (asked for by Block, 2026-12-23: "make all maps much larger"): partly built on branch `claude/project-thread-9d7i4t` (pull request 525).
  Built there: pages 4 times as wide with the same square size (Block, question 2800, changing his question 70 answer), a minimap showing about 256 m round you with zoom and drag on the map screen (2801), live bark and slab maps laying their next page by themselves (2802, changing the plan below that self-turning pages wait for later ages), and the page drawn in kept tiles so only changed squares are drawn again.
  Waiting on: how many pages a bark or slab map holds (question 2804; built as 4 and 9).
  Next step: Block's answer to 2804, then mark the pull request ready.

## Plan

From Block's features document. Maps are physical items the player makes and improves. They are never automatic or free.

- **Position arrow:** a simple directional arrow, in the map's art style, shows where the player is and which way they face, updating in real time.
  Each player's arrow has its own colour, and the system is ready to show every player's arrow once co-op exists.
- **Held in the off-hand:** a map works as a minimap only while held in the off-hand.
  That limits actions that need both hands and gives carried weight a purpose.
  The game has no off-hand yet; Block decided it gets one (2026-12-16, see question 50).
- **Updating:** a map held in the off-hand updates the arrow and its data in real time.
  A map that isn't held needs a short action (an animation) to update its area and the player's recorded position.
- **Coverage in real distances:** the test world is 512 × 512 m.
  The first one or two tiers cover less (for example 128–256 m on a side); good-quality higher Stone Age maps cover up to about 1024 × 1024 m; later tiers cover very large areas, so a few pages serve tens of thousands of blocks or long journeys.
- **Pages:** players can carry several maps.
  Early maps are switched by hand; later, better maps stack their pages and show the right one for where the player is.
  Regions can be named to keep them organised (optional).
- **What gets recorded:** the player doesn't have to mark every detail.
  Significant places visited or marked are recorded; higher quality fills in more useful information.
- **Materials and quality:** early maps are carved or painted on wood, bark or stone.
  Better tools, materials and crafting quality improve clarity, durability, precision and coverage.
  Maps are items: carried, dropped, stored, damaged or destroyed.
- **Stone Age tiers (decided by Block, 2026-12-16):**
  - **Crude stone** (pecked or scratched limestone or fieldstone): the least detail; can't be used in the off-hand.
  - **Birch bark:** simple scratched marks; cracks and fades over time; can't be used in the off-hand.
  - **Thin wooden slab:** clearer carved or ochre detail; the first practical portable minimap tier.
  - **Larger bound or multi-page wooden maps:** bigger coverage, but too large and heavy for the off-hand.
  - **Look (Block's concept art, 2026-12-16):** [`docs/concepts/map_tiers_stone_age.jpg`](docs/concepts/map_tiers_stone_age.jpg) shows the four tiers: a pecked stone slab, a curling bark sheet that rolls up, a wooden slab with a cord through a hole and ochre accents, and a book of wooden boards bound to a rod with cord.
    Map art follows it and `docs/texture_style.md`.
    The symbols on it (peaks, trees, rivers, a sun) suggest the map's own art style, which the position arrow matches.
- **Connections:** the quality, material condition and tool-stage rules; pigments and painting (M5); co-op player markers.
- **When (decided by Block, 2026-12-16):** now, before M5: Block asked for the four Stone Age tiers to be built straight away (closes question 49).
  Later tiers come with each later age.
- **The off-hand (decided by Block, 2026-12-16):** a real off-hand slot for general use, not only for maps.
  Any one-handed item can go in it; items marked `two_handed` can't.
  Two-handed work is **blocked** while the off-hand is full, not slowed (decided by Block, 2026-12-16); press F to put the off-hand item away.
  **Which work is two-handed (decided by Block, 2026-12-16, Q50):** realistic logic: using a digging stick, wooden spade, hafted axe, fire drill, bow drill, spear or leister, and any action that needs a braced stance or both hands on the tool.
  One-handed actions stay open with the off-hand full: eating, drinking, using a flake or knife, placing small items.
- **Coverage (decided by Block, 2026-12-16, Q70):** keep the Stone Age sizes: stone 96–160 m, bark 128–224 m, thin slab 192–320 m, bound 256–512 m per page (up to 4 pages).
  Future tiers follow the same pattern: each age roughly doubles useful coverage, while the early maps of an age stay smaller and less convenient.
  **Changed by Block, 2026-12-23 (question 2800, "make all maps much larger"):** every page 4 times as wide with the same square size: stone 384–640 m, bark 512–896 m, slab 768–1280 m, bound 1024–2048 m a page.
- **Pages that follow you (decided by Block, 2026-12-23, question 2802):** a bark or slab map in the map slot lays its next page by itself when you walk off one, edge to edge with the first, and shows the page you are on; this brings forward the plan above that only later maps stack their pages, for the live Stone Age maps.
  How many pages they hold is question 2804.
- **The minimap (decided by Block, 2026-12-23, question 2801):** shows about 256 m round you and moves with you; the map screen shows the whole page, with mouse-wheel zoom and drag.
- **Marking pace and sight (decided by Block, 2026-12-16, Q71):** strokes and update range scale with tier: low tiers see less and take more strokes, higher tiers see further in fewer.
  The range should be large enough that marking isn't tedious but within a believable visual distance for the era (roughly what a person could observe and remember from a vantage point).
- **Damage and fading (decided by Block, 2026-12-16, Q73):** lower tiers lose quality over time (fade, crack, blur); the player can touch them up to restore quality (a short action with fitting tools or pigments).
  Higher tiers don't fade from age alone; they lose quality only if the player dies carrying them.
  Optional later: wetness and fire can damage any map.
- **Off-hand use (decided by Block, 2026-12-16, Q74):** set by tier, size and weight: crude stone and birch bark are too heavy or brittle (two-handed, not in the off-hand); the thin slab is light and durable enough (off-hand); larger bound maps are too big and heavy (two-handed).
  **Changed by Block, 2026-12-20:** "birch bark should be usable in the off hand"; built as a live minimap from the off-hand, still fading and cracking (question 1241 asks whether it should only be held there to read).
- **A map slot instead of the off-hand (decided by Block, 2026-12-22, reversing the off-hand part of his question 74 answer and the 2026-12-20 bark change):** "Make maps more useful for early game players, minimap capable maps should go in a designated map slot instead of the off hand and will stay with you when you die."
  Minimap maps (birch bark, wooden slab) go in their own map slot, not the off-hand, which is left for other things; the map slot is kept on death.
  **A kept map still takes its death damage (decided by Block, 2026-12-22, question 2140):** a wooden slab in the map slot loses its 15 quality when you die, as question 73 says; bark has no death loss.
- **Maps useful early (asked for by Block, 2026-12-22):** first steps built with the map slot: a bark map you make or pick up goes in the empty map slot by itself, so the first map is a minimap at once; the map in the slot marks where you fell and your camp.
  **Found maps and a first-map hint (decided by Block, 2026-12-22, questions 2143 and 2144: build both):** an old bark map lies at the first abandoned camp (others by chance), marked round the camp when first carried, and a next-step hint suggests a first bark map after the first fire.
  Decided by Block (2026-12-22, on cards): a new map fills the empty slot by itself (question 2141) and marks where you fell and your camp (2142), as built; the map in the slot hangs at the hip like a belt tool (2145; built on PR 471, `PlayerModel._hip_map`).
- **Better-looking early maps (asked for by Block, 2026-12-20):** "Early game maps need to be better visual quality."
  The page is drawn on its material, after the concept art, with marks cut in as smooth carved lines (decided by Block, 2026-12-20, question 1240; a chunky pixel look was offered).
- **Named map signs (asked for by Block, 2026-12-20):** "players should be able to mark specific locations with name and small icons that match the styling."
  Built as pixel signs in the maps' own ink, marked from the map screen with a name; how many a page holds, what marking one takes and the sign set are questions 1242 to 1244.
- **Built (first draft, 2026-12-16; branch `claude/project-thread-1apdpu`):** numbers in `data/maps.json`, rules in `Maps`, the off-hand in `Hands`.
  The sizes, sight scaling, wear rules and off-hand tiers were decided by Block (questions 50, 70, 71, 73, 74); the exact numbers are first-draft tuning.
  - **The off-hand slot:** `offhand:0` in every inventory, kept out of crafting's areas but weighed and dropped on death.
    F swaps the held hotbar item with it; it shows right of the hotbar and beside the Back slot on the Tab screen.
    Two-handed items (`two_handed` in `data/items.json`: digging sticks, the spade, the hafted axe, fire and bow drills, spears, the leister, the bow, and the stone, bark and bound maps) can't go in it.
    While it holds anything, using (swinging, throwing or shooting) a two-handed tool, knapping, hewing, driving wedges, weaving, felling or splitting with an axe, and marking or touching up a map are refused with a message (blocked, Block's answer to question 50).
    Carving with a flake or knife stays open (one-handed, per Block's answer); the bow was added to the two-handed list as a both-hands tool (`claude/maps-answers`).
  - **Making the four tiers:** crude stone map (a flat fieldstone rubbed flat and pecked with a hammerstone); birch bark map (one sheet trimmed and pressed); wooden slab map (a plank hewn thin and scraped, a cord through a corner hole, and an optional ochre step that adds quality and ochre accents); bound wooden map (four planks hewn to leaves and bound to a pole spine with three cordage, optional ochre).
  - **Marking (the update action):** hold R with a map in hand.
    After a few strokes it marks the ground within sight.
    Scaled by tier (Block, Q71; `claude/maps-answers`): stone 8 strokes and 24 m, bark 6 and 32 m, slab 5 and 48 m, bound 4 and 64 m onto the current page, and your arrow: where you stood, which way you faced, and when.
    It needs the off-hand free and a carried tool that can mark it: a hammerstone or a sharp edge for stone, a sharp edge for the others.
    Walking off mid-way starts it again.
  - **Pages and coverage:** a page is laid out centred where it is first marked, and keeps its size: the side grows with quality (stone 96 to 160 m, bark 128 to 224 m, slab 192 to 320 m, bound 256 to 512 m a page) over a grid of 12, 16, 24 or 32 squares a side.
    The bound map has four pages, turned by hand ([ and ] or buttons on the map screen); a good one covers about 1024 m.
    Off the page's edge, marking fails and says so.
    A page can be named.
  - **What each tier shows:** water and bare rock on every tier, hills (ground at or above `hill_y`) on every tier, forest from bark up, and your fires, storage, woodpiles and traps (marks) on the slab and bound maps.
    Lower quality draws symbols less exactly.
    Scratched bark fades: squares marked more than 20 game days ago drop out.
  - **Wear and touch-ups (Block, Q73; built on `claude/maps-answers`):** the stone and bark maps lose quality with age (`wear` in `data/maps.json`: stone 0.5 and bark 1.5 quality a game day, never below 10), drawn as blurred marks, pits on stone and cracks on bark.
    Hold Shift+R with one in hand (a few strokes, the off-hand free, a hammerstone or sharp edge for stone, a sharp edge for bark) to touch it up: back to the quality it was made at, and its still-visible bark squares count as freshly marked (faded ones are gone).
    The slab and bound maps don't age; dying while carrying one costs it 15 quality for good (`death_q_loss`; the touch-up can't undo it).
    Touch-ups use tools only so far: pigments wait for M5 painting.
  - **Reading it:** M opens the map in hand (or else in the off-hand) on the map screen (`MapPanel`, drawn by `MapCanvas` in each tier's look).
    The wooden slab held in the off-hand is live: it marks the ground every 4 m you walk without any action and shows as a minimap at the top right, with your arrow moving in real time.
    Other maps show your arrow where you last marked it.
  - **Arrows and co-op:** each page keeps every player's last arrow by player id, drawn in that player's colour (`player_colors` in `data/maps.json`).
  - **Art:** icons (generator `icons_maps.py`), held models for the main hand and the off-hand (`MapModels`, after Block's concept art), a look per tier on the map screen; on the ground they use the plain sheet shape for now.
    Preview: `previews/maps/maps_preview_v1.png` in the project files.
  - **Worn trails (Block, question 72; built on `claude/project-thread-1apdpu`):** the slab and bound maps also record trails (`trails` in their `records`).
    Marking sets each map square in sight from `Trails` wear: a square with at least `trail_cols` (2) columns walked bare shows a dashed trail, drawn heavier where they are packed earth, and squares in sight are set afresh so a grown-over trail drops off at the next marking.
    Merely trodden grass and a single worn spot aren't drawn.
    The live slab draws them on the minimap as you walk.
    Stone and bark maps record no trails.
  - **Not built yet:** wet or burned maps (optional later, Block), pages that turn themselves (later tiers), shared marks between players.
    Marking with paint is built (`Maps.marking_tool` falls back to a carried paint; question 156).
