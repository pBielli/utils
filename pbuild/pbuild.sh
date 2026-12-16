#!/bin/sh
# pbuild.sh - the POSIX pbuild: builds an app on Linux from its build.json (same file as pbuild.ps1), without CI.
#
#   pbuild [path/to/build.json]       check the tools, run the steps, list the artifacts (default: ./build.json)
#   pbuild --tools [build.json]       only check the tools
#   pbuild --version | --help
#
# Same build file and the same output sections as pbuild.ps1 ("== tools", "== <step name>", "== artifacts"); builderBee
# reads those lines as the build stages. Differences from the Windows version, on purpose:
#   - tools are CHECKED, never installed (a Linux builder image pins its toolchains); a missing tool fails the build.
#     Checked: "command" (on PATH) and "check" (+ optional "match", an extended regex on its output). A tool that has only
#     Windows checks ("paths", "vswhere") is reported as "skip".
#   - no git clone/update: it builds the folder the build file sits in.
#   - "deliver" is honoured only when it is an absolute POSIX path; Windows paths are ignored.
# Steps run with `sh -c` in the repo folder (or "cwd" below it); a step whose exit code is not 0 fails the build.
# Build files may carry // comments on their own lines (like pbuild.ps1). Needs: jq.
# Exit codes: 0 built, 1 a step failed or an artifact is missing, 2 usage or build file error, 3 a tool is missing.
set -u
PBUILD_VERSION=1.0.0

die() { code=$1; shift; printf 'FAILED: %s\n' "$*" >&2; exit "$code"; }

tools_only=0
spec=
while [ $# -gt 0 ]; do
  case $1 in
    --tools|-Tools) tools_only=1 ;;
    --version) echo "pbuild.sh $PBUILD_VERSION"; exit 0 ;;
    -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) die 2 "unknown option $1" ;;
    *) [ -z "$spec" ] || die 2 "only one build file"; spec=$1 ;;
  esac
  shift
done
[ -n "$spec" ] || spec=./build.json
[ -f "$spec" ] || die 2 "no build file at $spec"
command -v jq >/dev/null 2>&1 || die 2 "jq is required"

repo_dir=$(cd "$(dirname "$spec")" && pwd) || die 2 "cannot enter the folder of $spec"
tmp=$(mktemp "${TMPDIR:-/tmp}/pbuild.XXXXXX") || die 2 "cannot create a temporary file"
trap 'rm -f "$tmp"' EXIT
# whole-line // comments only, like pbuild.ps1: a // inside a string ("https://...") is left alone
sed '/^[[:space:]]*\/\//d' "$spec" > "$tmp"
jq -e 'type == "object"' "$tmp" >/dev/null 2>&1 || die 2 "$spec is not a valid JSON object"
jq -e '(.steps // []) | type == "array"' "$tmp" >/dev/null || die 2 "\"steps\" must be an array"
jq -e '(.tools // []) | type == "array"' "$tmp" >/dev/null || die 2 "\"tools\" must be an array"
jq -e '(.artifacts // []) | type == "array"' "$tmp" >/dev/null || die 2 "\"artifacts\" must be an array"

q() { jq -r "$1 // empty" "$tmp"; }
name=$(q .name); [ -n "$name" ] || name=$(basename "$repo_dir")
echo "build file: $spec"

# ---- tools
echo "== tools"
missing=0
n=$(jq '(.tools // []) | length' "$tmp")
i=0
while [ "$i" -lt "$n" ]; do
  t=".tools[$i]"
  tname=$(q "$t.name"); cmd=$(q "$t.command"); check=$(q "$t.check"); match=$(q "$t.match")
  [ -n "$tname" ] || tname=${cmd:-tool $i}
  ok=1
  if [ -z "$cmd" ] && [ -z "$check" ]; then
    echo "skip $tname (no Linux check: only Windows checks)"
    i=$((i + 1)); continue
  fi
  if [ -n "$cmd" ] && ! command -v "$cmd" >/dev/null 2>&1; then ok=0; fi
  if [ "$ok" = 1 ] && [ -n "$check" ]; then
    if out=$(sh -c "$check" 2>/dev/null); then
      if [ -n "$match" ] && ! printf '%s\n' "$out" | grep -Eq -- "$match"; then ok=0; fi
    else
      ok=0
    fi
  fi
  if [ "$ok" = 1 ]; then echo "ok   $tname"; else echo "MISSING $tname"; missing=$((missing + 1)); fi
  i=$((i + 1))
done
[ "$missing" = 0 ] || die 3 "$missing tool(s) missing: this builder does not install tools (add them to the builder image)"
if [ "$tools_only" = 1 ]; then echo "Tools ready."; exit 0; fi

# ---- steps
n=$(jq '(.steps // []) | length' "$tmp")
[ "$n" -gt 0 ] || die 2 "the build file has no steps"
i=0
while [ "$i" -lt "$n" ]; do
  s=".steps[$i]"
  sname=$(q "$s.name"); run=$(q "$s.run"); cwd=$(q "$s.cwd")
  [ -n "$sname" ] || sname="step $((i + 1))"
  [ -n "$run" ] || die 2 "step '$sname' has no \"run\""
  echo "== $sname"
  dir=$repo_dir
  if [ -n "$cwd" ]; then
    case $cwd in /*|*..*) die 2 "step '$sname': cwd must stay inside the repo folder" ;; esac
    dir="$repo_dir/$(printf '%s' "$cwd" | tr '\\' '/')"
  fi
  (cd "$dir" && sh -c "$run")
  code=$?
  [ "$code" = 0 ] || die 1 "step '$sname' failed (exit $code)"
  i=$((i + 1))
done

# ---- artifacts: for every pattern, the newest matching file
echo "== artifacts"
deliver=$(q .deliver)
case $deliver in /*) ;; *) deliver= ;; esac
n=$(jq '(.artifacts // []) | length' "$tmp")
i=0
while [ "$i" -lt "$n" ]; do
  pat=$(jq -r ".artifacts[$i]" "$tmp" | tr '\\' '/')
  case $pat in /*|*..*) die 2 "artifact pattern '$pat' leaves the repo folder" ;; esac
  hit=$(cd "$repo_dir" && best=; for f in $pat; do
          [ -f "$f" ] || continue
          # shellcheck disable=SC3013 # -nt works in dash, busybox and bash
          if [ -z "$best" ] || [ "$f" -nt "$best" ]; then best=$f; fi
        done; printf '%s' "$best")
  [ -n "$hit" ] || die 1 "artifact '$pat' was not produced"
  if [ -n "$deliver" ]; then
    mkdir -p "$deliver" && cp -f "$repo_dir/$hit" "$deliver/" || die 1 "cannot copy $hit to $deliver"
    echo "-> $deliver/$(basename "$hit")"
  else
    echo "-> $repo_dir/$hit"
  fi
  i=$((i + 1))
done
echo "$name built."
