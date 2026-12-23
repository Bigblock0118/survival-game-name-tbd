# Questions 3300 to 3309: the spike pass (Block, 2026-12-23)

From the thread "Smooth frame spikes and fix F10 text", after Block's F10 runs of 2026-12-23 (High; noon, storm, snow, gale, heavy rain and co-op host and client).
What was built is in `docs/report/2026-12-23-spike-pass.md`.

- **3300 (open, asked on a card 2026-12-23): how far are animals drawn?**
  Block asked that animals shouldn't be drawn too far from the player, to save cost (2026-12-23, decided).
  Built as a Graphics option, Animal distance (64, 96, 128, 160, 224 or 320 m), with the presets at Low 96 m, Medium 128 m and High 160 m (recommended).
  Other options on the card: 160 m on every preset, or 96 m on every preset.
  Animals past it still live and move on the authority; only drawing stops (`docs/design/textures-and-models.md`).
- **3301 (open, a suggestion): lightning in land no one has filled lights no grass.**
  To keep a strike from filling a chunk column on the main thread, a strike with nothing tall to hit where the land isn't filled yet (usually beyond the loaded land) lights no tall grass there; trees and other objects there can still be hit and burn.
  Options: (a) keep it so (recommended: no one is near to see it, and the fire's spread would fill the land too); (b) fill the column on the worker threads and look a frame later.
- **3302 (open, a suggestion): the GPU side of the F10 runs.**
  The low sun's shadow pass drew about 15 M triangles a frame against 1.7 to 2.3 M at noon, and the snow run's GPU time (15 ms) was taken with a second game copy on the same card, so it isn't a clean measure.
  Suggested as a separate thread: measure the low-sun shadow casters and a clean snow run on one game copy before choosing any change to the look.
