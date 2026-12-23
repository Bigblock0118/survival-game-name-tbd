# Footprints and animal tracks

Decided by Block (questions 78 and 2214), picked to build by Kyle on 2026-12-23 (pull request 657).

- Players and land animals leave prints in lying snow, sand and mud, each species with its own shape: cloven hooves, a boar's dew claws, paws, a bear's five toes, webs, a hare's long hind feet.
- The crosshair says whose they are, how old, and which way they were heading.
- They fade over game hours; new snow buries the ones in snow and a thaw melts them.
- One draw call for all of them, and nothing ticks: a print's age is worked out when it is looked at.
- No save version change: a save from before loads with no prints.
- A player in moccasins, fur foot wraps or fibre foot wraps leaves the outline of the shoe (asked for by Kyle).
- New smoke step `smoke_footprints`.

Kyle looked at the prints on his own graphics card (2026-12-23): "the foot prints look good".

Left: a try in a live co-op game, and questions 3550 to 3553.
