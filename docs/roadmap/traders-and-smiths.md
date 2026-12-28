# Walking traders and the copper village smith (asked for by Block, 2026-12-28)

Part of the plan in `ROADMAP.md`.
This is step 4 of [settlements and trade](settlements-and-trade.md), "copper and later".
Status: walking traders are a first draft on main (pull request 1070); the smith is a first draft on main (pull request 1113).

## Decision

**Asked for by Block (2026-12-28):** "Copper, village smith: traders bring copper and salt, and a smith casts and mends your tools."
It is one of five landmarks he picked so that copper and bronze feel like ages of their own.

Already decided, and kept to here:

- Traders and smiths appear once a player has first smelted copper, away from players' camps (Block, question 2260).
- When walking traders exist, copper comes only with them; until then bands keep their small copper goods (Block, question 3424).
- Goods are swapped in the trade window with its balance bar (Block, questions 2263 and 2267); standing is kept per player with a share for the others (question 2266).
- A specialist such as a smith can join a band that players keep supplied (Block, question 2269).
- **Which camps get a smith (decided by Block, question 107001, 2026-12-28):** once a player has smelted copper, one band camp about 500 to 1,000 blocks away gains a smithy, and any other band kept supplied through winters can draw a smith.
- **What the smith makes and mends (decided by Block, question 107002, 2026-12-28):** any copper tool players can cast, without needing the mould; mending makes a worn tool new and lifts a poor one to the smith's own good quality.
- **The smith works arsenical copper too (decided by Block, question 107904, 2026-12-28):** mending and casting, keeping its arsenic ([arsenical copper](arsenical-copper.md)).
- **What the smith charges (decided by Block, question 107003, 2026-12-28):** the player brings the copper for the piece and pays for the hours of work in goods on the trade window's balance bar, with good standing making it cheaper.
- New art is shown to Block as pictures before it goes in.

## What is there today

- There are no villages yet: only Stone Age band camps, a fire and two lean-tos each.
  Farming villages (step 3) are not built.
- Players re-edge copper tools themselves with a few hammer blows, free and with no loss, so a smith who only sharpens would have nothing to offer.
- A copper tool's quality is fixed when it is cast, and a tool worn right through is gone.
  Raising a poor tool's quality is the thing a player can't do.

## Traders (first draft on main, pull request 1070)

- A trader belongs to a block of neighbouring regions and visits its band camps in turn, a couple of days at each.
  Where a trader is comes from the world seed and the clock, so nothing ticks while nobody is near, and every machine and save agrees.
- They carry copper (ingots, now and then nuggets), salt, and a few small copper goods, and take furs, leather, cloth, pots and dried food.
- When this is built the bands' own season copper stops (question 3424).
- First version: met at the camps, walking in and out of the last stretch.
  Meeting one on the open road comes later, with the pack animals of question 2218.
- A band's people say when the trader was last there and when to expect the next visit, so a player can plan the walk.

## The smith (first draft on main, pull request 1113)

- One band camp gains a smithy: an open-sided shed with a furnace, a stone anvil and a basket of charcoal, and a smith in the leather apron the Smith class already wears.
  It is stamped between visits, like every change to a camp, never on a camp a player has built at.
- E on the smith offers trade as now, and an order: what to make or mend.
- An order takes some game hours, and the player comes back for it.
  The finished piece waits for the player who ordered it; if the smith is ever gone, it lies where the anvil stood, so nobody loses a piece.

## Co-op

- Traders, orders and the smithy live in the settlements' shared record, run by the host.
- An order is a new `request_*` through the authority, forwarded from clients, and belongs to the player who placed it.

## Build order

1. Walking traders with copper and salt, and the bands' copper moved to them: first draft on main (pull request 1070).
2. The smithy and the smith, orders to cast, mending, the field guide page and a tip that points a player with a worn copper tool to the smith: first draft on main (pull request 1113).

Each comes with smoke checks; `tests/smoke_smith.gd` checks that metal and tools handed over come back once, as one piece.
No save version change is expected: the new record fields are optional and world generation stays as it is.

## Who changes what

- **Settlement growth (pull request 1026, Gemini)** adds the `smith` role to well-supplied bands with a few copper goods a season.
  It is on main; traders pass by a camp its band has left, and this work gives that role its smithy and its orders.
- **"Make bronze an age of its own"** adds bronze as a trade good.
  This work keeps traders' goods and the smith's metals as lists in data, so bronze is added there without changing the code.
- **Bandits and fighting people (pull request 1034, Kyle)** changes how people behave when struck; traders and smiths are the same `person` entities and follow it.
