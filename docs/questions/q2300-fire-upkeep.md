# Questions 2300 to 2309: fire upkeep

Raised by Block's ask "Fire doesn't last long enough" (2026-12-22): keeping a useful fire going should not mean stopping every few seconds to feed it, without making a fire that burns forever.
The numbers behind these are in `docs/report/2026-12-22-fire-upkeep.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2300. **How long should wood burn?**
      Now a piece burns 0.5 game hours a kilogram for birch (`hours_per_kg`; oak longer, pine and spruce shorter), whatever its size: a stick or a piece of firewood lasts about 12 game minutes (24 real seconds), a length of raw timber 90 (3 real minutes).
      Options:
      (a) Thick wood burns slower (recommended): raw timber lasts twice as long a kilogram (birch 3 game hours, 6 real minutes; oak about 4 h 20 min), sticks and firewood 1.5 times (about 18 game minutes, 36 real seconds), kindling and wood scraps as now, since they are for lighting.
      Splitting then lights a fire faster and whole timber keeps it through the night (about 4 lengths of birch for a 12 hour night instead of 8).
      Kilns, pit firing and smelting count hours of fire, so they would need less raw timber too; charcoal stays as it is.
      (b) Everything burns twice as long (`hours_per_kg` 1.0): simpler, sticks too, but splitting stays worth nothing in burn time.
      (c) Leave the burn times and rely on questions 2301 to 2303.
      **Answered by Block (2026-12-22, on a card): (b), every piece burns twice as long (`hours_per_kg` 1.0): birch sticks and firewood about 24 game minutes, raw timber 3 game hours. Built on branch `claude/project-thread-7f3d19` (pull request 495).**
2301. **What should happen when a fire is left too long?**
      Now its embers last 1 game hour (2 real minutes; 1.5 on shale paving, 2 on fireclay bricks), then it is out and needs tinder, kindling and the drill again.
      Options:
      (a) Embers last 3 game hours (6 real minutes; 4.5 on shale, 6 on bricks), and a fire can be banked (recommended): hold left mouse with the wooden spade on a fire that has ash in it and the ash is raked over the coals.
      Banked embers keep for 8 game hours (a whole night asleep), give about a tenth of a fire's warmth and almost no light, and dry wood put on brings the fire back with no drilling.
      (b) Embers last 3 game hours, no banking.
      (c) Keep 1 game hour.
      **Answered by Block (2026-12-22, on a card): (a), embers last 3 game hours (4.5 on shale, 6 on bricks), and the wooden spade banks a fire's embers under its ash: banked they keep 8 game hours with a little warmth, and dry wood brings the fire back. Built on branch `claude/project-thread-7f3d19` (pull request 495).**
2302. **How should a fire show how much wood it has left?**
      Now only the target box says it ("1 h 30 min of wood left"); the fire looks and lights the same until it falls to embers, and the only message comes then.
      Options:
      (a) All of these (recommended): the wood drawn in the fire shrinks as it burns (three looks, well loaded, half burned and nearly gone); the flames and light drop for its last 15 game minutes; a "The fire is burning low" message to players within 12 m at 15 game minutes left; the box text counts wood laid on but not yet caught, says when wind is burning it faster, shows the wood's weight through `Units.mass`, and gives the right embers time on a hearth.
      (b) Text only: the warning message and the box fixes, no change to the look.
      (c) As (a), plus a HUD badge ("Fire low") while you are within the fire's warmth and it has less than 15 game minutes left.
      **Answered by Block (2026-12-22, on a card): (a), the wood drawn shrinks as it burns, flames and light drop for the last 15 game minutes, a "burning low" warning, and the box text fixed (wood waiting, wind, weight through `Units.mass`, hearth embers time); no HUD badge. Built on branch `claude/project-thread-7f3d19` (pull request 495).**
2303. **Should a whole stack go on a fire at once?**
      Now wood goes on one piece per right-click (charcoal 6 at a time), so 4 raw timber are 4 clicks but an evening of sticks or firewood is 30 to 60.
      Options:
      (a) Shift with right-click puts the whole stack in hand on (recommended).
      (b) Holding right mouse puts on a piece every half second until you let go.
      (c) Keep one piece per click.
      **Answered by Block (2026-12-22, on a card): (a), Shift with right-click puts the whole stack in hand on; a plain right-click still adds one. Built on branch `claude/project-thread-7f3d19` (pull request 495).**
