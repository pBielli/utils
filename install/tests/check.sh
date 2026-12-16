#!/usr/bin/env bash
# Static checks for this PUBLIC repo (run on every PR, see .github/workflows/check.yml):
# ShellCheck on every .sh, LF only in .sh, install/<app>.sh shared part identical, and a scan that nothing
# sensitive is committed (tokens, private keys, private IPs, internal host names, e-mail addresses).
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 2
rc=0
mapfile -t SH < <(git ls-files '*.sh')
if command -v shellcheck >/dev/null; then shellcheck -S warning "${SH[@]}" || rc=1; else echo "shellcheck not installed"; rc=1; fi
for f in "${SH[@]}"; do if grep -q $'\r' "$f"; then echo "CRLF in $f"; rc=1; fi; done
shared() { sed -n '/^# ---- shared part/,/^# ---- end of shared part/p' "$1"; }
first=""; for f in install/*.sh; do
  [ -n "$(shared "$f")" ] || { echo "$f: shared part missing"; rc=1; continue; }
  if [ -z "$first" ]; then first="$f"; elif ! diff -q <(shared "$first") <(shared "$f") >/dev/null; then echo "$f: shared part differs from $first"; rc=1; fi
done
# public-repo scan (text files only); test fixtures use obvious fake values
PAT='gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|-----BEGIN [A-Z ]*PRIVATE KEY|AKIA[0-9A-Z]{16}|xox[abp]-[A-Za-z0-9-]{10,}'
PAT="$PAT"'|\b(10|127)\.[0-9]+\.[0-9]+\.[0-9]+\b|\b192\.168\.[0-9]+\.[0-9]+\b|\b172\.(1[6-9]|2[0-9]|3[01])\.[0-9]+\.[0-9]+\b'
PAT="$PAT"'|\b(eva01|firstchild)\b|duckdns\.org/update\?|[A-Za-z0-9._%+-]+@(gmail|outlook|hotmail|icloud)\.com'
if git grep -nIiE "$PAT" -- . ':!install/tests/fakegh.py' ':!install/tests/bootstrap.sh' ':!install/tests/check.sh'; then
  echo "sensitive-looking values above: this repo is public"; rc=1
fi
[ "$rc" = 0 ] && echo "checks: ok"; exit "$rc"
