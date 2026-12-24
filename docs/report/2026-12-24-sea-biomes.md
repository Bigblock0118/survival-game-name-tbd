# Sea biomes: kelp forests, seagrass meadows, mussel beds (2026-12-24)

Asked for by Kyle: "can we add dif sea biomes lie kelp forests in deep water".
Agent: Claude Code. First draft on branch `claude/sea-biomes-1798102938`.

- `SeaBiomes`: rocky reef and seagrass meadow patches from the seed alone.
- The generator leaves reef beds as bare rock; kelp grows only there, thick; eelgrass only in its meadows, thick.
- Sea mussel beds on low-water rock and gravel; raw sea mussels cook into the shared roasted and boiled mussels.
- More shellfish in clusters (Kyle OK'd the pictures): oyster clusters, periwinkles, whelks, queen scallops, soft-shell clams (dug), each raw, roasted and boiled; oyster and scallop shells as scrapers; sea mussels' own clump model. Art from `tools/items/shellfish_beds_art.py`.
- `SaveSystem.VERSION` 86 (main's next number when main was last merged in): generated chunks and plants along the coast change (the first 1024 m have no sea, so only the golden file's version line changed).
- Tests: `smoke_sea_life` 85 passed, 0 failed (reef beds bare rock in 514 of 514 reef columns sampled, none outside; 3,198 kelp stands, all on reefs, against 443 before).
