# Questions 3280 to 3289: thunder

Raised by making the thunder heard (asked for by Block, 2026-12-23: "thunder needs sound"; `docs/roadmap/wind-and-weather-effects.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3280. **How often should lightning flash in a full thunderstorm?**
      A game minute is 2 real seconds, so the far flashes (`data/climate.json` "storms" `strike_chance` 0.55 a game minute, first draft) come about every 4 real seconds, and with the ground strikes near you a full storm gives a thunderclap every few seconds, about half of them cracks within 1.5 km.
      Now that the thunder is heard, that can make a storm a nearly constant roar.
      The ground strikes that can start fires (question 550) are not changed by this.
      Options:
      (a) About one far flash every 10 real seconds (`strike_chance` 0.2) (recommended: a storm still flashes often, and each clap can roll out before the next).
      (b) Keep the first draft's rate, about every 4 seconds.
      (c) Fewer still, about one every 20 seconds (`strike_chance` 0.1).
      **Answered by Block (2026-12-23, on a card): (a).** `strike_chance` is 0.2 (first draft on branch `claude/project-thread-huqxez`, pull request 563).
