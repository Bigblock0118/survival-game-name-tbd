# Questions 1110 to 1119: getting hurt effects

Raised while building the getting hurt effects (asked for by Kyle, 2026-12-20; branch `claude/project-thread-69mqow`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1110. **How strong should a hit look and feel?** First draft (`data/survival.json` "hurt_look"): a hit is 2 or more health lost quickly; the red flash starts at 0.3 and adds 0.035 a health point (a wolf bite of 9 is about 0.6, a boar's goring of 14 about 0.8), fading over 0.8 s; the view jolts 0.18 degrees a health point, at most 3.5, settling in 0.35 s.
     Open.
     **Answered by Block (2026-12-21): (a), keep the hit flash and jolt as built (first draft numbers).**
1111. **An option to turn off the jolt?** Some players get motion sick from camera shake.
     Options: (a) an Options → Display "Camera jolt when hurt" toggle, on by default; (b) leave it as built.
     Recommended: (a). Open.
     **Answered by Block (2026-12-21): (b), leave it as built: no option to turn off the camera jolt.**
1112. **Show where a hit came from?** A wolf or boar biting from behind gives no hint which way to turn.
     Options: (a) a red mark at the screen edge toward the animal or fire for a second (knockback already gives the direction for bites and burns, through `player_pushed`); (b) no mark.
     Recommended: (a), as its own small change. Open.
     **Answered by Block (2026-12-21): (a), add a red mark at the screen edge toward the attacker for about a second, as its own small change. NEEDS CODE (HUD; co-op: attacker direction to clients).**
     **Built (2026-12-21, `HitMarks`; question 1393 asks about stings and arrows).**
1113. **More at very low health?** Options: (a) a slight blur and muffled sound below 10 health; (b) the dark rim and heartbeat only, as built.
     Recommended: (b) until it has been played. Open.
     **Answered by Block (2026-12-21): (b), keep the dark rim and heartbeat only; no blur or muffling.**
1114. **How hard should a hit throw you?** First draft (knockback, Kyle): 2 m/s plus 0.15 m/s a health point, at most 5 m/s, with a 2.2 m/s hop (a wolf bite of 9 health is about 3.4 m/s, so you stagger roughly a metre).
     Should bee stings or arrows (later) push too? Open.
     **Answered by Block (2026-12-21): (a), keep the knockback numbers; bites and burns push, bee stings and arrows don't.**
