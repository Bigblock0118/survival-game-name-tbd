# Questions 107001 to 107005

Raised by planning walking traders and the copper village smith (pull request 1070; Block, 2026-12-28; plan `docs/roadmap/traders-and-smiths.md`).
107001 to 107003 are answered (Block, 2026-12-28); answered questions stay, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

107001. **Which camps get a smith?** There are no villages yet, only band camps; farming villages (step 3 of settlements) are not built.
     Options: (a) **once a player has smelted copper, one band camp about 500 to 1,000 blocks away gains a smithy, and any other band kept supplied through winters can draw a smith** (settlement growth, pull request 1026); (b) about one camp in four, by the world seed, whatever players do; (c) farming villages are built first and the smith lives in one.
     Recommended: (a): every player has one smith within reach, and helping a band pays off.
     **Answered by Block (2026-12-28, on a card): (a).** First draft built (`docs/design/settlements.md`, "The copper smith").
107002. **What can the smith make and mend?** Players already re-edge copper tools free and without loss, so mending has to do more than sharpen.
     Options: (a) **any copper tool players can cast, without needing the mould, and mending that makes a worn tool new and lifts a poor one to the smith's own quality**; (b) small tools (knives, awls, chisels, fishhooks) and mending only; (c) as (a), plus a few copper pieces only a smith can make.
     Recommended: (a): it gives something a player can't do alone without locking anything behind a visit.
     **Answered by Block (2026-12-28, on a card): (a).** First draft built (`docs/design/settlements.md`, "The copper smith").
107003. **What does the smith charge?**
     Options: (a) **the player brings the copper for the piece and pays for the hours of work in goods on the trade window's balance bar, with goodwill counting as usual**; (b) goods only, with the smith's own copper; (c) copper only: about twice what the piece needs, and the smith keeps the rest.
     Recommended: (a): finding copper stays worthwhile, and surplus furs and food get a use.
     **Answered by Block (2026-12-28, on a card): (a).** First draft built (`docs/design/settlements.md`, "The copper smith").
107004. **How often does a trader come, and with how much?** A number only: `data/trade.json` "traders".
     Built: a trader's round takes in a square of 2 by 2 regions (about 1 km across), two days at each camp, so a camp is visited every 8 days for about a day and a half; a pack holds 2 to 5 copper ingots, 6 to 16 salt and a few small copper goods, new each round.
     Why: about three visits to a camp in a 28-day season, and enough copper for a tool or two but not to replace mining.
     With the bands' own prices, the first ingot costs six wolf furs in spring (measured in `tests/smoke_traders.gd`).
     **As built until a playtest (Block's rule, 2026-12-24).**
107005. **What does the smith's work cost, how good is it, and how long does it take?** Numbers only: `data/trade.json` "smith".
     Built: a new tool takes one ingot's worth of copper (0.5 kg) and 6 to 9 hours of work, mending at most 0.6 of that; pieces are ready after 8 game hours (new) or 5 (mended), at quality 65; the first smith's camp lies 500 to 1,000 blocks from the first smelted copper.
     Why: the hours are about what the bands ask for a copper knife beyond its metal, and 65 is better than a first casting but short of the best a practised player can pour.
     **As built until a playtest (Block's rule, 2026-12-24).**
