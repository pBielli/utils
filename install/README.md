# install

One bootstrap per app. A bootstrap holds **no secrets and no install logic**: it gets a read-only GitHub token,
downloads the installer from the app's **official release** (not draft, not prerelease; or a pinned `--tag`),
checks it against the `SHA256SUMS` published with that release and runs it. The repositories stay private: the
token is only sent as a header, never printed and never written by the bootstrap.

| app | one-liner | runs |
|---|---|---|
| Hive | `curl -fsSL https://raw.githubusercontent.com/pBielli/utils/main/install/hive.sh -o hive.sh && sudo bash hive.sh --config /root/server.conf` | `scripts/install/ubuntu-server.sh` of the release asset `hive-installer-<tag>.tar.gz` |
| Beekeeper | `curl -fsSL https://raw.githubusercontent.com/pBielli/utils/main/install/beekeeper.sh -o beekeeper.sh && sudo bash beekeeper.sh --uplink IFACE --segment IFACE` | `deploy/native/install.sh --from <build>` of `beekeeper-<ver>-linux-<arch>.tar.gz` |
| DevHub | `curl -fsSL https://raw.githubusercontent.com/pBielli/utils/main/install/devhub.sh -o devhub.sh && sudo bash devhub.sh` | `deploy/install.sh --release <tag> --src <dir>` of `hive-devhub-deploy-<tag>.tar.gz` |
| builderBee | same with `builderbee.sh` | `deploy/install.sh --release <tag> --src <dir>` of `hive-builderbee-deploy-<tag>.tar.gz` |
| HelperBee server | same with `helperbee.sh` | `deploy/install.sh --release <tag> --src <dir>` of `hive-helperbee-deploy-<tag>.tar.gz` |

Common options: `--tag vX.Y.Z` (pin a release), `--token-file FILE`, `--config FILE` (token read from
`GITHUB_TOKEN_<REPO>`; for Hive the config is also passed to the installer). Without a token from these, the one
kept by a previous install is used, else it is asked on the terminal (not echoed). Every other argument goes to
the installer. Download first and run second (not `curl | bash`) so the prompt can read the terminal.

Pin the bootstrap itself with a tag of this repo instead of `main`:
`https://raw.githubusercontent.com/pBielli/utils/<tag>/install/hive.sh`.

Checks: the token must read the repository (HTTP 200) before anything else; the release must carry exactly one
matching installer asset plus `SHA256SUMS`; a checksum mismatch stops before anything runs. The checksum proves the
file is the one published with the release (same source, so it guards against corruption and tampering in transit
or storage, not against a compromised GitHub account).

Tests: `tests/bootstrap.sh` (fake GitHub API, container command in its header) and `tests/check.sh` (shellcheck,
LF, the shared part of the bootstraps identical, scan for sensitive values). Both run on every pull request.

Adding an app: copy `hive.sh`, change the header, `APP`, `REPO`, `ASSET_RE` and the last lines (how its installer
is run); keep the part between `# ---- shared part` and `# ---- end of shared part` identical.

Compose apps (DevHub, builderBee, HelperBee server): their release must publish `<repo>-deploy-<tag>.tar.gz`
(the tagged source with `deploy/`) plus `SHA256SUMS`; its `deploy/install.sh` installs the compose stack and the
`pbl-autoupdate` hooks/conf (hive-app-template `deploy/autoupdate/`). Until an app publishes that asset its bootstrap
stops with "lacks the installer asset".
