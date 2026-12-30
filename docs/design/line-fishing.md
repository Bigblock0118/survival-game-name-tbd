# Fishing with a line

First draft on main (pull request FPRNUM), the third of the systems in [hand work beyond crafting](../roadmap/hand-work.md).
Block asked for it on a card (2026-12-29: "Bait, throw, time the strike, then give and pull line or the cord snaps. This widens your canoe-only choice.") and picked "Build it as planned" for the short spec the same day.
It replaces the hand line of question 3565 (b) and 4955, which was let down from a canoe and hauled in with one click.

## What the player does

Left click fishes, with a shell, bone or copper hook line in hand, or a fishing pole in hand and a hook line carried.

1. **Throw.** Hold to draw back, let go to throw: 3 m for a click, up to 9 m by hand and 15 m with a pole. One piece of the hook line's bait is used with each throw. From a boat a click lets the line straight down.
2. **Watch the float.** One to three small dips are nibbles; then it goes right under.
3. **Strike** while it is under. At a nibble it is too soon: the fish goes, the bait stays. After about a second and a half the bait is gone and the line comes in.
4. **The fight.** The fish runs and rests by turns. Pull (hold) while it rests, let go while it runs. The bar shows the strain on the cord, with a mark where it turns red.
   - Pulled too hard, the cord snaps and the hook line is lost.
   - Left slack too long while it rests, the fish throws the hook, and the line is kept.
   - Tired and close, it is landed as a carcass beside the player.

Right click brings a line in, with the bait if it is still on.
On foot with no line out, right click with a hook line still sets it as a trap.
From a canoe it hangs beside the hull, on the side looked to, and goes along as the stream carries the canoe (`HandLines.over_side`, `drift`; up to 1 m/s).
The line comes in by itself when the player walks or paddles off 5 m, takes another thing in hand or falls asleep.

- **Which fish come, and when,** is as for set lines: the water, depth, hour, season and stock (`HandLines.odds_at`), `mult` times as often. From the bank the hook lies in what water is there; from a boat it reaches the bed or 30 m.
- **Stronger fish** (their health) pull harder: perch and trout come in easily, a pike is the measure, salmon and sturgeon need patience.
- **A better made line holds more**, a pole's bend adds nearly half again, and fishing skill a little ("Fishing", raised by landing fish; it also gives longer to strike).
- **The fishing pole** is a pole shaved thin at one end with cordage lashed at the tip. It wears by one with each fish landed.

Not included: reels, flies, and new fish or baits.

## How it is built

- `LineFishing` (`scripts/gameplay/line_fishing.gd`): the line on the host, stepped each frame (`step_all`), and what `request_fish` does ("throw", "strike", "pull", "give", "in"). The line is kept in the authority's meta, not saved, so a line that is out is in the hand after loading.
- `LineFight`: the fight as numbers only, played through in `tests/smoke_line_fight.gd`.
- `HandLines`: which hook lines are fished by hand, their bait, the odds by depth and the next bite.
- `FishingHands` (player side): what left click does. A hook line fishes when the crosshair is on water or on nothing in reach; a pole also over ground, since it does nothing else.
- What others see is `players[pid]["fishing"]`: the float's place, the phase, and in a fight the strain. `FishingLineViews` draws the cord, float, rings and splashes from it for every player, and bows the pole (`FishingPole`, jointed).
- **The pole bows over toward the fish** (Block, 2026-12-29: "the pole should flex mor when pulled back with a fish on it"): its thin end turns toward the cord's line, more with the strain, so held up against a fish it bows far more than pointed at it (`FishingPole.bend`, `FIGHT_BEND`).
  Both hands are on it: it leans further forward than other tools, so the left hand has its own place (`data/motions.json` "fp_hands" "left" "tools").
- `FishCue` has the crosshair box and bar while a line is out, `FishingHints` the box before that.
- Numbers: `data/animals.json` "hand_lines" (question numbers FPRNUM01 to FPRNUM05 in `docs/questions/qFPRNUM00-line-fishing.md`).
- Checks: `tests/smoke_hand_lines.gd` (bank, pole, boxes, canoe), `tests/smoke_line_fight.gd`.
