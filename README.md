# utils

Shared assets and tools of pBielli: logo, loading animation, author tag for apps and installers, and `pbuild`.

Raw URL of any file:

```
https://raw.githubusercontent.com/pBielli/utils/main/<path>
```

## Layout

```
imgs/
  logos/   pBielli logo (SVG + PNG, light and dark)
  anim/    loading animation
author/    author identity for apps and installers (JSON, MSBuild, Inno Setup, Tauri)
pbuild/    one-command Windows builds from a build.json
install/   one-line bootstraps of the server installs (hive, beekeeper): token, official release, checksum
.github/   PR checks (shellcheck, LF, secret scan, bootstrap tests)
```

## Logo

| light | dark |
|:---:|:---:|
| <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/logos/pBielli.svg"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/logos/pBielli_dark.svg"/> |
| `imgs/logos/pBielli.svg` · `pBielli.png` | `imgs/logos/pBielli_dark.svg` · `pBielli_dark.png` |

Ring, mirrored **P**, vertical **BIELLI**. The SVGs are outlined shapes (no font needed) and the PNGs are 1024×1024
renders of them. Use the light one on light backgrounds, the dark one on dark backgrounds.

## Animation

| loading |
|:---:|
| <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/pBielli_loading.gif"/> |
| `imgs/anim/pBielli_loading.gif` (600×600) |

## Author tag

`author/` carries the same author identity into every app:

| file | use |
|---|---|
| `author.json` | name, URL (pbielli.com), GitHub, copyright, byline, logo URLs: read by apps for "by pBielli" links |
| `pbielli-{32,64,128,256}.png` | logo bitmaps (light) |
| `author.props` | MSBuild import for .NET apps: Company, Authors, Copyright in every .exe/.dll |
| `tauri.md` | the `tauri.conf.json` values (publisher, copyright) for Tauri apps |
| `inno/author.iss` + `inno/pbielli-small-{55,110}.bmp` | Inno Setup include: publisher, URLs, contact, copyright and the small corner logo |
| `inno/avatar.ps1` | round GitHub avatar for installer pictures |

Where it shows up on Windows: **Installed apps** (publisher, links, "by pBielli" comment), **Properties → Details** of
every file (copyright line `© 2026 pBielli · pbielli.com · github.com/pBielli`), the installer's own pages and file
properties. Each app keeps its own logo as the main picture; the author logo stays small in the corner.

When the year or links change, update `author.json`, `author.props`, `inno/author.iss` and `tauri.md` together.

## pbuild

`pbuild owner/repo` builds any app from its `build.json` on Windows (tools via winget, steps, artifacts).
See [`pbuild/README.md`](pbuild/README.md).

## install

One-line server installs (`install/<app>.sh`) for the private apps: no secrets here, the bootstrap fetches the
app's official release with the operator's token and checks its `SHA256SUMS`. See [`install/README.md`](install/README.md).

## Rules for this repo

It is **public**: nothing sensitive (tokens, keys, hosts, IPs, users, internal names beyond app names).
`install/tests/check.sh` scans for that on every pull request, with shellcheck and the LF check for `.sh`.
Pin a known version through a tag: `https://raw.githubusercontent.com/pBielli/utils/<tag>/<path>`.
The local checkout is nested (`utils/utils`) like the other product folders; it is left as it is.
