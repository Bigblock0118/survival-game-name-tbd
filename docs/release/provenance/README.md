# Art provenance records

One small file for each pull request that adds or changes art or sound, saying how it was made and what outside material went into it (asked for by Block and Kyle, 2026-12-26).
It covers textures, icons, models, sprites, pictures, fonts, video, sounds and music, in the game or on a store page.
The public record is kept as short as possible (Block, 2026-12-26): only the method and any outside source with its licence.
Who or what tool made it, which account or plan, who approved it, prompts and anything unknown go in the developers' private vault, not here.
A separate file for each pull request means two art branches don't conflict over the details.

## How to add one

Make `docs/release/provenance/<yyyy-mm-dd>-<topic>.md` in the same pull request as the art, copy the template below and fill in every line.
A change to art that already has a record adds a new record that links the old one.

```
# <topic>

- Pull request: <number>
- Files: <paths or folders>
- How: <generator script and how to run it, recorded in game, edited from a source, or made with an AI assistant>
- Third-party material: <none; or each source with its author, link, licence, and whether it ships or was only a reference>
- Changes to third-party material: <cut, re-coloured, re-encoded and so on; or none>
```

Then add the details the public record leaves out to the vault's art rights page (the `project/art-rights.md` note) or tell Block or Kyle, who keep it.

## Rules

- Write only what you know. A fact you can't check is left for the vault as "unknown", not guessed.
- Outside material that ships is CC0 or similar only; anything else waits for Block or Kyle.
- Don't strip provenance metadata or watermarks from a generator's output.
- The repository is public: no account names, plans, email addresses, local paths or private links. A prompt goes in only if it holds none of those.
- A `SOURCES.md` beside sound, music or UI files stays where it is; the record links it instead of copying its rows.
