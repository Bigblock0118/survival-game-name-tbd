# Faces that don't look like dolls

- Pull request: 1180
- Files: `assets/models/people/`, `tools/players/rig/people_male.bbmodel`, `tools/players/rig/people_female.bbmodel`, `assets/textures/player/player_sheet.png`, `assets/textures/player/player_face.png`, `assets/textures/entities/player_skin.png`
- How: the heads, noses, ears, brows, hair and beards are written in `tools/players/rig/people_shapes.py`, built into Blockbench projects and exported by `tools/players/rig/make_people.js`; the faces and strands are drawn by `tools/players/player_sheet_art.py`, with no source picture or model
- `player_skin.png` is the game's own earlier skin tile with its contrast cut to a fifth
- Reference: public screenshots of Vintage Story's characters were looked at for proportions and level of detail; nothing was copied or traced from them
- Third-party material: none
- Changes to third-party material: none
- The layout of the faces (where the features sit and how large they are) follows a reference sheet Block supplied; its picture is not in the repository, and every texel is drawn by the script
