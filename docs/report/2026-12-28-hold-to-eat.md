# Hold right click to eat, and other input fixes (2026-12-28)

The fifth of the fixes from the outside code review (Block, 2026-12-28; plan: `docs/roadmap/code-review-fixes.md`).

- **Eating is a held right click.**
  Hold it for about half a second with food in hand, anywhere, also when aimed at a fire or a basket: the hand goes to the mouth and one is eaten; keep holding for another.
  Before, a click with food in hand ate it at once, so the nine recipes that start from food (four jams, young cheese, honeyed meat and fish, two honey flatbreads) could never be laid down without Shift.
- **A quick right click lays food down** for those recipes, or puts it in, on or into what it is aimed at. With nothing to do there it says to hold.
- A right click works on the thing lying there before it picks it up: a hammerstone burnishes a leather-hard pot, lime putty goes on a hide, paint tints a tool. E still picks it up.
- Spears and throwing sticks aimed at a rack, mortar, tub or any other thing that takes items are offered to it instead of thrown at it.
- With a basket or box in both hands, joining, mending, spinning, grinding, weaving, map drawing, swapping hands and drawing from the belt are refused, as digging and placing already were; and a container is lifted off a hauler only with both hands free (not while pulling another hauler, climbing or walking a treadwheel).
- Dying in a treadwheel lets go of it.
- With a torch in the off hand, C sets the beam or rubble in the other hand instead of putting the torch out.
- M does nothing while the Esc menu is open (it used to give the player control back behind the menu), and Tab opens nothing while watching others after death in a one-life world.
- In the field guide, "Your journal" and "Your tech tree" are dark ink instead of cream on parchment.
- Tests: `tests/smoke_hold_to_eat.gd`; the target hint golden file was written again for the new "Hold RMB" lines.
