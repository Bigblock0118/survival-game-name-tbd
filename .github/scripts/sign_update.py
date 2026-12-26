#!/usr/bin/env python3
"""Writes the signed update file the game's Update button installs from.

Used by .github/workflows/sign-update.yml (docs/design/updates.md). The file is
{"manifest": "<base64 of the update's JSON>", "sig": "<base64 signature>"}: the
update's JSON names the zip, its SHA-256, its commit, its save version and
which kind of copy it is for, and the signature is RSA with SHA-256 (PKCS#1
v1.5, what `openssl dgst -sha256 -sign` makes) over exactly those bytes.
The game (GameUpdate.read_signed_feed) and the playtest launcher check it with
the public key in scripts/update/update_key.pem and install nothing else.

  sign:  sign_update.py sign --zip Z --url U --commit C --kind source \
             --title T --date D --save-version N --out update.json
         (the private key, as PEM text, comes from $UPDATE_SIGNING_KEY)
  check: sign_update.py check --feed update.json --key scripts/update/update_key.pem \
             [--zip Z]

Needs only Python 3 and the openssl command. The private key is written to a
file only this user can read, for openssl, and deleted straight after.
"""
import argparse
import base64
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile


def sha256_of(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def sign(args):
    key = os.environ.get("UPDATE_SIGNING_KEY", "")
    if "PRIVATE KEY-----" not in key:
        sys.exit("UPDATE_SIGNING_KEY isn't set to the signing key (PEM). See docs/design/updates.md.")
    if args.kind not in ("source", "windows"):
        sys.exit("--kind is source or windows")
    if not re.fullmatch(r"[0-9a-f]{40}", args.commit):
        sys.exit("--commit must be a full commit")
    if not args.url.startswith("https://"):
        sys.exit("--url must be https")
    manifest = {
        "kind": args.kind,
        "commit": args.commit,
        "save_version": int(args.save_version),
        "zip": args.url,
        "date": args.date[:10],
        "title": args.title,
        "sha256": sha256_of(args.zip),
    }
    body = json.dumps(manifest, sort_keys=True, separators=(",", ":")).encode("utf-8")
    with tempfile.TemporaryDirectory() as tmp:
        key_path = os.path.join(tmp, "key.pem")
        fd = os.open(key_path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "w") as f:
            f.write(key.strip() + "\n")
        body_path = os.path.join(tmp, "manifest.json")
        with open(body_path, "wb") as f:
            f.write(body)
        sig_path = os.path.join(tmp, "manifest.sig")
        try:
            subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path, "-out", sig_path, body_path],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
        except subprocess.CalledProcessError:
            sys.exit("openssl couldn't sign with UPDATE_SIGNING_KEY: is it an RSA private key in PEM form?")
        finally:
            os.remove(key_path)
        with open(sig_path, "rb") as f:
            sig = f.read()
    out = {"manifest": base64.b64encode(body).decode("ascii"), "sig": base64.b64encode(sig).decode("ascii")}
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(out, f)
        f.write("\n")
    print("signed %s update %s (%s)" % (args.kind, args.commit[:10], manifest["sha256"][:12]))


def check(args):
    with open(args.feed, encoding="utf-8") as f:
        feed = json.load(f)
    body = base64.b64decode(feed["manifest"], validate=True)
    sig = base64.b64decode(feed["sig"], validate=True)
    with tempfile.TemporaryDirectory() as tmp:
        body_path = os.path.join(tmp, "manifest.json")
        sig_path = os.path.join(tmp, "manifest.sig")
        with open(body_path, "wb") as f:
            f.write(body)
        with open(sig_path, "wb") as f:
            f.write(sig)
        r = subprocess.run(["openssl", "dgst", "-sha256", "-verify", args.key, "-signature", sig_path, body_path],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if r.returncode != 0:
        sys.exit("The update's signature doesn't match %s: the signing key and the game's key differ." % args.key)
    manifest = json.loads(body)
    if args.zip and sha256_of(args.zip) != manifest["sha256"]:
        sys.exit("The zip's SHA-256 isn't the one signed.")
    print("checked: %s update %s signed with %s" % (manifest["kind"], manifest["commit"][:10], args.key))


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("sign")
    for name in ("--zip", "--url", "--commit", "--kind", "--title", "--date", "--save-version", "--out"):
        s.add_argument(name, required=True)
    c = sub.add_parser("check")
    c.add_argument("--feed", required=True)
    c.add_argument("--key", required=True)
    c.add_argument("--zip")
    args = p.parse_args()
    sign(args) if args.cmd == "sign" else check(args)


if __name__ == "__main__":
    main()
