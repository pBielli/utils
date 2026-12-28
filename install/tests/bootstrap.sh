#!/usr/bin/env bash
# Tests of every install/<app>.sh against a fake GitHub API (no network, nothing installed).
# Run in a container from the repo root:
#   docker run --rm -v "$PWD:/r:ro" -w /r ubuntu:24.04 bash -c 'apt-get -qq update >/dev/null && apt-get -qq install -y curl python3 >/dev/null && bash install/tests/bootstrap.sh'
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/.." && pwd)"
T="$(mktemp -d)"; PORT=18765; pass=0; fail=0
printf '{"repo":"none"}' > "$T/state.json"
python3 "$HERE/fakegh.py" "$PORT" "$T" & SRV=$!
trap 'kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
export PBL_API="http://127.0.0.1:$PORT"
for _ in $(seq 50); do curl -s -o /dev/null "$PBL_API/" && break; sleep 0.1; done
ok() { if [ "$1" = 0 ]; then pass=$((pass+1)); echo "ok   $2"; else fail=$((fail+1)); echo "FAIL $2"; sed 's/^/     | /' "$T/out"; fi; }
printf 'test-token-ok\n' > "$T/tok"; printf 'wrong-token\n' > "$T/bad"
mkpkg() { # <app> <tag> : builds assets for the app like its release does
  rm -rf "$T/assets" "$T/b"; mkdir -p "$T/assets" "$T/b"
  if [ "$1" = hive ]; then
    mkdir -p "$T/b/hive-installer/scripts/install"
    printf '#!/bin/bash\necho "INSTALLER-RAN $*"\n' > "$T/b/hive-installer/scripts/install/ubuntu-server.sh"
    tar -C "$T/b" -czf "$T/assets/hive-installer-$2.tar.gz" hive-installer
    printf '{"repo":"pBielli/hive","release":{"tag_name":"%s","draft":false,"prerelease":false}}' "$2" > "$T/state.json"
  else
    local d="beekeeper-${2#v}-linux-amd64"; mkdir -p "$T/b/$d/deploy/native"
    printf '#!/bin/bash\necho "INSTALLER-RAN $*"\n' > "$T/b/$d/deploy/native/install.sh"
    tar -C "$T/b" -czf "$T/assets/$d.tar.gz" "$d"
    cp "$T/assets/$d.tar.gz" "$T/assets/${d/amd64/arm64}.tar.gz"
    printf '{"repo":"pBielli/hive-beekeeper","release":{"tag_name":"%s","draft":false,"prerelease":false}}' "$2" > "$T/state.json"
  fi
  (cd "$T/assets" && sha256sum ./*.tar.gz | sed 's#  \./#  #' > SHA256SUMS)
}
run() { bash "$ROOT/$1" "${@:2}" > "$T/out" 2>&1; }

# hive
mkpkg hive v1.2.0
printf 'GITHUB_TOKEN_HIVE=test-token-ok\n' > "$T/server.conf"
run hive.sh --config "$T/server.conf" --check; r=$?
[ $r = 0 ] && grep -q "INSTALLER-RAN --config $T/server.conf --check" "$T/out"; ok $? "hive: token from config, checksum ok, installer gets the args"
! grep -q test-token-ok "$T/out"; ok $? "hive: token never printed"
run hive.sh --token-file "$T/bad" --config "$T/server.conf"; [ $? != 0 ] && grep -q "cannot read pBielli/hive (HTTP 401)" "$T/out"; ok $? "hive: bad token refused early"
printf 'GITHUB_TOKEN_HIVE=<consumed>\n' > "$T/c2"; run hive.sh --config "$T/c2" < /dev/null; [ $? != 0 ] && ! grep -q INSTALLER-RAN "$T/out"; ok $? "hive: consumed token and no terminal -> stops"
run hive.sh --token-file "$T/tok" --config "$T/server.conf" --tag v9.9.9; [ $? != 0 ] && grep -q "no release v9.9.9" "$T/out"; ok $? "hive: unknown --tag refused"
run hive.sh --token-file "$T/tok" --tag 'v1;rm' ; [ $? != 0 ] && grep -q "must look like" "$T/out"; ok $? "hive: malformed --tag refused"
printf 'x' >> "$T/assets/hive-installer-v1.2.0.tar.gz"
run hive.sh --token-file "$T/tok" --config "$T/server.conf"; [ $? != 0 ] && grep -q "checksum mismatch" "$T/out" && ! grep -q INSTALLER-RAN "$T/out"; ok $? "hive: tampered asset refused"
mkpkg hive v1.2.0; rm "$T/assets/SHA256SUMS"
run hive.sh --token-file "$T/tok" --config "$T/server.conf"; [ $? != 0 ] && ! grep -q INSTALLER-RAN "$T/out"; ok $? "hive: release without SHA256SUMS refused"
mkpkg hive v1.2.0; sed -i 's/"prerelease":false/"prerelease":true/' "$T/state.json"
run hive.sh --token-file "$T/tok" --config "$T/server.conf"; [ $? != 0 ] && ! grep -q INSTALLER-RAN "$T/out"; ok $? "hive: prerelease refused"
printf '{"repo":"pBielli/hive"}' > "$T/state.json"
run hive.sh --token-file "$T/tok" --config "$T/server.conf"; [ $? != 0 ] && grep -q "no official release" "$T/out"; ok $? "hive: no release -> clear message"

# beekeeper
mkpkg beekeeper v0.4.0
printf 'GITHUB_TOKEN_HIVE_BEEKEEPER=test-token-ok\n' > "$T/bk.conf"
run beekeeper.sh --config "$T/bk.conf" --uplink eth0 --segment eth1; r=$?
[ $r = 0 ] && grep -qE "INSTALLER-RAN --from .*/beekeeper-0.4.0-linux-(amd64|arm64) --uplink eth0 --segment eth1$" "$T/out"; ok $? "beekeeper: right build, --from + args, --config not passed on"
run beekeeper.sh --token-file "$T/tok" --tag v0.4.0 --uplink eth0; [ $? = 0 ]; ok $? "beekeeper: --tag + --token-file"
printf 'x' >> "$T/assets/beekeeper-0.4.0-linux-amd64.tar.gz"; printf 'x' >> "$T/assets/beekeeper-0.4.0-linux-arm64.tar.gz"
run beekeeper.sh --token-file "$T/tok"; [ $? != 0 ] && grep -q "checksum mismatch" "$T/out"; ok $? "beekeeper: tampered asset refused"


# compose apps (devhub, builderbee, helperbee): asset <repo>-deploy-<tag>.tar.gz with deploy/install.sh
for pair in devhub:hive-devhub builderbee:hive-builderbee helperbee:hive-helperbee; do
  app=${pair%%:*}; repo=${pair#*:}
  rm -rf "$T/assets" "$T/b"; mkdir -p "$T/assets" "$T/b/$repo-deploy/deploy"
  printf '#!/bin/bash\necho "INSTALLER-RAN $*"\n' > "$T/b/$repo-deploy/deploy/install.sh"
  tar -C "$T/b" -czf "$T/assets/$repo-deploy-v1.0.0.tar.gz" "$repo-deploy"
  (cd "$T/assets" && sha256sum ./*.tar.gz | sed 's#  \./#  #' > SHA256SUMS)
  printf '{"repo":"pBielli/%s","release":{"tag_name":"v1.0.0","draft":false,"prerelease":false}}' "$repo" > "$T/state.json"
  run "$app.sh" --token-file "$T/tok" --foo bar; r=$?
  [ $r = 0 ] && grep -qE "INSTALLER-RAN --release v1.0.0 --src .*/$repo-deploy --foo bar$" "$T/out"; ok $? "$app: release + src + args passed to deploy/install.sh"
  printf 'x' >> "$T/assets/$repo-deploy-v1.0.0.tar.gz"
  run "$app.sh" --token-file "$T/tok"; [ $? != 0 ] && grep -q "checksum mismatch" "$T/out" && ! grep -q INSTALLER-RAN "$T/out"; ok $? "$app: tampered asset refused"
done

# builderBee tag builds publish the deploy asset without the tag in its name (static artifact list of build.json)
rm -rf "$T/assets" "$T/b"; mkdir -p "$T/assets" "$T/b/hive-builderbee/deploy"
printf '#!/bin/bash\necho "INSTALLER-RAN $*"\n' > "$T/b/hive-builderbee/deploy/install.sh"
tar -C "$T/b" -czf "$T/assets/hive-builderbee-deploy.tar.gz" hive-builderbee
(cd "$T/assets" && sha256sum ./*.tar.gz | sed 's#  \./#  #' > SHA256SUMS)
printf '{"repo":"pBielli/hive-builderbee","release":{"tag_name":"v1.0.0","draft":false,"prerelease":false}}' > "$T/state.json"
run builderbee.sh --token-file "$T/tok"; r=$?
[ $r = 0 ] && grep -qE "INSTALLER-RAN --release v1.0.0 --src .*/hive-builderbee$" "$T/out"; ok $? "builderbee: deploy asset without the tag in its name"

echo "bootstrap tests: $pass passed, $fail failed"; [ "$fail" = 0 ]
