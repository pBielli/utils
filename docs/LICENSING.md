# Licensing of the pBielli software (proprietary, all rights reserved)

Status 2026-12-24 (operator request: Inbox 2026-12-24 17:30, points 2+3). Same file in every first-party repository
(`docs/LICENSING.md`); the copy in `hive` is the master (`pBielli/hive` docs/LICENSING.md), this one is copied from it:
paths like `scripts/release/...` and `deploy/reposcan/...` refer to the hive repository.

This is a technical analysis of the licences actually found in the dependency trees, done from the licence texts and
the dependency inventories (SBOMs). It is **not legal advice**; the points under "Questions for a lawyer" are the ones
where the answer depends on how the software is distributed and should be confirmed before a commercial sale.

## 1. Decision

- The operator's own software is **proprietary, all rights reserved**: `LICENSE` = "Copyright (c) 2026 pBielli (Pat
  Bielli). All rights reserved."; every `package.json` has `"license": "UNLICENSED"` (and `"private": true`); every
  Cargo crate has `publish = false`; the hive-gui UI kit the same.
- Exception: **`pBielli/hive-helperbee-rustdesk`** (the RustDesk fork) is AGPL-3.0 and stays AGPL-3.0 and public: it is a
  derivative of RustDesk and cannot be made proprietary. The same applies to the branding files compiled INTO that
  client (`hive-helperbee/branding/rustdesk/`, see 4.3).
- Third-party components keep their own licences. Every release ships a generated `THIRD-PARTY-NOTICES.md` (section 5).
- Earlier MIT licence of `hive-beekeeper` and `hive-helperbee`: both repositories are private and every commit is by the
  operator, so no one outside received the code under MIT; the change to "all rights reserved" applies from now on (a
  copy someone received under MIT earlier would keep its MIT grant).

## 2. Where the data comes from

Hive repo scan of 2026-12-24 16:52 UTC (`/srv/hive/hostd/state/reposcan.json`, syft SBOM with the npm and Go registry
lookups, every `main` and `dev` branch of `pBielli/*`) plus a crates.io lookup of the 317 Rust crates the scan could not
resolve (syft reads `Cargo.lock`, which has no licence field). Raw tables: `_SCRATCH/patbee-hive/2026-12/licensing/`.

| Licence found (main branches, RustDesk fork excluded) | Packages | Where |
|---|---|---|
| MIT, BSD-2/3-Clause, ISC, Apache-2.0, 0BSD, Zlib, Unlicense, CC0, BlueOak, BSL-1.0, Python-2.0 | almost all | everywhere |
| OFL-1.1 | 3 font packages (`@fontsource/ibm-plex-mono`, `ibm-plex-sans`, `sora`) | every app with the hive-gui UI |
| LGPL-3.0-or-later (sharp's prebuilt libvips) | 14 (`@img/sharp-libvips-*`, `@img/sharp-win32-*`, `@img/sharp-wasm32`) | hive (`apps/api`, image thumbnails) |
| CC-BY-4.0 | `caniuse-lite` (browser support data, build time) | hive, app-template, brood, builderbee, devhub, macrobee |
| PSF-2.0 | `argparse` 3.x (JS port of Python's argparse) | hive (dev tooling) |
| MPL-2.0 | `cssparser` 0.37/0.38, `cssparser-macros`, `dtoa-short` (Rust, via Tauri's HTML parsing) | Rust desktop apps |
| Unicode-3.0 | `icu_*` 2.4.0, `litemap` (Rust, URL/IDNA support) | Rust desktop apps |
| UNKNOWN (registry lookup gap, checked by hand) | `ssh2`, `cpu-features`, `buildcheck`, `thirty-two` = MIT (old `licenses` array or no field; LICENSE file read); 317 Rust crates (section 4.5) | hive, Rust apps |
| GPL / AGPL / SSPL / EUPL / non-commercial | **none** in the first-party repositories | only the RustDesk fork (AGPL-3.0) |
| GitHub Actions references (`actions/*`, `docker/*`, ...) | CI only, never distributed | workflow files |

## 3. Can each licence be used in proprietary software?

| Licence | Proprietary use and distribution | What we must do |
|---|---|---|
| MIT, BSD-2/3, ISC, 0BSD, Zlib, BSL-1.0, BlueOak, Unlicense, CC0 | Yes | Keep the copyright + licence text (THIRD-PARTY-NOTICES). BSD-3: do not use the authors' names to promote. |
| Apache-2.0 | Yes | Licence text + the component's NOTICE file, if it has one, in the notices; mark files we modified (we modify none). |
| Python-2.0 / PSF-2.0 | Yes | Keep the licence text and the PSF copyright notice. |
| MPL-2.0 | Yes, unmodified | File-level copyleft: only changes to MPL files must be published. We use them unmodified: notice + tell where the source is. |
| OFL-1.1 (fonts) | Yes: the fonts may be bundled and embedded in proprietary software | Ship the OFL text with the fonts; never sell the fonts on their own; if a font is modified, it must be renamed (Reserved Font Name rule) and stays OFL. We use them unmodified. |
| CC-BY-4.0 (`caniuse-lite`) | Yes | Attribution (name, licence link) in the notices. It is build-time data; the part that reaches the bundle is a few derived browser lists. |
| Unicode-3.0 / Unicode-DFS-2016 | Yes | Keep the Unicode copyright and permission notice. |
| CDLA-Permissive-2.0 (data, e.g. `webpki-roots` in some Rust versions) | Yes | Keep the licence text. |
| LGPL-2.1/3.0 | Yes, under conditions (4.1) | Only as an unmodified, separately loaded library the user can replace; LGPL text + source offer; no clause forbidding reverse engineering for debugging those changes. |
| GPL-2.0/3.0 | **No** for code linked into the product | Would force the whole combined program under GPL. None found. |
| AGPL-3.0 | **No** | Like GPL, plus network use. Only the RustDesk fork, kept separate and public. |

## 4. Specific findings

### 4.1 sharp + prebuilt libvips (hive, LGPL-3.0-or-later)
`sharp` itself is Apache-2.0. Its platform packages carry a prebuilt `libvips` (8.18.7 in sharp 0.35.5, together with
the libraries it bundles: glib, pango, librsvg, libheif, cairo, ... listed in the package's `versions.json`) as a
**separate shared library** (`libvips-cpp.so.*`, `libvips-42.dll`) that the sharp addon loads at run time. That is the
LGPL "use the library as a shared library" case (LGPL-3.0 section 4(d)(1)): allowed in proprietary software if
1. the library is not modified (we install it from npm as published; never patch it);
2. the user can replace it with a modified version (it is a separate file in `node_modules/@img/sharp-libvips-*/lib`;
   Hive runs in Docker images the operator controls, the file stays replaceable, no signature check on it);
3. the product ships the LGPL-3.0 and GPL-3.0 texts and a notice that the library is used and is LGPL;
4. the source code of that exact library version is available: the release notices point to
   `https://github.com/lovell/sharp-libvips` at the tag of the installed version (`v1.3.4`) and the release gate keeps
   a copy of that source tarball next to the release assets when a release is published (written offer in the notices);
5. no licence term of ours forbids reverse engineering "for debugging such modifications" of the library: the Hive
   LICENSE does not contain an anti reverse-engineering clause; do not add one (or add the LGPL carve-out).
Accepted per package in `hive/.licence-exceptions` (approved by the operator's Inbox item); each new sharp version must
be re-checked (the exception is pinned to the version).

### 4.2 Fonts (OFL-1.1)
IBM Plex Mono, IBM Plex Sans (IBM) and Sora are bundled by the hive-gui UI kit and the apps' web UIs. Allowed as is.
Keep `OFL.txt`/`LICENSE` of each font package in the notices; do not offer the font files as a separate product.

### 4.3 HelperBee and RustDesk (AGPL-3.0)
- `hive-helperbee-rustdesk` (fork) stays AGPL-3.0 and public, with its full source for every build distributed.
- The HelperBee **agent** installs and starts the branded RustDesk client as a separate program (own installer, own
  process, talks to it through command-line arguments and config files). That is "aggregation" (AGPL section 5,
  last paragraph): the agent can stay proprietary.
- `hive-helperbee/branding/rustdesk/` (`helperbee_panel.dart`, `apply-branding.py`, icons) is compiled INTO the AGPL
  client: in the distributed client these files are covered by the AGPL. Mark that folder AGPL-3.0 (a `LICENSE` file in
  it; it is already published as part of the fork build) and keep it out of the proprietary claim. The operator still
  owns the copyright of his files and may also use them elsewhere.
- Never copy RustDesk code into the agent or the server.

### 4.4 hive-gui (the shared UI kit)
First-party UI kit: proprietary like the rest (`"license": "UNLICENSED"`). It is vendored as a tarball into the apps;
the scan now treats the hive-gui package scope, `@hive/*` and `github.com/pBielli/*` as first-party.

### 4.5 Rust desktop apps (hive-gui desktop/workerbee-ui, macroBee, LabelForge, CardReader, OrtoBanco, UnioneSuite)
Of the 317 crates looked up on crates.io, 2 are first-party (`cardreader-app`, `cardreader-core`); the other 315 are permissive (MIT and/or Apache-2.0 dual licences, BSD, Zlib, Unlicense, CC0,
0BSD, Unicode) or MPL-2.0 used unmodified (`cssparser`, `cssparser-macros`, `dtoa-short`). No GPL/AGPL/LGPL crate.
The repo scan still reports them as UNKNOWN because syft does not look up crate licences: until the scan resolves them
(`cargo metadata` in the builder, open item), the release gate of a Rust app uses the crates.io table of that release
(`_SCRATCH/.../licensing/crates-licences.tsv` regenerated for the release lockfile). Old crates.io syntax `MIT/Apache-2.0`
means OR. Ship the Tauri/WebView2 notices with the Windows installers.

### 4.6 Not in this pass
`claude-autorunner` (operator's own lane), the parked repos (`hive-brood`, `hive-comb`, `hive-macrobee`, `hive-beear`)
and the office apps developed in their own sessions (`pbielli-cronovia`, `-labelforge`, `-ortobanco`, `-cardreader`,
`-unionesuite`, `borgo`): same analysis applies (their findings are in the table above: fonts, caniuse-lite,
hive-gui, Rust crates); their LICENSE / manifest changes are left to their owner sessions.

## 5. Notices in every release
`scripts/release/third-party-notices.sh <sbom.syft.json> <repo dir with installed deps>` writes
`THIRD-PARTY-NOTICES.md`: one row per component (name, version, licence) and the component's own LICENSE / NOTICE /
COPYING files copied verbatim (they carry the copyright lines MIT/BSD/ISC/Apache require); LGPL components get the
replace-the-library + source offer text. It exits 3 when a component's licence file is not found, so an incomplete file
is never shipped silently. The release steps: release security gate (licence + CVE, `runner/INSTALL.md`) -> generate
the notices from the SAME SBOM -> attach `THIRD-PARTY-NOTICES.md` to the release and put it into the image/installer.

## 6. Release gate allow-list (`deploy/reposcan/licence-policy.jq`)
Allowed: MIT, MIT-0, BSD-2-Clause, BSD-3-Clause, 0BSD, ISC, Apache-2.0, MPL-2.0, Zlib, Unlicense, CC0-1.0,
BlueOak-1.0.0, Python-2.0, BSL-1.0 (unchanged) + OFL-1.1, CC-BY-4.0, PSF-2.0, Unicode-3.0, Unicode-DFS-2016,
CDLA-Permissive-2.0 (new, reasons in section 3). Not allowed (refuse the release): GPL, AGPL, SSPL, EUPL, CC-BY-NC/ND,
any unknown licence. LGPL only per package in `.licence-exceptions` after the 4.1 check. Skipped: first-party packages
and GitHub Actions references (CI only). Test: `deploy/reposcan/test/licence-policy.test.sh`.

## 7. Questions for a lawyer (before selling the software to third parties)
1. LGPL libvips inside a Docker image or installer delivered to a customer: is the "replaceable shared library" +
   source pointer/offer enough in Italian/EU practice, or must the libvips source be shipped with every copy? (We plan
   to attach the source tarball to each release, which covers both readings.)
2. HelperBee: confirm that installing the AGPL client as a separate program from the proprietary agent is aggregation,
   also when the agent ships the client's installer inside its own installer.
3. Wording of the proprietary LICENSE / end-user terms (warranty disclaimer and liability limits under Italian consumer
   law; the LGPL reverse-engineering carve-out of 4.1 point 5).
4. Relicensing from MIT: only relevant if someone outside already received a copy of hive-beekeeper or hive-helperbee
   (as far as we know, nobody did).
