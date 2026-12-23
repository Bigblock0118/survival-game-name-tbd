# Settlements, NPC people and trade (Block, question 2216, 2026-12-22)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

## Decision

Block chose to **start planning NPC villages, settlements and trade now** (question 2216, 2026-12-22, from the Vintage Story comparison check, `docs/report/2026-12-22-vintage-story-ideas-check.md`).
Planning first: nothing is built, and no milestone or build order is set yet.
The feature expansion direction (`docs/roadmap/feature-expansion.md`, Block, 2026-12-22) listed settlements last among its proposals; question 2216 started the planning now.
**Decided by Block (question 2268, 2026-12-22):** building starts after the M8 copper bridge with the first step (Stone Age bands and barter), and each later step comes with its age.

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
That gives players' trade a lasting mark on the world without simulating anyone in detail.

## Proposed build order (when: decided by Block, question 2268; the steps themselves are a proposal)

Step 1 starts after the M8 copper bridge; each later step comes with its age.

1. **Bands and barter:** a Stone Age band camp or two per region, people drawn near players with routines, barter in a trade window, needs and goodwill, catch-up by season, save and co-op.
2. **Learning:** techniques taught by bands, joined with the journal and the old work sites.
3. **Farming villages:** longhouses, fields and pens stamped by world generation, grain and seed in trade, growth and decline.
4. **Traders and smiths:** a trader walking a route between settlements, metal in trade, tool mending.
5. **Later ages:** towns, standard goods as money, roads; founding a settlement.

Each step needs its art (people's clothes, tents, longhouses, the trade window) shown to Block as previews first.

## Still to decide

Every planning question, 2260 to 2275, is answered (Block, 2026-12-22).
Left open, to ask when its step is built:

- Whether people also gesture (the emote gestures) or speak a few lines, beside the trade window's balance bar (question 2267 settled only the bar).
- Founding a settlement at a player's camp, asked again after the first steps are built (question 2261).
- The numbers: people drawn near a player, worth per item, how fast need, standing and goodwill move, raid strength.
- Art for people, tents, longhouses and the trade window, shown to Block as previews first.
