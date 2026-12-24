# Trade goodwill loop closed (2026-12-24)

The first-band walk (vault task T-0105, read at main `accdc0cd`) found that a band's trade could be looped for goodwill with no goods spent.
`Settlements.balance` valued what a player gave at worth times the band's want and what they took at worth times 1.15, both from the stores before the trade, so whenever the band wanted a kind more than 1.15 (salt, cloth, metal, pots, food in winter and spring once its own was bought), giving one and taking it back in the same trade was fair and added the difference to goodwill.
Run on main's code: 60 salt-for-salt swaps gave 13.7 hours of goodwill; swapping salt for thread and back gave 15.6 hours over 60 trades, so refusing the same item on both sides alone would not close it.
Goodwill stands in for up to half the ask of later trades, so the loop bought goods at half price.

## What changed

- `Settlements.prices` prices a trade over the change it makes to what the band holds: what they hand over comes out first, then what they're given goes in, each kind at the band's want averaged over that change (`mean_need`, the exact average of `need`'s curve).
  Their own goods cost 1.15 times that mean want, never less than 1.15 times worth.
- `balance` uses `prices`; `need` (the trade window's "they need this" and "they have plenty") is unchanged; `offer_value` and `ask_value` stay as the flat prices.
- The guide's trade page says they ask more again for what they are short of.
- No save format change, no data change, no change to co-op messages.

## Checks

- `tests/smoke_settlements.gd` `_goodwill_loops`, through the real `request_trade` on its own small authority: 60 salt-for-salt trades raise no goodwill; 60 salt-for-thread-and-back trades never add to the first trade's goodwill; four dried fish fetch the same in one trade or four; a band asks more for what it is short of.
  All four fail on main's `Settlements` (13.71 h, 15.55 h, 5.600 against 5.223, and no scarcity premium) and pass with the fix.
- `smoke_settlements` alone: 131 passed, 0 failed.

## Open

Question 5040 (`docs/questions/q5040-trade-pricing.md`): how a band should price what it is short of; Block chose option (a), keep it as built (2026-12-24).
