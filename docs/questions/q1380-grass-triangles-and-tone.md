# Questions 1380 to 1389: tall grass triangle load and tone

Raised by cutting what tall grass sends to the graphics card and darkening it (asked for by Block, 2026-12-21: "The earlier census showed grass as the biggest triangle load", "tall grass needs to be darker so the color matches the grass block better"; branch `claude/project-thread-wobyem`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1380. **Should the full-detail grass end nearer the player?** The cut built so far changes no pixel: each detail level is sent only the grass it draws, and 3.35 million triangles are sent where 5.41 million were.
      What is left is what is really drawn, 1.25 million triangles at six measured spots: 0.47 million as full 3 cm cubes out to 11 to 13 m, 0.39 million at half detail to 23 to 26 m, 0.13 million at quarter detail to 30 to 34 m and 0.26 million as distant tufts to 92 m.
      Cutting further means changing where the levels hand over (`LOD_NEAR_M`, `LOD_FAR_M`, `LOD_DISTANT_M`), which changes the picture a little at those distances; nothing of this is built or previewed.
      Options: (a) leave the distances as they are until Block's F10 benchmark shows the graphics card is what holds the frame rate back (recommended); (b) preview the full detail ending at about 8 m and the half detail at about 18 m, and measure what it saves.
      Block's F10 run of 2026-12-21 (High, RTX 4070) shows it isn't: the graphics card needs 5.5 ms a frame and the main thread's draw step 20 ms, so (b) would not raise his frame rate.
      **Answered by Block (2026-12-21, on a card): (a), leave the distances as they are.**
1381. **What should tall grass give way to, and how much?** Block's answer to question 1150 (2026-12-21): grass on the eight blocks around a low plant is drawn shorter and sparser, looks only.
      Built: a plant counts as low when its species grows no taller than 0.6 m (nettle, ramps, dandelion, yarrow, plantain and sphagnum, and the things gathered like plants: snails, nests, acorns, shellfish, ochre and pyrite), whatever its stage, so young grain doesn't count; the grass beside it is drawn at 0.45 of its height and 0.85 of its width, one tuft a stand (`give_way` in `data/plants.json`; previews `grass-give-way/give_way_walk_before_after.jpg` and `give_way_above_before_after.jpg` in the project files).
      Options: (a) as built (recommended); (b) gentler, about 0.6 of its height and two tufts, so the pocket shows less; (c) plants only, so nests and snails stay hidden in the grass; (d) go by the plant's height now and not its species, so young grain and seedlings count until they grow tall.
      **Answered by Block (2026-12-21, on a card): (a), as built.**
1385. **How dark should tall grass be?** Asked for by Block (2026-12-21).
      Measured with the game's renderer and light at five distances: the grass was 1.6 to 2 times as light as the grass block under it, in sun, shade, cloud and low morning sun alike, so one multiplier on its colour fits every light (`tone` in `data/plants.json`, applied in the grass shader to near and distant tufts).
      Built: 0.6, which leaves the grass about a tenth lighter than the ground on screen, so blades still show against it (previews `grass-tone/tone_eye_options.jpg`, `tone_far_options.jpg`, `tone_close_before_after.jpg` and `tone_overcast_before_after.jpg` in the project files).
      Options: (a) 0.75, a quarter darker than it was; (b) 0.6 (built, recommended); (c) 0.5, nearly level with the ground, where the grass starts to disappear into it.
      Only the brightness changes: the grass keeps the art pack's hues, a little greener and yellower than the block.
      **Answered by Block (2026-12-21): (b), 0.6, a touch lighter than the ground, as built.**
1386. **What grass distance should the Low and Medium presets use?** Block's answer to question 1274 (2026-12-21) made grass distance a Graphics option (46, 70 or 92 m) with 92 m the High default, and didn't say what the lower presets use.
      Built: Medium keeps 92 m, as it drew before the option, and Low uses 46 m, where its 96 m view drew grass to 80 m before.
      Options: (a) as built (recommended until an F10 run on a weaker card says otherwise); (b) Medium 70 m as well; (c) Low 70 m, so Low loses less of its look.
      On Block's PC the distance makes half a millisecond's difference a frame between 92 m and 46 m (F10 run, 2026-12-21, High), so on a card like his Low could keep more grass.
      **Answered by Block (2026-12-21, on a card): (a), as built: Medium 92 m, Low 46 m.** Low's distance is then lowered to 24 m with an Off step by Block's answer to question 1611 (same day), so only Medium's 92 m stays from this one.
