# Questions 2250 to 2259

Raised while building the clay oven and sourdough bread (Block, question 2213, 2026-12-22; branch `claude/project-thread-10bees`).
See "Open questions" in `ROADMAP.md` for the rules.
The design is in `docs/design/clay-oven-and-bread.md`.

2250. **How the clay oven is built:** (a) about 12 cob right-clicked onto a cold fire pit raise the floor rim, the walls with a door and the dome, and it dries for about a day before it holds baking heat; (b) brick by brick from fired fireclay bricks round a fire pit, like the updraft kiln; (c) shaped or crafted whole, dried and set down like a pot or rack.
      Recommended: (a), since Neolithic ovens were clay and cob domes, cob is already in the game, and bread then comes with the first grain.
      **Answered by Block (2026-12-23): (a), cob daubed on a fire pit.** Built so in PR 496.
2251. **How sourdough rises:** (a) a starter: flour and water sour over about two to three days (faster warm, slower cold, like milk); a starter kneaded with flour makes dough that rises in some hours; fed flour the starter doubles and keeps, unfed it goes off after some days; (b) no starter: dough left somewhere warm rises by itself over about a day; (c) a starter made once that never needs feeding.
      Recommended: (a), how sourdough really works, and like the game's milk and mead souring.
      **Answered by Block (2026-12-23): (b), dough rises on its own, with no starter.**
      Built: 2 flour kneaded with water in a bowl makes dough that rises by itself in about a day somewhere warm (48 hours at 10 °C); the starter items and recipe are gone.
2252. **Which flours make raised bread:** (a) grain flour only (einkorn and barley); acorn and cattail flour stay flatbread and porridge, having no gluten to rise; (b) every flour, acorn and cattail making a denser loaf that keeps less long.
      Recommended: (a).
      **Answered by Block (2026-12-23): (b), every flour.**
      Built: acorn and cattail dough, risen dough and loaves; their loaves are lower and denser and keep 8 and 7 days at 10 °C against grain bread's 14.
2253. **Rain on the oven's fire:** as built, rain puts out a fire inside the oven as it does an open fire.
      Options: (a) keep as built; (b) the dome keeps the rain off its fire, so an oven can be fired in the rain.
      Recommended: (b).
      **Answered by Block (2026-12-23): (b), the dome keeps the rain off its fire.**
      First draft on main (pull request 653): `Weather.rain_on_fire` stands down for a complete oven (dome laid), so it can be fired in the rain; a partial oven still takes the rain.
2254. **Too hot an oven:** as built, bread set in at full heat (320 °C) bakes like bread set in at 200 °C.
      Options: (a) keep as built; (b) bread set in over about 280 °C scorches (lower quality), so the baker lets the oven settle first; (c) as (b), and bread bakes faster the hotter the oven is.
      Recommended: (b), the real reason bakers wait after raking out the fire.
      **Answered by Block (2026-12-23): (a), keep as built.** Bread set in at full heat bakes as built.
2255. **More to bake in the oven:** as built, only risen dough goes in.
      Options: (a) bread only for now; (b) also roast meat and fish, and flatbread, on its floor; (c) as (b), and a clay pot of stew set in a cooling oven to simmer for hours.
      Recommended: (b).
      **Answered by Block (2026-12-23): (b), roasts and flatbread too.**
      First draft on main (pull request 653): raw meat and fish (`roast_items`) roast on the floor in `roast_hours`, and flour or meal makes flatbread there in `flatbread_hours` (bowl still needed, as on a fire); other fire foods (roots, mushrooms, eggs) stay out of the oven.
2256. **An oven's warmth:** as built, a hot oven warms the air round it only while its fire burns, like any fire.
      Options: (a) keep as built; (b) a hot oven's walls give off warmth while they cool, warming a room or anyone beside it.
      Recommended: (a) for now: it is lightweight, and rooms have their own warmth rules.
      **Answered by Block (2026-12-23): (b), a hot oven's walls give off warmth while they cool.**
      First draft on main (pull request 653): `Oven.warmth_at` warms the air by the oven's heat (`warmth_c` at full heat, falling off by `warmth_radius_m`), and `Fires.warmth_at` counts whichever is warmer, flames or walls, so a cooling oven warms players and rooms as a fire does.
2257. **First-draft numbers:** 12 cob; dries in 24 game hours (4 times faster with a fire inside); heats to full in 1.5 hours of fire; full 320 °C; cools in 6 hours (embers slow it to 0.3); bakes from about 196 °C in 45 minutes; 6 loaves; starter sours in 72 hours at 10 °C and keeps 5 days unfed; dough rises in 8 hours at 10 °C; a loaf is 250 kcal and keeps 14 days.
      Options: (a) keep until a playtest; (b) change some now.
      Recommended: (a).
      **Answered by Block (2026-12-23): (a), keep until a playtest.** The numbers stay as drafted until Block has played the bread.
2258. **Pies:** asked by Block (2026-12-23: "do we have pies included as well?"); nothing in the plan had them.
      Options: (a) later, after a bread playtest; (b) now, berry and meat pies in a crust of flour and fat; (c) no pies.
      **Answered by Block (2026-12-23): (a), later, after a bread playtest.** Not built; it comes back after Block has played the bread.
