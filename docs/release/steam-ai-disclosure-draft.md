# Steam AI content disclosure: draft answers

Written 2026-12-24 (asked for by Block; owner Block). Not submitted anywhere.
This is a draft for Block and Kyle to correct and approve.
Where the repository cannot say the answer, it says **UNKNOWN** and names who knows.
Updated 2026-12-26 with the provenance addendum Block passed on (register section 7): it names ChatGPT as the maker of the motion, UI and fireplace packs and of the later script-made art, and Kyle confirmed the ChatGPT Plus plan.
Where it differs from Block's 2026-12-24 statement (below), both are kept and each says whose it is.

## What Steam asks

I could not open the Steamworks form itself (it needs the developers' login), so this is from Valve's January 2026 rewrite as reported by [GamingOnLinux](https://www.gamingonlinux.com/2026/01/valve-tweak-steam-ai-disclosure-form-for-developers-to-clarify-its-for-content-consumed-by-players/) and [PC Gamer](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/).
Check the real wording on the form before submitting.

- The form is about AI used to create content "that ships with your game, and is consumed by players", and marketing material on the store page.
- AI-powered development tools used for efficiency (code assistants and the like) are not the focus of the form.
- Two parts: **pre-generated** content (made with AI tools while developing: art, sound, narrative, localization) and **live-generated** content (made by AI while the game runs, with a description of the guardrails that keep it from producing illegal content).
- The answers are shown to customers on the store page.

## Where the game stands

### Live-generated content: none

No AI model runs in the game.
The game's only network calls are the co-op invite lookup and the update check (`scripts/net/invite_maker.gd`, `scripts/update/update_check.gd`).
Neither is AI.
So the live-generated part is "No", and the guardrails question does not apply.

### Development tools: used, not disclosed on the form

AI coding assistants wrote most of the game's code, tests, tools and docs, under Block's and Kyle's direction: Claude Code (most of it), Codex, GitHub Copilot; Grok for research and review; a local model for small chores.
Valve says this kind of efficiency use is not what the form is about.
It should still be stated plainly if anyone asks, and the repository's `CLAUDE.md`, `AGENTS.md` and the pull request `Agent:` lines already record it.

### Pre-generated content that players see or hear

This is where the honest answer takes a decision from Block and Kyle.
Sorted by how clear it is:

| Content | What it is | Counts as AI-generated? |
|---|---|---|
| Music (12 pieces), recorded animal, footstep and thunder sounds (about 90 files) | CC0 recordings and compositions by human authors, cut and levelled by scripts | **No.** Not AI-generated. Register section 1. |
| Fonts | Open Sans and Merriweather | **No.** |
| Ambient sounds (22) and five animal sounds | Made by `make_ambient.py` and `make_animals.py` from noise and sine waves | **No generative AI model.** The scripts were written by an AI assistant. Sounds are plain synthesis. |
| Block, entity and item textures, icons, guide pictures, voxel models, carvings, far views | Python and GDScript generators draw them (box models, noise, shapes) and Block or Kyle approved them from preview pictures | **Not from an image model**, but the generators' code and their look were written by AI assistants. Judgement call, see question 1. |
| Player-facing text: field guide pages, item and recipe names, hints, journal lines, tips | Written mostly in sessions with AI assistants from Block's and Kyle's direction and rules | **Probably yes.** The form lists narrative and text. Commit history: 395 of 493 commits to the guide data are by AI sessions, and most of the rest are merges. See question 2. |
| Art redrawn from AI concept art (most textures, icons, voxel models) | Block said on 2026-12-24 that Grok, Meshy AI and ChatGPT made concept art only, used as examples, and that Claude drew a pixelated version | **Not AI-image or AI-3D output**, but drawn by AI assistants from AI-made references, as Block described it. Kyle's note and the addendum of 2026-12-26 describe the later natural-history and item art differently (next rows), so this row may cover less than it did. Same judgement call as the generator row, see question 1. |
| Title screen campfire video (`title.ogv`) | Recorded from the game itself with the capture tool (Block, 2026-12-24, replacing the Grok clip "to avoid risk") | **No** entry of its own: it is the game's own render, like a screenshot. The Grok clip it replaced no longer ships. |
| Motion clips, UI pictures, flame and smoke images (delivered 2026-12-17) | ChatGPT delivered them (addendum, 2026-12-26; Kyle). The clips are skeletal animation exported from Blender, not an image model. The UI pictures and the flame and smoke images were first drawn by a script or an image generator: **unverified**. Three guide plates were rendered from game models. | **Yes, AI-made (ChatGPT).** Disclose them. Register section 7. |
| Tree models, tool models, mussel shell, 13 terrain textures (older packs) | Kyle's note and Block's statement of 2026-12-26 say ChatGPT; the addendum could not trace them and no file shows it | **Yes, AI-made (ChatGPT) on Block's word; how they were drawn is unverified.** Register sections 3 and 7. |
| Later natural-history and item art (moor, fen and bog, nests and eggs, mushrooms, sand, leaf litter, legacy items, terrain refresh, tree textures) | Scripts that ChatGPT wrote build the voxel geometry and draw the pixels; photographs were references only (addendum). The addendum says this is not image generation. | **Yes.** The addendum advises counting script-generated art as pre-generated AI content too. Part of it is on `main` (moor, bog, some nests); the rest is in open pull requests (705, 707, 722, 731, 628, 630, 679). |
| Store page and trailers | Nothing made yet. `docs/promotion/` has Codex-assembled drafts of our own footage and art, with no AI voice or music | **Depends on what is made.** Disclose any AI picture, voice or music used there. |

## Draft statement (for the form's free-text box)

> Stone and Embers was built with AI coding assistants (Claude Code, Codex and GitHub Copilot), which wrote most of the game's code and tools under the developers' direction.
> OpenAI ChatGPT, including its code-execution workflow, created original game artwork for the game: procedural voxel models, textures, rendered sprites and inventory icons (plants, mushrooms, nests and eggs, terrain, tree surfaces, construction and crafting items), the menu and field-guide artwork, flame and smoke effects and baked player motion animations.
> Much of that art was made by scripts that build the geometry or draw the pixels; some older delivered images have no preserved record of how they were first drawn.
> The developers directed, reviewed and chose the art and put it into Godot.
> Real photographs were visual references for the nature art and were not used as pixels.
> Block says none of it was made by hand by him or Kyle; the older tree, tool, mussel and terrain art is ChatGPT's on his word, though no record shows how it was first drawn. [Kyle to confirm in his own words before submitting.]
> Music and recorded sounds are public-domain (CC0) works by human authors.
> No AI generates content while the game is running.

The addendum's own suggested wording is close to the lines above.
Block's 2026-12-24 account, that outside concept art was reference only and Claude drew the art, is not what Kyle's note and the addendum say about the later art, so the draft follows them; Block and Kyle decide which is right.
The addendum also says to name the exact release commit and to keep the plan and invoices.

Do not submit it until the bracketed lines are filled in or deleted by the people who know.
A form that says "none" while a pack was machine-made is the risk to avoid, and a form that says too much costs little.

## Questions only Block and Kyle can answer

1. **Procedural art made by AI-written scripts: tick "pre-generated AI content" or not?**
   Valve's text is about content "created with the help of AI tools".
   The scripts were written by AI and their output was approved by you.
   My recommendation is to tick it and describe it as procedural, since that is accurate and costs little.
   Valve decides how it reads the rule, not us.
2. **Player-facing text.**
   Is it fine to say the field guide and item text were written with AI assistance?
   If not, someone has to say what was rewritten by hand.
3. **The older packs (Kyle).**
   Kyle and Block say ChatGPT made the older tree models, the tool models, the mussel shell and the 13 terrain textures (Block, 2026-12-26: anything not Kyle's Claude's is ChatGPT's); the addendum could not trace them.
   Kyle should keep any record of how they were drawn and confirm none shipped finished by hand.
4. **Whether AI-made pictures ship at all, and hand finishing.**
   The motion, UI and fireplace packs, and the later script-made art, are ChatGPT output (addendum, Kyle).
   Block and Kyle decide whether they stay. Block says nobody finished any of it by hand; Kyle should say so himself.
   If the game is to carry none, say so before pull requests 705, 707, 722 and 628 merge.
5. **Store page and trailers.**
   Will any picture, voice or music on the store page be AI-made?
   The plan says Block or Kyle narrate, which would make the answer "no" for voice.
6. **CC-BY recordings (pull request 785, question 4800).**
   If you allow them, the credits screen becomes required, not optional.
7. **A caution on copyright.**
   Pictures made by an image generator may not be protected by copyright in some countries, which matters if you want to stop others copying them.
   This is a general note, not legal advice; a short check with someone qualified before release is sensible.

## Keep it true

Review this file and the asset register before each release build, and when a pull request merges that adds art, sound or text from a new source.
