#!/usr/bin/env bash
# Bootstrap of the Beekeeper native install (Ubuntu/Debian, amd64 or arm64). Holds no secrets and no install logic:
# it gets a read-only GitHub token, downloads the linux build of the latest OFFICIAL pBielli/hive-beekeeper release
# (or --tag), checks it against the release SHA256SUMS and runs its deploy/native/install.sh --from <build> with the
# other arguments (see that script's --help; it starts nothing without --start).
#   curl -fsSL https://raw.githubusercontent.com/pBielli/utils/main/install/beekeeper.sh -o beekeeper.sh
#   sudo bash beekeeper.sh --uplink IFACE --segment IFACE [--tag vX.Y.Z] [--token-file FILE | --config FILE]
# Token: --token-file, else GITHUB_TOKEN_HIVE_BEEKEEPER in --config, else the one kept by a previous install, else asked.
# --config is only read for the token here (the native installer takes its own flags).
set -euo pipefail
umask 077
APP=beekeeper; REPO=pBielli/hive-beekeeper
case "$(uname -m)" in x86_64|amd64) ARCH=amd64;; aarch64|arm64) ARCH=arm64;; *) echo "[beekeeper] ERROR: unsupported CPU $(uname -m)" >&2; exit 1;; esac
ASSET_RE="beekeeper-v?[0-9.]+-linux-$ARCH\\.tar\\.gz"
# ---- shared part: keep identical in every install/<app>.sh (tests/check.sh compares them)
API="${PBL_API:-https://api.github.com}"
say() { printf '[%s] %s\n' "$APP" "$*" >&2; }
die() { printf '[%s] ERROR: %s\n' "$APP" "$*" >&2; exit 1; }
TAG=""; CONFIG=""; TOKEN_FILE=""; PASS=()
while [ $# -gt 0 ]; do case "$1" in
  --tag) TAG="${2:?--tag needs a value}"; shift 2;;
  --token-file) TOKEN_FILE="${2:?--token-file needs a file}"; shift 2;;
  --config) CONFIG="${2:?--config needs a file}"; PASS+=("$1" "$2"); shift 2;;
  -h|--help) sed -n '2,/^set -/p' "$0" | sed '$d'; exit 0;;
  *) PASS+=("$1"); shift;;
esac; done
for c in curl sha256sum tar python3; do command -v "$c" >/dev/null || die "$c is required"; done
[ -z "$TAG" ] || [[ "$TAG" =~ ^v?[0-9]+(\.[0-9]+){1,3}$ ]] || die "--tag must look like v1.2.3"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT; chmod 700 "$W"
# token: --token-file, then the config key, then the token stored by a previous install, then asked (never echoed)
KEY="GITHUB_TOKEN_$(printf '%s' "${REPO#*/}" | tr 'a-z-' 'A-Z_')"
tok=""
if [ -n "$TOKEN_FILE" ]; then tok="$(tr -d '[:space:]' < "$TOKEN_FILE")"
elif [ -n "$CONFIG" ] && [ -r "$CONFIG" ]; then
  tok="$(sed -nE "s/^[[:space:]]*${KEY}[[:space:]]*=[[:space:]]*([^[:space:]]*)[[:space:]]*$/\1/p" "$CONFIG" | tail -n1)"
  case "$tok" in REPLACE-ME|'<consumed>') tok="";; esac
fi
[ -n "$tok" ] || [ ! -r "/etc/pbl-autoupdate/tokens/${REPO/\//__}.token" ] || tok="$(tr -d '[:space:]' < "/etc/pbl-autoupdate/tokens/${REPO/\//__}.token")"
if [ -z "$tok" ]; then
  [ -r /dev/tty ] || die "no token: pass --token-file, --config with $KEY, or run it on a terminal"
  printf '[%s] read-only GitHub token for %s: ' "$APP" "$REPO" > /dev/tty; IFS= read -rs tok < /dev/tty; printf '\n' > /dev/tty
fi
[ -n "$tok" ] || die "empty token"
printf 'Accept: application/vnd.github+json\nUser-Agent: pbl-install\nAuthorization: Bearer %s\n' "$tok" > "$W/h"; unset tok
gh() { curl -fsSL --max-time 600 -H "@$W/h" "$@"; }
code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 30 -H "@$W/h" "$API/repos/$REPO" || true)"
[ "$code" = 200 ] || die "the token cannot read $REPO (HTTP $code): check it is valid, not expired, Contents: read-only on $REPO"
# release: the latest OFFICIAL one (not draft, not prerelease), or the --tag one
if [ -n "$TAG" ]; then gh "$API/repos/$REPO/releases/tags/$TAG" > "$W/rel" || die "no release $TAG in $REPO"
else gh "$API/repos/$REPO/releases/latest" > "$W/rel" || die "$REPO has no official release yet"; fi
python3 - "$W/rel" "$ASSET_RE" > "$W/assets" <<'PY' || die "release is draft/prerelease or lacks the installer asset or SHA256SUMS"
import json, re, sys
d = json.load(open(sys.argv[1])); rx = re.compile(sys.argv[2]); out = {}
if d.get("draft") or d.get("prerelease") or not re.fullmatch(r"v?\d+(\.\d+){1,3}", d.get("tag_name", "")): sys.exit(1)
for a in d.get("assets", []):
    if a["name"] == "SHA256SUMS" or rx.fullmatch(a["name"]): out[a["name"]] = a["url"]
names = [n for n in out if n != "SHA256SUMS"]
if "SHA256SUMS" not in out or len(names) != 1: sys.exit(1)
print(d["tag_name"]); print(names[0], out[names[0]]); print("SHA256SUMS", out["SHA256SUMS"])
PY
TAG="$(sed -n 1p "$W/assets")"; read -r NAME URL < <(sed -n 2p "$W/assets"); SUMS_URL="$(sed -n '3s/^SHA256SUMS //p' "$W/assets")"
say "release $TAG: $NAME"
gh -H 'Accept: application/octet-stream' -o "$W/SHA256SUMS" "$SUMS_URL" || die "download of SHA256SUMS failed"
gh -H 'Accept: application/octet-stream' -o "$W/$NAME" "$URL" || die "download of $NAME failed"
grep -E "^[0-9a-f]{64}  \*?$NAME\$" "$W/SHA256SUMS" > "$W/sum" || die "$NAME is not listed in SHA256SUMS"
(cd "$W" && sha256sum -c --quiet sum) || die "checksum mismatch for $NAME: not installed"
mkdir "$W/x"; tar -xzf "$W/$NAME" -C "$W/x" --no-same-owner || die "cannot unpack $NAME"
rm -f "$W/h"
# ---- end of shared part
PASS2=(); skip=0
for a in "${PASS[@]}"; do if [ "$skip" = 1 ]; then skip=0; elif [ "$a" = --config ]; then skip=1; else PASS2+=("$a"); fi; done
D="$(find "$W/x" -mindepth 1 -maxdepth 1 -type d -name 'beekeeper-*' -print -quit)"
[ -n "$D" ] && [ -f "$D/deploy/native/install.sh" ] || die "$NAME has no deploy/native/install.sh"
say "running the native installer of $TAG"
bash "$D/deploy/native/install.sh" --from "$D" "${PASS2[@]}"
