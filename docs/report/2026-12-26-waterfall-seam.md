# Waterfall seam (2026-12-26)

The last of the five failures from build 15's picture tour on Kyle's card (RX 5600 XT, Direct3D 12), handed to Block's side with Kyle's draft pull request 941, where it was not started.

- **Seen:** in tour shots 05 and 14, a waterfall's sheet had a hard vertical line about two thirds across, with the parts either side at different depths.
- **Likely cause (from Kyle's notes, not confirmed in a picture):** the fall's lip steps back a cell there, so the two parts of the sheet stand at different depths, and the short side face joining them (a curtain quad or a cell side face) runs across the current. Seen from the front it is nearly edge-on, and at 0.88 to 0.97 cover it reads as a line.
- **Change:** in `water.gdshader`'s side-face branch, a face seen at a grazing angle fades out (fully gone under a cosine of 0.05, fully drawn from 0.35). A fall seen from the front or the side keeps its sheet; only faces seen nearly edge-on thin out.
- **Checked:** the shader compiles (Godot 4.8 under software OpenGL, which also reports a deliberately broken line). It has not been drawn at the tour's fall yet: seed 515151, the fall nearest (705, -1337), camera 12 m back along the 3/16 turn, 1.7 m over the ground.

No save version or generation change. It changes how water is drawn, so it waits for a look by Block or Kyle.
