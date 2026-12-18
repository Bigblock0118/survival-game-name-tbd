# Questions 152 and 153

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the world lighting:

152. **Eye adaptation:** answered by Block (2026-12-17): **eyes adjust, but complete darkness still needs a light to do much.** Built: the eye opens up slowly in the dark (about 20 s) and closes fast in bright light (about 2 s), at most 2.5x and never darker than the tuned look, so stepping out of a dark hut into noon dazzles briefly and a moonless night stays dark without a fire or torch.
     The light it adapts to comes from the sky light, the shelter class where you stand, and a fire or lit torch nearby (`SkyLight.eye_target`, `eyes` in `data/lighting.json`).
     Graphics option "Eye adaptation", on by default.
153. **Moonlight in gameplay:** answered by Block (2026-12-17): **no.** The moon affects only the lighting (moonlit nights are easier to see in), nothing else in the game.
