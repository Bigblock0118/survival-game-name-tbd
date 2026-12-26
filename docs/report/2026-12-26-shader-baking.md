# Shader baking on export (2026-12-26)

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

What is built:

- A second export preset in `export_presets.cfg`, "Windows Desktop (baked shaders)", the same as "Windows Desktop" with `shader_baker/enabled=true` and the output folder `build/windows-baked`.
  CI, the playtest release and the Update button still use "Windows Desktop" only, so nothing changes for players yet.
- `tools/export/bake_compare.ps1` exports both presets on Block's PC and writes the export time and the exe and PCK sizes.
- `tools/bench/first_start.ps1` starts each build with Godot's shader caches deleted and writes the time until the window shows and the processor seconds used, three runs each.
- The scripts were run on Block's PC (Windows, RTX 4070) on 2026-12-26 from a worktree of this branch; they had three bugs, fixed in commit cf8d26f1d.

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

Recommendation: don't keep the baked preset.
It doubles the export time, can only be made on Block's PC (CI cannot bake), and saves little where it matters.
Block decides whether to keep the preset anyway for playtest builds.
