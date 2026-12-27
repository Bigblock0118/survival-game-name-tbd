# First-person hands joined to the arms, and parts shown while joining

Asked for by Block (2026-12-27), from watching the promo drafts: in first person the hand didn't look attached to the arm, and the tool, part-built tool or parts weren't visible in the hands while combining them.
First draft on main (pull request 989).
The third thing he saw, a separate log falling beside the felled one, is fixed in its own branch.

What the player sees:

- During a swing each forearm runs from its fist down out of the bottom of the view, instead of swinging round the grip with the tool (strike, cut, dig) or pointing at the camera as a loose block (the baked chop).
- With nothing in the hand, the fist sits a little higher so its forearm shows.
- No gap or step shows where the forearm meets the fist: each forearm starts inside its fist (Block circled the gaps on the first pictures).
- The fist is the end of the forearm, turned with it, as other blocky games draw a first-person arm: hand and arm stay one straight limb in every pose, and the arm runs off the edge of the view (Block asked for the hand and arm to connect more realistically, with other blocky games as the reference).
- A haft, axe head, flake, cord or other part held to join shows in the hand that holds it; the off-hand draws its item in a left fist with its forearm.
- A part-built piece shows as the tool it is becoming.
- Holding R to join brings both hands up together in front of the chest, each with what it holds, and the joined piece shows after each step; the hands ease back down after the last join.

How it works: `docs/design/action-animations.md` (first-person hands).
The numbers are in `data/motions.json` ("fp_hands" and the new "fp_join"); the new motion is "join" (kind "join").
Drawing only: nothing reads or changes game state, and the save version is unchanged.

Tested: new smoke step `smoke_fp_hands_join` (parts drawn in both hands, the hands brought together and back, every forearm in view and below its wrist through chop, strike, cut and dig, the off-hand hiding a second left hand on the axe), with `smoke_motion_pack`, `smoke_motions` and `smoke_character_look` passing, and all four smoke shards passing with main merged in.
Every fist stays in line with its forearm (`_no_gap_at_wrist`).
Before and after pictures (software renderer, shapes only) are in `/mnt/project-files/previews/fp-hands/`.

Block looked at the pictures and OK'd them (2026-12-27).
