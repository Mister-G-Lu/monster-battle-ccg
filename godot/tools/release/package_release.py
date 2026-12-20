#!/usr/bin/env python3
"""Build versioned release archives and checksums.

Usage (from the repo root):
    python3 godot/tools/release/package_release.py [--skip-export] [--targets windows,linux]

The version comes from the root VERSION file. The script syncs it into
godot/project.godot and the Windows export preset, exports builds, stamps the
Windows executable metadata with rcedit, then writes versioned archives plus a
SHA256SUMS file into dist/release/.
"""

import argparse
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
GODOT = ROOT / "godot"
DIST = ROOT / "dist"
RELEASE = DIST / "release"
VERSION_FILE = ROOT / "VERSION"
PROJECT_FILE = GODOT / "project.godot"
PRESETS_FILE = GODOT / "export_presets.cfg"
ICON_FILE = GODOT / "icon.ico"
EXPORT_SCRIPT = GODOT / "tools" / "release" / "export_builds.sh"
COPYRIGHT = "Copyright (c) 2026 Monster Battle CCG contributors"

TARGETS = {
    "windows": {
        "binary": DIST / "windows" / "MonsterBattleCCG.exe",
        "pck": DIST / "windows" / "MonsterBattleCCG.pck",
        "archive_binary": "MonsterBattleCCG.exe",
        "platform": "windows-x86_64",
        "format": "zip",
    },
    "linux": {
        "binary": DIST / "linux" / "MonsterBattleCCG.x86_64",
        "pck": DIST / "linux" / "MonsterBattleCCG.pck",
        "archive_binary": "MonsterBattleCCG.x86_64",
        "platform": "linux-x86_64",
        "format": "tar.gz",
    },
}


def read_text(path):
    with open(path, "r", encoding="utf-8", newline="") as handle:
        return handle.read()


def write_text(path, text):
    with open(path, "w", encoding="utf-8", newline="") as handle:
        handle.write(text)


def read_version():
    if not VERSION_FILE.is_file():
        raise SystemExit("VERSION file is missing at the repo root")
    version = read_text(VERSION_FILE).strip()
    if not re.match(r"^\d+\.\d+\.\d+(?:\.\d+)?$", version):
        raise SystemExit(f"VERSION must look like 0.2.0, got {version!r}")
    return version


def sync_version(version):
    """Keep project.godot and the Windows preset metadata in sync with VERSION."""
    changed = []
    project = read_text(PROJECT_FILE)
    updated = re.sub(r'(?m)^config/version="[^"]*"', f'config/version="{version}"', project)
    if updated != project:
        write_text(PROJECT_FILE, updated)
        changed.append("godot/project.godot")
    file_version = version if version.count(".") == 3 else f"{version}.0"
    presets = read_text(PRESETS_FILE)
    updated = re.sub(r'(?m)^application/file_version="[^"]*"', f'application/file_version="{file_version}"', presets)
    updated = re.sub(r'(?m)^application/product_version="[^"]*"', f'application/product_version="{version}"', updated)
    if updated != presets:
        write_text(PRESETS_FILE, updated)
        changed.append("godot/export_presets.cfg")
    for rel_path in changed:
        print(f"Synced version {version} -> {rel_path}")


def run_export(targets):
    shell = shutil.which("sh")
    if shell is None:
        raise SystemExit("sh was not found; run package_release.py from Git Bash or a Unix shell")
    command = [shell, EXPORT_SCRIPT.as_posix(), *targets]
    print("Exporting:", " ".join(targets))
    subprocess.run(command, cwd=str(ROOT), check=True)
    for target in targets:
        info = TARGETS[target]
        for key in ("binary", "pck"):
            if not info[key].is_file():
                raise SystemExit(f"Export did not create {info[key].relative_to(ROOT)}")


def find_rcedit(explicit):
    candidates = []
    if explicit:
        candidates.append(Path(explicit))
    env_path = os.environ.get("RCEDIT_PATH", "").strip()
    if env_path:
        candidates.append(Path(env_path))
    candidates.append(GODOT / "tools" / "editor_data" / "rcedit.exe")
    found = shutil.which("rcedit") or shutil.which("rcedit-x64")
    if found:
        candidates.append(Path(found))
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    return None


def stamp_windows_exe(version, rcedit):
    if not ICON_FILE.is_file():
        raise SystemExit("godot/icon.ico is missing; cannot stamp the Windows icon")
    if rcedit is None:
        raise SystemExit(
            "rcedit was not found for Windows metadata.\n"
            "Set RCEDIT_PATH or put rcedit.exe in godot/tools/editor_data/rcedit.exe.\n"
            "Download: https://github.com/electron/rcedit/releases"
        )
    exe = TARGETS["windows"]["binary"]
    file_version = version if version.count(".") == 3 else f"{version}.0"
    command = [
        str(rcedit), str(exe),
        "--set-icon", str(ICON_FILE),
        "--set-file-version", file_version,
        "--set-product-version", version,
        "--set-version-string", "CompanyName", "Monster Battle CCG",
        "--set-version-string", "FileDescription", "Monster Battle CCG",
        "--set-version-string", "ProductName", "Monster Battle CCG",
        "--set-version-string", "LegalCopyright", COPYRIGHT,
    ]
    print(f"Stamping Windows metadata with {rcedit}")
    subprocess.run(command, cwd=str(ROOT), check=True)


def release_readme(version):
    return f"""MONSTER BATTLE CCG v{version}
{"=" * (22 + len(version))}

The Shadow Road - an offline single-player lane battler.

RUN
- Windows: MonsterBattleCCG.exe
- Linux:   ./MonsterBattleCCG.x86_64  (run chmod +x if needed)
Keep MonsterBattleCCG.pck in the same folder as the executable.

CONTROLS
- Click a hand card, then a glowing slot, or drag the card to a slot.
- Space ends the turn.
- F cycles battle speed.
- N starts a new training battle.
- Esc clears a selection.
- Settings changes battle speed and toggles sound effects.

SAVES AND RUN LOG
Godot stores the campaign save and the active run log in the user data folder:
- Windows: %APPDATA%\\Godot\\app_userdata\\Monster Battle CCG\\
- Linux:   ~/.local/share/godot/app_userdata/Monster Battle CCG/
The save is shadow_road.json.
The run log is run_log.json. A new campaign deletes the old run log and starts
a fresh one, so the log only holds the current run.

LICENSE
MIT License. See LICENSE in this folder.
"""


def stage_release(target, version, stage_dir):
    info = TARGETS[target]
    stage_dir.mkdir(parents=True, exist_ok=True)
    binary_dest = stage_dir / info["archive_binary"]
    shutil.copy2(info["binary"], binary_dest)
    if target != "windows":
        os.chmod(binary_dest, 0o755)
    shutil.copy2(info["pck"], stage_dir / "MonsterBattleCCG.pck")
    shutil.copy2(ROOT / "LICENSE", stage_dir / "LICENSE")
    write_text(stage_dir / "README.txt", release_readme(version))
    return [binary_dest, stage_dir / "MonsterBattleCCG.pck", stage_dir / "LICENSE", stage_dir / "README.txt"]


def build_archive(target, version, stage_dir):
    info = TARGETS[target]
    folder = f"MonsterBattleCCG-v{version}-{info['platform']}"
    archive = RELEASE / f"{folder}.{info['format']}"
    files = stage_release(target, version, stage_dir)
    if info["format"] == "zip":
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as bundle:
            for path in files:
                bundle.write(path, f"{folder}/{path.name}")
    else:
        with tarfile.open(archive, "w:gz") as bundle:
            for path in files:
                arcname = f"{folder}/{path.name}"
                tarinfo = bundle.gettarinfo(str(path), arcname)
                if path.name == info["archive_binary"]:
                    tarinfo.mode = 0o755
                with open(path, "rb") as handle:
                    bundle.addfile(tarinfo, handle)
    return archive


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--targets", default="windows,linux", help="Comma-separated targets: windows,linux (default both)")
    parser.add_argument("--skip-export", action="store_true", help="Package the existing dist/ binaries without exporting")
    parser.add_argument("--rcedit", default="", help="Path to rcedit.exe (default: RCEDIT_PATH, the local ignored copy, or PATH)")
    args = parser.parse_args()

    targets = [item.strip() for item in args.targets.split(",") if item.strip()]
    if not targets or any(target not in TARGETS for target in targets):
        raise SystemExit("--targets must be a comma-separated list of: windows,linux")
    version = read_version()
    sync_version(version)
    if not args.skip_export:
        run_export(targets)
    else:
        for target in targets:
            for key in ("binary", "pck"):
                if not TARGETS[target][key].is_file():
                    raise SystemExit(f"Missing {TARGETS[target][key].relative_to(ROOT)}; run without --skip-export")

    if "windows" in targets:
        stamp_windows_exe(version, find_rcedit(args.rcedit))

    RELEASE.mkdir(parents=True, exist_ok=True)
    for stale in RELEASE.glob("MonsterBattleCCG-v*"):
        if stale.is_file():
            stale.unlink()
    checksums = RELEASE / "SHA256SUMS"
    if checksums.exists():
        checksums.unlink()
    archives = []
    with tempfile.TemporaryDirectory(prefix="monster-battle-release-") as temp_root:
        for target in targets:
            stage_dir = Path(temp_root) / TARGETS[target]["platform"]
            archive = build_archive(target, version, stage_dir)
            archives.append(archive)
            print(f"Built {archive.relative_to(ROOT)} ({archive.stat().st_size:,} bytes)")

    lines = [f"{sha256(archive)}  {archive.name}" for archive in sorted(archives)]
    write_text(checksums, "\n".join(lines) + "\n")
    print(f"Wrote {checksums.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
