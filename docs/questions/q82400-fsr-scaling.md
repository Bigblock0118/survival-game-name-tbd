# Question 82401 (answered)

Raised by pull request 824 (branch `claude/fsr-scaling-option`, 2026-12-24), which adds the Upscaling option (Bilinear or FSR 1.0) beside Render scale, default Bilinear.
See "Open questions" in `ROADMAP.md` for the rules.

82401. **Should any preset use FSR?** Low draws at 75% render scale and stretches it bilinearly; FSR 1.0 (the Forward+ and Mobile renderers only) looks sharper at the same scale and costs a little more per frame.
     No real graphics card has measured it yet, so the option is a player's choice and no preset sets it (Block, 2026-12-24: no default changes until real-card F10 numbers exist).
     Options: (a) leave it a player's choice for good; (b) Low uses FSR once F10 runs on Block's and Kyle's cards (including Kyle's RX 5600 XT) show it is worth its cost; (c) also offer FSR 2.2, which is sharper still but slower and needs more of the card.
     Recommended: (a) until the F10 numbers are in, then reconsider (b).
     **Answered by Block, 2026-12-24: (a), players' choice.** FSR stays an option the player picks beside Render scale and no preset sets it.
