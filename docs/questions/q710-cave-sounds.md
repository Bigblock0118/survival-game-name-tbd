# Questions 710 to 719

Raised by cave sounds (asked for by Block, 2026-12-18). See "Open questions" in `ROADMAP.md` for the rules.

710. **Do player-dug mines sound like caves?** Open.
     Built for now (first draft): yes, because the cave sounds follow the same daylight share as the darkness, so a deep mine gets the drips, the still air and the echo.
     Options: (a) keep it, a deep mine sounds like a cave (recommended: real mines drip and echo too); (b) only natural caves drip, mines just echo; (c) natural caves only.
711. **How strong the echo is.** Open.
     Built for now: a reverb whose wet share goes from 0.18 in a tight passage to 0.5 in a big chamber (`data/sound.json` "cave", "echo").
     Options: (a) keep it subtle as built (recommended: it never drowns the hit sounds); (b) stronger, with a clear slap-back echo in big chambers; (c) an option slider for it under Options, Sound.
