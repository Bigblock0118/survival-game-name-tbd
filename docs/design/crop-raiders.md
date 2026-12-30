# Deer and boar in the fields (current design)

First draft, pull request 1337 (Block, 2026-12-28: "crops first, then animals raiding open fields as its own change"; spec picked "Build it as planned", Block, 2026-12-29).
Code: `CropRaiders` (which nights, what stops them), `CropDamage` (what they leave and what the crosshair says); numbers in `data/animals.json` "crop_raiders".

- **A field** is the crops standing within `field_link_m` (3 m) of each other.
  The first crop of it to step in the curing pass answers for all of them, so a field costs one look an hour.
  More than 150 (`field_max`) are more than one field.
- **Once a night** its luck is rolled from its oldest crop's place and the night: about one night in four (`night_chance`), shared between red deer, roe deer and wild boar, at an hour of its own between 20:00 and 05:00.
  Less with the woods further off (full within 40 m of four trees, none beyond 120 m), with fewer deer or boar about (`WildStocks`, none once hunted out), and a quarter with a lit fire within 10 m.
- **Deer browse:** grain, peas, lentils, flax, nettles and dandelions lose 40% of their growth, so a stage, and grow again; what was left has done a third worse (`bitten_fit`), so a crop bitten once when ripe gives about an eighth less.
- **Boar root up:** wild leeks at any size, half-grown pulses and ripe grain; the crop is gone and the plot is bare dirt.
  The plot's record waits in the block's data (`rooted`), so tilling it again gives back the strengths it had, no more and no less.
- **One or two plots a night,** those with the fewest crops round them, the second on the same side of any fence; an animal already near by goes for the nearest it can reach.
  A crop is safe from the nights before it was sown.
- **A closed fence stops both:** hurdles, walls, shut doors, steep edges (`CropRaiders.fenced`, the pens' own barriers, `Husbandry.barrier`).
  Closed only with drive fences counted, raids come about a third as often (`brush_mult`), and the one that does come pushes through the brush, in and out (`pushes` on the animal, the hour until which it may: `pushes_h`, two game hours; then brush turns it again).
  It looks along four lines first, so an open field answers at once, and only on a night something comes.
  Nothing built is ever broken.
- **Someone awake within 14 m or a dog on duty** stops them; someone asleep doesn't, and neither does having been elsewhere (`awake_h`).
- **With a player awake within 48 m nothing is eaten unseen:** the animal steps out up to 26 m off, toward the trees, and walks in (`WalkIns`, kind "crop"), to be scared off or hunted.
  It keeps its moving legs and neck to 64 m (`AnimalFar.WATCHED_M`), where other animals are drawn stiff past 30 m, so its walk and its lowered head show from across the field.
  At the crop it stands with its head down for `eat_s` (5) seconds before anything is lost (`FeedPose`), so there is a last moment to drive it off.
  A live deer or boar already near by may turn to the field too, if no fence of any kind closes it, and as seldom far from the trees or by a lit fire as one nobody sees (`CropRaiders.pick`).
- **A long absence** leaves two raids at the most (`away_max`).
- **What you see:** the crop box and the turned earth's box say what came and when, tracks lead over the plots and to the trees (tilled soil takes prints at any time, `Footprints` "soil"), a first-time tip (`crop_raiders`) and the guide page "Deer and boar in the fields".
- **Co-op:** the host decides; crops, blocks and prints reach the others as they always do.
  No save format change: a crop only gains keys.
- Not included: a scarecrow, hares, animals getting used to a guard.
- Numbers: questions 133701 to 133704 in `docs/questions/q133700-crop-raid-numbers.md`.
- Checks: `tests/smoke_crop_raiders.gd`.
