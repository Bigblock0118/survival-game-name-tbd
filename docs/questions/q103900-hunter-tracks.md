# Questions 103900 to 103902: hunter track reading

Nothing here waits on an answer; issue #1203 is closed.

Raised while building Block's answer to [question 3553 (c)](q3550-footprints.md) (pull request 1039).
The design is `docs/design/footprints.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

103900. **Are the hunter track reading numbers right?**
        First draft values under `footprints` in `data/animals.json`: `hunter_life_mult` 1.5 (54 h snow, 36 h mud, 15 h sand), `hunter_view_m` 48 m (versus 32 m), `hunter_group_m` 4 blocks and `hunter_group_h` 1.0 game hour.
        **As built until a playtest (Block's rule, 2026-12-24).**
103901. **What extra details should a hunter read from tracks?**
        Built: longer readable lifetime, further draw distance, exact hour age (`under an hour old`, `1 hour old`, `N hours old`), and estimated count (`(N animals)` / `(N people)`).
        Options: (a) **keep count, exact age, longer life and further view as built** (recommended: clear payoff without cluttering the crosshair box); (b) also show speed/gait (walking versus running); (c) also flag wounded/bleeding tracks from blood signs even before spotting a blood drop.
        **Answered by Block (2026-12-28, on a card): (a), count and age as built ("Count and age, as built").**
103902. **Should hunters also see a person count on player footprints?**
        Built: yes — player and shoe tracks read `(1 person)` or `(N people)` to a hunter, matching animal tracks (`(1 animal)` or `(N animals)`).
        Options: (a) **keep person counts on player footprints** (recommended: consistent rule for every track, useful in co-op or raids); (b) show counts only for wild animal tracks, leaving player footprints as a single count.
        **Answered by Block (2026-12-29, on a card): (a), keep person counts on player footprints.**
