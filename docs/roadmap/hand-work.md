# Hand work beyond crafting: systems that need more to them (plan)

Part of the plan in `ROADMAP.md`.
Butchery and the work stations are built as first drafts; nothing else here is.

## Direction

- **Asked for by Block (2026-12-29):** a plan for which other systems need more to them, now that crafting and building are worked by hand ([hands-on crafting](hands-on-crafting.md)).
- Seven systems on `main` were still a held button, one click or a menu; Block answered each one on its own card the same day.
- They are built one system at a time in the order below, each on its own branch, once a track is free (at most 3 at once) and Block or Kyle has OK'd a short spec for it.
- The hand work keeps Block's rules for crafting (questions 109101 to 109104): aim and sweep, practice makes strokes do more, and bad work lowers quality without losing the item.

## To build, in this order

The order is Claude's suggestion, the small ones that reuse the crafting hand moves first; Block set only that crop raiding comes before the farm and herd work.
Lines marked (Block) are what the card said; the ideas under them are Claude's, to be settled in each spec.

1. **Butchery follows cut lines (Block):** you follow lines on the carcass and the hide peels back; clean cuts give a better hide, ragged ones a worse one.
   - **Built:** a first draft on main (pull request 1326), to the short spec Block OK'd on a card (2026-12-29): [design](../design/butchery.md), numbers in questions 132601 to 132603.
2. **Work at stations by hand (Block):** you aim where to pound, grind or beat, and keep a steady rhythm at the spindle.
   - **Built:** a first draft on main (pull request 1333), to the short spec Block OK'd on a card (2026-12-29, "Build it as planned"): [design](../design/stations-by-hand.md), numbers in questions 133301 to 133304.
   - The card named the mortar, quern, threshing floor and spindle; the crushing stone and both spinning wheels went with them (Claude's reading).
3. **Line fishing from the bank and the canoe, with a fight (Block):** bait, throw, time the strike, then give and pull line or the cord snaps.
   - This widens question 3565 (b), where Block had the hand line used only from a canoe (`HandLines`).
   - **Built:** a first draft on main (pull request 1335), to the short spec Block OK'd on a card (2026-12-29, "Build it as planned"): [design](../design/line-fishing.md), with a float to watch and a fishing pole; numbers in questions 133501 to 133505.
4. **Farm and herd work by hand, after crop raiding (Block):** deer and boar raiding fields comes first, as already agreed ([farming and husbandry](farming-and-husbandry.md); first draft on main, pull request 1337), then sowing, binding sheaves, milking and plucking wool by hand.
   - **Built:** a first draft on main (pull request FHNUM), to the short spec Block OK'd on a card (2026-12-29, "Build it as planned"): [design](../design/farm-work-by-hand.md), numbers in questions FHNUM01 to FHNUM05.
   - Left out of the first draft: tilling, watering, feeding and eggs stay as they were; ploughs, scythes and new animals.
5. **Camp people do more than trade, without quests (Block):** learn by watching them work, hear what they need, earn a place at their fire, and have them come to you.
   - **Built:** a first draft on main (pull request CPNUM), to the short spec Block OK'd on a card (2026-12-29, "Build it as planned"): [design](../design/camp-people.md), numbers CPNUM01 to CPNUM05.
   - Learning and supply were decided in question 2262 ([settlements and trade](settlements-and-trade.md)); this puts them on the list to build.
   - Ideas: a night in their shelter or a warning about wolves for good standing; a hungry camp sends someone to ask for food in winter and remembers the answer.

## Left as it is

- **Cooking (Block, 2026-12-29):** food is put on, waited for and taken off; no turning the spit, stirring pots or kneading by hand, and the nine foods still made by holding the button stay so.
- **Healing (Block, 2026-12-29):** remedies only, as Block chose on 2026-12-18: no wounds to clean and dress.
