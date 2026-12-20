# Questions 790 to 799

Raised by animal sounds (asked for by Block, playtest 2026-12-19). See "Open questions" in `ROADMAP.md` for the rules.

790. **How to make the better animal sounds.** Block (2026-12-19): the generated first draft goes in now as placeholders, but the sounds need to be improved.
     Answered by Block (2026-12-19): **free public-domain (CC0) recordings**, trimmed and levelled, with every source listed (chosen over generating with more detail, or recordings for voices only).
     Built: 43 CC0 recordings from Freesound (Block approved every cut from previews, 2026-12-19), listed in `assets/sounds/animals/SOURCES.md`; five sounds with no CC0 recording found stay generated.
791. **Their own volume slider?** Built: animal sounds play on the Ambient bus, so the Ambient volume setting covers them.
     Open: give animals their own slider (they matter for hunting), or keep them under Ambient.
     **Answered by Kyle (2026-12-19): give animals their own volume slider,** since a hunter listens for them.
     Built (2026-12-20, asked for by Kyle): an Animals slider in Options, Sound, on the animals' own `Animals` bus.
792. **Seasonal calls.** Built: a red deer stag roars only in the autumn rut, a fox screams only on winter nights, and a roe buck barks a little in summer; other calls go on all year.
     Open: keep calls tied to the season like this, or let them happen all year.
     **Answered by Kyle (2026-12-19): keep calls tied to the season,** as built.
793. **Distant howls.** Built: only animals near a player (the ones that exist) make sounds, so wolves are heard once they come within about 90 m.
     Open: on a wolf night, also play now and then a far-off howl from wolves that are not near yet, as a warning.
     **Answered by Kyle (2026-12-19): yes, far-off howls on a wolf night,** as a warning before the wolves come near.
     Built (2026-12-20, asked for by Kyle): `AnimalSounds.far_howl`, numbers in `data/sound.json` "animals" "far_howl".
794. **How often and how loud the far-off howls are.** Built as a first draft: about one every two and a half minutes (0.4 a minute) through the whole wolf night while no wolf is within 90 m, heard as if 75 m off and 9 dB quieter than a near howl, from one side each night.
     Open: (a) keep it; (b) rarer and only in the first hours of the night; (c) the side they come from is the side the wolves then really come from (needs the host to choose it, so co-op players hear the same).
     Recommended: (a), and tune after a playtest.
     **Answered by Block (2026-12-20): (b), far-off howls come rarer, and only in the first hours of the night.** Built on branch `claude/project-thread-34lrra`: 0.25 a minute, in the first 3 hours of a wolf night (numbers are question 1012).
