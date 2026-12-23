# Questions 3300 to 3309

Raised by the snow and low-sun graphics card pass (`docs/report/2026-12-23-snow-low-sun-gpu.md`, thread "Cut snow and low-sun GPU cost").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3300. **A sun within a few degrees of the horizon about doubles the shadow pass's graphics card time: should shadows get cheaper while it is that low?**
      On lavapipe at the start spot, a 2° sun took the shadow pass from 4.2 to 9.0 s a frame with the same triangles, because a grazing sun sees the sides of the land's steps, trees and hills face on, many deep, so the shadow map takes far more filling; Block's sunset storm run on `main` 4a48370 showed the graphics card's time doubling too (8.3 ms against about 4.4 ms at noon, though in another place).
      It lasts about a minute of real time at each sunrise and sunset.
      Options, while the sun is below about 5°: (a) **one shadow split instead of two** (shadow pass 7.1 s to 1.5 s on lavapipe; shadows near the player blurrier for that minute; recommended if the preview pictures look right to Block); (b) a shadow map half as wide (7.1 s to 1.85 s; every shadow blurrier for that minute); (c) shadows fade out over the last degrees before sunset and in after sunrise (no shadow pass at all then; the long sunset shadows go); (d) leave it, and first take an F10 run at noon and at sunset in the same place with one copy of the game, to see what a real card pays.
      Preview pictures of (a) and (b) at a 2° and a 4° sun are with the question on the thread.
      **Answered by Block (2026-12-23, on a card): (a) one shadow split while the sun or moon is below about 5°.**
      Built in pull request 570: `WorldLighting` switches the light to one split below `sun.one_split_below_deg` in `data/lighting.json` (5°) and back to two above it.
