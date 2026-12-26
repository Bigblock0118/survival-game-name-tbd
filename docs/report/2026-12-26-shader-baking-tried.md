# Shader baking on export: tried and dropped (2026-12-26)

Asked for by Block, 2026-12-26 (row 27 of the 2026-12-24 review): try Godot's shader baker, keep it only if it helps.

What the Godot 4.8 docs say (pipeline compilations page, export options):

- Since 4.5 the baker compiles shaders at export and puts them in the PCK, so the first start skips shader compilation.
  It mostly shortens the first load, it does not cure stutters, and it helps most on Direct3D 12 and Metal, whose first compile is much slower than Vulkan's.
  The PCK grows by a few megabytes and the export takes a little longer.
- It works only with Forward+ and Mobile (this project is Forward+), and only for the driver in `rendering/rendering_device/driver` for the target.
  This project sets `d3d12` for Windows (`project.godot`).
- It does not work in a `--headless` export, and an editor on Linux can bake Vulkan only.
  So CI, which exports headless on Linux, cannot make a baked build: it has to be exported on Block's Windows PC with a window and the graphics card.
- Players whose card falls back to Vulkan or the Compatibility renderer get no benefit and no harm.

What was tried (draft pull request 890, closed without merging; branch `claude/shader-baking` kept):

- A second export preset, "Windows Desktop (baked shaders)", the same as "Windows Desktop" with `shader_baker/enabled=true`, and two PowerShell scripts for Block's PC that export both and time cold first starts (`tools/export/bake_compare.ps1`, `tools/bench/first_start.ps1`).
- They were run on Block's PC (Windows, RTX 4070) on 2026-12-26 from a worktree of the branch; the scripts had three bugs, fixed on the branch.

Result (three cold first starts of each build, alternating):

| | Windows Desktop | with baked shaders |
|---|---|---|
| Export time | 21.2 s | 43.2 s |
| pck size | 330.4 MB | 340.6 MB |
| exe size | 99.7 MB | 99.7 MB |
| Window shows | 0.5 to 0.6 s | 0.5 to 0.6 s |
| CPU seconds in the first 30 s, Godot's cache cleared | 5.9 to 7.1 | 4.8 to 5.5 |
| Same, graphics driver's cache cleared too | 14.0 to 14.7 | 13.3 to 14.1 |

- The bake ran ("Baking shaders (483 steps)") with no errors in the log.
- With the driver's own cache empty, as on a new player's PC, both builds use 13 to 15 s of CPU and baking saves about 4%.
  Most of a new player's first-start cost is the driver compiling, which baking doesn't remove.
- Three runs each is a small sample, and the PC was busy for part of the session (one run is noisy).
  Whether baking means less stutter in game was not measured.

Outcome: dropped (the coordinator's call on 2026-12-26 after the numbers; Block can reopen it).
It doubles the export time, can only be made on Block's PC because CI cannot bake, and saves little where it matters.
Try it again only if the game moves to a renderer or driver where first compile is much slower, or if in-game stutter on first use of a shader turns out to be the problem (that was not measured).
