# Questions 3630 to 3639: summer heat

Nothing here waits on an answer; issue #1236 is closed.

Raised while building summer heat (Block, question 3533 (b), 2026-12-23; `docs/design/summer-heat.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.

3630. **How does summer heat fit the warm south's body heat?**
      Two answers by Block from the same day read differently.
      Question 2503 (warm south biomes, `docs/roadmap/biomes.md`): (a) body heat runs hot too, so heavy clothes, sun and work in the heat overheat you and make you thirsty faster, and shade and water cool you.
      Question 3533 (summer in general): (b) summer only spoils food faster and dries wet things, with no heat level for the player.
      Built so far: question 3533 only, with no body heat anywhere.
      Options: (a) both stand: body heat runs hot only in the warm south biomes (scrub, steppe, semi-desert) when they are built, and summer elsewhere only spoils food and dries things; (b) question 3533 replaces question 2503: no body heat anywhere, the south included; (c) question 2503 wins everywhere: body heat runs hot in any hot summer weather too.
      Claude's suggestion, not decided: (a), since the two answers were about different places.
      **Answered by Block (2026-12-23, on a card): (c), body heat runs hot in any hot summer weather too.** First draft on main (pull request 652; `docs/design/summer-heat.md`).
3631. **Should cold weather slow drying?**
      As built, heat above 15 °C speeds drying and cooler air changes nothing, so a winter woodpile seasons as fast as a spring one.
      Options: (a) no, as built: only summer heat changes drying; (b) yes: below about 5 °C drying slows, to about half at freezing.
      Claude's suggestion, not decided: (a), since question 3533 asked only for summer.
      **Answered by Block (2026-12-29, on a card): (a), only heat changes drying, as built.**
3632. **Should food carried in the open feel the summer sun?**
      As built, the sun's heat reaches only food lying out in the open; food you carry feels the air (warmer in summer) and any fire you stand by, as before.
      Options: (a) no, as built; (b) yes, half the sun's heat while you stand in the open in daylight, so a long summer walk spoils meat in your pack faster.
      Claude's suggestion, not decided: (a), since summer's warm air already spoils carried food faster.
      **Answered by Block (2026-12-29, on a card): (a), carried food feels only the air and fires, as built.**
3633. **Should the sun warm a cold body?**
      As built, the sun's heat counts only above normal body heat (the heat load that can overheat you) and for drying a wet player; a chilled player standing in winter sunshine warms no faster than in shade.
      Raised by Grok's review of pull request 652 (2026-12-24).
      Options: (a) no, as built: only air, shelter, clothes and fires warm a cold body; (b) yes: the sun's heat out in the open counts as felt warmth in the cold too, so a clear winter noon (about 3 °C of sun) helps a little and a cold spring noon more.
      Claude's suggestion, not decided: (b), since sunshine warming you is what players expect and the number is already worked out; it would make cold days in the open a little easier.
      **Answered by Block (2026-12-29, on a card): (b), the sun warms a cold body too.** Not built yet.
