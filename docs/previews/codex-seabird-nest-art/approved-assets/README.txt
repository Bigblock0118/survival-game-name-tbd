STONE AND EMBERS — SEABIRD NEST AND EGG ART
Private review pack, original cube geometry in the same native formats as the
approved duck/goose/grouse nests. No changes posted to GitHub.

Target: seabirds draft PR #638, https://github.com/Bigblock0118/survival-game-name-tbd/pull/638
Inspected head 4561a7fab1ec66fa0543abfbd007f5af1cb5abd0:
common eider (eider), herring gull (gull), Atlantic puffin (puffin).

INCLUDED:
- Two nest looks per bird (6 world models, 6 matched distant sprites).
- Matching empty nests (6 world models), optional future art.
- Three individual picked egg box models and corresponding inventory icons.
- Optional puffin burrow cutaway, a geometry-only demonstration of the
  grass-lined chamber; not a generated tunnel or a terrain change.
- Rendered JPG previews, source generator, reference notes and validation.

INTEGRATION NOTE:
The inspected PR currently uses the existing generic bird_egg item in all
three birds' lays maps. It does not define separate nest plant entries or
individual egg item IDs. The new eider_egg, gull_egg, puffin_egg and
plant.<species>_nest_* keys are PROPOSED art identifiers, not active game IDs.
The visible clutches (4 eider / 3 gull / 1 puffin) are chosen for art based on
natural nest photos; they do not dictate loot or gameplay. Egg dimensions
are approximate visual design values, not claimed exact biological averages.

AFTER APPROVAL, CLAUDE / INTEGRATION OWNER:
- Merge selected entries of seabird_nest_voxel_models.json into
  assets/models/voxel_plants.json, and of seabird_egg_voxel_items.json into
  assets/models/voxel_items.json; do NOT replace entire shared registries.
- proposed_nest_models_map.json and proposed_nest_entities_map.json are
  art registrations for data/textures.json models/entities, respectively,
  only once corresponding world entity IDs exist.
- sprite_frames.json is a data/far_art.json sprite_frames map delta.
- Copy new art files from assets/textures to matching repository paths.
  Register the three icons only once corresponding item IDs are defined.
- Empty nests and the optional cutaway are unregistered by design.
- Preserve existing generic eggs and all other gameplay until a separate
  design decision is made. Claude handles any new species-specific item,
  laying, nest placement, collection, cooking or burrow mechanics.
- Import and test in Godot. Geometry and palette checks passed offline,
  but it has not been play-tested. Eider and gull have higher voxel counts
  than most typical plants; test near/far transitions and crowded islands.

SOURCE: GAME_REPO=/path/to/game python source/seabird_models.py then
GAME_REPO=/path/to/game python source/render_seabirds.py. Requires Python,
numpy, Pillow and the game's tools/plants helpers. Source is not needed
at runtime. All art is original; no reference photo pixels are reused.
Preview renders show actual exposed voxel geometry in review lighting.
