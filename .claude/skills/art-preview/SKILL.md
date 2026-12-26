---
name: art-preview
description: Make new art for the game and show it as a preview before it goes in. Use when a branch adds or changes an icon, texture, model or field guide picture, or needs a picture that shows colour or light.
---

# Art and its preview

New art is shown to Block or Kyle as a preview before it goes in, and their word is recorded with the art.
The rules are "Engine and code" and "Workflow" in `CLAUDE.md`, `.claude/rules/rendering.md`, `docs/texture_style.md` and `docs/roadmap/art-and-textures.md`.

## Make it

1. Read `docs/texture_style.md`: every model and texture is blocky voxel, and textures are 64×64.
2. Look at the free sources first for textures and sounds (freesound.org, ambientcg.com, polyhaven.com, kenney.nl; CC0 or similar only), and record each source and licence in the pull request and beside the files.
   Outside or AI-made art is a reference for what to draw, never the file that ships, unless Block or Kyle say so; what ships is recorded in `docs/release/asset-register.md`.
3. Draw it with a generator script under `tools/` (Python with Pillow), in the folder for its kind, so it can be drawn again.
   Field guide pictures come from `tools/guide/guide_art*.py` and carry no numbers with units.
4. Put the files where the game reads them, and commit their `.import` and `.uid` files.
   A block or entity texture's `.import` file uses `importer="image"`: copy a neighbour's and keep the new file's own uid.
   ```
   godot --headless --path . --import
   ```
5. Name it in the feature's own `data/textures/<feature>.json` (icon, entity look, model), not in the big file.

## Show it

1. Make one preview sheet: the new art beside what it replaces or beside its neighbours, at a size a person can judge.
2. Ask before rendering screenshots of the game; a headless check is preferred where it answers the question.
3. A picture that shows colour (a tint, a texture against the ground, light) is rendered with the game's own renderer and light:
   ```
   godot --path . --rendering-driver vulkan -s <your shot script>
   ```
   with `WorldLighting`, on lavapipe where there is no graphics card, never `opengl3`.
   Numbers and screenshots from a real graphics card come from Block's PC (skill `f10-benchmark`).
4. To show that a change left a picture alone, or where it changed it, compare two shots:
   ```
   python3 tools/pictures/picture_diff.py before.png after.png --out diff.png
   ```
5. Send the sheet to the person and wait for their word; the pull request stays a draft until then.

## Record it

- In the plan file: what was shown, who approved it and when, in their words.
- In the pull request: the preview, the generator script, and any source and licence.
- In `docs/release/provenance/`: a new record (template in its `README.md`; method and third-party source only, the rest goes in the private vault).
- The smoke test checks every item has an icon; run skill `run-tests` before marking the pull request ready.
