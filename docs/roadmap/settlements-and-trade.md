# Settlements, NPC people and trade (Block, question 2216, 2026-12-22)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

## Decision

Block chose to **start planning NPC villages, settlements and trade now** (question 2216, 2026-12-22, from the Vintage Story comparison check, `docs/report/2026-12-22-vintage-story-ideas-check.md`).
Planning came first; a simple test version of the first step is now being built (Block, 2026-12-23; see "Test version").
The feature expansion direction (`docs/roadmap/feature-expansion.md`, Block, 2026-12-22) listed settlements last among its proposals; question 2216 started the planning now.
**Decided by Block (question 2268, 2026-12-22):** building starts after the M8 copper bridge with the first step (Stone Age bands and barter), and each later step comes with its age.
That timing is superseded:
**Decided by Block (2026-12-23):** "Let's begin a simple test version of settlements for the storage into copper, add more and refine as the next ages come in" (read as the Stone Age into copper).
On a card the same day he chose the slice: band camps in most regions, a few people near players, the trade window with its balance bar, goodwill, seasonal goods, and copper goods once a player has smelted copper; fighting, raids, learning, villages and walking traders come later.
See "Test version" below.

## The idea as raised

The outside comparison suggested discovering small settlements or founding your own, with NPC farmers, smiths, hunters, traders and builders.
Settlements would have needs (food, fuel, tools, shelter) that players can supply, so they grow, specialise and trade along routes, which gives a reason to make goods in bulk.

## Design (planning draft, 2026-12-22)

This section began as a proposal for Block and Kyle to react to.
Block answered every one of its questions, 2260 to 2275, on 2026-12-22 (`docs/questions/q2260-settlements-and-trade.md`, `docs/questions/q2270-settlement-raids.md`); the lines marked "Decided by Block" are his choices, and the rest is the proposal that goes with them, to be checked again as each step is built.
Numbers (people drawn, worth per item, how fast standing moves) are set when building starts.
It follows the rules every system follows: realism first, lightweight simulation, co-op ready, and the Low hardware tier.

### What it is for

Other people give the world three things it doesn't have now.
- **A use for surplus:** a pile of tanned hides, smoked fish or chert blades can be exchanged for what a player can't yet make or find nearby (salt from the coast, obsidian, a copper awl), so bulk work pays.
- **Knowledge from outside:** a band that knows how to set a fish weir or fire a pot shows it, which joins the progression aids (carvings, old work sites, journal) instead of a tech tree.
- **A world that has a history:** paths, camps and fields made by people who were here before, and who are still about.

What it is not: a city builder or a quest giver.

### Who the people are, age by age

Realism says the first farmers and the last hunter-gatherers lived side by side for centuries, and that metal arrived by trade long before people smelted it themselves.
The proposal follows that.
- **Stone Age bands (from the start):** small groups of hunter-gatherers, a handful of people shown at a camp of two or three lean-tos or skin tents beside water, moving between a few seasonal camps in their home area (a fishing camp in summer, a sheltered camp in winter).
  They trade what their land gives: furs, dried fish, flint or obsidian from their own outcrops, ochre, shell beads, birch tar.
- **Farming villages (when players reach farming):** a few longhouses of posts, wattle and daub with a thatched roof, small fields, a pen of goats or sheep, pottery.
  They want what farmers lack: game meat, furs, good stone, salt; they give grain, seed (a domestic line, question 2215), wool, cloth, pots and cheese.
- **Traders and smiths (copper and later):** a trader who walks a route between settlements with a pack (later a pack animal, question 2218) carrying copper, salt, amber and fine stone; a smith in the larger villages who casts and mends tools.
- **Later ages:** towns with a market, standard goods that act like money (copper ingots or rings in the copper and bronze ages, weighed silver or coins with iron), roads.

**Decided by Block (question 2260, 2026-12-22):** Stone Age bands are in the world from the start; farming villages appear when a player first sows a field, and traders and smiths when a player first smelts copper, each placed in regions away from players' camps.

### Found, and later founded

The proposal starts with settlements the world makes, placed by world generation per region like the old camps (`Camps.place_region`), from the world seed so every player and every save agrees.
Their buildings are stamped like the camp lean-to (`Shapes.stamp_generated`), leaving the chunks unmodified until someone changes them.
**Decided by Block (question 2261, 2026-12-22):** settlements are only the ones the world makes; founding one (people coming to live at a player's camp) is asked again after the first steps are built.

### What players do with them

**Decided by Block (question 2262, 2026-12-22):** barter, learn techniques, and supply what a settlement is short of; hiring help is not planned.
Block put learning, hearing what they need, a place at their fire and their coming to you on the list to build, without quests (2026-12-29; [hand-work.md](hand-work.md)).

- **Barter** (question 2263 for how): goods for goods, valued by need.
- **Learn:** each settlement knows a few techniques; staying near its people while they work (or trading for it) writes the technique in the journal and unlocks its hint, the same reward as an old work site (question 2212).
  In co-op this sits beside the teaching boost players give each other (`Teaching`).
- **Supply:** a settlement short of something (fuel before winter, meat after a poor hunt) asks for it, and pays better for it.
- **Not planned:** hiring a helper (question 2262); sending goods with a trader or marrying into a village were not proposed.

### Barter without money

Realism: Stone Age exchange was barter and gift-giving between people who knew each other, where a gift made an obligation to give back later.
The proposal:
- Each item has a **worth** in hours of work, read from data (`data/trade.json`, new): how long it takes to get or make, roughly, times its quality.
- A settlement's **need** for each kind of goods (food, fuel, hides and furs, stone, tools, pots, cloth, salt, metal) goes up when its stores are short and with the season, and down when it is full; what it offers for something is worth times need.
- A trade doesn't have to balance: giving more than you take builds **goodwill**, which the settlement pays back in later trades, in teaching, or by letting you use its fire and shelter; taking more builds a debt they remember.
- **Decided by Block (question 2263, 2026-12-22):** these rules (worth by work, quality and need, and goodwill carried over) are shown in a **trade window** listing both sides, rather than goods set out on a trade mat in the world.
  Unlike crafting, which has no window, trading opens one when you talk to a person.
  **Decided by Block (question 2267, 2026-12-22):** the window shows a balance bar between the two sides for how fair they find the offer.

### How much is simulated

The proposal keeps it light, as the expansion direction asks, and pays nothing per frame for a settlement nobody is near.
- A settlement is a small record in the world's meta (like the camps' sites): its people (names, roles, ages), stores by kind (a few numbers), needs, goodwill per player, what it knows, its buildings' state.
- The record moves on **only when it is looked at**: when a player comes near, or once a season, it catches up on the time since (stores used and made, people born, aging, leaving), the same catch-up used for curing and regrowth.
  Nothing about it ticks while everyone is far away.
- **People are drawn only near players**, like animals: a capped number spawned through a queue (`Animals.spawn_queued`'s pattern), standing and moving between a few work spots (the fire, the drying rack, the weir, the field) on a daily routine, with work motions from the action animations.
  What they "make" comes from the catch-up, not from their motions, so they never place blocks or items themselves.
- A settlement's buildings change only between visits: a new house or a fallen one is stamped when the record catches up, out of sight.
- Cost on the Low tier: a cap of about six people drawn near a player (they share the player body, `PlayerRig`, with a few clothes and colours), a routine step of well under a millisecond, and the walk test kept green; the numbers are set when building starts.

**Decided by Block (question 2264, 2026-12-22):** people keep routines near players, and what a settlement makes and uses is worked out in the catch-up, as above; people don't gather, farm or build in the world themselves.

### Co-op

- The host runs settlements and their people, like animals; clients see the people as entities synced like animals, and the settlement record through `NetSync.shared_state()`.
- Trades go through the authority (`request_trade_*`, forwarded by `ReplicaAuthority`), so two players trading with one settlement can't both take the same goods.
- **Decided by Block (question 2266, 2026-12-22):** standing is kept per player, and a trade by one player gives the other players a smaller share of its goodwill.
- People's ids are stable (from the seed and the settlement), and the save keeps the records.

### Realism and tone

- **Decided by Block (question 2265, 2026-12-22):** people can be hurt and fight back, and raids go both ways: a settlement can raid players, and players can raid a settlement.
  How fighting and raids work is questions 2270 to 2275 (`docs/questions/q2270-settlement-raids.md`): what makes a settlement raid, how people fight, raids while no player is near, what raiders are after, what raiding a settlement gives and costs, and one life worlds and co-op.
  - **What makes a settlement raid (Block, question 2270, 2026-12-22):** only causes players can see and change: low standing (after a theft or a raid of theirs), or a hungry season when a player's camp nearby holds plenty; they warn first (gestures, a sign left at the camp), and raid at most once a season.
  - **How people fight (Block, question 2271, 2026-12-22):** with the weapons of their age, the same as players' (clubs, spears, throwing sticks, then bows and copper), about as strong as a player; like animals they break off and flee when badly hurt, and their strikes use the same paths as players' (`Hunting`, `Thrust`).
  - **What raiders are after (Block, question 2273, 2026-12-22):** stores: they take food, tools and goods and fight to drive players off, killing only if a player keeps fighting; they leave once they carry what they came for or are hurt.
  - **Raids while no one is near (Block, question 2272, 2026-12-22):** people raid a camp only while a player is near it (awake or asleep there, waking them); a camp nobody is near is never raided by people, though animal raiders still take food from storage as now (`Raiders`).
  - **Raiding a settlement (Block, question 2274, 2026-12-22):** only standing with the raided settlement falls; the other settlements don't hold it against the raider.
    Its stores (ordinary placed storage) can be taken, its people fight back, and a raided settlement loses people or moves away (question 2269).
  - **One life worlds and co-op (Block, question 2275, 2026-12-22):** no special rules: a death in a raid counts like any death (out for good in a one life world); in co-op a raid on a camp comes for the players near it, and its standing loss falls on whoever raided or stole; the host runs the fight, as it runs wolves.
- The trade window shows their view of an offer as a balance bar (Block, question 2267); whether people also gesture (the emote gestures co-op players have) or speak a few lines is not decided yet.
- Names, clothes and buildings follow the age and the land (longhouses on loess plains, tents in the north), never a fantasy race or a real modern people.

### Growing and shrinking

**Decided by Block (question 2269, 2026-12-22):** a settlement that is supplied through hard times grows over the years (a new family, a new longhouse, a specialist such as a potter or a smith), and one left short through a hard winter, or raided, loses people or moves away; the change is worked out in the catch-up and stamped between visits.
First draft on main (pull request 1026; `SettlementGrowth`, `docs/design/settlements.md`, questions 102600 to 102602; raids hook present, raids not built yet).
That gives players' trade a lasting mark on the world without simulating anyone in detail.

## Test version (Block, 2026-12-23)

Status: first draft on main (pull request 580).
Its design is in `docs/design/settlements.md`; its questions are 3420 to 3425, all answered (`docs/questions/q3420-settlements-test.md`).

Built in the slice:
- **Band camps:** world generation puts at most one Stone Age band camp in each 512 m region (most regions have one), beside water on open flat ground: a fire pit with two whole camp lean-tos facing each other across it (`SettlementSites`).
  The start region's band camps a short walk (120 to 230 m) from the first old camp.
- **Records:** each band is a small record on the host (people with names, roles and looks, goods, each player's goodwill), made from the seed when first needed and caught up only when a player comes near or trades: a new season brings new goods (`Settlements`).
- **People near players:** when a player comes within about 96 m, the band's people (3 to 5, at most 6 drawn) come out and walk between work spots round the fire, keeping to the fire at night; they go in when everyone has left.
  Each walk is one entity change, and every machine works out where they are on it from the clock.
  They wear hides, with furs in autumn and winter, on the player body.
- **Trade window:** E on any of a band's people opens it (Block, questions 2263 and 2267): what you carry that they want, what they have, the mat between, and a balance bar; the host decides (`request_trade`).
  Worth is hours of work times quality; what they give is worth times their need for that kind (by season, less when they already hold plenty); their own goods cost 15% more.
  Since the goodwill loop fix (first draft on main, pull request 800): each trade is priced over the change it makes to what the band holds, and their own goods cost 15% more than their want for them, at least 15% over worth, so trading a thing away and back can't raise goodwill; how they price scarce goods stays as built (decided by Block, question 5040, 2026-12-24).
  First draft on main (pull request 655, Codex): the window and host guard both sides of a trade against changed row contents, resolve the quoted goods before merging same-kind gifts, and rebuild clicked rows safely.
  Next: watch in a co-op playtest that a whole offer clearing when a chosen row changes reads clearly.
- **Goodwill:** giving more than you take builds it, credit uses it; up to half of what they ask can be covered by it; others get a quarter of each change (question 2266).
- **Copper:** once any player has smelted or cast copper (the journal, or carrying a cake, bar or casting), bands have copper awls, beads, fishhooks and now and then a knife, as copper reached Stone Age peoples by trade.
- Save version 57 introduced the first band camps; co-op: records in the shared state, trades forwarded from clients; field guide page "People and trade".

Block's answers to the test version's questions (2026-12-23), first draft on main (pull request 592):
- **Finding a band (decided by Block, question 3420 (a)):** smoke rises from each band's fire and is seen from far off (`BandSmoke`, about 640 m), and the old bark map at the first abandoned camp marks the nearest band's fire; the first band now camps 120 to 230 m from that old camp, so it is always on the map's page.
- **The band's fire (decided by Block, question 3423 (a)):** it burns with its smoke and light while the band's people are out, kept fed by them so it uses no one's fuel, and goes cold when they go in.
- **Theft (decided by Block, question 3422 (a)):** taking down a piece of a band's lean-tos lowers your standing with that band by what it was worth, and the band puts its camp right when its people next come out at most once a season (decided by Block, question 3425 (a)), so a camp can't be stripped for building pieces again and again.
- **Anger at a taken-down camp (asked for by Block, 2026-12-28):** the band is angry with the player who takes its camp apart, will not trade with them for two days, and its people turn to face them; first draft on branch `claude/project-thread-iof738` (pull request 1035), putting the pieces back calms them at once (decided by Block, question 103502).
- **Goods at the season's turn (decided by Block, question 3421 (a)):** food and fuel players brought are used up, and the band keeps half of everything else (tools, pots, hides, stone) beside the new season's goods.
- **Copper before traders (decided by Block, question 3424 (a)):** bands keep their copper goods until walking traders are built (step 4), then copper comes only with the traders. The traders are a first draft on main (pull request 1070), and bands no longer have copper of their own.

- **Small signs of life (asked for by Block, 2026-12-28):** people breathe out of step, blink, turn their heads to whoever is near, carry a spear or basket, stir a pot or tend the fire, and have a soft shadow under their feet; first draft on main (pull request 1149).

Left for later steps (each with its age, as before):
- Learning techniques from bands (step 2), farming villages (step 3), walking traders and smiths (step 4), towns and standard goods (step 5).
- People being hurt, fighting back and raids both ways (questions 2265, 2270 to 2275): people being struck, fighting back and fleeing, and bands raiding a player's stores are a first draft on main (pull request 1034, built with Kyle's bandits, `docs/roadmap/bandits.md`); players raiding a band (question 2274) is not built yet.
- Growing and shrinking with supply (question 2269), founding a settlement (question 2261), gestures or speech beside the bar (question 2267).
- Their own art: tents and drying racks at the camp; people use the player body and camp lean-tos for now.

## Villages and cart traders

Asked for by Block (2026-12-29): more established villages once machines have come, possibly with travelling traders and carts.
Block OK'd a short spec for it (2026-12-30) after answering its questions:

- **Two kinds of village (decided by Block, 2026-12-30):** a timber farming village that arrives in the farming age, and larger stone villages that arrive in the iron age.
- **The stone village's look (decided by Block, 2026-12-30):** a medieval village of dark stone, with stone walls, iron bars and cobbled streets.
- **What a stone village has (decided by Block, 2026-12-30):** a mill, a forge and a wall, besides houses, fields and pens.
- **Where villages come from (decided by Block, 2026-12-30):** new ones are found, and a well-fed camp can also become one.
- **The carts (decided by Block, 2026-12-30):** ox carts carry bulk materials, far goods, and finished iron goods, nails, rivets and machine parts too.

Built in five pieces, one pull request each, the timber village first:

1. **The timber village:** first draft on main (pull request 1353); houses, a log wall and gate, fields, a goat and sheep pen, a well, its people and their trade.
   Block said it looks good (2026-12-31).
   Its numbers are questions 135301 to 135306 (`docs/questions/q135300-villages.md`), as built until a playtest.
2. **The stone village:** partly built on branch `claude/project-thread-l9opax` (pull request 1355): dark stone, cobble paving and iron bars that players can make too, and the village with its hall, houses, barn, wall, towers, gatehouse and gate, field, pen, people and trade.
   Next: Block's look at the video and the test build.
   Its numbers are questions 135501 to 135506 (`docs/questions/q135500-stone-villages.md`), as built until a playtest.
3. **The stone village's mill and smithy:** not started.
4. **Camps growing into villages:** not started.
5. **Ox cart traders:** not started.

Left out for now: coins, founding your own village, attacks on villages, and roads.

## Proposed build order (when: decided by Block, question 2268, then 2026-12-23; the steps themselves are a proposal)

Step 1 is being built now as a test version (Block, 2026-12-23; see "Test version"); each later step comes with its age.

1. **Bands and barter** (test version first draft on main, pull request 580; Block's answers to its questions first draft on main, pull request 592): a Stone Age band camp or two per region, people drawn near players with routines, barter in a trade window, needs and goodwill, catch-up by season, save and co-op.
2. **Learning:** techniques taught by bands, joined with the journal and the old work sites.
3. **Farming villages:** see "Villages and cart traders" above: timber houses, fields and pens, grain and seed in trade; growth and decline later.
4. **Traders and smiths:** a trader walking a route between settlements, metal in trade, tool mending.
   Started for the copper age (asked for by Block, 2026-12-28); its plan is [walking traders and the copper village smith](traders-and-smiths.md).
5. **Later ages:** towns, standard goods as money, roads; founding a settlement.

Each step needs its art (people's clothes, tents, longhouses, the trade window) shown to Block as previews first.

## Still to decide

Every planning question, 2260 to 2275, is answered (Block, 2026-12-22).
Left open, to ask when its step is built:

- Whether people also gesture (the emote gestures) or speak a few lines, beside the trade window's balance bar (question 2267 settled only the bar).
- Founding a settlement at a player's camp, asked again after the first steps are built (question 2261).
- The numbers: people drawn near a player, worth per item, how fast need, standing and goodwill move, raid strength.
- Art for people, tents, longhouses and the trade window, shown to Block as previews first.
