# Questions 150 and 151

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by M5 haulers:

150. **Hauler numbers:** answered by Block (2026-12-18): **keep the numbers,** and lying snow and frozen ground (question 200) make the sledge much easier to drag.
     **Built (first draft):** `Haulers.ground_at` gives snow, ice and frozen ground; the plank sledge drags 1.8, 1.7 and 1.3 times as easily there (a load never makes you faster than walking free).
151. **Logs and blocks on a hauler:** answered by Block (2026-12-18): **a hauler can also take one felled log lashed on,** dragged with it and weighed by its length and species; full blocks stay off haulers.
     **Built (first draft, same branch):** while pulling a hauler, cordage right-clicked on a felled log beside it lashes the log on (`Haulers.lash`; at most `log_max_m`: travois 3 m, sledge 5 m; one log); it weighs its volume times its wood's density, 1.4 times while green (`Haulers.log_kg`); cordage on the hauler again cuts it loose beside it.
