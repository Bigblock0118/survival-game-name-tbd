# Farm and herd work by hand

First draft (pull request 1341), the fourth of the systems in [hand work beyond crafting](../roadmap/hand-work.md).
Block asked for it on a card (2026-12-29: "Sow, bind sheaves, milk and pluck by hand", after crop raiding) and picked "Build it as planned" for the short spec the same day.

## What the player does

| Work | Hold | What the player sees |
|---|---|---|
| Sowing | right click with seed, sweeping over plot after plot | the seed lies on each patch cast; what is bare shows, with a gold mark |
| Binding a sheaf | the hand moves of any craft laid on the ground: gather, then tie | ears come together, a twist of straw goes round |
| Milking | right click with a water container, let go at the mark, go on | the bar fills to its mark; milk squirts in |
| Plucking wool | E, sweeping over the loose tufts | tufts come away and the short dark coat shows |

What they give is what they always gave when done well.
Tilling, watering, feeding and eggs are as they were.

## Sowing (`SeedCast`)

- A plot has four patches.
  The first cast takes the plot's seed out of the stack and sets the crop growing (`Farming.sow`); the rest of the plot costs nothing more.
  When that was the last of the seed, the empty hand still sows the rest of that plot and no other (`SeedCast.seed_for`).
- The crop keeps the patches cast in `cast` and when in `cast_h`; a crop without them (an older save, a wild stand) counts as even.
- A bare patch can be filled for 24 hours with the same seed.
  At harvest the yield is multiplied by `lerp(thin, 1, share sown)`: four fifths with one patch of four.
- Until the crop is `sprout` (6%) grown it is only seed on the soil (`SeedViews`, one MultiMesh); after that each patch that was sown grows a stand of its own, so a crop fills its plot to the edges and a bare patch shows (`CropStands`; Block, 2026-12-29: "crops should fill out the tilled fields more").
  Past 14 m a crop is one stand widened to the ground that was sown, near model and far sprite alike.

## Sheaves (`Sheaves`)

- Eight ears of einkorn, barley, emmer or domestic barley; the tie is a twist of their own straw, so it costs nothing (Claude's reading of the spec, so nothing is lost or gained).
- An item's `stand_dry` block says what it dries into and after how many dry hours (48).
  It dries lying or standing on the ground in the curing pass, by `Weather.dry_share`; an hour of rain undoes half an hour.
  Time away is taken in the order it came, an hour at a time, so a sheaf dries the same whether the player stays or not.
  Hours done are kept on the stack in `cure`, as for fibre, so stacks average them.
- A green sheaf is as much work to thresh as eight loose ears, a dry one a third less, and both give eight threshed ears and eight straw.
- It keeps the mean seed line of the ears that went in, rounded down (`Domestication`).

## Milking (`HandMilking`)

- The player's `milking` keeps the animal, when the hand closed and how much is in so far.
  The host times the squeeze, so a client can't claim a good one.
- Let go within `window_s` of `mark_s`: an eighth of a full udder, two or three with practice.
  Off the mark: nothing comes, nothing is lost, the animal frets.
- `MilkViews` stands the vessel under the udder while someone milks and draws the squirt, read from the animal's milk going down, so every player sees it, with the vessel that whoever milks holds.
- A panel opened mid-squeeze, or a load, takes the hand off ("stop"): neither good nor bad.

## Wool (`WoolPluck`, `WoolTufts`)

- Sixteen tufts in the sheep's own frame, six a flank and four along the back.
  They are the sheep's own red-brown, and so is raw wool (Block, 2026-12-29: "sheep wool should match the sheeps color"); the winter coat covers its pale saddle patch until it is plucked.
  Only those facing the player can be reached.
- The sheep keeps `moult` while its wool is loose and the tufts plucked in `tufts`; both are part of its look, so everyone sees the same.
- Every fourth tuft gives a handful, so a whole fleece gives the four it always did.
  What is left when the season ends falls out in the pasture.

## Nervous animals (`HerdCalm`)

- Hands on an animal hold it still for a moment.
- A squeeze off the mark or a tug at bare skin adds 1 to its fret; past its patience it steps 3 m away and won't be touched for a few minutes of game time.
- Tame, well fed animals and a practised hand allow more.

## Input and co-op

- `FarmHands` (one per player) turns the held buttons into `GameAuthority.request_farm_work(pid, what, target)` with "sow", "squeeze", "let_go", "stop" or "pluck"; `ReplicaAuthority` forwards it and `RequestCheck` looks at its target.
  A joined player's hold ends when the host's refusal comes back (`FarmHands.answered`).
- `FarmHands.draw` marks the bare patches of a plot and the loose tufts facing the player in gold, the one aimed at in white.
- Food that is seed too (ramps, peas) is cast over a plot with a bare patch and eaten anywhere else (`FarmHands.seed_at`).
- Farm work and herd work are two skills (`data/recipes.json`), practised as other skills are (`HandMoves.pace`).
- Other players see the motions "sow", "milk" and "pluck".
- No save format change: crops, animals and players only gain keys.

Numbers: `data/soil.json` "farming" "cast"; `data/animals.json` "husbandry" "milk" "squeeze", "wool" and "calm"; `data/items/sheaves.json`; questions 134101 to 134105 in `docs/questions/q134100-farm-work-numbers.md`.
Guide pages and tips: `data/guide/farm_work.json`, `data/tips/farm_work.json`.
Checks: `tests/smoke_farm_work.gd` and `tests/smoke_farm_hands.gd`.
