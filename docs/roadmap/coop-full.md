# Co-op (moved to the end of the plan; decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Co-op** (moved from the status table in `ROADMAP.md`, 2026-12-18): Full co-op (dedicated server, 2–8 players, streaming): planned

## Plan

Comes last, after the metal ages (the M8 copper bridge, then bronze and iron), which are developed first, and after kinetics and industry (decided by Block; it was M7, right after the M6 Stone Age playtest, also decided by Block).
It still needs all core systems tested and the game working solo.
Until then, every system stays co-op ready (the Architecture rules in `CLAUDE.md`), so adding co-op later needs no rewrite.

- 2–8 players. A listen server first (a minimal one for 2–4 players is built for the M6 playtest, see M6), then a dedicated headless server.
- Chunk sync. Every edit goes through the authority, which is already in place.
- Autosave every 5 minutes.
- Any player can continue any workpiece.
- Steam joining: once the studio's Steamworks account exists, the GodotSteam plugin adds inviting a friend from the Steam overlay as a second way to join beside the address, behind one helper so the game still runs without Steam (decided by Block, 2026-12-27, question 81801 (a)); not built yet.

## Steam joining: the written plan (2026-12-28, no code yet)

Written after the outside review Block shared asked for it.
The choice itself was made on 2026-12-27 (question 81801 (a), above): GodotSteam, as a second way to join, once the studio has a Steamworks account.

**What it fixes.** Joining today needs the host's router to open a port (UPnP, or by hand).
That cannot work behind a provider's shared address (CGNAT), and needs setting up by hand on a router with UPnP off.
On Steam, a friend accepts an invite and Valve's relay network carries the game, with no router setting on either side.

**Steps.**

1. The developers make the Steamworks account and pay the Steam Direct fee (100 US dollars for each game, not refunded, paid back after 1,000 dollars of sales; [Valve's page](https://partner.steamgames.com/doc/gettingstarted/appfee)).
2. A trial branch adds the GodotSteam GDExtension, whole, in the repository, and checks it on Godot 4.8 with CI, the smoke test and the Windows export.
   GodotSteam reports that its GDExtension needs no rebuild for 4.8; nobody has tried it in this project.
   Valve's sample app id 480 can stand in for first tries before our own id exists, with limits (two PCs and two Steam accounts).
3. One helper, `SteamLink`, is the only code that names Steam: it makes a lobby when hosting, shows the invite, and hands `NetSession` a `SteamMultiplayerPeer` where it makes an `ENetMultiplayerPeer` today.
   With no Steam running or no add-on, the helper says so and the game plays as now.
4. `NetSession` uses ENet's own link timeouts and statistics (`_patient`, `link_report`, the ENet peer's address for the password lockout): each needs a Steam counterpart or a way round it.
   This is the part most likely to hold surprises, above all the long frames that once dropped a joiner.
5. Keep the password, the player key, the build check and the refusal messages as they are: they travel over either link.
6. Test with two PCs on different networks, one of them behind a shared address if possible.

**What stays.** Joining by address stays for copies not run through Steam (playtest zips, itch.io).
Valve's relay is for games on Steam, so those copies cannot use it ([Valve's page](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)).

**The ways that need no add-on, compared.**

| Way | Gets through shared addresses | What it costs | Note |
|---|---|---|---|
| Today: UPnP or a port opened by hand | No | Nothing | Built. |
| Tailscale on both PCs | Yes, in most cases | Each player installs an app and signs in | The invite already offers a Tailscale address. The simplest stopgap for playtests. |
| Our own meeting server and hole punching (`ENetConnection.socket_send`) | Often not | A server to run and keep up | Godot's documentation says it never works for a client behind a symmetric NAT. |
| Our own relay server over WebSocket (built in) | Yes | A server that carries every game's traffic | All traffic over TCP, so a bad line stalls more. |
| WebRTC | With a relay server | A server, and an add-on on desktop anyway | Not add-on free. |

For the first outside playtest, before any of this exists, Tailscale is the way round a router that will not open.

## Steam invite trial on Valve's test game (partly built, not to be merged yet)

Built early, before the Steamworks account, to find out whether an invite works with our co-op.
Block queued it on 2026-12-29 (on a card: the trial goes on the waiting list after the crafting redesigns), from a short spec; it stays on its own branch until Block says otherwise.

**Status:** partly built on branch `claude/project-thread-f68eyu` (pull request 1351).
The game side is written and its checks pass with a stand-in for Steam (`tests/smoke_steam_invite.gd`); nothing has run against Steam or the add-on yet.
**Next step:** add the add-on to a test build, check it loads on Godot 4.8, and try it on two PCs with two Steam accounts.

- **Where Steam is on.** Only where `steam_appid.txt` (holding `480`, Valve's test game Spacewar) sits beside the game and the GodotSteam add-on is there; otherwise nothing changes.
- **The add-on** (GodotSteam GDExtension 4.24, from codeberg.org/godotsteam/godotsteam, unpacked to `addons/godotsteam/`) carries Valve's own library, so both it and `steam_appid.txt` are ignored by git until there is an account.
- **A hosted session is by Steam or by address, not both:** the game has one network link at a time.
  The Co-op panel's "Host through Steam" box picks, on by default where Steam is on, and hosting through Steam shows **Invite Steam friend** in place of Copy invite.
- **Inviting** opens Steam's invite window, or, where its overlay isn't in the game, lists friends online in the panel.
- **Joining** is by accepting the invite in Steam with the game already open; the player's own world is saved first, then they join with their name and password as typed.
- **Under the test game** Steam shows "Spacewar", and Join Game in the friends list starts Spacewar when our game is closed.
- **Big messages** go in pieces over Steam (`NetSession._h_part`, `PROTOCOL` 14): Steam sends at most 512 KB at once and, unlike ENet, splits nothing.
- **Long frames:** Steam's own 10 s link timeout is raised to the waits co-op already uses (`SteamLink.set_link_wait`).
- **The code:** `SteamLink` (the only code that names Steam), `SteamFriends` (the friends list), and `NetSession.host(..., through_steam)` and `join_steam`.

