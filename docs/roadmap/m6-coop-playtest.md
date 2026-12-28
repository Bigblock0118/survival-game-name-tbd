# Co-op for the playtest (asked for by Block, 2026-12-16)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block's brief: a minimal listen-server co-op for 2–4 players, built on the co-op-ready authority, so the Stone Age playtest can be played together.
No dedicated server, voice chat, anti-cheat or full animal AI networking in this step.
His order: connection and player ids, the request bridge, remote player models, voxel and entity sync, join in progress and disconnects, then checking maps and shared fires, storage and workpieces with 2 and then 3–4 players.

- **Built (first draft, branch `claude/project-thread-ld30io`):**
  - **Connection:** Godot's high-level multiplayer over ENet (`NetSession`, node `Main/Net`).
    The host plays as player 1.
    Esc → Co-op... hosts (port 7777 by default) or joins by address and name; joining restarts into the host's world.
    Command line: `-- --host` or `-- --join=ADDRESS --name=NAME [--port=N]`.
  - **Player ids:** not ENet peer ids.
    The host gives each name the next free id (2, 3, 4) and the same id every time it joins, so a player who drops and rejoins gets their character back.
    A player who leaves is set aside with everything they carry (the authority's `away`, saved), so nothing steps their meters while they are gone.
    A second player under a name already playing is refused.
  - **Request bridge:** a client runs a `ReplicaAuthority` (a `GameAuthority` that simulates nothing).
    Every `request_*` and the F6 debug calls go to the host, which runs them as the sender's player, only from an explicit allow-list with argument types (`ReplicaAuthority.FORWARDED`).
    The client gets a pending result at once and the host's answer after (sounds, opening a workpiece or storage).
    Remote swings get a little more rate slack for network jitter (`rate_slack`).
  - **Join in progress:** the host sends the joining player a snapshot (the same data as a save: `SaveSystem.snapshot`), and the client loads it into its own copy of the world (generated from the same seed).
  - **Sync (`NetSync`):** ten times a second the host sends what changed: entities by stable id (added, changed, removed; a rolling hash sweep also catches changes made without a signal), edited chunks (blocks and per-block data, `VoxelWorld.net_dirty`), each player's state (inventory, meters, skills) and the shared state (work in progress, tall grass, trails).
    Fifteen times a second, unreliably: every player's position and facing, every animal, and the clock.
  - **Other players:** drawn as their `PlayerModel` with their body and what they wear, their name above them in their map arrow colour, lying down while asleep (`RemotePlayers`).
  - **What other players do (second step, branch `claude/project-thread-ld30io`):** their held item is drawn in their right hand (`HeldModels`), and when they swing, scoop, place, throw, strike or weave a workpiece or mark a map, the host tells everyone else (`NetSession.acted`): their arm swings and the chips and sounds play where they hit.
  - **Saves:** only the host saves and loads; the autosave (every 5 minutes by default; Options → Gameplay sets it) includes every player, those set aside too.
    The host can't quickload while others are connected.
    Online, a player's own Esc menu doesn't pause the world.
  - **Host pause (Block, question 88; branch `claude/project-thread-ld30io`):** the host's Esc menu has "Pause for everyone" (and then "Resume for everyone").
    The world stops on every machine, the others see "<host> paused the game." at the top of the screen, and while paused the host refuses every forwarded call and ignores moves (`NetSession.set_world_paused`, `world_pause_changed`).
    A player who joins a paused game is told at once.
    Stopping hosting lifts the pause.
    Not saved.
  - **Maps:** marking runs on the host, so every player's arrow lands on the page by player id, in their colour (checked with two players in the smoke test).
  - **Shared workpieces (code health review, Block chose "co-op fixes, then file splits", 2026-12-18; branch `claude/project-thread-170jz1`):** a laid workpiece keeps who laid it (`by`) and who put each part in (`taken_by`, beside `taken`).
    Others' things (decided by Block, Q530, 2026-12-18): everything is shared like one camp, and the owner is told.
    Taking a half-made piece apart, or a weave or coiled pot unpicking itself, gives the piece and every part to whoever does it ("if Kyle starts a pot and I remove pieces they should go into my inventory", Block); this replaced a first draft that gave each part back to whoever put it in.
    Whoever laid a workpiece or put a part in, set a trap, set down storage or keeps an animal is told by name when someone else finishes, takes apart or picks up the piece, empties or takes up the trap, takes from or picks up the storage, or kills the animal; a player who is away hears it when they next join (`Ownership`).
    Checked with two players in `tests/smoke_coop_workpieces.gd`.
  - **Emotes (asked for by Block, 2026-12-18: "hand wave, stop gesture, shrug, yes, no, etc."; first draft, branch `claude/project-thread-pw1qj8`):** hold B and a wheel of eight gestures opens round the crosshair (`EmoteWheel`): wave, come here, yes, look there, cheer, stop, no and shrug.
    Point the mouse at one and let go of B, or press its number; the middle, right click or Esc cancels, and the camera holds still while it is open.
    The pick goes through `GameAuthority.request_emote` (forwarded for clients, at most one every half second, refused while asleep; `Emotes`), and the host passes it on like any other visible action (`NetSession.ACTIONS`).
    Other players see your body make the gesture (`emote_*` motions in `data/motions.json`, which also lists the emotes: name on the wheel, motion, and the words shown under your name while it plays, such as "waves").
    In your own view only what you hold moves.
    Nothing is saved.
    Field guide page "Emotes" under "Playing together", F1 help line.
    Preview shown to Block: `previews/emotes/` in the project files.
    Open questions 560-562.
  - **Text chat (asked for by Block, 2026-12-23: "we need in game text chat"; first draft on main (pull request 565)):** T opens a chat line at the bottom left (decided by Block, question 3230); Enter sends to every player in the world (question 3232) and Esc closes it.
    Lines show beside the hotbar with the sender's name and fade after 12 s; while the line is open the last 100 lines show on a leather plate and scroll back with Page Up/Down or the mouse wheel (`ChatBox`).
    The player stands still while typing, and the typed keys never reach the game's keys.
    A line goes through `GameAuthority.request_chat` (`Chat`; forwarded for clients), and the host sends it to everyone, its sender too, so all see the same order.
    The host keeps each line to 200 characters with no line breaks or control codes, and refuses lines closer than 0.6 s, more than 5 in 10 s, or the same line again within 20 s; the sender is told why.
    Joins and leaves are system lines in the chat (they were HUD messages); players can talk while the host has paused the world, and when out of a one-life world.
    /mute Name hides a player's lines on your own screen for the session, /unmute shows them again; no word filter (decided by Block, question 3233).
    Live only: nothing is saved and nothing is written outside the game (decided by Block, question 3231).
    The debug +1 hour moved from T to Shift+T.
    Field guide page "Text chat" under "Playing together", F1 help line; checked over real ENet in `tests/smoke_chat.gd`.
    Next step: a real playtest with 2 to 4 players.
- **The host no longer freezes when a joined player turns up in land it hasn't made (first draft on main (pull request 1055); from Block's co-op playtest of test build 6, 2026-12-28):** an F6 jump on the joiner's side, or a join into far land, is held where the host had the player until the host has made that land in the background (`Arrivals`).
  On Block's World 18 in the cloud the host's longest frame round a joiner's sea jump went from 9 to 19 s to under a second; the jumper shows at their old place for the 25 to 30 s the land takes.
  A host that loads a saved world now also sets the save's absent players aside after the load: before, they stayed in play (meters running, their far land made at once, a returning name given a second character).
- **Tested:** the smoke test runs a host and a client over real ENet on loopback in one process, each with its own world: joining, matching worlds and entities, the client's position and swings reaching the host, dug cells, dropped items, added and removed entities, the sweep, inventories and meters, map arrows by player id, remote models, leaving, the save keeping a player who left, and rejoining.
  Two game processes (host and client, headless) also join on loopback.
- **Joining makes less land at once (first draft on branch `claude/coop-join-freezes-1798435067`, pull request 1047; from Block's co-op playtest of test build 6, 2026-12-28):** a full pool's spill restored by a load or a client's mirror no longer makes the land under it, a join makes only the view's land at once as a load does, and drawing another player far off no longer makes the land under them.
  On Block's World 18 in the cloud the join's reading of the host's world went from 24 s to 0.3 s and the host's own load from 66 s to 41 s.
  Still slow: meshing the land round the joiner behind the loading screen, and the F6 far jump (about 20 s making land and 9 s meshing in one frame); making the jump run over several frames is the next step if wanted.
- **Co-op comfort (from the outside review Block shared, 2026-12-28; spec only, waiting for Block's OK before any code, his spec-first ask of the same day):**
  Two things the review found, both checked on `main`.
  - **Sleep messages.** Today a sleeper whose friend is up reads "Time runs 1 times as fast.", and the player who is up is told nothing.
    The sleeper's screen will say "Waiting for the others to sleep (1 of 2)." until everyone sleeps, then how fast time runs, as now.
    A player who is up gets a small chip under the meters, "Kyle is asleep (1/2)" (two names at most, then "3 are asleep (3/4)"), with a first-time tip.
    "Z to get up." becomes "Press Z to get up.", so a gamepad shows its own button (a changed keyboard key already showed).
    An out player of a one-life world is counted in neither number.
    Once the new HUD (pull request 1130) is in, the chip joins the badges it keeps on screen.
    New helper `CoopSleep`; `main.gd` only asks it for the two lines.
  - **Where a new player starts** (question 116701, open): proposed, a player joining this world for the first time starts beside the host's camp.
    It applies only while the host has a camp that still passes `HomeCamp.missing`; otherwise they start at the world's start, as now.
    Until they make their own camp they wake at that same spot after dying.
    Returning players come back where they left, as now.
    New helper `JoinSpot` picks a dry, clear spot a few steps from the bed, after the land there is made (`Arrivals`).
  - Finding each other after that is the maps' job: pull request 1130 shows the other players on both maps, with a marker at the edge for one off the shown part.
- **Not built yet / next steps:**
  - A playtest with 2, then 3–4 real players (step 6 of the brief), on a LAN or a forwarded port.
    Kyle's first join over the internet (2026-12-22) got "Could not connect": no answer from the host, so the address, the router's UDP port forward or the firewall.
    The messages now say what to check (`JoinHelp`).
  - Easier joining (decided by Block, 2026-12-22, questions 2080 to 2082): first draft on main (pull request 508).
    Hosting has an "Open the port on my router (UPnP)" switch, on by default and remembered, and the Co-op panel and a message say whether the router agreed (`RouterPort`).
    The Host address box starts empty or with the last address joined (`CoopPrefs`), and Join with it empty asks for the host's address; an address typed with its port (`203.0.113.5:7777`) uses that port (`JoinHelp.split_address`).
    Next step: a real join over the internet through a router that allows UPnP; the router keeps the port for 2 hours, renewed while hosting (Block, question 2430, changed 2026-12-25); "Your name" starts with the last name used for joining or hosting, beside the address (Block, question 2431, 2026-12-23): first draft on main (pull request 649).
  - Copy invite button (asked for by Block, 2026-12-23): first draft on main (pull request 522); next step a real paste to a friend.
    While hosting, the Co-op panel's Copy invite puts a short invite on the clipboard: the address and port to type, where to type it, and the save version both need (`CoopInvite`).
    It uses the router's public address when UPnP opened the port, else this PC's Tailscale address, else its home network address with a note on swapping in the public IP.
  - Invite follow-ups (decided by Block, 2026-12-23, questions 2600 and 2601): first draft on main (pull request 529).
    When the router gives no public address and there is no Tailscale address, the game looks the public IP up online (api.ipify.org) and invites with it (question 2600).
    Hosting copies the invite once by itself when the router's answer is in, and a message says so (question 2601).
  - A joiner's land (found by the 2026-12-23 bug test, asked for by Kyle): first draft on main (pull request 589).
    A joined game makes the land ahead of its own player in the background as the host does, instead of each region at once when first read (the joiner froze 8.5 s walking 180 m from where it joined, on a 4-core machine with no graphics card).
    A generated thing the host removed in land a client hasn't made yet no longer stands again for that client when it makes the land.
    Next step: a real two-PC or two-window join; Kyle sent it for review before trying one (2026-12-24).
  - A long frame no longer drops the joined player (Block and Kyle's co-op play on test build 6, 2026-12-28): first draft on main (pull request 1033).
    Kyle's F6 jump to the sea held his game 63.8 s in one frame, the host dropped him at 60 s, and his game, never told, played on alone; now the side about to hold a long frame (any land made at once while online: an F6 jump, a save loaded, a longer view chosen while playing) tells the other first, which waits for it as for a join (`NetSession.long_step_ahead`, `docs/design/coop.md`).
    Kyle's pull request 1029 fixed the same drop; Block chose this one to go in (2026-12-28), and Kyle's extra cases are carried in it.
    Next step: Block and Kyle play test build 7; the joined game's own long frames while making land (49 to 53 s joining, up to 10 s walking into new land, the jump itself) are still there.
  - Debug tools host-only (decided by Block, 2026-12-25): first draft on main (pull request 865).
    A joined player's F6 debug calls are refused unless the host ticks "Let joined players use the debug tools" (F6 Player page, off each time hosting starts); a second hello from a joined peer is ignored.
    Next step: a real join with an outside player.
  - Join protection for outside testers (decided by Block, 2026-12-25): first draft on main (pull request 882).
    An optional host password (blank lets anyone join), each character kept for the computer that made it, bug report screenshots taken without name tags, chat or messages, and the router's forward asked for 2 hours and renewed while hosting (changing question 2430's answer, at Block's word).
    A router that refuses a time limit gets a forward with none (Block, question 88201, 2026-12-26); a player moving to a new computer copies the key file (Block, question 88202, 2026-12-26).
    Next step: a real join with an outside player.
  - Build check (decided by Block, question 3025, 2026-12-23): first draft on main (pull request 601).
    The invite names the build (commit and a fingerprint of the game data including the per-feature `data/items/`, `data/guide/` and `data/textures/` files, `CoopBuild`), and the host refuses a player whose protocol, save version or game data differ before it sends its world, naming both builds.
    Next step: a real join between two copies, one with a changed data file; question 3480 answered by Block: only the data must match, the commit is shown.
  - Other players' walk, run, swim and idle motions are built (`PlayerRig`); their off-hand item isn't drawn yet (only the light from a lit torch or lamp in it).
  - Animals on clients ease toward each update (the entity views already smooth them), with up to a tenth of a second of lag.
  - The whole 512 m world is sent as edits only, so a big save makes a big join snapshot; chunk streaming (world generation phase 2) changes this.
  - What a player leaves behind: the brief allowed keeping their items in the world; they keep them (decided by Block, 2026-12-17; question 86).
- **Open questions from the brief:** two-handed items (50, 74), map coverage, marking and damage (70, 71, 73) were answered by Block on the maps branch (`claude/project-thread-1apdpu`); 72 was answered by Block on 2026-12-17 (see "Open questions").
  None of them changes the co-op work: the host runs the map rules for everyone, so all players see the same result whatever the numbers.
  Shelter (51): Block answered it (shelter classes, see M5).
  The first-draft structure status (`Shelters.evaluate`) reads only the world and the position it is given, so each player, host or client, sees the class where they stand; Block asked that the real room evaluation (M5) also works with several players inside the same structure (see M5).

- First draft on main (pull request 692, Codex): panels follow the local player on joining without a list of panels to rebind.
