# 2026-12-23: invite follow-ups (questions 2600 and 2601)

Block answered both questions raised by the Copy invite button (pull request 522) with (b).
Branch `claude/project-thread-oj0nxh`, pull request 523.

- Question 2600: when the router gives no public address and the PC has no Tailscale address, the game looks the public IP up online (api.ipify.org, once per hosting session, 6 s limit) and invites with it.
  The panel's line says it was looked up, and to forward the UDP port when the router didn't open it.
  Not when the router opened the port behind a provider's shared address, since that address can't be reached.
  The address stays in memory only.
- Question 2601: hosting copies the invite once by itself when the router's answer (and the lookup) is in, and a message says so; Copy invite copies it again.
  Only where there is a clipboard, so headless runs and tests never ask online.
- New `scripts/net/invite_maker.gd` (`InviteMaker`); `CoopInvite` gains `needs_lookup`, `read_lookup` and the looked-up address; one line in `main.gd` shows the message.
- Tested: `smoke_coop_invite` grows to 23 checks (when to look up, what is taken from the answer, waiting for the router, one invite by itself, no second lookup, a new session forgetting the address), with a made-up answer and no network.
