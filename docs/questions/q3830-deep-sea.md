# Questions 3830 to 3839: the deep sea and the world's lift

Part of the open questions in `ROADMAP.md`; the plan is in `docs/roadmap/ocean-and-coasts.md`.

- **3830: headroom over the peaks.**
  Kyle asked for a much deeper open sea (2026-12-23) and chose about 75 m, which lifts every height by 64 blocks (`Basins.LIFT`).
  Block decided peaks near 200 m with headroom left above them for trees and building (question 3220); under the old 320 ceiling the lifted peaks would have kept about 36 m where they had about 100.
  Options were: (a) keep 36 m; (b) raise the ceiling to 384; (c) a smaller lift.
  **Answered by Block, 2026-12-26: "Raise the ceiling to 384" (b), built on main in pull request 903; the peaks keep about 100 m of headroom.**
- **3831 (open): what the deep sea is for.**
  Nothing lives or lies deeper than the shelf yet: sea life is placed by distance from the shore and depth near it.
  Options: deep-water fish for boats, wrecks or finds on the bed, nothing until boats exist.
- **3832 (open): diving, and how deep water looks.**
  A swimmer can dive as deep as breath lasts; light does not dim with depth and there is no pressure.
  Pictures on Block's graphics card (2026-12-27, pull request 952) show what that means now: the water's surface seen from under it fades out between 4 and 8 m down, and from 12 m the bed shows clear to the horizon with the sky through the water and no tint or fog; seen from above, 48 m of sea has the colour of 6 m, since the water mesh carries depth only to 6 blocks (`ChunkMesher.WATER_DEEP`).
  Options: leave it; darker water with depth; harm below some depth.
- **3833 (open): the 64 blocks of granite under the land.**
  The rock beds are lifted with the land, so mining meets the same rock at the same depth under the ground, and below the beds there are now 64 more blocks of plain granite down to the floor.
  Options: leave it plain; put later ages' ores down there (`docs/roadmap/later-ages.md`).
