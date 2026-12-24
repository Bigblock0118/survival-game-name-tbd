# Approved common eider, herring gull and Atlantic puffin art

6 world nest models, 6 optional empty nests, 3 individual egg models, 6 distant sprites, 3 inventory icons and 1 optional burrow cutaway.

User approved the preview. This is an art-only handoff (no runtime code or shared registry edits).

![Coastal nests](Seabird_Nests_Preview.jpg)

![Coastal egg items](Seabird_Eggs_Preview.jpg)

## Integration

PR #638 still uses the generic bird_egg and has no separate nest IDs. The art IDs in approved-assets/ are proposals only and not yet registered. Claude can select and wire up these art entries when the game design allows; they do not set gameplay counts. Preserve existing generic eggs, all mechanics, and unrelated entries.

See [the asset pack instructions](approved-assets/README.txt) and [validation counts](approved-assets/validation.json). Offline geometry checks passed; Godot playtesting is still needed.
