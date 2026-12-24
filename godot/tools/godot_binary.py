#!/usr/bin/env python3
"""Shared Godot binary lookup and isolated user-data environment for Python tools."""

import os
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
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


def require_godot():
    binary = find_godot()
    if binary is None:
        print("No Godot binary found. Set GODOT_BIN or put godot on PATH.", file=sys.stderr)
        raise SystemExit(1)
    return binary


def isolated_env():
    env = os.environ.copy()
    # MB_USERDATA gives each parallel run its own user:// folder.
    override = env.get("MB_USERDATA", "").strip()
    userdata = Path(override).resolve() if override else GODOT_DIR / ".userdata"
    for key, subdir in (
        ("APPDATA", "roaming"),
        ("LOCALAPPDATA", "local"),
        ("TEMP", "temp"),
        ("TMP", "temp"),
    ):
        target = userdata / subdir
        target.mkdir(parents=True, exist_ok=True)
        env[key] = str(target)
    return env
