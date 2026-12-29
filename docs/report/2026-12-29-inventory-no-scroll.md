# The inventory never scrolls (2026-12-29)

Asked for by Block: "inventory menu should never require scrolling".

What scrolled before: with a large pack, pouches and more details asked for, a 1600×900 window cut off the hotbar and showed scroll bars; small windows and bigger text did too.

- The whole panel is drawn smaller when the window is too small for it, with no lower limit (`PanelFit`).
- Pack and open box lists no longer scroll on their own.
- Item details that are longer than their column are drawn smaller inside it (`ShrinkBox`), so hovering never moves a slot.
- The top bar's words wrap, so a long forecast doesn't widen the screen.

`FitScroll` is removed; nothing else used it.

The cost: in a window smaller than 1280×720 the words get small (about half size at 800×600).
