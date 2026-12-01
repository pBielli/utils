#!/bin/sh
# Tests of pbuild.sh. Usage: sh pbuild/tests/run.sh   (needs sh, jq; runs in a temporary folder, no network)
set -u
PB=$(cd "$(dirname "$0")/.." && pwd)/pbuild.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "ok   $1"; }
ko() { fail=$((fail + 1)); echo "FAIL $1"; [ -f "$T/out" ] && sed 's/^/     /' "$T/out"; }
# expect <name> <exit code> <grep -E pattern that must be in the output> [pattern that must NOT be]
expect() {
  name=$1 want=$2 pat=$3 notpat=${4:-}
  if [ "$code" != "$want" ]; then ko "$name (exit $code, want $want)"; return; fi
  if ! grep -Eq -- "$pat" "$T/out"; then ko "$name (no /$pat/)"; return; fi
  if [ -n "$notpat" ] && grep -Eq -- "$notpat" "$T/out"; then ko "$name (unexpected /$notpat/)"; return; fi
  ok "$name"
}
run() { sh "$PB" "$@" > "$T/out" 2>&1; code=$?; }
repo() { rm -rf "$T/r"; mkdir -p "$T/r"; cat > "$T/r/build.json"; }

# 1. a full build: comments, tools, steps in order, cwd, the newest artifact per pattern, a // inside a string kept
repo <<'J'
{
  "name": "Demo",
  // a comment line, like in pbuild.ps1 files
  "repo": "https://github.com/pBielli/demo",
  "tools": [ { "name": "Shell", "command": "sh" }, { "name": "Inno Setup", "paths": ["C:\\x.exe"] },
             { "name": "jq 1.x", "check": "jq --version", "match": "^jq-1\\." } ],
  "steps": [ { "name": "compile", "run": "mkdir -p out && echo one > out/a-1.bin && sleep 1 && echo two > out/a-2.bin && echo compiled" },
             { "name": "in sub", "cwd": "out", "run": "test -f a-1.bin && echo \"$PWD\" > ../where" } ],
  "artifacts": [ "out\\a-*.bin" ],
  "deliver": "%USERPROFILE%\\Downloads"
}
J
run "$T/r/build.json"
expect "full build: sections in order" 0 "== tools"
tr '\n' '|' < "$T/out" > "$T/flat"
grep -q '== tools|.*== compile|.*== in sub|== artifacts|' "$T/flat" && ok "sections are tools, steps, artifacts" || ko "section order: $(cat "$T/flat")"
grep -q "ok   Shell" "$T/out" && grep -q "skip Inno Setup" "$T/out" && grep -q "ok   jq 1.x" "$T/out" && ok "tools: command, Windows-only skipped, check+match" || ko "tools lines"
grep -q -- "-> $T/r/out/a-2.bin" "$T/out" && ! grep -q "a-1.bin" "$T/out" && ok "artifacts: newest match, Windows pattern" || ko "artifact pick"
[ "$(cat "$T/r/where")" = "$T/r/out" ] && ok "step cwd" || ko "step cwd"
grep -q "Demo built." "$T/out" && ok "built line" || ko "built line"

# 2. a failing step stops the build with exit 1, later steps do not run
repo <<'J'
{ "steps": [ { "name": "bad", "run": "echo before; exit 7" }, { "name": "never", "run": "touch ran" } ], "artifacts": [] }
J
run "$T/r/build.json"
expect "failing step" 1 "step 'bad' failed \(exit 7\)" "== never"
[ ! -e "$T/r/ran" ] && ok "no step after a failure" || ko "a step ran after a failure"

# 3. a missing tool fails before any step, nothing is installed
repo <<'J'
{ "tools": [ { "name": "Nope", "command": "pbuild-no-such-command" }, { "name": "Old jq", "check": "jq --version", "match": "^jq-0\\." } ],
  "steps": [ { "name": "s", "run": "touch ran" } ] }
J
run "$T/r/build.json"
expect "missing tools" 3 "2 tool\(s\) missing" "== s"
grep -q "MISSING Nope" "$T/out" && grep -q "MISSING Old jq" "$T/out" && ok "both missing tools listed" || ko "missing tools listed"
run --tools "$T/r/build.json"
expect "--tools with a missing tool" 3 "MISSING Nope"

# 4. a missing artifact
repo <<'J'
{ "steps": [ { "name": "s", "run": "true" } ], "artifacts": [ "out/*.exe" ] }
J
run "$T/r/build.json"
expect "missing artifact" 1 "artifact 'out/\*.exe' was not produced"

# 5. bad build files and usage
repo <<'J'
{ "steps": [ { "name": "s", "run": "true" } ],
J
run "$T/r/build.json";   expect "invalid JSON" 2 "not a valid JSON"
repo <<'J'
{ "steps": [] }
J
run "$T/r/build.json";   expect "no steps" 2 "no steps"
repo <<'J'
{ "steps": [ { "name": "s", "run": "true" } ], "artifacts": [ "../etc/passwd" ] }
J
run "$T/r/build.json";   expect "artifact outside the repo" 2 "leaves the repo folder"
repo <<'J'
{ "steps": [ { "name": "s", "cwd": "../..", "run": "true" } ] }
J
run "$T/r/build.json";   expect "cwd outside the repo" 2 "cwd must stay inside"
run "$T/none.json";      expect "no build file" 2 "no build file"
run --bogus;             expect "unknown option" 2 "unknown option"
run --version;           expect "version" 0 "^pbuild.sh [0-9]+\.[0-9]+\.[0-9]+$"

# 6. default build file is ./build.json; deliver to an absolute POSIX path
repo <<'J'
{ "name": "D", "steps": [ { "name": "s", "run": "echo x > f.txt" } ], "artifacts": [ "f.txt" ], "deliver": "DEST" }
J
sed -i "s#DEST#$T/dl#" "$T/r/build.json"
(cd "$T/r" && sh "$PB" > "$T/out" 2>&1); code=$?
expect "default ./build.json + deliver" 0 "-> $T/dl/f.txt"
[ -f "$T/dl/f.txt" ] && ok "delivered file exists" || ko "delivered file"

echo "pbuild.sh tests: $pass passed, $fail failed"
[ "$fail" = 0 ]
