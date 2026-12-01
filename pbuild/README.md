# pbuild

One command builds any pBielli app on a Windows PC, no CI needed.

```
install.cmd                          (once: adds `pbuild` to your PATH)
pbuild pBielli/switchboard           clone/update + tools + build + copy artifacts
pbuild C:\src\app\build.json         build a local checkout
pbuild pBielli/switchboard -Tools    only check/install the tools
pbuild pBielli/switchboard -NoUpdate build what is on disk
```

Each app keeps a `build.json` in its repo root: tools (checked, installed with winget when missing), steps (run in the
repo folder, fail on non-zero exit), artifacts (copied to `deliver`). See the header of `pbuild.ps1` for the format.
Log of the last run: `%LOCALAPPDATA%\pbuild\logs\<name>.log`. One build per app at a time.

## Linux: `pbuild.sh`

The same `build.json` builds on Linux (the builderBee builder container uses it as `pbuild`):

```
sh pbuild.sh [path/to/build.json]    check tools, run the steps (sh -c), list the artifacts (default ./build.json)
sh pbuild.sh --tools build.json      only check the tools
sh pbuild/tests/run.sh               tests (needs sh and jq)
```

Same sections as `pbuild.ps1` (`== tools`, `== <step>`, `== artifacts`). Tools are checked, never installed (`command`,
`check` + `match`; tools with only Windows checks are skipped). Steps fail the build on a non-zero exit. `deliver` is used
only when it is an absolute POSIX path. No clone/update: it builds the folder the build file is in. Needs `jq`.
Exit codes: 0 built, 1 step failed or artifact missing, 2 usage/build file error, 3 tool missing.
