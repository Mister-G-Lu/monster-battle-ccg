#!/usr/bin/env python3
"""Run the headless GUT suite with the local or PATH Godot binary.

Set GODOT_BIN to override the binary. Returns non-zero when GUT fails,
finds no binary, or reports broken/ignored test scripts.
"""

import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
GODOT_DIR = ROOT / "godot"


def find_godot():
    env_bin = os.environ.get("GODOT_BIN", "").strip()
    candidates = []
    if env_bin:
        candidates.append(Path(env_bin))
    tools = GODOT_DIR / "tools"
    if tools.is_dir():
        candidates.extend(sorted(tools.glob("Godot*_console.exe")))
        candidates.extend(sorted(tools.glob("Godot*.exe")))
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            candidates.append(Path(found))
    for candidate in candidates:
        if candidate.is_file():
            return str(candidate)
    return None


def main():
    binary = find_godot()
    if binary is None:
        print("No Godot binary found. Set GODOT_BIN or put godot on PATH.", file=sys.stderr)
        return 1
    env = os.environ.copy()
    userdata = GODOT_DIR / ".userdata"
    for key, subdir in (
        ("APPDATA", "roaming"),
        ("LOCALAPPDATA", "local"),
        ("TEMP", "temp"),
        ("TMP", "temp"),
    ):
        target = userdata / subdir
        target.mkdir(parents=True, exist_ok=True)
        env[key] = str(target)
    command = [
        binary, "--headless", "--path", str(GODOT_DIR),
        "-s", "res://addons/gut/gut_cmdln.gd", "-gexit",
    ]
    print("Running GUT:", " ".join(command), flush=True)
    result = subprocess.run(
        command,
        cwd=GODOT_DIR,
        env=env,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if result.stdout:
        sys.stdout.write(result.stdout)
        sys.stdout.flush()
    if result.stderr:
        sys.stderr.write(result.stderr)
        sys.stderr.flush()
    if result.returncode != 0:
        return result.returncode
    combined = (result.stdout or "") + "\n" + (result.stderr or "")
    markers = (
        "SCRIPT ERROR",
        "Parse Error",
        "Failed to load script",
        "Ignoring script ",
    )
    problems = [
        line.strip()
        for line in combined.splitlines()
        if any(marker in line for marker in markers)
    ]
    if problems:
        print("GUT reported broken or ignored test scripts:", file=sys.stderr)
        for line in problems[:10]:
            print("  " + line, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
