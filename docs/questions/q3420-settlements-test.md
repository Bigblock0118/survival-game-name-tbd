# Questions 3420 to 3429

Raised by building the settlements test version (Block, 2026-12-23: "a simple test version of settlements for the Stone Age into copper"; plan `docs/roadmap/settlements-and-trade.md`, design `docs/design/settlements.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3420. **How do players find a band's camp?** The first band camps a few minutes' walk from the start (130 to 320 m), the others one in most 512 m regions; nothing points to them yet.
      Options: (a) **smoke rising from the band's fire, seen from far off, and the old bark map at the first abandoned camp marking the nearest band** (recommended: found by looking, as people found each other, and the map already marks the old camp); (b) nothing more: found by exploring; (c) a journal line pointing the way once a player has made a fire.
      **Answered by Block (2026-12-23): (a)** smoke rising from the band's fire, seen from far off, and the old bark map at the first abandoned camp marking the nearest band. Built: `BandSmoke`, the band sign in `Maps.fill_found`, and the first band 120 to 230 m from the first old camp.

3421. **What happens to the goods players trade to a band when the season turns?** Built now: a new season brings the band a fresh set of goods, and what players brought has been used or traded on.
      Options: (a) **food and fuel are used up, and they keep half of everything else (tools, pots, hides) beside the new season's goods** (recommended: what you trade leaves a mark, and a band you supplied with pots has pots to spare later); (b) as built: all of it is used or traded on; (c) they keep all of it, and need falls until they use it.
      **Answered by Block (2026-12-23): (a)** food and fuel are used up, and they keep half of everything else beside the new season's goods. Built: `Settlements.kept_at_turn`, the record's `brought`.

3422. **Can players take down a band's lean-tos or take from its camp?** Built now: the band's lean-tos are ordinary placed pieces, so a player can take them down as at any old camp, and nothing follows.
      Options: (a) **taking a band's pieces or things counts as theft: their standing with you falls by what it was worth, and they put the camp right at the next catch-up** (recommended: conduct matters, as question 2265 asked, without fighting yet); (b) leave it as built; (c) a band's pieces can't be taken at all.
      **Answered by Block (2026-12-23): (a)** taking a band's pieces counts as theft: standing falls by what it was worth, and they put the camp right at the next catch-up. Built: `Settlements.took_piece` and `Settlements.mend` (once a season; question 3425).

3423. **Should the band's fire burn while its people are out?** Built now: their fire pit is cold, like an old camp's.
      Options: (a) **yes: a burning fire with its smoke and light while people are there (they keep it fed, so it uses no one's fuel), cold again when they go in** (recommended: a camp reads as lived in, and the smoke helps question 3420); (b) leave it cold; (c) a real fire that burns its own fuel, which players can feed for goodwill.
      **Answered by Block (2026-12-23): (a)** a burning fire with its smoke and light while people are there, kept fed by them so it uses no one's fuel, cold again when they go in. Built: `Settlements.keep_fire` and `put_out`.

3424. **Should bands have copper before walking traders come?** Built now as a stand-in: once any player has smelted or cast copper, bands sometimes have copper awls, beads, fishhooks and a knife (question 2260 had traders and smiths appear when a player first smelts copper; walking traders are step 4).
      Options: (a) **keep it until walking traders are built, then copper comes only with them** (recommended: copper reaches the game now, and moves to the traders when they exist); (b) no copper with bands: wait for the traders; (c) bands keep some copper for good, beside the traders.
      **Answered by Block (2026-12-23): (a)** keep copper with the bands until walking traders are built, then copper comes only with them. As built; moves to the traders in step 4.

3425. **How often should a band put its camp right?** Built now (from Block's answer to question 3422): a band whose lean-tos were taken down puts the missing pieces back when its people next come out, at most once a season, so a player could take a camp's thatch, posts and walls once a season at the cost of goodwill.
      Options: (a) **once a season, as built** (recommended: the camp is whole again on the next visit and the cost in goodwill outweighs the pieces); (b) every time its people come out (the camp is always whole, but it becomes a free supply of building pieces for anyone who doesn't mind the goodwill); (c) only pieces the band can make again from its own goods, so taking from a band leaves it poorer until the next season.
      **Answered by Block (2026-12-23): (a)** once a season, as built (`camp.mend_per_season`).
