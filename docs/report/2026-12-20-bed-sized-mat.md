# Bed-sized reed mat and E to sleep (2026-12-20)

Asked for by Kyle: make the reed mat the size of a bed for the character, and add a button to sleep at it.

- The woven reed mat is laid two blocks long (1 m by 2 m), its head one block on from where you aim, away from you.
  It needs 2 m of clear, supported ground; both ends come up and fall together, as one mat.
- E on a reed mat, leaf litter or a down bedroll lies you down in its middle and sleeps (same rules as Z: tired enough, warm enough, not in water).
  The crosshair box shows "[E] Lie down and sleep".
- Better beds rest you faster (Kyle's follow-up): rest comes back 1.25 times as fast on the reed mat and 1.5 times on the down bedroll; the floor and leaf litter stay at the usual rate. The crosshair box says so.
- Old saves still load: a mat laid before this loads as a one-block mat (its foot).
- Field guide: the sleep and bedding pages say so.
- Tests: new smoke checks in `test_m41_camp_and_drive` (`_test_mat_bed`): the two ends, the item on the foot, old-save mats, E sleeping and lying in the middle, refusing without room, taking it up whole by its head.
- Open: questions 1070 to 1072.
