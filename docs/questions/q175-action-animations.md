# Questions 175 to 177

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by action animations:

175. **First-person hands:** the first-person view shows only the held tool (bare hands are a plain block), so eating, drinking, gathering and drilling read only from how the item moves.
     Options: (a) leave it; (b) draw the right forearm and hand holding the tool, and the left one for two-handed tools, in the body's skin or worn mitts; (c) (b) plus the off-hand's arm.
     Recommended: (b).
     **Answered by Block (2026-12-17): (b)**, built on `claude/fp-hands`.
176. **Walking and idle motions for other players:** co-op players now move their bodies when they act, but they still glide when they walk, swim or stand.
     Options: (a) leave it; (b) add a walk and run cycle from their speed, like `AnimalRig`, plus a swim stroke and an idle breath; (c) (b) plus crouching and sitting by the fire.
     **Answered by Block (2026-12-17): (c), walking, running, swimming and idle plus crouching and sitting by the fire.** First draft built (`PlayerRig`).
177. **Motions while crafting in the panel:** knapping, carving, assembly and weaving happen in the crafting panel, over the world.
     Other players already see the knap or cut motion; should your own held view also play it behind the panel, or should the panel show the hands at work?
     **Answered by Block (2026-12-17): play it behind the panel.** First draft built (`CraftPanel.worked`).
