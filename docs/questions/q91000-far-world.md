# Questions 91000 to 91099

Raised by the far world work (asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite"; pull request 910, `docs/roadmap/far-world.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

91000. **How far the climate stays as at the start, and whether the map has an edge** (changes Block's own answers to questions 160 and 164).
     Options: (a) no edge; the start stays temperate for 10 km each way (about 25 minutes' sprint), then grows colder to the north and warmer to the south over the next 10 km, and holds after that; (b) no edge; the climate changes slowly from the start and reaches its far ends at 10 km, today's 5 km stretched out; (c) an edge 50 km out each way (about two hours' sprint), the climate as in (a).
     Both (a) and (b) need the floating origin, and so does (c), so an edge saves little work.
     "No edge" in practice means one so far out nobody reaches it: positions lose a millimetre more of precision every time the distance doubles, so somewhere past a hundred kilometres the cap is set where walking still feels smooth.
     The southern wildwood and Kyle's taiga are placed by latitude, so they move out with the climate.
     Recommended: (a), which reads "start at 10k" as where the changes begin.
     **Answered by Block (2026-12-26, on a card): (a), no edge; the climate stays as at the start for 10 km each way, then changes over the next 10 km and holds.**
     Not built yet: Block asked for a plan before any change (2026-12-26), so pull request 910 is parked until he agrees it.
