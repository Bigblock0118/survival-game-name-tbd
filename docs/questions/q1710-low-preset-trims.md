# Questions 1710 to 1719

Raised by the Low preset trims (2026-12-21, `docs/report/2026-12-21-low-preset-trims.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1710. **Is "Tree detail distance" the right name and set of steps for the new Graphics option?** Built as 30, 45 or 60 m (Low 30, Medium and High 60) because the preset needs a value to hold and every preset value is an option.
      Options: (a) **keep it as built** (recommended: the menu shows what Low does); (b) hide it and keep the 30 m only inside the Low preset (the menu stays shorter, but "Custom" then can't change it).
      **Answered by Block (2026-12-21, on a card): (a), keep it as built (Tree detail distance, 30, 45 or 60 m, shown in the menu).**
1711. **Draw less of the grass that is close on Low?** The census found Low's grass is about 840,000 to 1,060,000 triangles in one view whether it reaches 24 m or 46 m, because the grass past about 13 m is already a lighter copy and past 34 m one small tuft: the cost is the grass within 24 m.
      Options: (a) **on Low, hand the grass over to its lighter copies nearer** (for example full detail to 6 m, half to 12 m; recommended: about half of Low's grass triangles go, and only the grass at your feet is at full detail; it does change how the near grass looks on Low); (b) leave the detail where it is and use the Off step on the weakest machines; (c) keep it as it is.
      This is question 1380 (move the detail hand-over distances nearer) for Low only.
      **Answered by Block (2026-12-21, on a card): (a), on Low, hand the grass over to its lighter copies nearer (for example full detail to 6 m, half to 12 m); not built yet.**
1712. **Join the flat-coloured parts of a far animal too?** A joined animal is one surface per material: 5 or 6 for most, 10 for a goose, because every flat colour (bill, eyes, nose, legs) is its own material.
      Options: (a) **put the flat colours on vertex colours in one shared material** (recommended: a goose goes from 10 draws to about 6, the picture stays the same, about two hours' work and a pixel check); (b) leave them (c) also cap how many surfaces a joined animal may have.
      **Answered by Block (2026-12-21, on a card): (a), put the flat colours on vertex colours in one shared material, checked pixel for pixel; not built yet.**
1713. **Should a bedded animal that is far away show its folded legs?** The joined mesh is the standing rest pose; a bedded animal sinks by the same amount as near, but its legs are not folded under it past 30 m.
      Options: (a) **leave it** (recommended: at 30 m the legs are a few pixels); (b) a second joined mesh for the bedded pose.
      **Answered by Block (2026-12-21, on a card): (a), leave it; a far bedded animal keeps the standing joined mesh.**
