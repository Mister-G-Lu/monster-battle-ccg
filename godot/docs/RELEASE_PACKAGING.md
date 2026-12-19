# Release Packaging — Future Ideas

This note records release-packaging work for later. It is a plan, not a
finished release process. The current export helper is
`godot/tools/export_builds.sh`; presets live in `godot/export_presets.cfg`.

## Current state

- Presets: **Windows Desktop** (x86_64) and **Linux** (x86_64).
- Outputs: `dist/windows/MonsterBattleCCG.exe` and
  `dist/linux/MonsterBattleCCG.x86_64` (`dist/` is ignored by Git).
- The project uses `godot/icon.svg` as its project icon.
- Exports exclude `tests/`, `addons/`, `docs/` and GUT config.
- Windows signing is disabled, the Windows icon fields are empty, and builds
  are unsigned. There is no APK target.
- Export templates for the matching Godot 4.7.x version must be installed
  locally before `export_builds.sh` can run.

## Ideas to review before a public release

1. **Windows metadata and icon.** Set `application/icon` and
   `application/console_wrapper_icon`, enable resource editing, and add
   company name, product name, version and copyright fields. Godot's
   Windows export needs `rcedit` configured for these resource edits.
2. **Code signing.** Decide whether to buy a Windows code-signing certificate
   and configure Authenticode signing in the export preset or a release
   script. Keep signing keys and passwords out of Git; use CI secrets.
3. **Release archives and checksums.** Package each export with a short
   `README`/licence file, a versioned archive name, and SHA-256 checksums.
   Decide whether Linux builds also get a `.tar.gz` and checksums.
4. **Versioning.** Pick one version string for the project, export metadata,
   archive names and Git tags. Update it in one place before export.
5. **CI release workflow.** Add a manual or tag-triggered GitHub Actions
   workflow that installs Godot 4.7.x templates, runs `export_builds.sh`,
   uploads artifacts and attaches checksums to the release.
6. **Smoke test.** Launch each exported binary on a clean machine or Windows
   sandbox and check: startup, title screen, one training battle, one campaign
   battle, settings, save reload and exit. Record the result in the release
   notes.
7. **macOS decision.** Decide later whether macOS is a target. It needs its
   own preset, universal or arm64/x86_64 builds, and notarization; it is out
   of scope today.

## Suggested order

1. Icon and Windows version metadata.
2. Archive naming, licence inclusion and checksums.
3. CI export plus clean-machine smoke test.
4. Signing certificate once distribution needs it.

Keep this file updated when a release choice is made so the steps do not live
only in old chat notes.
