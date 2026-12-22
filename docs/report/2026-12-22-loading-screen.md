# Loading screen like the main menu (2026-12-22)

Asked for by Kyle.
Branch `claude/project-thread-i19dut`.

- Loading into a world showed one line of text on a grey screen, and nothing moved until it was done.
  It now shows the main menu's burning campfire and logo, the world's name, what is being made, a bar with a percentage and a changing tip, then fades into the world.
- The same screen is used for a new world, a saved one, joining a co-op host (Esc gives up waiting) and Load last save.
- Loading takes about 2 s longer on the 4-core cloud machine without a graphics card (45.9 s against 43.7 s, the mean of three headless runs each, which vary by 2 to 3 s).
  Drawing is held to about a sixth of the load at most, however slow the machine.
- Tried in the real game on a software renderer: new world, saved world, Load last save, a join with nobody there and Esc, and a join to a running host.
  Pauses of the picture left there are 1 to 2 s at worst, at a few places (the join's last step about 3 s).
- Not tried on a real graphics card yet, nor on Windows.
