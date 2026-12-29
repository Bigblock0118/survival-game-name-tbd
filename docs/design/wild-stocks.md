# Game and fish stocks (current design)

Decided by Block (question 2210, 2026-12-22: game and fish both); first draft on main (PR 493, 2026-12-22).
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- `WildStocks` (`scripts/gameplay/wild_stocks.gd`) splits the land into squares `cell_m` (256 m) on a side.
  Each square keeps a stock level per group of species, 1 when full and 0 when hunted or fished out.
- The groups are in `data/animals.json` "stocks": deer (red and roe), boar, hill game (wild goats and sheep), small game (hare, grouse), waterfowl (duck, goose), furbearers (beaver, fox, badger), predators (wolf, bear) and fish (trout, pike, perch, eel and the sea's kinds).
  Wolves and bears share the predators group (Block, question 2233; first draft on main, pull request 667): a wolf or bear killed takes 0.25 of it, and the gap closes by about two thirds in 30 days, the slowest of any group (numbers: question 3841).
  A thinned predator stock scales the wolves' `max_near` like any other, so fewer come on a wolf night and a pack is smaller (a pack needs room for two under it), and a bear's spawn roll follows the level too.
  Raids by animals nobody sees (`Raiders`, `HiveRaiders`) don't follow any stock yet; Block decided they should (question 3842, on cards, 2026-12-24 and 2026-12-29; not built).
  `GameData` refuses a species in two groups or a group naming an unknown species.
- Only squares something was taken from are kept, as `{"cx,cz": {group: [level, game hour]}}` in `GameAuthority.stocks`.
  Nothing ticks: the level now is worked out from those two when asked (`WildStocks.grown`), closing the gap to full by 1 - 1/e every `recover_days` (6 days for small game up to 20 for furbearers).
- What takes from it (`WildStocks.take`, the group's `take` each, a young one `young_mult` of it):
  a player's kill (`Hunting._hit`: strikes, thrusts, throws and shots), a wounded animal bleeding out (`Wounds.bleed_out`), a trap's catch taken with E (`Traps.interact`, a net's whole count), a live animal from a box trap (`Traps.interact`) or a pit (`Herding.haul_out`), and a wild young one grabbed (`Husbandry.grab`).
  Slaughtering a kept animal (`Husbandry.is_kept`) takes nothing, and predators' kills don't count (question 2232).
- What follows it:
  - Spawning near a player (`Animals._spawn_species`): the species' `max_near` is scaled by the level at the player (`WildStocks.max_near`, none below `empty_below`), and a spawn goes ahead only on a roll under the level at the spot found.
  - A trap's hourly catch chances (`Traps.step`) are scaled by the level at the trap for each species (`WildStocks.scaled_odds`), after bait and lures.
- What the player sees, with no numbers: below `few` (0.6) or `scarce` (0.3), each group's `few_text` or `scarce_text`.
  - Inspect (I): `Thoughts.remark` adds `WildStocks.remark`: at water the fish or waterfowl, at an animal, carcass or trap its own kinds, elsewhere the thinnest land group.
  - The player is told when a take of theirs moves a place into a thinner band, and taking a catch from a trap on thin ground says so each time.
  - The field guide page "Game and fish stocks" (`game_stocks`, linked from "Traps and fishing").
- Saved with the authority (`"stocks"`, `WildStocks.to_save` leaves out squares grown back to full; save version 48).
- Co-op: stocks change only on the host; clients get them as shared state (`NetSync` key `"stocks"`, every 4 s when changed, `WildStocks.mirror`), so their inspect remarks read the same levels.
- Checks: `tests/smoke_wild_stocks.gd` (step `smoke_wild_stocks`).
