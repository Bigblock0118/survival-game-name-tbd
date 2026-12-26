# Art provenance records

One small file for each pull request that adds or changes art or sound, saying how it was made and what outside material went into it (asked for by Kyle, 2026-12-26).
It covers textures, icons, models, sprites, pictures, fonts, video, sounds and music, in the game or on a store page.
The [asset register](../asset-register.md) stays the list of everything that ships: the pull request adds its row there too, with a link to its record.
A separate file for each pull request means two art branches don't conflict over the details.

## How to add one

Make `docs/release/provenance/<yyyy-mm-dd>-<topic>.md` in the same pull request as the art, copy the template below and fill in every line.
A change to art that already has a record adds a new record that links the old one.

```
# <topic>

- Pull request: <number>
- Files: <paths or folders>
- Made by: <person or agent, and the AI model or image generator if one was used; for an image generator also the plan, free or paid>
- How: <generator script and how to run it, hand-drawn, recorded in game, edited from a source, or image generator>
- Third-party material: <none; or each source with its author, link, licence, and whether it ships or was only a reference>
- Changes to third-party material: <cut, re-coloured, re-encoded and so on; or none>
- Approved by: <Block or Kyle, date, what they were shown>
- Unknown: <anything the repository can't show; or none>
```

## Rules

- Write only what you know. A fact you can't check is "unknown", and one you have only from a description says who said it.
- Outside material that ships is CC0 or similar only; anything else waits for Block or Kyle.
- Don't strip provenance metadata or watermarks from a generator's output.
- The repository is public: no account names, email addresses, local paths or private links. A prompt goes in only if it holds none of those.
- A `SOURCES.md` beside sound, music or UI files stays where it is; the record links it instead of copying its rows.
