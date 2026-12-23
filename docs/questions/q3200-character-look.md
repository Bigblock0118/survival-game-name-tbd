# Questions 3200 to 3209: character customization

Raised by the first draft of character customization (`docs/design/character-look.md`, `docs/roadmap/hud-and-equipment.md`; asked for by Block, 2026-12-23).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3200. **What does the first version include?**
      Answered (b) by Block, 2026-12-23: the look plus a height setting and a slim or stocky build.
      Block then asked for more beards and hair styles, "especially a long shaggy beard" (2026-12-23): seven beards and eight styles are built.
      Options:
      (a) The male or female body (already there), 6 skin tones, 6 hair colours, 4 hair styles (short, long, tied back, cropped), a beard (none, short, full) and 4 eye colours (recommended: colours and a few boxes on the head, so no garment needs refitting, and co-op players still look clearly different).
      (b) That plus a height setting and a slim or stocky build; every garment then has to fit each build, so it takes noticeably longer.
      (c) Only skin tone and hair colour beside the body.
3201. **Where is the look set and changed?**
      Answered (b) by Block, 2026-12-23: chosen on a character creator when a world starts or on the first join, then locked for that world.
      Options:
      (a) A Character page on the start screen keeps your look in the settings file and gives it to your character the first time you play a world, yours or a host's; in a world, Tab → Change look changes it any time (recommended: your look follows you into friends' co-op worlds without setting it each time).
      (b) Picked when a world starts or when you first join someone's world, then locked for that world.
      (c) Only in the inventory's You column, separately in each world; nothing on the start screen.
3202. **What comes after the first version?**
      Answered (b) by Block, 2026-12-23: more face shapes. Built on branch `claude/project-thread-hl2tg9` (pull request 568): four brows (straight, heavy, arched, thin), four noses (straight, small, broad, hooked) and four jaws (average, square, long chin, pointed chin), `PlayerFace`.
      The other ideas stay for later, none chosen: scars from wounds, hair that greys with game years, face paint made in the game (`docs/design/paint.md`).
      Options:
      (a) Leave the look as it is until a playtest shows what is missing.
      (b) Pick one or more of the ideas above to build next.
3203. **Do height and build change play?**
      Answered (b) by Block, 2026-12-23: small effects, with the numbers as listed (`BodyBuild`, `data/classes.json` "body"):
      each height step from average reaches and sees from 4% further and higher (tall) or less (short) and gets hungry 2% faster or slower; stocky carries 8% more before slowing and is 5% hungrier, slim the reverse.
      Options:
      (a) Looks only: eye height, reach, speed and carrying stay the same for everyone.
      (b) Small effects, such as a taller body reaching and seeing a little further and a stocky one carrying a little more, each with a small cost.
