# Signed updates for the Update button (2026-12-26)

Asked for by Block (2026-12-26: "fix update button"), after the security review before outside testers; pull request 894.

## What was built

- Copies run by the playtest launcher, and published builds, install only an update signed with the game's update key (`GameUpdate.read_signed_feed`): the update names its zip, the zip's SHA-256, its commit, its save version and which kind of copy it is for, and all of that is signed.
- Launcher copies update only from the playtest builds Block publishes (Block's card, 2026-12-26, "Only builds you publish", changing his question 2153 answer).
- `.github/workflows/sign-update.yml` signs a playtest tag's project files after "Playtest release", with a key that only `main`'s own workflow can use (`docs/design/updates.md`, "Signed updates"), using `.github/scripts/sign_update.py`.
- The launcher checks Godot's download against Godot's published SHA-512, and takes its first copy of the game from the signed update, checked with the same key by PowerShell.
- Block's public key is in `scripts/update/update_key.pem` and the launcher; the Windows export's `include_filter` names the key file, and the export check fails if it is missing from the pack.
- Git clones are unchanged.

## Copies people already have

- An existing launcher copy installs the newest `main` one last time the old way; from then on it takes only signed playtest builds, and says none has been published until the first `playtest-*` tag after this merge is signed.
- An old launcher file still unpacks what the game downloads; a new folder should be set up with the new launcher, since the old one takes its first copy straight from `main`.
- Exported builds don't update themselves yet (question 2150's "Publish build" isn't built), so nothing changes for them.
- Kyle has nothing to do: his clone still pulls `main`.

## Tests

- `tests/smoke_update_signing.gd` (new step) and `tests/smoke_updates.gd`; a fixture in `tests/fixtures/update_signing/` was signed by `sign_update.py` with openssl, and its private key was thrown away.
- The launcher's PowerShell check ran in PowerShell 7 on Linux against a good and a changed update; Windows PowerShell 5.1 on Block's PC is still to try.
