# 2026-12-23: Copy invite button for co-op hosts

Asked for by Block ("can we add an invite button?").
Branch `claude/project-thread-oj0nxh`, pull request 522.

- While hosting, Esc → Co-op... has a **Copy invite** button beside Stop hosting.
  It copies a short invite to the clipboard: the address to type (with the port when it isn't 7777), where to type it, and the save version both players need.
- The address is chosen on the host's PC at the moment it is pressed: the router's public address when UPnP opened the port, else a Tailscale address, else the home network address (with a note in the invite and the panel that it works only in the same house, and how to put the public IP in its place).
  Nothing is sent to an outside service, and no address is written to a file.
- New helper `scripts/net/coop_invite.gd` (`CoopInvite`); the panel change is in `scripts/ui/coop_panel.gd`; field guide "Getting connected" mentions it.
- Tested: `tests/smoke_coop_invite.gd` (step `smoke_coop_invite`, 12 checks with documentation addresses only): which address wins, the port after it, IPv6 brackets, no address known, the button only while hosting, and the panel's line.
- Open questions 2600 (look up the public IP) and 2601 (offer the invite where hosting starts).
