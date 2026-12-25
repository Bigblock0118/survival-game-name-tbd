# Fish frames, stockfish and the beach seine (2026-12-24)

Kyle's ocean picks 6 and 7, built on branch `claude/project-thread-cv5hkk`.

- Three fish frames (one, two and three bars; 20, 40, 60 fish) as rack items, drawn with each fish by its species, big fish in pairs and herring and roach in strings of four.
- Raw fish keep their species from butchery; a blade with a raw fish in the off hand splits it, drying in 0.6 of the time.
- Fish drying in cold air with no fire become stockfish (new item, keeps about 100 days).
- The beach seine: set out on the bank, held ends follow their players, the swept water is summed, and with both ends ashore the haul lands fish by habit, area and local stock; it wears, more over rock, and tears.
- New field guide page "Fish frames, stockfish and the seine"; icons and ground models from `tools/items/fish_frames_art.py`.
- Tests: new step `smoke_fish_frames`; full smoke test run before the pull request.
- No save version change: new item ids, a new entity type and new stack keys; old saves load.
