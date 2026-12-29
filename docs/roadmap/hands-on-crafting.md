# Hands-on crafting (asked for by Block, 2026-12-28)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

**Asked for by Block (2026-12-28):** "work on ways to make all crafting an actual player process beyon just clicking".
Earlier the same day, about forging: "forging also needs actual in world crafting not just click through steps".
It carries on an older plan of Block's: crafting was to move from patterns to actions once the core systems were there ([follow-ups](follow-ups.md), "Follow-ups from M2").

## Status

- **Decided (Block, 2026-12-28, on a card, question 109101):** a piece is worked by aiming at the places that need work and sweeping over them; each one changes as it is worked, in the same time as now.
- **Decided (Block, 2026-12-28, on a card, question 109102):** as a skill grows, one stroke covers two or three places, so making the same thing again is quick but still done by hand.
- **Decided (Block, 2026-12-28, on a card, question 109103):** bad work only lowers the quality and never loses the piece; knapping can still break, as now.
- **Decided (Block, 2026-12-28, on a card, question 109104):** big things such as racks, boats and mills are put up part by part where they will stand, and several players can work on one; small things are still made on the ground.
- **Partly built:** slice 1 (below), 18 crafts of the first day, is a first draft on main (pull request 1091), handed to Block as a test build with pictures ("looks good", 2026-12-28): [design](../design/hand-moves.md), [report](../report/2026-12-28-hand-moves.md).
- **Partly built:** slice 2, 106 hide, leather and cloth crafts, is a first draft on main (pull request 1127): [report](../report/2026-12-28-hide-moves.md).
  Block answered the first slice's test build, asked whether hides, clay and grinding should work this way too, with "looks good" (2026-12-28).
  Block OK'd its look and asked for it to go in and be played from main ("Merge it, and will test from main build. Then begin the clay systems.", 2026-12-28), so how it plays is still to be tried.
- **Partly built:** slice 3 starts with clay (asked for by Block, 2026-12-28: "Then begin the clay systems"): 37 crafts mixed, pressed, cut and built from clay, a first draft on main (pull request 1133): [design](../design/clay-forming.md), [report](../report/2026-12-28-clay-moves.md).
- **Decided (Block, 2026-12-28):** clay forming works like the coil pots, laid piece by piece and smoothed in, not swept over from mark to mark: "The coil cost system worked well, can we do something similar with other clay forming, it's hard to tell from pictures but this looks a bit confusing."
  Shown the coil-style version as a video and a test build, Block answered "That looks good" (2026-12-28).
- **Decided (Block, 2026-12-28, on a card):** paint, pitch and glue are built as the short plan below says ("Build it as planned"), scorching included.
- **Partly built:** the rest of slice 3, those 18 crafts, is a first draft on main (pull request 1173): [design](../design/pitch-and-paint.md), [report](../report/2026-12-28-pitch-moves.md).
  Pitch, tar, salve and paint had no quality to lower, so bad work gives a poor batch that works less well: picked by the project's coordinator (a Claude session); Block can change it.
  Shown a video and test build 11 with that in it, Block answered "that looks good" (2026-12-28).
- **Decided (Block, 2026-12-28, on a card):** stone, bone and metal are built as the short plan below says ("Build it as planned"): stone and bone first, then copper and bronze, each with a video and a test build before it is asked to merge.
- **Partly built:** the first half of slice 4, 71 stone, bone, antler, shell and tusk crafts, is a first draft on main (pull request 1196): [design](../design/stone-and-bone.md).
- **Partly built:** the second half of slice 4, 37 copper and bronze crafts, is a first draft on main (pull request 1196): [design](../design/copper-by-hand.md).
  Shown videos and test build 13 with both halves in it, Block answered "this looks right" (2026-12-28, evening).
- **Decided (Block, 2026-12-28, evening, on a card):** slice 5, big things put up part by part, is built as planned ("Build it as planned"): racks and boats first (13), then machines (33), each with a video and a test build before it is asked to merge.
- **Partly built:** the first half of slice 5, 13 racks and boats, is a first draft on main (pull request 1282): [design](../design/building-big-things.md).
- **Partly built:** the second half of slice 5, machines and mills, is a first draft on main (pull request 1304), same design file.
  It is 40 rather than the plan's 33: the bucket elevator, threshing drum, rope walk jack, sorting gate, bin trip, copper clutch and pulley block are the same kind of thing and had been missed in the count.
- **Decided (Block, 2026-12-29, on a card):** the last small crafts are built as the short plan below says ("Build it as planned"): soft things first (71), then wood and tools (51), each with a video and a test build before it is asked to merge.
- **Partly built:** the first half of those, 71 soft things, is a first draft on main (pull request 1312): [design](../design/soft-things.md).
  With it badly mixed cob, mortar, plaster and limewash become a poor batch that goes on slower and uses up no more, which closes the gap slice 3 left.
  Shown the video and test builds 18 and 19 with it in, Block answered "Those are good" (2026-12-29).
- **Built:** the second half, 53 wood and tool crafts and mendings, is a first draft on main (pull request 1319): [design](../design/wood-by-hand.md).
  It is 53 rather than the plan's 51.
  Shown the video and test build 19 with it in, Block answered "Those are good" (2026-12-29).
- The rest under "Proposed" is not decided.
- The questions behind these answers, 109101 to 109104, are in [`docs/questions/q109100-hands-on-crafting.md`](../questions/q109100-hands-on-crafting.md).
- Tuning numbers built for slice 1 are questions 109105 to 109107, for slice 2 questions 112701 and 112702 ([`q112700-hide-moves.md`](../questions/q112700-hide-moves.md)), for clay questions 113301 and 113302 ([`q113300-clay-forming.md`](../questions/q113300-clay-forming.md)), and for pitch and paint questions 117301 and 117302 ([`q117300-pitch-and-paint.md`](../questions/q117300-pitch-and-paint.md)), and for stone and bone questions 119601 and 119602 ([`q119600-stone-moves.md`](../questions/q119600-stone-moves.md)), and for racks and boats questions 128201 to 128203 ([`q128200-build-sites.md`](../questions/q128200-build-sites.md)), as built until a playtest.
- Tuning numbers for the soft things are questions 131201 and 131202 ([`q131200-soft-things.md`](../questions/q131200-soft-things.md)).
- Next step: none here; butchery and work at stations are planned in [hand-work.md](hand-work.md), and the 9 foods stay a held button (Block, 2026-12-29).
  What Block finds when playing slices 2 and 3 from main is fixed alongside it.
- Still to come with the big water mill, which is not on main yet: an outline over several blocks with a flume whose length depends on the site, the head of water checked at the first right click, and a facing side for the drive.

## Where crafting stands (counted on main at cc6a5987, 2026-12-28)

`data/recipes.json` has 481 recipes.

- 52 are already done by aiming at the piece: 17 knapped or carved outlines, 21 weaves and cords, and 14 coil pots.
- The other 429 (410 step recipes and 19 repairs) have 1,057 steps, and every one of them is worked the same way: look at the piece and hold the left mouse button (or R, in the hands) until the count runs out.
  The piece doesn't change until the step ends, where the player aims makes no difference, and grinding, sewing and tying feel the same.
- The middle recipe takes about 9 seconds of work and nine in ten take under 20; the longest, a ground axe head, takes 68.
- Forging's steps are being replaced by real smithing moves in pull request 1089 and are left to it.

So the time spent is mostly fine; what is missing is that the player decides and sees something with each stroke.

## Proposed: one set of hand moves that every recipe uses

Writing 429 crafts by hand would never be finished or stay consistent.
Instead each step's verb picks one of a few moves, and the move works on the piece's own model.

- A step shows **work spots** on the piece: the places that still need doing.
  The player aims at one and works it, and that spot changes at once: bark comes off, a wrap of cord appears, the skin goes pale where it was scraped.
- A step with 10 swings today has 10 spots, so it takes the same time as now.
  Balance, tool speed, skill and wear stay as they are.
- Where the player works matters: each move has one simple thing to get right (below).
- The next good spot is always marked, so nobody has to guess, and holding the button while sweeping along the piece keeps working. It is not one click per spot.

| Move | Steps today (about) | What the player does | What there is to get right | What they see |
| --- | --- | --- | --- | --- |
| Cut: whittle, hew, split, trim | 310 | Sweep the blade along the wood or the marked line | Work along the grain, away from the end already thinned | Shavings fall, pale wood shows, the point forms |
| Tie: lash, bind, lace, sew, twine | 205 | Go round the joint, or from hole to hole along the seam | Follow the order; a skipped hole or wrap is a loose spot | Each wrap or stitch appears and pulls tight |
| Fit: lay, seat, peg, fold, press | 170 | Put each part where its outline shows | The right part in the right place, turned with R | The thing stands up part by part |
| Strike: chip, hammer, drive, crush | 140 | Hit the marked place | Hit high spots and wedges square, not the thin edge | Chips fly, the wedge sinks, the crack runs |
| Rub: scrape, grind, stretch, brush | 115 | Sweep back and forth over the whole face | Cover all of it; staying on a finished patch wears it thin | The worked patch changes colour and spreads |
| Mix: knead, tread, mash, stir | 55 | Stir round in the pot, or step on the heap to tread it | Stop when it is even; too wet or dry shows in its colour | Colours blend until it is one |
| Heat: warm, melt, dip | 20 | Hold the piece over the fire and lift it off | Lift it when it shines, before it smokes | It softens, shines, then smokes |

The numbers come from sorting each step by its verb and tool, so they are close, not exact.

### What a few crafts would be like

- **Stake:** sweep a flake down one end of the stick; bark peels where the blade passes and the point forms.
- **Stone axe:** carve the socket where it is marked, push the head in, then wind the cord: each sweep across the joint lays one wrap, crossing over and under the head.
- **Wolf pelt:** the skin lies flesh side up; scrape every patch until it is pale, then brush it.
- **Fur cloak:** cut along the drawn line, then sew from hole to hole down the seam.
- **Cob:** pile the clay, sand and grass and walk on it until the colour is even.
- **Drying rack:** set four poles where their outlines stand, lay the bars across, and lash each corner.

### Keeping it from getting tedious

Block has said crafting in the world must not feel cumbersome (2026-12-26), so these hold for every move:

- No craft takes longer than today.
- No precise clicking: a sweep near a spot counts, on a mouse and on a controller.
- No timing bars or pop-up mini-games; everything is read from the piece itself.
- Making the same thing again gets quicker: a practised stroke covers two or three places (question 109102).

## Paint, pitch and glue (rest of slice 3; plan approved by Block, 2026-12-28)

The short plan as Block approved it, before it was built (Block's rule, 2026-12-28: "approved short spec first").
It covers 18 crafts, and follows clay: one gold place at a time, left click does it, right click finishes it where there is something to finish.

| Crafts | What the player does | What can come out worse |
|---|---|---|
| Spruce, ochre and beeswax pitch, resin salve (4) | Push each resin lump to the fire's side of the stone, where it turns from dull to shining; then fold in the ash, ochre, wax or fat until it is one colour | Working a lump that already shines scorches it |
| Birch tar (1) | Roll each bark roll up, then scrape the black tar off the stone, strip by strip | A strip skipped leaves tar behind |
| White, red, green and black paint (4) | Grind the powder into the fat in rounds on a flat stone, and the colour spreads until no pale streaks are left | A streak left in |
| Bark box, container, tub and bucket, log pail (5) | Fold each side up along its line, pierce and stitch from hole to hole, then run pitch down each seam in a dark, shining line | A skipped hole or a gap in the seam |
| Arrow, dart, sickle, tooth chisel (4) | Scrape or carve, seat the point, dab warm pitch on the joint, then bind it over | A bare spot in the glue or a skipped wrap |

- Worse work only lowers the quality, and nothing is lost (question 109103).
- Nothing is timed: a lump scorches when it is worked again after it shines, not because a clock ran out.
- Each craft takes the time it does now, and practice lets one click cover two or three places (question 109102).
- Recipes, amounts and saves stay as they are.
- Left for later: metal tools, whose glue step goes with their grinding in slice 4, and jam and honey bread, which are cooking.
- It comes to Block as a short video and a test build before it is asked to merge.

## Stone, bone and metal (slice 4; plan approved by Block, 2026-12-28)

The short plan as Block approved it, before it was built (Block's rule, 2026-12-28: "approved short spec first").
It covers 108 crafts in two pull requests, stone and bone first (71), then copper and bronze (37).
The player holds left click and goes from mark to mark, as with hides; one place shows in gold at a time where order matters.

| Crafts | What the player does | What can come out worse |
|---|---|---|
| Stone moulds (15) | Chip along the drawn outline until the hollow is open, then rub the hollow until it is smooth | A hollow left rough |
| Querns, mortars, anvils, millstones, stone blocks, slates and other slabs (20) | Knock off each high spot, which stands up from the face; then rub the face until it is even | Going on chipping a place that is flat already leaves a dent |
| Ground axe and adze heads (2) | Knock the ridges down, rub both faces from dull to polished, then draw the edge along the wet slab | A patch left dull, an edge skipped |
| Flakes, scrapers, points and re-edged stone tools (13) | Strike or press along the edge, one small flake after another | A skipped place leaves the edge uneven |
| Bone, antler, shell and tusk (21) | Groove or whittle along the line, then rub the tip and barbs sharp on the stone | A barb or patch left rough |
| Copper and bronze tools (14) | Hammer along the cast edge from one end to the other, rub it bright, then seat the head, dab pitch and bind it | A dull place on the edge, a skipped wrap |
| Nails, wire, awls, hooks, beads and the copper pot (11) | Hammer along the piece, which grows longer or thinner under each blow | A thick place left in |
| Re-edging copper and bronze (12) | Hammer the blunt places thin again | A blunt place left |

- Worse work only lowers the quality, and nothing is lost (question 109103).
  Knapping a stone to its outline stays as it is and can still break; this slice only covers the steps after it.
- Copper going brittle from too much hammering stays as it is, counted in blows as now.
- Each craft takes the time it does now, and practice lets one stroke cover two or three places (question 109102).
  The longest are the ground axe and adze heads, about a minute each: rubbing goes on while the button is held, so it is a sweep, not 48 clicks.
- Recipes, amounts and saves stay as they are.
- Left out: hot iron and copper on the anvil, which has its own hand smithing (pull request 1089), and mills, carts and other big things, which are slice 5.
- Each half comes to Block as a short video and a test build before it is asked to merge.

## Big things put up piece by piece (slice 5; plan approved by Block, 2026-12-28)

The short plan as Block approved it, before it was built (Block's rule, 2026-12-28: "approved short spec first").
It covers 46 things in two parts, racks and boats first (13), then machines (33).

### How it plays

1. Hold the first part (a pole for a fish frame, a beam for a mill) and pick the thing from the list, as now.
2. A see-through outline of the whole thing shows on the ground where you look, green where it can stand and red with the reason where it can't. Right click starts it there.
3. The next part's place shows in gold. Hold that part and right click to set it in.
4. Hold left click and go from mark to mark to fix it: lash the joint, drive the peg, sew the hide. These are the moves the small crafts use already.
5. When the last part is fixed, it stands there and works.

| Things | What the player does | What can come out worse |
|---|---|---|
| Drying, clothes and tool racks, three fish frames, raised cache, compost bin, loom (9) | Stand each pole up, lay the bars across, wrap each joint | A skipped wrap |
| Hide boat, travois, sledge, cart (4) | Lay the long poles, bend the ribs in one by one, stretch and sew the hides, grease the seams | A gap in a seam, a loose lashing |
| Press, mills, wheels, shafts, gears, belts, chutes, hammers, saw and other machines (33) | Hew or cut each part where it lies, set it in its place, peg it | A rough part, a loose peg |

### Rules

- Several players can work on one at once, each on a different part.
- An unfinished one stays where it is and is saved. E takes the last part back, and you get back exactly what went in.
- Worse work only lowers the quality, and nothing is lost (question 109103).
- Practice lets one stroke cover two or three places (question 109102). Each thing takes about as long as now.
- Recipes and amounts stay as they are.
- A finished one can still be picked up whole and set down somewhere else, as now.
- Things you already own, or buy from traders, are set down as now.

### Order

1. Racks and boats (13), with a video and a test build.
2. Machines (33), with a video and a test build.

Left for later: about 130 small crafts that are still made by holding the button (baskets, nets, planks, doors, shields, bows, and pelts added to the game since the hides were done).
Most can use moves that exist already.

## The last small crafts: short plan (2026-12-29)

Approved by Block on a card (2026-12-29, "Build it as planned").
On main today, 131 crafts are still made by holding the button until a count ends.
This covers 122 of them in two parts: soft things first (71), then wood and tools (51).
After it, the 9 foods are the only crafts from the list that are still a held button.

### How it plays

Nothing new to learn: hold left click and go from mark to mark, and one place shows in gold where the order matters.

#### Part 1: soft things (71)

| Crafts | What the player does | What can come out worse |
|---|---|---|
| Wolverine, marten and squirrel pelts and clothes, rain cape, padded tunic, hide armour (22) | The same scraping, cutting and stitching as the other hides; the tunic is quilted row by row, the armour laced plate by plate | A patch not scraped, a skipped hole |
| Baskets, nets, fishing lines, bowstrings, ropes, bead strings (22) | Go round or along, knot by knot, and the basket or net grows as you go | A skipped knot sits loose |
| Bark bowls, baskets, pouches and hive, bladder flask, stomach bag, bark map (7) | Fold each side up along its line, then stitch from hole to hole | A skipped hole |
| Thatch, bedding, tinder, grass brush, moss dressing (16) | Pull the handful into shape in two or three strokes, then tie it | A loose band |
| Clay moulds for spear, dagger, halberd and sword (4) | The same as the other clay moulds | A hollow left rough |

Part 1 also closes a gap from the clay work: badly mixed cob, mortar, plaster and limewash becomes a poor batch, as pitch and paint do.
Today rough work on those four costs nothing, although the game says it does.

#### Part 2: wood and tools (51)

| Crafts | What the player does | What can come out worse |
|---|---|---|
| Planks, beams, rafters, posts, wall logs, framed walls, floors, stairs, doors, shutters, ladder (21) | Hew along the marked line, drive the wedge down the split, lay each board in its outline, peg it | A rough face, a loose peg |
| Shields, bow staves, harpoons, box, trough, trap, log hive, saddle, yoke, mallet, club, slab maps and other tools, and five quick repairs (30) | Carve along the line, seat each part, bind it | A place left thick, a skipped wrap |

### Rules

- Each craft takes about the time it does now. Tinder and bedding stay two or three strokes.
- You make many walls and planks, so this matters most there: practice lets one stroke cover two or three places (question 109102), and holding the button while sweeping is enough.
- Worse work only lowers the quality, and nothing is lost (question 109103).
- Recipes and amounts stay as they are.

### Order

1. Soft things (71), with a video and a test build before I ask to merge.
2. Wood and tools (51), the same way.

### Left for later

- Jam, cheese and honeyed food (9): left as they are (Block, 2026-12-29).
- Work at stations, which was never in this list: mortar, threshing floor, crushing stone, spinning and butchery; now planned in [hand-work.md](hand-work.md) (Block, 2026-12-29).
- Hot metal on the anvil is done already.

## How it would be built

- `data/recipes.json` stays as it is. A table maps each verb and tool to its move, and a step can name its own `move` where the table is wrong.
- A focused helper, `HandMoves`, gives a step its spots from the piece's model and says what a stroke at a spot does; `game_authority.gd` only forwards to it.
- The stroke goes to the host with the spot aimed at, like a knapping strike does (`request_craft_strike`), so co-op works the same way and other players see the piece change.
- The spots already done are kept in the workpiece; an older piece still loads, so the save version is unchanged.
- Trip hammers and other machines keep working by count.
- It follows forging's `Smithing` helper (pull request 1089) for aiming and drawing where the two can share code.

## Proposed order, one pull request each

1. **The first day:** cut and tie, for stakes, snares, torches, the stone axe, knife and spear. Every player meets these in the first hour, and they prove the idea.
2. **Hides and clothes:** scrape, stretch and sew.
3. **Clay, mortar and paint; pitch and glue:** mix and heat.
4. **Stone and grinding:** strike and rub, for querns, moulds, ground axes, copper cold-work.
5. **Big things:** racks, boxes, sledges, boats and mills, put up part by part (question 109104).
6. **Work at stations,** which is not in `recipes.json` and also runs on a held button: mortar, threshing floor, crushing stone, spinning, butchery. Looked at once the moves have been played.

Each slice brings its field guide page and tips, and is tried in a test build before the next one starts (Block chose to play slice 2 from main while slice 3 is built, 2026-12-28).
