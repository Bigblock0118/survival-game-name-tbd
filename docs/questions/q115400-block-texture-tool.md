# Question 115401

Raised by the block texture redraw (pull request 1154), which drew limestone and dirt both ways for comparison.

115401. **What the rest of the block textures are drawn with:** Block's message of 2026-12-28 suggested Material Maker, so limestone and dirt were also made in it (`tools/materials/`).
     Options: (a) **the generator scripts in `tools/`, as built**; (b) Material Maker for every block face; (c) Material Maker for stone faces and scripts for the rest.
     Recommended: (a), because a script can keep a face's edges plain for per-block turning and gives each variant and rock from one place.
     **Answered by Block (2026-12-28): (b), Material Maker for every block face.**
