# Questions 1350 to 1352

Raised by the blood decal's in-game preview (2026-12-21, thread "Review blood decal preview"), a follow-up to question 219.
Answered questions stay, marked answered, so their numbers are never reused.

1350. **Which blood decal look:** Block's 2026-12-18 rule is that every texture is blocky and voxel-like, but the first preview (`previews/animals/blood_decal_v1.png`) was soft and round-edged.
     Options: (a) the **blocky** decal: the same four patterns cut to 32 px each (about 64 px per metre, like the block art), hard-edged, three flat tones, drawn with nearest filtering; (b) the **soft** decal as first previewed (not chosen; its file is deleted).
     Recommended: (a), because it follows the blocky rule and sits better beside the block textures.
     **Answered by Block (2026-12-21): blocky.** Built on `claude/project-thread-s2l6dj`; the soft atlas file is deleted.
1351. **Blood colour in daylight:** the blocky tones are a deep red (`TONES` in `tools/fx/blood_art.py`), darker than a bright signal red so it looks like blood and not paint under the game's sun.
     Options: (a) leave it; (b) brighter red when fresh; (c) browner.
     Recommended: (a) until Block sees it in a real playtest.
     **Answered by Block (2026-12-21): (a) leave it: keep the deep red until a real playtest.**
1352. **Rain and snow on old drops:** drops now dry darker, browner and fainter over their game day and are gone after it (`Wounds` `fade_h`), whatever the weather.
     Options: (a) leave it; (b) rain washes drops away in about half the time; (c) fresh snow covers them.
     Recommended: (a); (b) is a small later change if Block wants trails to be harder to follow in wet weather.
     **Answered by Block (2026-12-21): (a) leave it: drops dry over a game day whatever the weather.**
