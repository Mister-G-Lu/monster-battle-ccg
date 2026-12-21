# Release Packaging

Current version: **v0.3.0**, stored in the root `VERSION` file. The last packaged
release was **v0.2.0**. `godot/tools/release/package_release.py` syncs the version into
`godot/project.godot` and the Windows export preset before it exports and packages.

## Current pipeline

- Presets in `godot/export_presets.cfg`: **Windows Desktop** (x86_64) and
  **Linux** (x86_64). Exports exclude `tests/`, `addons/`, `docs/` and GUT
  config.
- Version metadata: `VERSION` holds `0.3.0`; `project.godot` has
  `config/version="0.3.0"`; the Windows preset has file version `0.3.0.0`,
  product version `0.3.0`, company/product/description and copyright
  metadata, plus `res://icon.ico` for both executable and console wrapper icons.
  `application/modify_resources` stays `false` because the packaging script
  stamps the exported executable directly.
- Windows icon: `godot/icon.ico` has 16, 32, 48, 64, 128 and 256 px frames,
  rendered from `godot/icon.svg` (which remains the Godot project icon).
- Packager: `godot/tools/release/package_release.py` exports both targets, runs
  `rcedit` on `dist/windows/MonsterBattleCCG.exe`, and writes into
  `dist/release/` (ignored by Git):
  - `MonsterBattleCCG-v<version>-windows-x86_64.zip`
  - `MonsterBattleCCG-v<version>-linux-x86_64.tar.gz`
  - `SHA256SUMS`
  Before writing, it removes old `MonsterBattleCCG-v*` archives and
  `SHA256SUMS` from `dist/release/`, so a partial target run (for example
  `--targets linux`) never leaves an unlisted archive beside the checksums.
  Each archive has a single top-level folder containing the executable,
  `MonsterBattleCCG.pck`, `LICENSE` and a short `README.txt` with run
  instructions, controls, save/run-log locations and licence.
- `rcedit` is needed for Windows metadata. Put `rcedit-x64.exe` at the ignored
  path `godot/tools/editor_data/rcedit.exe`, set `RCEDIT_PATH`, or have
  `rcedit` on `PATH`. Download:
  <https://github.com/electron/rcedit/releases>. The packager stops with an
  error if Windows metadata is requested without it.
- CI release workflow: `.github/workflows/release.yml` runs on tags matching
  `v*` and on manual dispatch. On `windows-latest` it downloads Godot 4.7.2
  and export templates, downloads `rcedit`, runs the static checks, GUT tests
  and changed-line coverage, runs `package_release.py`, smoke-starts the
  exported Windows exe with
  `--headless --quit`, uploads the archives and checksums as workflow
  artifacts, and attaches them to the GitHub release for a tag.

## Commands

From the repository root (needs Godot 4.7.x export templates installed and
`rcedit` for Windows):

```sh
python3 godot/tools/release/package_release.py                 # export both + package
python3 godot/tools/release/package_release.py --targets linux # only Linux archive
python3 godot/tools/release/package_release.py --skip-export   # package existing dist/
make release                                           # same as full packager
```

Raw builds alone still come from `godot/tools/release/export_builds.sh` into
`dist/windows/` and `dist/linux/` (or `make export`). Set `GODOT_BIN` if Godot
is not found automatically.

## Release steps

1. Edit `VERSION` (for example `0.3.1`), update `CHANGELOG.md` and update release notes.
2. Run `python3 godot/tools/release/package_release.py` (or `make release`). This
   updates the version fields in `godot/project.godot` and
   `godot/export_presets.cfg`.
3. Run `python3 godot/tools/checks/run_checks.py --tests`.
4. Commit the version change, then tag `v<version>` and push the tag. The
   release workflow builds and attaches the archives and `SHA256SUMS`; a
   manual workflow run uploads artifacts without creating a release.
5. Verify the downloaded archives: extract them, run the Windows exe and the
   Linux binary, and compare hashes with
   `sha256sum -c SHA256SUMS` (or `Get-FileHash` on Windows).

## Verified locally (2026-12-20, v0.2.0 — last packaged release)

- `python3 godot/tools/release/package_release.py` exited 0 with the local Godot
  4.7.1 templates and local `rcedit`.
- `dist/release/MonsterBattleCCG-v0.2.0-windows-x86_64.zip` (49,865,412 bytes)
  and `dist/release/MonsterBattleCCG-v0.2.0-linux-x86_64.tar.gz` (40,134,895
  bytes) were written; `sha256sum -c SHA256SUMS` passed for both.
- Zip and tarball entries were inspected: executable, `.pck`, `LICENSE`,
  `README.txt`; the Linux executable mode is `0755`.
- A partial `--targets linux --skip-export` rebuild removed the stale Windows
  archive and left only the Linux archive listed in `SHA256SUMS`; the full
  rebuild then restored both archives.
- PowerShell/rcedit read back `ProductName` and `CompanyName`
  `Monster Battle CCG`, `FileVersion 0.2.0.0`, `ProductVersion 0.2.0`, and
  the copyright string from the exported Windows exe.
- The exported Windows exe started with `--headless --quit` and exit code 0.
- The Linux binary was not launched, and neither build was play-tested in a
  window. The new GitHub release workflow has not run on GitHub yet.
- The v0.3.0 tree has synced version metadata in `VERSION`, `godot/project.godot`
  and `godot/export_presets.cfg`, but its archives are not built or verified yet.

## Still open before a public release

1. **Code signing.** Builds are unsigned. Decide whether to buy a Windows
   code-signing certificate and configure signing in the preset or release
   workflow. Keep signing keys and passwords out of Git; use CI secrets.
2. **Manual clean-machine smoke test.** On a clean Windows machine/sandbox and
   a Linux desktop, check startup, title screen, one training battle, one
   campaign battle, camps, settings, save reload, run-log rewrite on new
   campaign, and exit. Record results in the release notes.
3. **Linux launch check.** Run the extracted `.tar.gz` on a real Linux desktop
   (the local build host is Windows).
4. **macOS decision.** macOS is not a target today; it would need its own
   preset, universal or arm64/x86_64 builds, and notarization.
