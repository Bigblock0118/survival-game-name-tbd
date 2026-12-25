# Questions 4310 to 4319: lighting the updraft kiln

Raised by Block's playtest note "i cant seem to light a pit kiln" (2026-12-24; `docs/design/kiln-and-lime.md`, questions 2030 to 2037).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4310. **Should a sealed kiln's dome keep rain off the fire in its firebox?**
      Found first: in dry weather a kiln lights like any fire pit (tinder, sticks and wood right-clicked onto it, a fire drill held on it), and its wood catches about 25 game minutes after the tinder.
      In rain, though, its fire went out after about 12 game minutes on tinder and kindling, before the wood caught, because only a complete clay oven was spared (Block, question 2253); so a kiln couldn't be lit, or kept burning through a 3 hour firing, in the rain.
      Built in pull request 750 as the recommended answer: (a) a sealed kiln keeps the rain off its fire, as the oven does.
      Options: (a) a sealed kiln, as built; (b) also an unsealed kiln once its dome is up (all 12 bricks laid); (c) no: rain puts out a kiln fire, as before, and the target box only warns.
      Recommended: (a), since the dome and the bricks round the firebox cover it as well as an oven's dome covers its fire, and the sealing step is what makes the kiln ready to fire.
      **Answered by Block (2026-12-24, on a card): (a), a sealed kiln keeps the rain off its fire, as built.**
4311. **Should the target box warn before you light an open fire in the rain?**
      Built in the same pull request as a first draft: holding a fire starter at a laid fire in the open while rain or snow falls on it, the box adds "Rain is falling on it: lit here, it goes out before the wood catches (light it under a roof, or in a sealed kiln)".
      Options: (a) keep the warning, as built; (b) also refuse to drill while it rains on the pit; (c) no warning.
      Recommended: (a): the player can still try, and learns why it goes out.
      **Answered by Block (2026-12-24): (a), keep the warning, as built.**
