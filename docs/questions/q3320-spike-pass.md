# Questions 3320 to 3329: the spike pass

Raised by the spike pass after Block's F10 runs of 2026-12-23 (thread "Smooth frame spikes and fix F10 text"; `docs/report/2026-12-23-spike-pass.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3320. **How far are animals drawn?**
      Block asked that animals aren't drawn too far from the player, to save cost (decided by Block, 2026-12-23).
      It is built as a Graphics option, Animal distance (64, 96, 128, 160, 224 or 320 m); past it an animal isn't drawn or animated, but it still lives and moves on the authority (`docs/design/textures-and-models.md`).
      Options (asked on a card, 2026-12-23):
      (a) The presets at Low 96 m, Medium 128 m and High 160 m (recommended: it scales like tree detail, and 160 m on High still shows a herd well past bow range; built this way).
      (b) 160 m on every preset.
      (c) 96 m on every preset.
      **Answered by Block (2026-12-23, on a card): (a), Low 96 m, Medium 128 m and High 160 m, as built.**
3321. **Does a strike in land no one has filled light grass there?**
      To keep a lightning strike from filling a chunk column on the main thread, a strike with nothing tall to hit where the land isn't filled yet (beyond the loaded land) lights no tall grass; trees and other objects there can still be hit and burn.
      Options:
      (a) Keep it so (recommended: no one is near to see it, and the fire's spread would fill the land too).
      (b) Have the column filled on the worker threads and look again a frame later.
      **Answered by Block (2026-12-23, on a card): (a), keep it so, as built.**
3322. **What about the GPU side of the 2026-12-23 F10 runs?**
      The low sun's shadow pass drew about 15 M triangles a frame against 1.7 to 2.3 M at noon, and the snow run's GPU time (15 ms) was taken with a second game copy on the same graphics card, so it isn't a clean measure.
      Options:
      (a) A separate thread measures the low-sun shadow casters and a clean snow run on one game copy before any change to the look (recommended).
      (b) Leave it until the next round of F10 runs.
      **Answered by Block (2026-12-23, on a card): (a), a separate thread measures the low-sun shadow casters and a clean snow run on one game copy before any change to the look.**
      Measured on one game copy on Block's PC and on lavapipe (`docs/report/2026-12-23-low-sun-snow-measure.md`): snow costs nothing on the card, and the 15 M was thick forest with two splits; what next is questions 3500 and 3501.
