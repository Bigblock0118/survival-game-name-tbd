# Tall grass: fewer triangles sent, darker tone, distance option, giving way round plants (2026-12-21)

Asked for by Block: "The earlier census showed grass as the biggest triangle load, about 1.6 M at spawn on Medium. A lighter far-grass version hasn't been built"; then "tall grass needs to be darker so the color matches the grass block better"; and his answers to questions 1274 (b) and 1150 (a).
Branch `claude/project-thread-wobyem`, pull request 357.

- **Measured first** (six spots, 160 m view, a headless census of what each grass node holds): 1.25 million triangles drawn, 5.41 million sent, 13.7 million vertices.
  The distant tufts were 0.26 million drawn; the waste was near the player, where every detail level was sent every tuft of its column.
- **Each level is sent only the 4 m cells it can draw** (`TallGrassView.cell_masks`, `_show_cells`, `_step_cells`), and **the full-detail tufts share their corners** (`shared_corners`).
  Sent: 3.35 million triangles (38% fewer), 6.7 million vertices (51% fewer); drawn: unchanged; draw calls 224 to 210.
  Five views rendered on main and on the branch differ in no pixel.
  The grass view's frame step on the 4-core test machine, old and new alternated twice: standing 22 microseconds both; walking 5 m/s about 620 to 690 mean (the cell step adds about 60).
- **Dropped:** merged faces on the full-detail tufts (a third fewer near triangles) drew one-pixel lines at blade edges under the wind.
- **Tone:** `tone` in `data/plants.json` (0.6), applied by the shader to near and distant tufts.
  With the game's renderer and light the grass was 1.6 to 2 times as light as the grass block in every light; Block picked 0.6 from previews of three amounts (`previews/grass-tone/` in the project files; question 1385).
- **Grass distance** (question 1274): a Graphics option, 46, 70 or 92 m (`grass_m`), in the presets (Low 46, Medium and High 92; question 1386) and in the F10 settings sweep.
- **Grass gives way round low plants** (question 1150): `give_way` in `data/plants.json`; looks only (question 1381 for what counts and how much; previews in `previews/grass-give-way/`).
- Tests: `tests/smoke_grass_cells.gd`, `smoke_grass_tone.gd`, `smoke_grass_distance.gd`, `smoke_grass_give_way.gd`.
- Found on the way: colour previews rendered with `--rendering-driver opengl3` show the grass block much lighter than the game does (tall grass looked darker than the ground there, the opposite of the game).
  Render colour previews with the game's renderer (`--rendering-driver vulkan`; lavapipe on a machine without a graphics card) and the game's light (`WorldLighting`).
- Not measured: frames per second on a real graphics card. Block's F10 benchmark on main and on this branch at High, without the debugger, is the test; his earlier Medium run was not clearly held back by the graphics card, so the cut may show more in the triangle count than in the frame rate.
