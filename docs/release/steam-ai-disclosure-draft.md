# Steam AI content disclosure: draft answers

Written 2026-12-24 (asked for by Block; owner Block). Not submitted anywhere.
This is a draft for Block and Kyle to correct and approve.
Where the repository cannot say the answer, it says **UNKNOWN** and names who knows.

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
| Art redrawn from AI concept art (most textures, icons, voxel models) | Block says Grok, Meshy AI and ChatGPT made concept art only, used as examples, and that Claude drew a pixelated version (2026-12-24) | **Not AI-image or AI-3D output**, but drawn by AI assistants from AI-made references. Same judgement call as the generator row, see question 1. |
| **Title screen campfire video** (`title.ogv`) | Grok generated it from a screenshot of the game; Claude darkened it and added the pan (Block, 2026-12-24) | **Yes.** AI-generated video that ships and is the first thing players see. Tick pre-generated and name it. |
| Files from Block's packs that look imported, not redrawn: tree models, tool models, motion clips, UI panels | Maker and tool not recorded | **Probably yes (ChatGPT), unconfirmed.** Block says they came from Kyle and believes they are all ChatGPT; Kyle must confirm. Register section 3. |
| Kyle's ChatGPT art (trees, bog plants and icons, legacy item icons, terrain) | Pull requests say ChatGPT made it; all still open, none on `main` | **Yes, if it merges and comes from an image or 3D model.** Register section 4. |
| Store page and trailers | Nothing made yet. `docs/promotion/` has Codex-assembled drafts of our own footage and art, with no AI voice or music | **Depends on what is made.** Disclose any AI picture, voice or music used there. |

## Draft statement (for the form's free-text box)

> Stone and Embers was built with AI coding assistants (Claude Code, Codex and GitHub Copilot), which wrote most of the game's code and tools under the developers' direction.
> Much of the game's art and sound is drawn by code generators in the project (procedural textures, box-built voxel models, synthesised ambience), and the generators and the in-game text were written with AI assistance.
> Reference concept art was made with Grok, Meshy AI and ChatGPT, and was only used as examples: the art in the game was drawn by AI coding assistants as procedural, blocky voxel art. The title screen's looping campfire video was generated with Grok from a screenshot of the game and then edited by us. [UNKNOWN, Kyle to confirm: the tree and tool models, motion clips and UI panels are believed to be ChatGPT output.]
> [UNKNOWN, Kyle: whether the ChatGPT art is image-generated, and whether it ships.]
> Music and recorded sounds are public-domain (CC0) works by human authors.
> No AI generates content while the game is running.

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
3. **The files that look imported (Kyle).**
   Block believes the tree and tool models, motion clips and UI panels are all ChatGPT output from Kyle.
   Kyle should confirm that, say whether any shipped as it came, and under what terms.
   The sooner this is known, the sooner the register and this form can be finished.
4. **Kyle's ChatGPT art.**
   Does it ship, and was it made by an image generator?
   If the game is to carry no generated pictures, say so before pull requests 705, 707, 722 and 556 merge.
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
