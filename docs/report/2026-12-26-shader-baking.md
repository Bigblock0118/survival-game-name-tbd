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
- Checked here: the preset file parses and `--export-pack` with it works.
  Not checked here: the bake itself (no graphics card), so no numbers yet.

Decision after Block's test: keep the baked preset for the weekly playtest build only if the first start is clearly shorter; otherwise delete the preset.
Making it the normal build would need a PC-side export step, since CI cannot bake.
