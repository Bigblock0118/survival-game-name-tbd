# Approved mushroom artwork
Block reviewed and approved the exact rendered geometry on 2026-12-23.
16 world fruiting models and 16 picked-item raw/cooked box models replace their existing keys.
The 16 distant sprites, 16 inventory icons and sprite frames match those models.
No gameplay, block/plant/item definitions, IDs or save versions change.
Only approved target entries are merged into the three shared art registries.
The art generator is supplied here as reproducible source, not runtime GDScript; set GAME_REPO to the checkout when generating.
Previews are offline renders of the supplied geometry; not Godot playtest screenshots.
World cells increase from 13,462 to 35,495 (2.64x), so check real GPU performance and visibility before merging.
