# Butchery by hand

First draft on main (pull request 1326), the first of the systems in [hand work beyond crafting](../roadmap/hand-work.md).
Block asked for it on a card (2026-12-29: "You follow lines on the carcass and the hide peels back. Clean cuts give a better hide, ragged ones a worse one.") and picked "Build it as planned" for the short spec the same day.

## What the player does

Hold left click on a carcass with a sharp edge and sweep from mark to mark, as on a [piece worked by hand](hand-moves.md); the next mark is gold.
Each animal takes as long as it did, and gives as much meat, bone, sinew and feathers.

| Step | Where the marks are | What the player sees |
|---|---|---|
| Skin | first the cut along the belly and down the legs, in order, then patches over the body in any order | a dark cut, then the hide peels back patch by patch, folded over at its edge |
| Pluck | over the breast, back and wings, any order | bare skin where the feathers were |
| Gut, clean, cut out the liver | along the belly, each from where the last one ended | the belly opens |
| Joint, take the bones | rows at the neck, shoulders, hips (or tail) and across the back | the head and legs come away and lie beside the body |
| Blubber and meat of big sea animals | strips over the body, one beside the next | each strip comes off; the far side is cut from the far side |
| Minke whale, orca, basking shark | strips down both flanks, from the back to the belly | the animal's own voxels, one layer deeper each step: skin, red flesh with a pale edge of blubber, ribs you can see through, then nothing; fins, head and tail stay |
| Fish, crabs, small birds, the turtle's shell | one to six marks | a small cut |

- **The skin's quality follows the cuts, and nothing else does.**
  A place cut out of turn, or a patch gone over again once it is loose (it warns first), is a nick; each takes off what a loose place takes off a craft.
  A skin with no nick is a little better than one was before.
  The skin itself is never lost (question 109103).
- **It carries on into the leather.** Raw stock passes no quality on, so the skin's stack keeps the factor its cuts gave it (`"cut"`), and scraping, tanning and the first thing sewn from it count it once each.
- **Practice:** butchery is a skill of its own; a stroke covers two places from level 20 and three from 55, as in crafting (question 109102), and nicks cost less.
- **Two players** can work one carcass: the places are kept on it, so each sees what the other cut.

Left out, as the spec said: rolling the animal over, hanging it up, and meat spoiled by a cut gut.

## How it is built

- `ButcheryCuts` (rules): how many places, which ones are open, what a stroke does, nicks, the skill and the skin's quality.
  A step has one place for each of its `swings` in `data/animals.json`; `butchery` there gives each verb its look and words.
  `Butchery` keeps the steps, what they give and the time (`place_seconds`).
- `CarcassShape` measures the drawn model once a species and step: a grid of heights over the body, without its fins, and where its limbs join.
  A new animal needs nothing here.
- `CarcassSpots` lays the places out over that, `CarcassMarks` aims at them, draws the marks and dresses the model, and `CarcassCuts` builds the cuts as small blocks.
- `WhaleCuts` does all of that for the two whales and the basking shark, which lie on their bellies (Block, 2026-12-29: "looks good for animals whales need improvement").
  It measures the two flanks from the model's voxels, leaving out fins, and `whale_cuts.gdshader` colours or leaves out each voxel by how deep it is cut.
  A step that comes twice takes the front half first, then the rear; the shark's liver is a slit low on one flank.
- On an animal too tall to see over (1.2 m), places lie on its two flanks.
  A place on the side turned away can't be aimed at until nothing else is left, so an animal against a cliff can still be finished.
- `SpotAim` is the player's sweep over marks, for pieces and carcasses (moved out of `player.gd`).
- A carcass from an older save goes on where it was: its `work` counts from the first place, and the save format is unchanged.

## Tests

`tests/smoke_butchery.gd` (fast tier): every place of every step of every animal is aimed at from over it; time, amounts and quality; nicks, practice, an older save, two players, and the parts that come away.
