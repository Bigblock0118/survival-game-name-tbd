# Fire upkeep: how long fires burn, and options (2026-12-22)

Asked for by Block (2026-12-22): "Fire doesn't last long enough. The player should be able to keep a useful fire going without constantly stopping what they're doing to feed it. The goal isn't an endlessly burning fire. It's making fire maintenance feel reasonable instead of like a chore."
This is an investigation only: nothing in the game changed.
Numbers are from `main` at 9e41a1b (`data/fire.json`, `data/materials.json`, `data/items.json`, `scripts/gameplay/fires.gd`).
The choices are questions 2300 to 2303 (`docs/questions/q2300-fire-upkeep.md`).

## Earlier fire decisions this keeps

- Felt warmth `felt_mult` 2, the warm-back-up rate and the 2 m / 6 m reach (Block, questions 1100 to 1102).
- A campfire in its pit never spreads (Kyle, question 521); Block's wish for pits to spread stays open as question 1130 until both agree.
- Wind-blown embers at their first-draft numbers (Block, question 1132).
- Thick dry sticks burn as fuel once a fire is going (Block, question 761), drills that last about 15 fires, damp wood that catches on burning kindling (Block, 2026-12-19).
- Rain puts out an uncovered fire (Block), ash chokes a fire at 2 kg (Block).
- No earlier decision set how long wood burns, so nothing here reverses one.

## How burning works now

- A piece burns `weight × hours_per_kg (0.5) × ref_burn_rate (50) / burn_rate` game hours (`Fires.piece_hours`).
  The species' `burn_rate` trait sets it: oak 35 (slowest), elm and yew 45, birch 50, hazel 55, willow 65, pine 70, spruce 75; charcoal 22.
  The wood's condition changes its heat (green and rotten burn cooler) but not how long it lasts.
- One game hour is 2 real minutes (`GameClock.REAL_SECONDS_PER_DAY` 2,880), so a fire burns about 2 kg of birch a game hour, which is a real campfire's rate, but that is 1 kg every real minute.
- Wind in the open burns it faster: up to 1.5 times at full wind (`Wind.fire_mult`, `fire_per_ms` 0.03).
- Once a fire is on fuel, every piece put on it catches at once and adds its hours, with no limit (`max_pieces` 16 only limits wood waiting unlit), so a fire can be loaded for as long as the wood carried allows.
- Wood goes on one piece per right-click; only charcoal goes on by the handful (6).
- When the wood is gone the fire falls to embers for `embers_hours` (1 game hour, 2 real minutes; 1.5 on shale paving, 2 on fireclay bricks).
  Dry wood put on embers brings it back without drilling; after that it is out, and a new fire needs tinder, kindling and the drill again.

## Burn time of one piece (game minutes; real seconds are twice the number)

| Piece (weight) | Oak | Elm, yew | Birch | Hazel | Willow | Pine | Spruce |
|---|---|---|---|---|---|---|---|
| Kindling (0.25 kg) | 11 | 8 | 8 | 7 | 6 | 5 | 5 |
| Firewood (0.375 kg) | 16 | 12 | 11 | 10 | 9 | 8 | 8 |
| Stick (0.4 kg) | 17 | 13 | 12 | 11 | 9 | 9 | 8 |
| Raw timber (3 kg) | 129 | 100 | 90 | 82 | 69 | 64 | 60 |

A handful of charcoal (6 pieces, 0.3 kg) burns 20 game minutes.

## Does it fit the work of getting the wood?

- **Raw timber is a fair trade.** A dead fallen log (0.1 to 0.18 m radius, 2.5 to 5 m long, dry from day 1) gives 5 to 10 lengths of raw timber, each 8 to 12 axe swings (`Gathering.buck_needed`; about 7 to 10 real seconds with a hand axe).
  So about 10 real seconds of chopping buys 3 real minutes of birch fire, and one log is 15 to 30 real minutes of fire.
  A stack of 4 (one slot) is 6 game hours of birch, 12 real minutes.
- **Sticks and firewood are where it turns into a chore.** A stick or a piece of firewood lasts 11 or 12 game minutes, about 22 to 24 real seconds, so a fire fed on them needs a right-click every 20 to 30 seconds, or a pile of 25 to 30 of them for 10 real minutes away.
  The first nights are fed on sticks, since raw timber needs an axe.
- **Splitting gains no burn time.** Splitting raw timber into firewood keeps the same weight (and the offcuts burn as kindling), so the swings spent splitting buy quicker seasoning and quicker catching, but not a longer fire; one raw timber becomes 8 clicks of firewood instead of 1.
- **A whole night is a lot of wood.** From 19:00 to 07:00 is 12 game hours: about 24 kg of birch, 8 raw timber or about 60 sticks or pieces of firewood.

## Can a player leave a fire to work nearby?

- With raw timber, yes: 4 lengths keep it going 12 real minutes while knapping, carving or chopping nearby, and its warmth reaches 6 m.
- With sticks or firewood, not really: a handful is gone in a couple of real minutes.
- When it runs out there is little slack: the embers last 2 real minutes, then the whole lighting has to be done again (tinder, kindling, drill).
  That is the part that most feels like a punishment for walking away.
- Asleep, time runs 10 times faster, so the same wood is gone ten times quicker in real time; a cold sleeper does wake, so this is a warmth problem, not a hidden death.

## Does the fire show how much fuel it has?

- Only in the target box, when the crosshair is on it: "Burning well (1 h 30 min of wood left)", or "Embers (dying in 45 min)".
- The fire's model and light change by stage (laid, tinder, kindling, burning, embers), not by how much wood is left, so a fire about to fall to embers looks the same as one loaded for the night (`FireModels.parts`, `Fires.light_m`).
- The only warning is the message when it has already fallen to embers ("Put dry wood on it soon"), to players within 12 m.
- Three small mismatches in the text:
  - "dying in" ignores a shale or brick hearth (`Fires.describe` uses `embers_hours` without `BrickHearths.embers_mult`), so it says 1 hour where the embers last 1.5 or 2.
  - The "of wood left" time leaves out wood laid on but not yet caught (`Fires.hours_left`, used by the first-night hints, counts it).
  - It doesn't say that wind is burning it faster, so in a strong wind the time shown runs out up to a third sooner.

## What would help most

1. **Thick wood burning longer per kilogram** (question 2300): the realistic rule that a big log burns slower than the same weight split small, which also gives a choice between splitting (lights fast, burns fast) and loading whole timber (for the night).
2. **Slack when it runs low** (question 2301): embers that last a few game hours, and banking a fire under its own ash, the old way to keep coals overnight, so walking away costs warmth, not the whole lighting.
3. **Seeing the fuel** (question 2302): the wood drawn in the fire shrinking as it burns, the flames and light dropping when it is low, a "burning low" warning before it falls to embers, and the box text fixed.
4. **Fewer clicks** (question 2303): Shift with right-click puts a whole stack on.

What keeps it from being an endless fire: every hour still costs wood that has to be cut and carried (a night still needs a fallen log's worth), wind and rain still take their toll, and ash still chokes a fire that isn't cleared.

## Built from Block's answers (2026-12-22)

Block answered all four on cards the same evening; built as a first draft on the same branch (pull request 495).

- **Question 2300, (b):** `hours_per_kg` 0.5 to 1.0, so every piece burns twice as long: a birch stick or piece of firewood about 24 game minutes (48 real seconds), raw timber 3 game hours (6 real minutes), oak timber about 4 h 20 min.
  A 12-hour night now takes about 4 lengths of birch timber or 30 sticks.
  Kilns, pit firing and smelting count hours of fire, so they now need half the wood.
- **Question 2301, (a):** `embers_hours` 1 to 3 (4.5 on shale paving, 6 on fireclay bricks).
  A wooden spade held on embers with ash in the pit banks them (`Fires.bank`): 8 game hours, a tenth of the embers' warmth, 0.6 m of light, no glow drawn; dry wood relights the fire.
  The spade used to refuse embers ("Let the embers go out first"); it still digs out ash only from a cold pit.
- **Question 2302, (a):** `Fires.fuel_band` (well loaded from 2 game hours, nearly gone under 15 minutes) sets the look: a teepee of charred wood on a well-loaded fire, no logs and flames half as tall when nearly gone, its light 0.6 as far.
  One "The fire is burning low" message at 15 game minutes left, to players within 12 m.
  The target box now says how loaded it is, the time at the wind blowing now, the weight burning (`Units.mass`), the weight and time of wood waiting, and the right embers time on a hearth; the message when it falls to embers says how long they last and that it can be banked.
- **Question 2303, (a):** Shift with right-click (the target's existing Shift flag) puts the whole stack in hand on, up to what the fire holds unlit; the right-click line says "(Shift: the whole stack)" when holding more than one.
- Tests: new step `smoke_fire_upkeep` (24 checks); `smoke_copper_path` waits up to 24 game hours (was 12) for its pit-firing fire to burn out, since 3 oak timbers and the embers now take about 17; `test_m4_fire_pit`'s "spade won't touch glowing embers" check now checks banking; the target hint golden file was written again (only fire lines changed: 176 looks, all the new text).
