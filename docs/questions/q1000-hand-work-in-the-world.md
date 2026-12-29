# Questions 1000 to 1009

Raised by moving weaving and coil pots into the world and removing the crafting window (Block, 2026-12-20, questions 781 and 782). See "Open questions" in `ROADMAP.md` for the rules.

1000. **One click per crossing or coil, or hold and sweep?** Open.
      Built (first draft): one click weaves one crossing or lays one coil; a click made while the last is still being worked is kept and done next; holding the button does nothing more.
      Knapping and carving keep holding and sweeping along the edge.
      Options: (a) keep one click each (recommended: each crossing and each coil is its own choice, and a sweep would weave a whole row "over" or lay a coil at whatever width the crosshair crosses first); (b) hold left click to sweep along the row, weaving each crossing over, the way knapping sweeps.
     **Answered by Block (2026-12-21): (a), keep one click per crossing or coil.**
1001. **Where the cloth on a loom is woven.** Open.
      Built (first draft): like any weave, flat on the ground in front of the loom where its workpiece lies; the loom's own web still fills as you weave (`RackModels.loom`).
      Options: (a) keep it on the ground (recommended for now: no new aiming or model work); (b) weave on the upright web of the loom itself, aimed on the loom's face.
     **Answered by Block (2026-12-21): (b), weave on the loom's own upright web, aimed on its face. NEEDS CODE (aiming on the loom face, loom model).**
     **Built (2026-12-21): the cloth is a mat stood up on the loom's warp plane, aimed on that plane from the loom's front (`HandWorkModels.web_frame`); see "Spinning and weaving cloth" in `docs/design/spinning-and-weaving.md`.**
1002. **How a coil's width is chosen.** Open.
      Built (first draft): aim beside the pot at the next coil's height; how far out from the pot's middle the crosshair is sets the width, on an upright plane through the pot that turns to face you, with the wall's outline dashed on it and a ring showing the coil you would lay.
      Options: (a) keep it (recommended); (b) aim only at the pot's rim and set the width with the mouse wheel or R before clicking.
     **Answered by Block (2026-12-21): (a), keep it: aim beside the pot and the crosshair's distance from the pot's middle sets the coil width.**
1003. **The typed filter on long recipe lists.** Open.
      Block's answer to question 836 keeps "a filter box from 12 recipes", but that box was in the crafting window, which question 782 removed; the pick list by the crosshair keeps the mouse captured and uses the letter keys, so it has no typed filter.
      Built: no filter box anywhere now; long lists still have group headings, the held tool's narrowing and "Show N more".
      Options: (a) leave it out (recommended: the held tool and headings keep lists short, and typing would need the mouse released); (b) add a typed filter to the pick list, opened with a key such as F or Tab, that frees the letter keys while it is open.
     **Answered by Block (2026-12-21): (a), leave the typed filter out; headings, the held tool's narrowing and Show N more keep lists short.**
     **Changed by Block (2026-12-28): (b), "a search box when > 10 recipes exist";** the mouse is free on the tiles now, so the box is clicked or opened with /.
