# Questions 1380 to 1389: tall grass triangle load and tone

Raised by cutting what tall grass sends to the graphics card and darkening it (asked for by Block, 2026-12-21: "The earlier census showed grass as the biggest triangle load", "tall grass needs to be darker so the color matches the grass block better"; branch `claude/project-thread-wobyem`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1380. **Should the full-detail grass end nearer the player?** The cut built so far changes no pixel: each detail level is sent only the grass it draws, and 3.35 million triangles are sent where 5.41 million were.
      What is left is what is really drawn, 1.25 million triangles at six measured spots: 0.47 million as full 3 cm cubes out to 11 to 13 m, 0.39 million at half detail to 23 to 26 m, 0.13 million at quarter detail to 30 to 34 m and 0.26 million as distant tufts to 92 m.
      Cutting further means changing where the levels hand over (`LOD_NEAR_M`, `LOD_FAR_M`, `LOD_DISTANT_M`), which changes the picture a little at those distances; nothing of this is built or previewed.
      Options: (a) leave the distances as they are until Block's F10 benchmark shows the graphics card is what holds the frame rate back (recommended); (b) preview the full detail ending at about 8 m and the half detail at about 18 m, and measure what it saves.
      Open.
1385. **How dark should tall grass be?** Asked for by Block (2026-12-21).
      Measured with the game's renderer and light at five distances: the grass was 1.6 to 2 times as light as the grass block under it, in sun, shade, cloud and low morning sun alike, so one multiplier on its colour fits every light (`tone` in `data/plants.json`, applied in the grass shader to near and distant tufts).
      Built: 0.6, which leaves the grass about a tenth lighter than the ground on screen, so blades still show against it (previews `grass-tone/tone_eye_options.jpg`, `tone_far_options.jpg`, `tone_close_before_after.jpg` and `tone_overcast_before_after.jpg` in the project files).
      Options: (a) 0.75, a quarter darker than it was; (b) 0.6 (built, recommended); (c) 0.5, nearly level with the ground, where the grass starts to disappear into it.
      Only the brightness changes: the grass keeps the art pack's hues, a little greener and yellower than the block.
      Open.
