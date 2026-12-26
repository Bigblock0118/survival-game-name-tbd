# Steam AI content disclosure: draft

A draft for Block and Kyle to correct and approve. Not submitted anywhere.
The detailed answers and open questions are kept privately by the developers (decision of 2026-12-26: the public repository carries as little as possible).

## What Steam asks

I could not open the Steamworks form itself (it needs the developers' login), so this is from Valve's January 2026 rewrite as reported by [GamingOnLinux](https://www.gamingonlinux.com/2026/01/valve-tweak-steam-ai-disclosure-form-for-developers-to-clarify-its-for-content-consumed-by-players/) and [PC Gamer](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/).
Check the real wording on the form before submitting.

- The form is about AI used to create content that ships with the game and is consumed by players, and marketing material on the store page.
- AI development tools used for efficiency (code assistants) are not the focus of the form.
- It has two parts: content made with AI tools while developing (pre-generated) and content made by AI while the game runs (live-generated).

## Where the game stands

- **Live-generated content:** none. No AI model runs in the game.
- **Pre-generated content:** yes. The game's code, art, text and animation were made with AI assistants under the developers' direction. Music and recorded sounds are public-domain (CC0) works by human authors, and the fonts are open licensed.

## Draft statement

> Stone and Embers was made with AI assistants under the developers' direction: its code, art, text and animation.
> Its music and recorded sounds are public-domain (CC0) works by human authors.
> No AI generates content while the game is running.

Review this file before each release build.
