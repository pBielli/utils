#!/usr/bin/env bash
# Bootstrap of the builderBee (server + worker) install (Ubuntu, docker compose). Holds no secrets and no install logic: it gets a
# read-only GitHub token, downloads the deploy asset hive-builderbee-deploy[-<tag>].tar.gz (builderBee tag builds name it
# without the tag) of the latest OFFICIAL
# pBielli/hive-builderbee release (or --tag), checks it against the release SHA256SUMS and runs its deploy/install.sh.
#   curl -fsSL https://raw.githubusercontent.com/pBielli/utils/main/install/builderbee.sh -o builderbee.sh
#   sudo bash builderbee.sh [--config FILE] [--tag vX.Y.Z] [--token-file FILE] [installer args]
# Token: --token-file, else GITHUB_TOKEN_HIVE_BUILDERBEE in the config, else the one kept by a previous install, else asked.
set -euo pipefail
umask 077
APP=builderbee; REPO=pBielli/hive-builderbee; ASSET_RE='hive-builderbee-deploy(-v?[0-9.]+)?\.tar\.gz'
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
I="$(find "$W/x" -path '*/deploy/install.sh' -print -quit)"
[ -n "$I" ] || die "$NAME has no deploy/install.sh"
say "running the installer of $TAG"
bash "$I" --release "$TAG" --src "${I%/deploy/install.sh}" "${PASS[@]}"
