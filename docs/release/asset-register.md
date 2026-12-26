# Asset register

Written 2026-12-24 from `main` at `a62edbec` and the pull request list of that day.
It lists what ships in the game build, then what does not ship, then what is still unknown.
Counts are files in git (a texture or sound and its `.import` file count once).

**How sure each row is.**
"Recorded" means a file in the repository names the source and the licence (a `SOURCES.md`, `data/sound.json`, or a script header).
"Stated" means a pull request or doc says it, with no file to check.
"Unknown" means nothing in the repository says how it was made.
Licences below were copied from those records.
They were not looked up again on the source sites in this pass.

## 1. Third-party material (licensed)

All of it is CC0 (public domain) or an open font licence.
CC0 needs no credit, and the authors are listed anyway.

| Group | Files | Source | Licence | Recorded in |
|---|---|---|---|---|
| Background music | 12 `.ogg` in `assets/music/` | OpenGameArt: TinyWorlds, HaelDB, wipics, yd, cynicmusic (2), Écrivain, Trex0n, Yoiyami, Tsorthan Grove, pauliuw, Bobjt. Re-encoded and levelled by us. | CC0 | `assets/music/SOURCES.md`, `data/sound.json` "music" |
| Animal calls, alarms and footsteps | 47 `.wav` in `assets/sounds/animals/` | Freesound recordings, cut by `tools/audio/cut_recording.py`; one author or recording per row | CC0 | `assets/sounds/animals/SOURCES.md` (every row names the recording, author and cut) |
| Player footsteps and swimming | 27 `.wav` (9 surfaces x 3 variants) + 3 swim strokes in `assets/sounds/footsteps/` | Freesound: Fission9, Phil25, RNAn_SoundDesign, Nox_Sound, SpliceSound, ChristopherJngs, felix.blume, tbsounddesigns | CC0 | `assets/sounds/footsteps/SOURCES.md` |
| Thunder | 4 `.wav` in `assets/sounds/ambient/` | Freesound: Dave Welsh, roboroo, saha213131, elmoustachio | CC0 | `assets/sounds/ambient/SOURCES.md` |
| Font: Open Sans (regular, bold) | 2 `.ttf` | Google's Open Sans | Apache 2.0 (`assets/fonts/Apache-2.0.txt`, `OpenSans_NOTICE.txt`) | `assets/ui/SOURCES.md` |
| Font: Merriweather (regular, bold) | 2 `.ttf` | Merriweather | SIL Open Font License (`assets/fonts/OFL.txt`) | `assets/ui/SOURCES.md` |

Notes:
- The Freesound licence of each recording was read from its own page by the agent that added it (pull requests 265, 359 and 563; the animal clips' pull request 785 says the same).
  A spot check of a few pages before release is cheap and worth doing.
- The fonts came inside Block's UI art pack.
  The Apache 2.0 and OFL texts are in the repository.
  Steam builds should ship those licence texts with the game (a `licences` or credits screen is the usual place; none exists yet).
- Open pull request 785 (Kyle) replaces the 43 animal WAVs with 138 Ogg clips cut from 115 more Freesound recordings, all stated to be CC0, with its own table in `SOURCES.md`.
  It also asks (question 4800) whether credited CC-BY recordings may fill the gaps.
  Nothing CC-BY is on `main` today, and this register must be updated if that question is answered yes.

## 2. Made by code in this repository (procedural)

These are written by Python or GDScript generators and need no outside licence.
The generators were written by AI coding assistants (Claude Code, Codex), and their output was approved by Block or Kyle from preview pictures.
See `steam-ai-disclosure-draft.md` for why that matters for Steam.

| Group | Files | How it is made | Recorded in |
|---|---|---|---|
| Ambient sounds (wind, streams, rain, fire, birds, owls, cave air, drips) | 22 `.wav` in `assets/sounds/ambient/` | `tools/audio/make_ambient.py`, numpy noise and sine waves, fixed seed | `assets/sounds/ambient/SOURCES.md` |
| Five animal sounds with no recording (fox yelp, goat snort, hare scream, beaver slap, hare hop) | 5 `.wav` | `tools/audio/make_animals.py` | `assets/sounds/animals/SOURCES.md` |
| Block textures | 126 PNG in `assets/textures/blocks/` | Python generators (numpy, PIL) at 256 px scaled to 64. The older generators are "kept outside the repo; ask Block". 13 terrain textures were replaced by Block's terrain albedo pack (see section 3). | `docs/roadmap/art-and-textures.md`, `docs/texture_style.md` |
| Entity textures (animals, plants, tree and wood surfaces, effects) | 476 PNG in `assets/textures/entities/` | the same generators; `tools/trees/`, `tools/plants/`, `tools/fx/`, `tools/ground/` hold the ones in the repository | `docs/roadmap/art-and-textures.md` |
| Item icons | 648 PNG in `assets/textures/items/` | `tools/items/*.py` and generators outside the repository; icons are drawn from voxel boxes | `docs/roadmap/art-and-textures.md` |
| Other textures (effects, cave carvings, paint, storage) | 5 + 13 + 1 + 5 PNG | `tools/fx/`, `tools/caves/cave_paintings.py` and others | `docs/design/textures-and-models.md` |
| Voxel ground and held models | 16 JSON files in `assets/models/` (`voxel_items*.json`, `voxel_plants.json`, `voxel_scenes.json`, `voxelized.json`, mill and power models) | generators in `tools/` and outside; boxes with colours, no meshes from other people | `docs/design/textures-and-models.md` |
| Tree far views | 72 PNG in `assets/models/trees/impostors/built/` and 4 albedo and normal maps of the pack birch and oak | `tools/trees/bake_built_impostors.gd`, `bake_impostors.gd` (renders of our own built trees, and of the tree pack models in section 3) | `docs/roadmap/art-and-textures.md` |
| Field guide pictures | 54 PNG in `assets/guide/` (4 are plates from Block's UI pack) | `tools/guide/guide_art*.py` | `docs/design/hud-and-equipment.md` |
| Title logo | `assets/ui/title_logo.png` | `tools/ui/make_title_logo.py` (Merriweather Bold, after Block's mockup) | `assets/ui/SOURCES.md` |
| Title screen campfire video | `assets/ui/title.ogv`, `title.png` | recorded from the game's own render with the capture tool (`title_campfire` shot, `tests/capture/loop_frames.gd`), a 6 s loop at 1280 x 720 with no sound; no AI image or video model and no outside footage. It replaced Grok's clip (Block, 2026-12-24: "We will replace it to avoid risk"), and no frame of that clip is in it. | `assets/ui/SOURCES.md`, `docs/design/capture-tool.md` |
| Animals and the player body | built in GDScript from boxes (`AnimalModels`, `PlayerModel`) with small generated textures | game code; six 64 px player tiles were added by Codex's pull request 500 and approved by Block | `docs/roadmap/art-and-textures.md`, pull request 500 |
| 30 construction and basket models | 30 `.glb` in `assets/models/items/` | exported with the generator name "Survival voxel art" (blocky models from Block's sheets 15 and 16) | `docs/roadmap/art-and-textures.md` |
| Baked motions | `data/motion_pack.json`, `data/motions.json` | baked from Block's motion pack by `tools/animation/bake_motion_pack.gd` (pack: section 3) and hand-written motions | `docs/roadmap/art-and-textures.md` |

## 3. Supplied by Block or Kyle: how they were made is NOT recorded

**Newer evidence (2026-12-26): section 7 and the [addendum record](provenance/2026-12-26-chatgpt-addendum.md) say more about the motion, UI and fireplace packs than the rows below; where they differ, read both and note the source of each.**

The repository calls these "Block's art packs".
It never says which tool or person made them, or under which licence.
Block and Kyle know.
**This is the main gap in the register.**

| Pack | What ships | What the repository says |
|---|---|---|
| UI art pack `survival_ui_art_v01` (2026-12-17) | 44 files in `assets/ui/` + 14 icons, 4 guide plates | "original artwork made for this game" (`assets/ui/SOURCES.md`). Maker and tool not stated. |
| Tree pack v03 and fix pack v04 | 4 `.glb` (silver birch and oak with a lighter version of each), their bark, leaf and twig JPEGs, and the baked far views | "Block's six-species tree pack"; the models are 70,000 to 113,000 triangles each. Files carry the Blender glTF exporter tag only. |
| Primitive tool pack v01 | 32 tool `.glb` + 122 JPEG textures in `assets/models/tools/` | The tool models were replaced by our voxel versions; the old `.glb` files "stay for now, unused" (Block, question 960). `export_filter="all_resources"` means they still ship in the build. Checked 2026-12-26: `HeldModels.pack_model` loads a `.glb` from this folder only for a tool with no voxel model, and all 33 tools in its `PACK` table have one (`assets/models/voxelized.json`, `src` starting `tools/`), so no file here is drawn today; the voxelizer tools read them only at build time. |
| Foraged food pack v01 | mussel shell `.glb` + 2 JPEGs in `assets/models/foraged/` | Same: kept, unused except the shell. |
| Terrain albedo pack (bedrock, limestone, chert, sands, gravel, clay) | 13 block textures | "replaces those 13 block textures at 64 px" (`docs/roadmap/art-and-textures.md`) |
| Motion pack v03 (axe chop, digging stick, knapping, fire drill, spear throw, eat) | baked into `data/motion_pack.json`; source GLBs in `tools/animation/pack_v03/` (not shipped) | The pack's `README.txt` has a section headed "HANDOFF FOR CLAUDE", so it was written for an AI assistant. That hints at an AI-assisted workflow, but it does not say how the clips were made. |
| Fireplace and smoke pack v01 (flame flipbook, smoke sprites) | `assets/textures/fx/flame_flipbook_4x4.png`, `smoke_puffs_2x2.png` | "the pack's 4x4 flipbook ... four smoke sprites" |
| Farming, sled and tall grass packs, and the first 100 or so pack items | rebuilt as voxel art by our scripts; the original smooth `.glb` files were deleted (Block's choice, question 700) | `docs/roadmap/art-and-textures.md` |

**Block's answers (2026-12-24, in the project thread).**
First: "Concept art has come from grok, meshy ai or chatgpt."
Then: "None of the art was directly used, you've drawn a pixelated version, we've only used outside art as examples of what you needed to make."
So, as Block describes it, the AI-made concept art (Grok, Meshy AI, ChatGPT) was reference only, and the art in the game was drawn by Claude Code or Codex from it, in the project's blocky voxel style.
That is the route for the generated textures, icons and voxel models in section 2.

Some files in this section do not look like redrawn art, and the repository says nothing that settles them:
the four birch and oak tree models and their JPEG textures (70,000 to 113,000 triangles each, exported from Blender), the 32 tool models, the mussel shell model, the motion clips and the UI pack's panels, which `import_ui_art.py` copies from the pack and rescales.
Block says these all came from Kyle and that he believes they are all ChatGPT output, but that needs Kyle's confirmation (Block, 2026-12-24).
Until Kyle confirms, count them as probably AI-generated (ChatGPT) and treat the maker and terms as unconfirmed.
Meshy's terms were never checked, and need checking only if any Meshy output ships as it came.
Kyle's own ChatGPT art (section 4) is described by his pull requests as the art itself, so Block's answer may not cover it.

Questions for Block (and Kyle) to answer, one line each, so the register can say it:
1. **Kyle:** for the files listed above that do not look redrawn (tree models, tool models, motion clips, UI panels): were they all made with ChatGPT, did any output ship as it came, and was anything made or finished by hand?
2. If any output of Meshy, Grok or ChatGPT ships as it came: which plan or account made it, and do its terms allow commercial use?
3. If anything was bought or downloaded, what is its licence and where is the receipt?

## 4. Kyle's ChatGPT-made art

Pull requests by or for Kyle say plainly that **ChatGPT** made some art.
Checked on `main` on 2026-12-26 (this section said on 2026-12-24 that none of it was on `main`; that has changed):
- **On `main`:** the fen and bog art.
  Pull request 556 merged with its 36 voxel plant models and 36 far sprites (Codex's pull request 577, made by `tools/plants/bog_models.py`), the cranberry and bog myrtle icons (678) and their ground models (702); the pull requests call it "ChatGPT's".
  Also on `main`: the duck, goose and grouse nest and egg art (Codex's pull request 680, carried by 854).
- **Not on `main` yet (open):** pull request 722 (tree bark, leaves, needles, end grain, "Kyle's new ChatGPT art", 26 PNGs), 705 (35 icons and 30 ground models), 707 (19 terrain textures, "the user-approved artwork pack"), 628 (sand, Block) and 630 (mushrooms, Block): art "approved" by its owner and put in by Codex.

**A list Block sent on 2026-12-26 (who wrote it is not confirmed)** says ChatGPT did "artwork creation and refinement" for: voxel vegetation and mushroom models, bird nests and egg models, terrain textures (sand, soil, grass, stone, leaf litter), tree bark, foliage, needles and wood growth rings, and inventory icons, ground models, crafting materials, clothing and construction assets.
It says Claude did earlier procedural textures, code-generated tree, wildlife and object models, and the art's integration, texture mapping, model rendering and animation.
The list names no files, so it matches the pull requests above by kind only.

Not settled by this list alone: whether "ChatGPT" means pictures made by an image generator or models and textures that scripts drew (Codex runs inside the ChatGPT app, and the pull requests say the plant art was "made by `tools/plants/bog_models.py`").
The addendum of 2026-12-26 (section 7) says the later natural-history and item art is script-generated, with the generators preserved, and that the plan was ChatGPT Plus (Kyle).
Kyle's pull requests say it is the art itself, so Block's 2026-12-24 statement that outside art was only reference does not cover it.
Each file that ships from this goes in this register as AI-assisted, with the tool named, once Kyle says how it was made.
Decide whether the game will carry AI-generated pictures at all: that decides the Steam form's answer (see the disclosure draft).

## 5. Not shipped in the game (but public)

| What | Where | Notes |
|---|---|---|
| Concept art | `docs/concepts/` (`.gdignore`d, excluded from export) | `map_tiers_stone_age.jpg`; origin not recorded |
| Preview pictures and benchmark files | `docs/previews/`, `docs/benchmarks/` | our own renders, tests and screenshots |
| Promo drafts | `docs/promotion/` (11 MP4s and notes) | made by Codex from our own item art, guide pictures and old development screenshots, silent or with the game's own quiet ambience; marked "review copy only", not posted. They first held the old Grok title clip; on 2026-12-26 every shot of it was replaced (Block: "can we have groks menu video removed from all promos"): framed shots now show the in-game title clip (`assets/ui/title.ogv`, recorded from the game) and full-screen shots show gameplay recorded with the capture tool (`vert_camp_dusk_orbit`), so no frame of the Grok clip is left in them. Narration is to be recorded by Block or Kyle. Any music or voice added later goes in this register. |
| Source for Block's packs | `tools/animation/pack_v03/` | excluded from export (`tools/*`) |

Anything used on the Steam page (capsule, screenshots, trailer, description text) is also "content shipped to players" for the form, so it belongs here too once it exists.
Nothing for the store page has been made yet.

## 6. Checks before release

1. Answer the questions in section 3 and the open items in section 7, then fix those tables.
2. Ship the Apache 2.0 and OFL texts and a short credits screen (fonts; CC0 authors are optional but already collected).
3. Decide the unused smooth `.glb` files: delete them or accept they ship.
4. Re-run the sound counts: `git ls-files assets/sounds | grep -c wav` and compare with `SOURCES.md` after pull request 785 merges.
5. Update this file whenever a pull request adds art.

## 7. Evidence received 2026-12-26: the provenance addendum

Block passed on an "artwork provenance addendum" dated 2026-12-26, written for Kyle, Block and Claude.
It is a report, kept here as evidence: its own to-do list is not an instruction from Block or Kyle.
The full record is [provenance/2026-12-26-chatgpt-addendum.md](provenance/2026-12-26-chatgpt-addendum.md).
The photograph references it lists (titles and links, no photographs) are kept in the vault's rights page.

Each line says what the addendum adds and where it differs from what was recorded before.

| Group | Recorded before | The addendum (2026-12-26) | Now |
|---|---|---|---|
| Motion pack v03 | "Made with ChatGPT (Kyle, 2026-12-26)", method open | ChatGPT delivery of 2026-12-17; skeletal clips exported from Blender, not image generation; both shipped GLBs match the archive by SHA-256 | Maker and method known. Keyframe script and any hand edits unknown. |
| UI pack | Maker ChatGPT (Kyle), method open | Delivery of 2026-12-17; 45 pictures are ChatGPT originals with the script-or-generator question open; 3 plates rendered from game models; 44 of 44 imported files match; fonts are separate | Maker known. Method of the 45 and the smokehouse cutaway unverified. |
| Fireplace and smoke | Maker ChatGPT (Kyle), method open | Delivery of 2026-12-17; flame flipbook and the four smoke puffs match the archive; first drawing method unverified | Maker known. Method unverified. |
| Bog, moor, nests, mushrooms, sand, leaf litter, legacy items, terrain refresh, tree textures | "ChatGPT's" in Kyle's pull requests; image generator or script unknown | Made by scripts ChatGPT wrote; generators preserved; photographs only as references | Method known where the generator is kept. Nest scripts are not in this repository. |
| Older tree models and textures, 32 tool models, mussel shell, 13 terrain albedo textures | Kyle: ChatGPT (same day) | "Need independent source verification"; origin not established | Maker: ChatGPT, on Kyle's note and **Block's statement of 2026-12-26 (below)**; no file or archive shows it. Method unverified. |
| Account and plan | Unknown | ChatGPT Plus, confirmed by Kyle for the 2026-12-17 to 2026-12-23 deliveries; no invoice seen | Plan stated by Kyle. Invoice and account holder open. |
| Terms | Not checked | OpenAI's consumer Terms of Use (effective 2026-01-01) assign OpenAI's interest in output to the user as far as the law allows; no claim of exclusive copyright | Read once, by the addendum's author. Not a legal opinion. |
| Hand finishing | Unknown | None documented in the archives; later human changes unverified | Block says nobody, Block or Kyle, made any art by hand (below). Kyle has not attested himself. |
| Title video | Replaced by a recording of the game (Block, 2026-12-24) | Says the same | No change. |

**Block's statement (2026-12-26 09:17 UTC):** "the answers would cover the art nothing was hand made by myself or kyle. and if it isnt attributed to kyles claude it is chat gpt".
It is Block's word, kept apart from what the files show.
It means no hand-made art by Block or Kyle, and ChatGPT as the maker of anything not attributed to Kyle's Claude, which covers the older packs the addendum could not trace.
It does not say whether a script or an image generator first drew any of it.

Who can answer what is still open:
- **Kyle:** his own word on hand edits (Block has said none); the scripts or records for the UI pictures, flame, smoke and baked maps and for how the older packs were drawn; the invoice and account.
- **Block:** whether AI-made pictures ship at all; the Steam answer. Grok and Meshy are covered by his statement of 2026-12-26 09:27 UTC (below).
- Do not write "hand-drawn", "exclusive copyright" or "all AI art was only reference" anywhere without a record that says so.

**Block's statement on Grok and Meshy (2026-12-26 09:27 UTC):** "we already removed groks content, and meshy was only reference material".
It is Block's word, kept apart from what the files show.
What the repository shows on `main` (checked 2026-12-26):
- No Grok file is in the game tree. The title video is the game's own recording (section 2), and the eleven promo drafts were rebuilt without the Grok clip (`docs/report/2026-12-26-promo-drafts-without-grok.md`).
- The old Grok clip and the first drafts that held it are still in the repository's git history, which is public.
- Meshy: no Meshy file is in the tree. Whether any Meshy output shipped as it came is Block's word that none did.
So the Meshy plan question (free or paid) matters only if that turns out to be wrong; it stays listed as unrecorded, not as open work.
Other mentions of Grok in the repository are about the assistant that does research and reviews, not about art.

**Block on the promo drafts (2026-12-26 09:30 UTC):** "i narrated thge promos edited and you polished, you provided the drafts".
It is Block's word.
So the narration is Block's own voice and Block edited the videos; the drafts were made and polished by AI assistants (Codex and Claude) from the game's own footage, item art and guide pictures.
No AI voice or music is recorded in them.
The AI-made art inside the footage is the game art listed above, which the Steam form counts for any trailer or store page that shows it.
Narration or music added later still goes in this register.

