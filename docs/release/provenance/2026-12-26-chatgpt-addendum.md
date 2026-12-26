# ChatGPT packs and script-made art: the provenance addendum of 2026-12-26

- Pull request: this one (docs only).
- Files: the three December 17 packs (`data/motion_pack.json`, `assets/ui/`, `assets/textures/fx/flame_flipbook_4x4.png` and `smoke_puffs_2x2.png`), and the later art packs listed below.
- Made by: OpenAI ChatGPT, including its code-execution workflow (Codex), under Kyle's and Block's direction.
  The model version of each delivery was not established.
- Source of this record: an "artwork provenance addendum" dated 2026-12-26 that Block passed on, written for Kyle, Block and Claude.
  It is a report, so what follows says "the addendum says" wherever a fact rests on it alone.
  Its own to-do list is not an instruction from Block or Kyle.
- How: see the two tables below.
- Third-party material: real photographs were visual references for the natural-history packs and were not used as pixels, the addendum says.
  Their titles and links are kept in the vault's rights page, not copied here.
  Fonts (Open Sans, Merriweather) are separate third-party material (register section 1).
- Changes to third-party material: none recorded.
- Approved by: Kyle and Block from preview pictures, as each pull request says.
  The addendum says no manual painting, sculpting or hand-finishing step was documented in the delivery archives, and that later human changes are unverified.
- Unknown: see "Still unknown" at the end.

## The three December 17 deliveries

The addendum says the three original archives were recovered from Kyle's ChatGPT Library, that the Library records them as model-generated, and that they date from 2026-12-17.
The word "Claude" in their file names names the intended recipient for integration, not the maker.

| Pack | Method the addendum supports | Matched against this repository |
|---|---|---|
| Player motion v03 (axe chop, digging stick, knapping, fire drill, spear throw, eat) | Six skeletal clips on a 28-bone rig, exported from Blender as glTF; the axe baked at 120 Hz, the other five at 30 Hz; checked in Blender and Godot. The keyframe script is not in the archive. Not image generation. No motion-capture or outside motion reference is recorded. | The first-person and third-person v03 GLBs have exactly the same SHA-256 as the archive (`4e1c5583f8b3a13b377f3cbc21fad19d7827e0046fa5c229e236414d8c6ac882` and `64da409824369d91f0ed7f7cfeb95417448d46a928deccddc26ac518d595994d`). |
| Menu, HUD and field guide v01 (49 PNGs) | The 45 pictures in `hud/`, `handbook/` and `icons/` and the smokehouse cutaway are ChatGPT originals; whether a script or an image generator drew them is **unverified**. Three guide plates (foraged food, primitive tools, wild grains) were rendered from existing game models, per the pack's README. A user-supplied layout reference was used, not a flattened screenshot. | `tools/ui/import_ui_art.py` copies four plates and rescales 40 sprites with Pillow Lanczos; the addendum reproduced all 44 at the decoded pixel level. That shows the repository imported the pack, not that anyone redrew it. |
| Fireplace and smoke v01 | Seven campfire and hearth models exported from Blender, seven icons rendered from them; flame and smoke flipbooks, four smoke puffs, a spark and six baked maps were supplied as images, and how they were first drawn is **unverified**. | The flame flipbook has exactly the SHA-256 `817e04ce85dfdd05c35e8cd0106376faf1401cd43a826df9364574c772430a40`. The four smoke puffs match the four quadrants of `smoke_puffs_2x2.png`. Only the flame flipbook and the puff atlas are drawn by the game today. |

The comparison was made against a local snapshot of the repository at commit `227c19e5`, not against current `main`.

## Later art made by scripts

The addendum says the creator here is ChatGPT through its code-execution workflow: it wrote Python that builds coloured cuboid cells and draws pixels, and rendered sprites and icons with the project's own helpers.
Where the generator survives this is confirmed; it is not image generation and not concept art redrawn by a person.
Reference photographs were used for shape and colour only, the addendum says.

| Group | Pull requests | Where it stands (checked 2026-12-26) |
|---|---|---|
| Granite moor plants and ground | 535, 576 | On `main`; `tools/plants/moor_models.py` and `tools/ground/moor_ground_art.py` are in the repository. |
| Fen and bog plants, cranberry and bog myrtle icons and ground models | 556, 577, 678, 702 | On `main`; `tools/plants/bog_models.py` is in the repository. |
| Duck, goose and grouse nests and eggs | 680, 854 | On `main`; the generator scripts are not in the repository. |
| Eider, gull and puffin nests and eggs | 638, 679 | 679 still open. |
| Mushrooms (eight species) | 630 | Open. |
| Sand | 628 | Open. |
| Leaf-litter terrain | 554 | Not re-checked. The addendum says to verify the final version separately. |
| Legacy items (35 icons, 30 ground models) | 705 | Open. |
| Terrain refresh (19 textures) | 707 | Open. |
| Tree textures and cut-face log rings | 722, 731 | Open. The existing oak and birch models are a separate, older pack. |

Anything marked open is not in the game yet, so it is not in the Steam inventory until it merges.

## Plan and terms

- Plan: ChatGPT Plus, **confirmed by Kyle on 2026-12-26** for the 2026-12-17 to 2026-12-23 deliveries.
  This is Kyle's own statement; no invoice has been looked at.
- Terms: the addendum read OpenAI's consumer Terms of Use effective 2026-01-01 on 2026-12-26.
  It says they assign OpenAI's interest in the output, if any, to the user as far as the law allows, and that similar output can exist for other people.
  That is not a claim of exclusive copyright.
  The Business terms are separate.
  Nobody has checked whether the account used was a personal one, which the addendum assumes.

## Block's statement (2026-12-26, after the addendum)

Block wrote: "the answers would cover the art nothing was hand made by myself or kyle. and if it isnt attributed to kyles claude it is chat gpt" (Block, 2026-12-26 09:17 UTC).
This is Block's statement, kept apart from what the files themselves show.
Read with the addendum it means three things:
- Nobody, Block or Kyle, made any of this art by hand.
  It is Block's word for both of them; Kyle has not attested in his own words.
- Art that is not attributed to Kyle's Claude was made by ChatGPT.
  That covers the older tree models and textures, the 32 tool models, the mussel shell and the 13 terrain textures, which the addendum could not trace.
  For those four packs the maker is now ChatGPT on Block's statement, not on a record in the files.
- It does not say how any of it was first drawn (a script or an image generator), so that stays unverified.

## Still unknown

- Hand finishing: Block says nobody did any (above); Kyle's own attestation is still wanted for the record.
- The first authoring method of the UI pictures, the smokehouse cutaway, the flame and smoke images and the six baked maps: a script or an image generator.
  The scripts or tool records, if they exist, are with Kyle.
- A covering invoice and the account holder, for the Plus plan; the plan for any art made on other dates.
- The older tree models and their textures, the 32 tool models, the mussel shell and the 13 terrain albedo textures: the maker is ChatGPT on Kyle's note and Block's statement, but no file or archive shows it, and how they were drawn is unverified.
- Any Grok or Meshy material that ships, and the Meshy plan (register sections 3 and 4).
- Block's and Kyle's decision on whether AI-made pictures ship at all.
