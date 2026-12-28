# Easing the early game (Block's playtest, 2026-12-19; branch `claude/project-thread-sm577a`)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block's playtest notes of 2026-12-19 said the food and hunger system was too punishing early on, the first fire was too hard to make, the first day shouldn't rain, and the early hints should be more direct and guide the player through the first night.
Picking up placed items, choosing what to take from a woodpile, in-world knapping and animal sounds are other threads.
Every number below is tuning that can change after the next playtest.

- **Hunger (decided by Block, 2026-12-19: the "realistic digestion set" on a card; built, first draft):**
  - The stomach empties at 30 bulk a game hour (was 15), a full meal in about 3 game hours like a real stomach, so raw cattail roots alone can cover a working hour.
    Before, even unlimited raw roots let in about 64 kcal an hour while work burned about 95.
  - Being just "Hungry" no longer stops health recovering; Very hungry and Starving still do.
  - Nutrient groups fade at 0.4 an hour (was 0.8): low after about 2.5 game days from the start instead of 1.3.
  - Cattail roots carry about their real energy: 100 kcal raw (was 60), and everything made from them scaled the same way.
  - Also from Block's notes ("hunger is too fast"): a new game starts with a full belly (3,000 kcal, was 2,400) and "Hungry" starts below 1,200 kcal (was 1,500).
  - **Calories drain slower (asked for by Block, 2026-12-19):** 35 kcal an hour resting (was 50), 30 more working (was 45), 30 more shivering (was 40).
  - Raising meat and fish toward their real energy was offered and not chosen in the digestion set.
  - **Meat and fish energy (decided by Block, 2026-12-19, question 760):** after a playtest with the new burn, raise meat, fish, fat and marrow part way toward their real energy (somewhere between today's third and real values; the number is picked from the playtest).
- **First fire (asked for by Block, 2026-12-19; built, first draft):**
  - Two dry sticks make a fire drill (recipe `fire_drill_sticks`: the hearth board split from the second stick with a flake), so the first fire no longer needs a knapped hand axe and a dead log; the raw timber recipe stays.
  - Fire drills last four times as long (Block: "low durability of fire starters"): 600 strokes at quality 50, about 15 fires with fresh birch bark (bow drill 1,200).
  - Damp wood (Block: "fire not starting because of wood moisture"): green or punky wood on burning kindling catches after twice the usual kindling time, smoky and cool; it still never catches from tinder or embers alone, and the drill still needs dry wood.
  - Mullein leaves make very dry tinder (90%).
  - **Sticks as fuel (decided by Block, 2026-12-19, question 761; built, first draft):** once a fire is going, thick dry sticks count as fuel, so a fire fed only sticks reaches the fuel stage and full heat (`data/fire.json` `fuel_once_going`, `Fires.going`); sticks on tinder or new kindling are still kindling, and each lasts only minutes.
- **A dry first day (asked for by Block, 2026-12-19; built):** no rain or snow before 06:00 on day 2, the weather fading back in over the morning; never overcast until then.
  Asked for again by Block on 2026-12-28 ("No rain until the first morning, so a new player's first fire doesn't go out before they understand it"), and already met by this.
- **A good start spot (asked for by Block, 2026-12-28):** "Always begin close to water, sticks, tinder and shelter materials."
  A new world keeps the seed's first clear grass when all of it lies close, and otherwise starts at the nearest spot within 48 m that has it; land generation and saved worlds are unchanged (`docs/design/new-world-start.md`).
  First draft on main (pull request 1053).
- **Direct hints through the first night (asked for by Block, 2026-12-19; built, first draft):** the early hint lines say what to do and which key does it; raw timber comes after the first fire; from 15:00 the steps to a fire start with "Before dark:"; once a fire is lit and before a shelter, at night the hint says to go back to the fire, load it before sleeping, or sleep beside it (Z).
  The third start tip says to have a fire by dusk and sleep beside it.
  - **Fires while sleeping (decided by Block, 2026-12-19, question 762):** leave it as built: a fire burns at its usual rate while time runs fast in sleep, and loading it first is the player's job.
- **Exhaustion and six-hour sleep (asked for by Block, 2026-12-20; built, first draft; branch `claude/project-thread-ud3khr`):**
  - Tiredness is labelled exhaustion everywhere the player sees it: the HUD meter (was "Rest"), its stages (Mildly exhausted, Exhausted, Severely exhausted; were Tired, Very tired, Exhausted), the field guide page "Sleep and exhaustion", the sleep screen and the messages.
    The data keeps its `fatigue` key and the vitals keep `awake`, so saves and co-op are unchanged.
  - Six hours of sleep reset it fully, from any amount: the pace is set when you lie down (`full_rest_hours` 6, never slower than a 16-hour day, `full_rest_floor_h`), and Kyle's better beds still shorten it (mat 4.8 h, bedroll 4 h).
    Before, each hour asleep took away 2 hours, so a 16-hour day took 8 hours and a collapse at 48 hours took 24.
  - Open: questions 1170 and 1171 (whether the six hours count on the bare ground or on a bed, and the pace of a broken sleep).
- **M6 fire maintenance follow-up (Block, 2026-12-22; Claude Code, PR 495):** fire burns out too quickly in play.
  Block's choices for twice-longer wood burn time, longer and banked embers, visible fuel/low-fire feedback and bulk refuelling are in `docs/questions/q2300-fire-upkeep.md` (questions 2300 to 2303); see [M4 fire and foraging](m4-fire-and-foraging.md).
  All four are a first draft on main (pull request 495).
  Verify the result in the same co-op first-night playtest as [storage](storage-and-carrying.md).
- **The path to night 3 (gaps found by Grok's read-only review, 2026-12-24; handed out for Block and built by Claude Code, first draft on main, pull request 673):** hint, guide and small UI fixes, no balance changes.
  The third start tip says to hold E at the stream to drink (drinking is hold E); the ladder gets a hafted tool step in parts, cordage first; the shelter lines no longer ask for rafters or cordage a narrow reed-thatched hut doesn't need, name pole uprights and ask for a door; the night lines name Shift+right-click, banking with a spade and leaf litter; "Your first day" links "First shelters" and says what needs cordage.
  The journal leads with the ladder's step, so a side find no longer hides it, and the Tab panel spells out the status badges, whose tooltips could never be hovered.
  Decided (Block, 2026-12-24, questions 3880 to 3882 in `docs/questions/q3880-night-3-path.md`): the hafted tool step comes before the shelter, the journal shows the ladder's step first and then what the newest find could become, and the Tab panel lists the badges while the chips can be hovered, all as built.
- **Hammerstones struck from bank cobbles (decided by Block, 2026-12-25):** "The hammerstone should be made by striking a hard stone on a rock to shape instead of being a separate stone in the world to make early game easier to understand."
  The banks lay cobbles that are knapping stones, the same item as the chert and the other stones (Block, 2026-12-25: "make the round stones the same item as the other stones"); one laid on solid rock and struck by hand becomes a hammerstone; only hard stones count (Block, on a card: "Only hard stones": granite, quartzite and basalt, limestone refused as too soft).
  Chert, flint, quartz and obsidian are refused as too brittle to be struck into one, limestone doesn't knap, and granite knaps to a rougher edge (Block, 2026-12-26, chose "Granite too, poorer" after his playtest).
  Raw-stone recipes take a granite, basalt, quartzite or limestone cobble, and hot stones any knapping stone.
  The hammerstone looks shaped from the cobble (Block, 2026-12-25: "hammerstones should be clearly refined frome the stone shape"): a squat loaf with flat, pale striking ends, where the cobble is a smooth egg.
  First draft on main (pull request 870; `docs/report/2026-12-25-bank-cobbles-and-start-tips.md`).
- **Making a hammerstone by just hitting rock (decided by Block, 2026-12-28; replaces laying the cobble down and choosing the recipe):** "Holding a hard cobble, left click on rock or a boulder. No crafting key and no list."
  "Each hit gives a crack, some chips and a change in the stone's shape, and about four hits finish it."
  A soft cobble teaches: "Limestone crumbles with 'Too soft. Try a harder, heavier stone.'"
  The crosshair on rock says "Strike to shape a hammerstone", and "a few hard cobbles always lie near the start, close to bare rock".
  As built: the prompt shows every time a hard cobble is held, not only the first; a new world lays three granite cobbles by the bare rock nearest the start, and where none shows within 24 m it sets a small granite boulder there.
  First draft on main (pull request 1050; `docs/report/2026-12-28-hammerstone-strike.md`); Block OK'd the look of the strike stages (2026-12-28).
- **Blade flakes, a handle and pressure flaking (decided by Block, 2026-12-25):** "flakes should have a more blade shape, be able to add a handle, and use a pressure flaker to make a higher quility".
  Sharp flakes are drawn as long, narrow blades; carrying a pressure flaker while striking them adds an optional retouch that raises their quality, as for points and scrapers.
  The handle is the stone knife (a flake set in a slotted stick), which now holds with glue alone or cordage alone, both together best (Block, on a card: "Glue or cordage, either").
  First draft on main (pull request 870).
- **A reason for every failed try (decided by Block, 2026-12-28):** "When a craft or placement doesn't work, say what's missing, such as 'needs cordage in your other hand'."
  Most refusals already said why; the gaps were hold R with hands that join nothing (silent) and a right click with a part that isn't placed (a line about selecting a block).
  Both now say what is missing or how the part is used (`CraftWhy`).
  First draft on main (pull request 1052; `docs/report/2026-12-28-craft-why.md`).
- **Next step:** Block plays the first day again, then meat and fish energy is raised part way (question 760).

## Start steps that show what they need (asked for by Block, 2026-12-28)

Block chose three of six suggestions for this pass (the other three are built in their own pull requests).
First draft on main (pull request 1054); design in `docs/design/progression-hints.md`.

- Soft outlines on what the current step needs, which can be turned off (decided by Block).
- Pictures and keys in the tips, so there is less to read (decided by Block).
- A more exact tip after a few minutes without progress, such as which way to look (decided by Block).
- The outlines and the direction lines are one switch, off by default, and the tips say where to find it (decided by Block, 2026-12-28).

Block OK'd the look (2026-12-28).
The cards for steps 2 and 6 follow the hammerstone striking and the earth-wall shelter of pull requests 1050 and 1051.
