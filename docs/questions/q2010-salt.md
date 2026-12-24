# Questions 2010 to 2019: salt springs and salting

Raised while building salt (Block chose it from the ranked list of missing survival systems, 2026-12-22; the first copper-bridge suggestion of question 331), branch `claude/project-thread-4lwzjr`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2010. **How rare should salt springs be, and where should they rise?**
      Options: (a) **about one in every second 512 m region, only where shale, limestone or sandstone lie below, on the region's fault, ringed by a white salt crust** (recommended: brine comes from salt in bedded rock and rises where a fault breaks it, so it stays logical and a find without a long trek); (b) very rare, one in four or five regions, so a spring is worth a journey and a place to settle near; (c) one or two in every region, so salt is everyday early on.
      **Answered (b) by Block (2026-12-22): very rare, worth a journey.**
      Built: about one region in four or five (`SaltSprings.CHANCE`), none in the first 1024 m map; if none of the regions just round the first map is picked, the first of them (in hash order) where one fits gets one, so every world has a spring within reach (9 of 32 regions round the first map in the smoke test's seed, 2 of them in that ring).

2011. **How should brine be boiled down into salt?**
      Options: (a) **in fired clay or fireclay pots on a fire, leaving salt in the pot like sap leaves syrup** (recommended: matches the roadmap's clay pots and reuses the sap path); (b) in any vessel that boils sap, bark pots and hot-stone tubs too, so salt comes before pottery; (c) clay pots that sometimes crack as the salt cake is knocked out, as Neolithic salt pots were broken.
      **Answered (a) by Block (2026-12-22): clay pots on the fire.** Built.

2012. **How should players salt meat, fish and hides?**
      Options: (a) **rub dry salt in by hand: salt in hand, right-click at nothing salts the first raw meat, fish or fresh hide carried, like linseed oil on tools** (recommended: quick, covers all three, reuses a pattern players know); (b) that, and spring brine poured into a lidded storage jar also salts the food in it, the way vinegar pickles now; (c) brine jars only, hides salted the same way in a jar or tub.
      **Answered (b) by Block (2026-12-22): dry salt and brine jars.**
      Built: rubbing dry salt stays, and spring brine poured into a lidded storage jar (the pickling jar) salts the raw meat and fish in it after a two-day soak (`BrineJars`); a jar holds brine or vinegar, never both.

2013. **Should drinking brine do something worse than be refused?**
      Now brine can't be drunk at all ("far too salty to drink").
      Options: (a) keep refusing it (recommended: simple and clear); (b) let the player drink it, and each sip takes water away instead of giving it.
      **Answered by Block (2026-12-23, on a card): (a), keep refusing it, as built.**

2014. **Should the salt crust round a spring give a little salt by hand?**
      Options: (a) no, salt only comes from boiling brine (recommended for now: it keeps pottery as the step that unlocks salt); (b) scraping the crust with a flake or knife gives a small amount of dirty salt now and then, so a first taste of salting comes before pots.
      Claude's suggestion, not decided.
      **Answered by Block (2026-12-23): (b), scraping the crust with a flake or knife gives a small amount of dirty salt now and then, so a first taste of salting comes before pots.** First draft on main (pull request 604).
2015. **Should animals come to salt springs to lick the salt?**
      Deer, goats and sheep seek out salt licks, so springs could be good hunting spots.
      Options: (a) not now (recommended: it touches the animal AI, a branch of its own); (b) grazing animals drift toward a salt spring within a few hundred metres now and then.
      **Answered by Block (2026-12-23, on a card): (b), grazing animals (deer, goats and sheep) within a few hundred metres sometimes drift to a salt spring, making it a hunting spot.** First draft on branch `claude/salt-lick-visits-1798103683` (pull request 773): `SaltLicks` (`docs/design/salt.md`); how visits show and their numbers are questions 4620 to 4622.

2016. **Should salt be part of the diet?**
      Options: (a) no salt need (recommended: the meters already cover food, water and warmth); (b) salted food gives a small bonus to how filling or healing a meal is; (c) a salt need that drops with sweating and work.
      **Answered by Block (2026-12-23, on a card): (b), salted food gives a small bonus to how filling or healing a meal is; no salt need.**
      First draft on main (pull request 704): a salted portion gives 10% more kcal and a little health when eaten, and stays salted when cooked (Block's answers to questions 4020 to 4023).

2017. **Should brine also dry into salt in the sun?**
      Options: (a) no, boiling only (recommended: inland Neolithic salt was boiled, and it keeps one path); (b) a shallow clay dish of brine left in the sun in warm dry weather slowly leaves salt, with no fire.
      **Answered by Block (2026-12-23, on a card): (a), no, boiling only (and scraping the crust, question 2014).**
