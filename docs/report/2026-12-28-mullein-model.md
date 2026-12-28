# A better mullein model (Kyle, 2026-12-28)

Kyle sent a picture of a flowering great mullein, a square post with yellow squares on it, and asked for a better model.

- All four stages (young, mature, flowering, seeding), two looks each, are redrawn in `tools/plants/plants_voxel.py`, in 2 cm cells instead of 2.5 cm.
- In flower: a rosette of broad leaves, leaves clasping the stem and shrinking upward, and a tapering spike of buds with yellow flowers round it.
- In seed: a rough dark brown club of split pods on a dry stalk with a few limp leaves.
- The far sprites and their frame sizes are drawn again from the new models, so near and far match.
- Only the mullein's rows in `assets/models/voxel_plants.json` changed. A full run of the script now would drop the shore plants and nests (other scripts add them), so the eight rows were put in on their own.
- A flowering plant has about 2,400 cells (920 before), the same as meadowsweet.
- Heights, stages, what it gives and saves are unchanged.
