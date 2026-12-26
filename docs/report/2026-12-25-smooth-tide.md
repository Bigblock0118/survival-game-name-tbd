# The sea moves smoothly to a new tide (2026-12-25)

Asked for by Kyle: "can we make the tide rise and lower slowly instead of snapping to the next tide".

- The tide already followed the clock smoothly (about 2 mm a second of play); it snapped when the clock itself jumped, as F6's time skips do.
- Now the surface moves to its new height at most 0.06 m a real second (`Sea.eased`, `data/climate.json` "tides" `catch_up_mps`), and everything that reads the sea's height reads the moving one.
- Checked in the running game (headless): a 6 hour skip took the sea 0.65 m down in about 12 seconds, where it was one frame before.
- No save change.
- Kyle saw it on his graphics card (2026-12-26): "i like how the tide flows to the next step now".
