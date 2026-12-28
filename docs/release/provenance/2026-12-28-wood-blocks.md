# Wood blocks by wood

- Pull request: 1124
- Files: `assets/textures/blocks/wood_plank.png`, `wood_plank_top.png`, `wood_log.png`, `wood_log_top.png`, `wood_rough.png`, `wood_rough_top.png`
- How: colourless copies of the project's own approved plank, hewn log and rough log pictures, made by `tools/items/wood_block_art.py` (each picture divided by its average colour and scaled to a grey of 0.80). The game tints them to each wood's colour, and draws the project's own tree bark pictures on rough log sides.
- Also: `assets/textures/blocks/wood_frame_<wood>.png` (one strip of seven tiles per wood), made by `tools/items/wood_frame_art.py` from the project's own framed wall faces by recolouring the frame and braces.
- Third-party material: none
- Changes to third-party material: none
