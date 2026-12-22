# Build report: game and fish stocks (2026-12-22)

Block chose question 2210 (a): game and fish that thin out where they are hunted and fished, and recover over game weeks.
Built on branch `claude/project-thread-cddz0g`; design in `docs/design/wild-stocks.md`.

- New helper `WildStocks`; numbers in `data/animals.json` "stocks" (validated by `GameData`).
- Kills, bleed-outs, trap and net catches, live takes from box traps and pits and grabbed young take from the stock of the 256 m square they came from; kept animals and predators' kills don't.
- Spawning near players and trap catch chances follow the local stock.
- The player notices thin places when pressing I and when taking a catch; new field guide page "Game and fish stocks".
- Saved with the authority (save version 47 to 48; the generation golden file's version line only) and sent to co-op clients as shared state.
- No new art: nothing new is drawn.
- New open questions 2230 to 2233 (square size, the numbers, predators' kills, wolf and bear stocks).
- Tests: `tests/smoke_wild_stocks.gd`.
