extends RefCounted
## Smoke checks for signed updates (docs/design/updates.md): a launcher copy or
## a published build installs only an update signed with the game's update key,
## of its own kind and with a checksum, and the launcher checks with the same
## key. No network: a key is made here, and the fixture in
## tests/fixtures/update_signing/ was signed by .github/scripts/sign_update.py
## with openssl, as the signing run does (its private key was thrown away).

const FIXTURE := "res://tests/fixtures/update_signing/"
const COMMIT := "0123456789abcdef0123456789abcdef01234567"


static func run(t) -> void:
	print("-- signed updates")
	var crypto := Crypto.new()
	var priv := crypto.generate_rsa(2048)
	var key := GameUpdate.key_from(priv.save_to_string(true))
	t.check(key != null and GameUpdate.key_from("") == null and GameUpdate.key_from("not a key") == null,
		"a public key is read from PEM text, and anything else isn't taken for one")
	var manifest := {"kind": "source", "commit": COMMIT, "save_version": 90, "zip": "https://x/game.zip",
		"date": "2026-12-26", "title": "Playtest", "sha256": "ab".repeat(32)}
	var good := _signed(crypto, priv, manifest)
	var f := GameUpdate.read_signed_feed(good, key, "source")
	t.check(f.get("commit", "") == COMMIT and f.get("zip", "") == "https://x/game.zip" and int(f.get("save_version", 0)) == 90
		and f.get("sha256", "") == "ab".repeat(32),
		"a signed update is read: its commit, zip, save version and checksum")
	var tampered := good.duplicate()
	var other := manifest.duplicate()
	other["zip"] = "https://y/other.zip"
	tampered["manifest"] = Marshalls.raw_to_base64(JSON.stringify(other).to_utf8_buffer())
	t.check(GameUpdate.read_signed_feed(tampered, key, "source").is_empty(),
		"an update changed after it was signed is refused")
	var stranger := crypto.generate_rsa(2048)
	t.check(GameUpdate.read_signed_feed(_signed(crypto, stranger, manifest), key, "source").is_empty(),
		"an update signed with another key is refused")
	t.check(GameUpdate.read_signed_feed(good, key, "windows").is_empty() and GameUpdate.read_signed_feed(good, null, "source").is_empty(),
		"a source zip is never installed as a published build, and a copy with no key installs nothing")
	var no_sum := manifest.duplicate()
	no_sum.erase("sha256")
	var bad_ok := GameUpdate.read_signed_feed(_signed(crypto, priv, no_sum), key, "source").is_empty()
	for d in [{}, {"manifest": "", "sig": ""}, {"manifest": "!!", "sig": "??"}, {"commit": COMMIT, "zip": "https://x/game.zip", "sha256": "ab".repeat(32)}]:
		bad_ok = bad_ok and GameUpdate.read_signed_feed(d, key, "source").is_empty()
	t.check(bad_ok, "an update with no checksum, no signature, or the old unsigned form is refused")
	_fixture(t)
	_launcher(t)
	t.check(GameUpdate.signed_feed_for("source") == GameUpdate.SIGNED_FEED and GameUpdate.signed_feed_for("clone") == ""
		and GameUpdate.kind_for("release") == "windows" and GameUpdate.kind_for("source") == "source",
		"a launcher copy asks for the signed update, a published build for its own link")


## Signed as the signing run signs: RSA with SHA-256 over the manifest's bytes.
static func _signed(crypto: Crypto, priv: CryptoKey, manifest: Dictionary) -> Dictionary:
	var body := JSON.stringify(manifest).to_utf8_buffer()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(body)
	var sig := crypto.sign(HashingContext.HASH_SHA256, ctx.finish(), priv)
	return {"manifest": Marshalls.raw_to_base64(body), "sig": Marshalls.raw_to_base64(sig)}


## The fixture was signed by openssl through sign_update.py: the game reads what
## the signing run writes.
static func _fixture(t) -> void:
	var key := GameUpdate.key_from(FileAccess.get_file_as_string(FIXTURE + "test_key.pem"))
	var d = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE + "update.json"))
	var f := GameUpdate.read_signed_feed(d if d is Dictionary else {}, key, "source")
	t.check(f.get("commit", "") == COMMIT and int(f.get("save_version", 0)) == 90
		and str(f.get("zip", "")).ends_with("/releases/download/playtest-2026-12-26/StoneAndEmbers-source-playtest-2026-12-26.zip"),
		"an update signed by the signing run's script (openssl) passes the game's check")


## The launcher checks the first copy with the same key the game has.
static func _launcher(t) -> void:
	var bat := FileAccess.get_file_as_string("res://tools/playtest/play_game.bat").replace("\r\n", "\n")
	var game_key := ""
	if FileAccess.file_exists(GameUpdate.KEY_FILE):
		game_key = FileAccess.get_file_as_string(GameUpdate.KEY_FILE).replace("\r\n", "\n").strip_edges()
	t.check(game_key == "" or GameUpdate.key_from(game_key) != null,
		"the game's update key, when it has one, is a public key")
	var block := bat.get_slice("$pem = @'\n", 1).get_slice("\n'@", 0).strip_edges()
	var want := game_key if game_key != "" else "-----BEGIN PUBLIC KEY-----\n-----END PUBLIC KEY-----"
	t.check(block == want, "the launcher checks the first copy with the same update key as the game")
	t.check(bat.contains("GODOT_SHA512=77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a")
		and bat.contains("Get-FileHash -Algorithm SHA512") and not bat.contains("codeload.github.com"),
		"the launcher checks Godot's download against Godot's published SHA-512 and takes the game only from the signed update")
