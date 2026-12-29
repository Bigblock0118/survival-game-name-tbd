# Questions 115501 and 115502: hunting hit and wound feedback

Unanswered questions here are open as issue #1218: answer there.

Raised while building Block's hunting feedback notes of 2026-12-28 (pull request 1155).
The design is `docs/design/animals-hunting-traps.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

115501. **Are the wound numbers right?**
        In `data/animals.json` "wounds": `limp_share` 0.4 (Block said about 40% health), `limp_drop_m` 1.5, `trail_h` 6 game hours, `limp_dip` 0.09 of its height; in `data/sound.json` "animals": `wounded_per_min` 1.5.
        **As built until a playtest (Block's rule, 2026-12-24).**
115502. **Are bows, spear-throwers and slings drawn by holding right click?**
        Built: yes, like the thrown spear (question 108201), so the aim cue has a draw to show. A click now looses after the draw time (bow 1.4 s, spear-thrower 1.1 s, sling 2.0 s, less with quality) and not at once.
        Options: (a) **hold to draw, as built** (recommended: it works like the spear); (b) loose on the click as before, with the cue only for thrown spears and sticks.
        Kept as built for now: the pick of the project's coordinator (a Claude session) on 2026-12-28, not Block's or Kyle's answer, so the question stays open.
