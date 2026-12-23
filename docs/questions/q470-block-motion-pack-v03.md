# Questions 470 to 473

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by Block's motion pack v03:

470. **First-person framing:** the pack frames the tool itself (the axe comes up close past the right of your view on the backswing), so in first person the baked clips move the tool from the game's resting place to the pack's framing and back.
     Options: (a) keep the pack's framing, as built; (b) keep the tool at the game's resting place and copy only the pack's turns and moves from its first frame; (c) (a) with a field-of-view setting tuned to the pack.
     Answered by Block (2026-12-18): **(c), keep the pack's framing and add a field-of-view setting tuned to it.** Not built yet: the framing is built, the field-of-view setting is not (needs code).
471. **Clip speed:** each clip plays at its own length (the axe chop 1.6 s) down to half of it when the action's time is shorter, so a quick swing can be cut off by the next one.
     Options: (a) as built; (b) always play the clip at its own speed and make each action wait for its event (the chop lands at 0.86 s); (c) speed clips up as far as the action needs.
     Answered by Block (2026-12-18): **(a), as built for now.**
472. **More clips:** 12 motions are still hand-made (strike, cut, scoop, hand scoop, till, saw with the bow drill, stab, shoot, gather, place, drink, mark a map), and the pack has none for walking, sitting or swimming.
     Options: (a) Block sends more clips in the same rig and they go through the same bake; (b) keep the hand-made ones.
     Answered by Block (2026-12-18): **(a), Block sends more clips in the same rig,** baked the same way; the hand-made motions stay until they arrive.
473. **The pack's eat clip:** the right forearm turns about 43 degrees in one 1/120 s frame near 0.43 s (in the pack's own data, `RightLowerArm`), which shows as a quick twist of the forearm box.
     Fix in the pack (v04) or leave it?
     Answered by Block (2026-12-18): **smooth it in the bake:** `tools/animation/bake_motion_pack.gd` evens out that one jump, so no new pack is needed.
     First draft on branch `claude/player-visual-polish-1797979659` (pull request 511, carried on from Codex's PR 500): smooth the two abrupt third-person forearm turns in the bake, compensate the held grip rotation and re-bake; first-person keys and the other five clips stay unchanged.
     Next: the in-game co-op visual check and reviewed merge.
