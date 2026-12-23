# Co-op: the link dropped as the join frame ended (2026-12-23)

Asked for by Kyle: "it cant connect now", joining Block's game on main `28c6b0df` (with PR 468).
His log: connected, joined as player 2, then "Long frame: 70.8 s" and "Link to the host dropped: last heard 0.5 s ago".

## What was wrong

PR 468 gave a joining link `JOIN_WAIT_MS` (300 s), but the client went back to `LINK_WAIT_MS` (60 s) in `_h_welcome`, as soon as the world's data was in.
The frame that makes the host's world does not end there: `main._on_net_joined` then makes and draws the land, and the whole frame was 71 s on Kyle's PC.
When it ended, the client's packets from before it were over 60 s without an answer and ENet dropped the link.
The host did the same at the client's first `_c_move`, with later long frames still to come.

## What changed

- `NetSession._settle`: a joined peer goes back to `LINK_WAIT_MS` only after it has played `SETTLE_MS` (30 s).
  The host counts from the client's first `_c_move`; the client from its first frame under a second after joining (a long frame starts the count again).
- The smoke check for the join wait was changed on purpose to refuse `_patient(1)` straight after joining.

## Checked

- Host and joiner here: the joiner stopped (SIGSTOP) for 75 s right after "Joined" and let go again stays linked; see the pull request for the run without the change.

## Still open

- The join frame itself (71 s on Kyle's PC on High) is longer than before PR 468 drew the land in it; making the host's world over frames is the real fix.
