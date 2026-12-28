# Winter dangers (2026-12-28)

Asked for by Kyle; pull request 1057.
Four new dangers of winter, first draft: blizzards, frostbite, hungrier wolves and thin ice.
How each works is in [docs/design/winter-dangers.md](../design/winter-dangers.md).

- New: `Blizzards`, `Frostbite` and `ThinIce` in `scripts/gameplay/`, a "Blizzard" button on the F6 Weather page, the field guide page "Winter dangers".
- Changed mechanic: ice of 2 to 5 cm used to be open water to someone walking; it now bears them and cracks. This changes Block's answer to question 3151, agreed by Block (passed on by Kyle).
- Changed mechanic: in winter wolves come on more nights, for longer, in bigger packs, and hunt kept animals.
- No save version bump: holes in the ice and the frostbite vitals are optional keys.
- No new art or sound files: the ice sounds are the ice footstep, played lower and louder.
- Tests: `tests/smoke_winter_dangers.gd`.
- Not built: animals and boats on ice, snow load on roofs and avalanches (not picked).
- Kyle tried the first blizzard on a graphics card and asked for "less white wash and more snow blowing to block your view" (2026-12-28): the haze is now light, and flakes and sheets of blown snow (`BlizzardSnow`) hide the land instead.
- The new blowing snow has been seen only on the software renderer, and the look of thin ice not at all; both still need a graphics card, with a frame time check.
