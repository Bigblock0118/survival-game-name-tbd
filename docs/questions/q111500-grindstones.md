# Questions 111501 to 111599

Raised by automation step 3's first slice, the grindstones (asked for by Block, 2026-12-28; pull request 1115, `docs/roadmap/automation.md`, `docs/design/grindstones.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

111501. **How fast the treadle grindstone sharpens:** each stroke takes `stroke_s` seconds and gives back `share` of the tool's full edge (`data/survival.json`, `power.grindstone.treadle`).
      Built at 0.6 s and 0.1: a fully worn edge comes back in ten strokes, about 6 s of holding right click, against the whetstone's one 3 s stroke for the same edge.
      **As built until a playtest (Block's rule, 2026-12-24).**
111502. **How much quality the treadle grindstone takes:** `q_loss` quality points for a whole edge, pro rata (`power.grindstone.treadle`).
      Built at 0.5, half the whetstone's 1 point, so a tool kept sharp on the wheel lasts about twice as many resharpenings before it falls to `min_q`.
      **As built until a playtest (Block's rule, 2026-12-24).**
111503. **How fast the powered grindstone sharpens:** `stroke_s` and `share` in `power.grindstone.powered`, its share falling to as little as half when less than `max_w` reaches it.
      Built at 0.4 s and 0.2: a whole edge in five strokes, 2 s at full power.
      **As built until a playtest (Block's rule, 2026-12-24).**
111504. **How much quality the powered grindstone takes:** `q_loss` in `power.grindstone.powered`.
      Built at 0.4 points a whole edge, a little kinder than the treadle, since a steady wheel holds the angle better.
      **As built until a playtest (Block's rule, 2026-12-24).**
111505. **How much power the powered grindstone needs:** `min_w` to turn at all and `max_w` for its full share (`power.grindstone.powered`).
      Built at 30 W and 300 W: a treadwheel (90 W) turns it at the slowest share, a small water mill at full; it draws only for the moment of a stroke.
      **As built until a playtest (Block's rule, 2026-12-24).**
111506. **How long a grindstone is drawn turning after the last stroke:** `stop_h` game hours (`power.grindstone`).
      Built at 0.05 (3 game minutes), so the wheel runs down soon after someone stops grinding.
      **As built until a playtest (Block's rule, 2026-12-24).**
