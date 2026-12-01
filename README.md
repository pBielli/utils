# utils

Shared assets and tools of pBielli: logo, animations, author tag for apps and installers, and `pbuild`.

Raw URL of any file:

```
https://raw.githubusercontent.com/pBielli/utils/main/<path>
```

## Layout

```
imgs/
  logos/   pBielli logo (SVG + PNG, light and dark)
  anim/    animated GIFs (pBielli and Hive)
author/    author identity for apps and installers (JSON, MSBuild, Inno Setup, Tauri)
pbuild/    one-command Windows builds from a build.json
tools/
  anim/    the script that draws the GIFs
```

## Logo

| light | dark |
|:---:|:---:|
| <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/logos/pBielli.svg"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/logos/pBielli_dark.svg"/> |
| `imgs/logos/pBielli.svg` · `pBielli.png` | `imgs/logos/pBielli_dark.svg` · `pBielli_dark.png` |

Ring, mirrored **P**, vertical **BIELLI**. The SVGs are outlined shapes (no font needed) and the PNGs are 1024×1024
renders of them. Use the light one on light backgrounds, the dark one on dark backgrounds.

## Animations

Transparent looping GIFs, 400×400 at 25 fps (except the original, 600×600).

**pBielli**

| water | slosh | drops | loading (original) |
|:---:|:---:|:---:|:---:|
| <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/pBielli_water.gif"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/pBielli_slosh.gif"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/pBielli_drops.gif"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/pBielli_loading.gif"/> |
| `pBielli_water.gif` — fills with waves and bubbles, then drains | `pBielli_slosh.gif` — half full, rocking (endless loader) | `pBielli_drops.gif` — drops fall in and fill it, then it drains | `pBielli_loading.gif` |

**Hive**

| honey pour | Hive mark | comb |
|:---:|:---:|:---:|
| <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/pBielli_honey.gif"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/hive_honey.gif"/> | <img height="120" src="https://raw.githubusercontent.com/pBielli/utils/main/imgs/anim/hive_comb.gif"/> |
| `pBielli_honey.gif` — a stream of honey fills the logo ("by pBielli" in Hive apps) | `hive_honey.gif` — honey drips into the Hive mark | `hive_comb.gif` — seven comb cells fill one by one, then empty |

All of them except the original are drawn frame by frame by `tools/anim/make.py` (Python 3 + numpy + Pillow,
`rsvg-convert` for the logo): `python tools/anim/make.py` redraws all, `python tools/anim/make.py honey` only one
(`water`, `slosh`, `drops`, `honey`, `hive_mark`, `hive_comb`). Colours, speed and size are at the top of the script.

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
