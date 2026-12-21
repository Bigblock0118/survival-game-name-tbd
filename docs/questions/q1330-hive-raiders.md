# Questions 1330 to 1349: hive raiders, stings and honey

Raised while building hive raiders, sting protection and Kyle's honeycomb plan (asked for by Block, 2026-12-21; the plan is under "Beekeeping" in `docs/roadmap/m4-1-fish-and-small-game.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1330. **How dangerous should the brown bear be?** First draft: 160 health, charges a player who comes within 6 m or hurts it, 30 health a blow every 2 s, runs after 3 hits or below half its health; about on 30% of days from day 4, never in winter.
     Options: (a) keep these and tune after a playtest (recommended); (b) make it rarer and less deadly (an encounter you can usually walk away from); (c) more dangerous (it hunts players at night like the wolves).
     **Answered by Block (2026-12-21): (a), keep the bear numbers and tune after a playtest.**
1331. **Do bears keep away from fire?** Wolves keep out of firelight; the bear doesn't yet, though a burning fire near a hive makes raids less likely.
     Options: (a) bears keep a few metres from a burning fire, like wolves (recommended); (b) fire only lowers the raid chance, as now.
     **Answered by Block (2026-12-21): (a), bears keep a few metres from a burning fire, like wolves; a lit fire near a hive or camp keeps brown bears away, badgers unchanged** (built 2026-12-21, branch `claude/project-thread-6kltav`: `fire_fear_m` on the bear, `fire_mult` 0 for the bear's hive raids).
1332. **What can liquid honey do?** Drained honey can be sipped and poured like any liquid.
     Options: (a) also pour it into a full container of water to start mead by measure, and use it in place of a comb in the honeyed food recipes (recommended); (b) keep it as a food you sip.
     **Answered by Block (2026-12-21): (a), liquid honey can also be poured into a full container of water to start mead by measure, and used in place of a comb in the honeyed food recipes** (built 2026-12-21, branch `claude/project-thread-6kltav`: `Bees.pour_honey`, `LiquidUses`).
1333. **Badger and bear sounds?** They borrow the boar's grunts and snorts (pitched lower for the bear) and the fox's yelp.
     Options: (a) make their own: a badger's chitter and growl, a bear's huff, jaw-pop and roar (recommended); (b) keep the borrowed ones.
     **Answered by Block (2026-12-21): (a) make their own: badgers and bears get their own sounds. Needs audio.**
     Built for bears (2026-12-21, branch `claude/project-thread-8u8s2w`: CC0 growl, roar and huff); badgers wait on question 1431.
1334. **Raids on wild nests nobody sees?** Kept hives are raided by hourly rolls when nobody is near; a wild nest is raided only by a bear the player is near enough to see walk to it.
     Options: (a) leave wild nests to live bears (recommended, it keeps the hourly pass off every oak); (b) roll hourly raids on wild nests near players too.
     **Answered by Block (2026-12-21): (a) only by live bears: wild nests are raided only by bears that are actually in the world, not when nobody is watching.**
1335. **Something to cover the face?** Clothing keeps up to 80% of stings off; the face stays bare.
     Options: (a) no face cover in the Stone Age: smoke is the real protection (recommended); (b) a fine-woven cloth or net hood later, with weaving, that takes the rest.
     **Answered by Block (2026-12-21): (b) net hood later: a face-covering net hood is wanted later, not in the first draft. Needs code and art later.**
1336. **The new honeycomb and brood comb look.** The honeycomb's icon and ground model are now a voxel slab of capped hexagon cells with honey at the broken edge (Kyle's plan), replacing the sheet 01-06 icon; the brood comb is pale wax with tan capped brood and white grubs.
     Options: (a) keep the new look (recommended); (b) go back to the sheet icon for the honeycomb; (c) changes (say which).
     **Answered by Block (2026-12-21): (a) keep the new honeycomb and brood comb look.**
