# Spoilage and preservation (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Simple spoilage comes in the Stone Age, with preservation right after it.

- **Spoilage:** food spoils over game days.
  - **Rate (decided by Block):** warmth and direct sunlight both make food spoil faster; cold slows it.
    Sunlight only affects food stored in the world, not food you carry (decided by Block).
  - **Stacks (decided by Block):** food of close freshness stacks on its own; bigger differences go in separate stacks, but you can still stack them by hand.
    Combining always averages the spoil times.
  - **How it shows (decided by Block):** fresh food shows its name and the time until it starts to spoil.
    Once it starts spoiling it shows as spoiled, with how far along it is (for example "Spoiled cattail root, 40%"), until it is completely spoiled.
  - **Spoiled food (decided by Block):** completely spoiled food becomes a rotten item, a separate item which can go into compost; other uses may come later.
    Boiling makes partly spoiled food usable, at lower quality (see "Boiling" under M4 Fire).
  - **Eating it unboiled (decided by Block):** eating partly spoiled food without boiling it lowers health and increases hunger.
  - **Health (decided by Block):** a new health meter from 0 to 100 comes with spoilage.
    Spoiled food lowers it now; animals, falls and injuries can later.
    It recovers slowly while you're fed, watered, warm and rested.
    At 0 you die, like the other meters.
  - **Built (first draft):** each food has a fresh life and a spoiling time in `data/items.json` (raw fish keeps 18 game hours, greens 36, cattail roots a week, leached acorn meal a month, at 10 °C).
    The rate doubles every 10 °C warmer and halves every 10 °C colder, almost stops at freezing, counts nearby fire as warmth, and is 1.5× in daylight under open sky for food lying in the world.
    Food merges on its own within 15% of a fresh life of each other.
    Eating spoiling food unboiled gives less food, costs up to 150 kcal and up to 40 health.
    Boiling it gives fresh boiled food at quality 100 minus up to 60, which scales its food value; roasting doesn't save it.
    Rotten food is a new "waste" item.
    Health recovers 1.5 an hour while fed, watered, warm and rested.
    All numbers are first-draft tuning in `data/survival.json` and `data/items.json`.
  - **Low-health stages (decided by Block):** health has stages: Unwell below 70, Sick below 40 and Gravely ill below 15.
    They lower crafting quality and, from Sick, movement speed.
    Gravely ill also stops sprinting.
- **Preservation, also in M4 (decided by Block):**
  - A drying rack (moved here from the "not yet placed" list). The same rack dries bark (decided by Block; see "Drying" under M4 Fire).
    - **Order (decided by Block):** the rack is built now for bark; drying food on it is added with spoilage, which gives it a purpose.
      (Rack built for bark; see "Drying" under M4 Fire.)
    - **Food drying built (first draft):** raw fish, raw meat, cattail roots and nettle tops hang on the rack one portion at a time and dry into dried fish, dried meat, dried cattail root and dried nettle (30, 36, 48 and 12 game hours; 1.5× faster in daylight under open sky and 1.5× by a fire).
      While drying they spoil at 0.35× the usual rate, and sunlight on a rack doesn't add to spoiling.
      Fresh food dries into fresh dried food; food already spoiling stays spoiled.
      Dried food keeps a month or more (dried cattail root about three months), weighs less, fills less and gives no water; it boils into the boiled version.
      Which foods dry, and all the numbers, are a first draft open to change.
  - Smoking food over a campfire, with racks and suitable fuel (moved here from the deferred "Storage and preservation" entry). It needs M4 fire.
    - **Built (first draft, `Smoking`):** a drying rack within 1.6 m of a burning or glowing fire smokes raw fish (16 game hours) and raw meat (24) into smoked fish and meat, which keep about two months (dried keeps one).
      Food spoils at 0.15x while in smoke.
      The fuel matters: the fire's last wood sets the quality, hardwood 100 and resinous softwood 75 (bitter, less food value).
      Other rack food still dries.
      Which foods smoke, the hours and the qualities are first-draft choices, open to change.
      Green-grass smudge smoke stays with M4.1 (grass uses).
    - **Fish frames and stockfish (Kyle, 2026-12-24):** pole frames for 20 to 60 fish, split fish and stockfish from cold drying; first draft on main (pull request 791), planned in `docs/roadmap/ocean-and-coasts.md` (stage 4).
- **Clay oven and sourdough bread (decided by Block, question 2213, 2026-12-22: the oven and bread first):** a domed clay oven heated by a fire inside, baking on its hot floor, and sourdough bread that keeps longer than flatbread.
  - **Built (first draft, PR 496, merged 2026-12-23):** `Oven` on a cold fire pit from 12 cob, dough that rises by warmth, loaves that keep 14 days (`docs/design/clay-oven-and-bread.md`).
  - **Decided by Block (2026-12-23):** the oven is cob daubed on a fire pit (question 2250); dough rises on its own with no starter (question 2251); every flour makes bread, acorn and cattail loaves denser and keeping less long (question 2252).
    2251 and 2252 are first draft on main (pull request 518).
  - **Decided by Block (2026-12-23):** the dome keeps rain off the oven's fire (question 2253); bread set in at full heat bakes as built (question 2254); roasts and flatbread bake on its floor too (question 2255); a hot oven's walls warm the air while they cool (question 2256); the first-draft numbers stay until a bread playtest (question 2257).
    2253, 2255 and 2256 are first draft on main (pull request 653; `docs/questions/q2250-clay-oven-bread.md`).
  - **Pies: later, after a bread playtest (decided by Block, question 2258, 2026-12-23).**
  - Butter churned from cream, vegetables soured in brine and sausages in gut casings were offered with it and wait until later (question 2213).
- **Store rooms (asked for by Kyle, 2026-12-24: "food spoiling add store rooms and stuff to keep food longer"):** an unheated closed room keeps stored food better than a hut, without the 5 m dig a cellar needs.
  - **First draft on main (pull request 739):** any closed room with no open gaps and no fire inside is a store room: it evens out the day by its insulation, leans toward the deep ground's cool the deeper its floor is sunk (a shallow cellar, like a pit house or a store dug into a hillside), and keeps foxes and wolves out (cellars too); the storage target box, the Surroundings panel and a new "Store rooms" field guide page say so (`StoreRooms`, `docs/design/shelters-cellars-smokehouses.md`).
  - **Decided by Kyle (2026-12-24): animals must not spawn in a store room.** Built in the same pull request: wild animals never spawn, appear with their herd or bed down inside any closed room (store rooms, cellars and shut huts).
  - Already built and kept as they are: lidded and sealed bark boxes, lined storage pits, pickling and brine jars, the raised cache, deep cellars, caves and limewashed rooms.
  - **Decided by Kyle (2026-12-24, question 4300 (a)): a fire warms the food stored in its room.** Built in the same pull request: food in storage in a closed room with a fire or embers keeps at the room's added warmth, so a cold store apart from the hut is worth building.
  - **Decided by Kyle (2026-12-24, question 4301 (a)): stores are damp or dry.** Built in the same pull request (`DampStores`): cellars, caves, deep-sunk store rooms and grass-lined pits are damp, and open storage is damp in the rain; lidded jars, sealed bark boxes, the raised cache and bark-lined pits keep dry; damp moulds dried and smoked food, grain, flour, nuts and bread faster, and keeps roots, cheese and raw meat a little better.
  - **Decided by Kyle (2026-12-24, question 4302 (b)): no mice or rats for now.**
  - Snow stores (decided by Block, 2026-12-28, question 4303 (a)): snow packed into a pit or cellar in winter keeps it near freezing, melting away over weeks with the outside warmth; first draft on main (pull request 1080), packed in at the store as Block picked (question 108001, `docs/design/snow-stores.md`); meltwater makes the store damp, and a bigger cellar is to need a least amount of snow before it cools (Block, questions 108002 and 108003, 2026-12-29; the minimum is not built yet).
  - Open, with recommendations (questions 4304 and 4305): a raised granary, and the first-draft numbers.
  - Next: Block's review, then a food playtest.
- **Later:** cellars come with M5 building (see "M5: Building"), built as rooms that meet a cellar's criteria; smokehouses are built the same way (decided by Block, 2026-12-16).
  Cleanliness is designed (see "Food cleanliness") but not yet placed.

Where it goes (decided by Block): spoilage comes with food, so it arrives with M4 foraging, before M5's cellars, which need it.
Preservation follows right after it, within M4 (decided by Block).
