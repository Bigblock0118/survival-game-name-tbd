# Questions 3840 to 3842: the predator stock

Nothing here waits on an answer; issue #1242 is closed.

Raised while building Block's answer to question 2233 (b): wolves and bears get a stock that thins when they are killed (`docs/design/wild-stocks.md`).
These are suggestions, not decisions: each is built as its recommended option until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3840. **One stock for wolves and bears together, or one each?**
      Built: one "predators" group, as question 2233 put it, so killing a bear also makes wolves fewer there and the other way round.
      Options: (a) **one shared predator stock** (recommended: what the answer to 2233 said, and the land holds only so many big hunters); (b) a wolf stock and a bear stock of their own, so each only thins its own kind.
      **Answered by Block (2026-12-29, on a card): (a), one shared predator stock.** As built. An earlier card pick (2026-12-24) was (b), a wolf stock and a bear stock; the newer one stands unless Block says otherwise.

3841. **Are the numbers right?**
      Built: a wolf or bear killed takes 0.25 of the stock (a young one half that), and the gap to full closes by about two thirds in 30 game days, slower than any other group.
      A pack of three wolves killed leaves a quarter: one wolf at most comes near on a wolf night and no pack; four kills empties the square for about a week.
      Options: (a) **keep these and tune after a playtest** (recommended); (b) a bear takes more than a wolf (a bear 0.5, a wolf 0.25), since there are far fewer bears; (c) grow back faster (about two weeks, like deer).
      **Answered by Block (2026-12-24, on a card): (a), keep these and tune after a playtest.** As built.

3842. **Should a thin stock also mean fewer raids by animals nobody sees?**
      Built: no. Stored food and kept hives are raided by hourly rolls for animals that aren't there as entities (`Raiders`, `HiveRaiders`), and those rolls follow no stock, for foxes and badgers too.
      Options: (a) **leave the raids as they are** (recommended: a fire, a dog and raised or sealed stores already keep raiders off, and it keeps the stocks one simple rule); (b) scale each raider's hourly chance by its stock where the store is, so hunting out wolves, bears, foxes and badgers round a camp also guards it.
      **Answered by Block (on cards, 2026-12-24 and again 2026-12-29): (b), raids by unseen animals scale with the stock.** Not built yet.
