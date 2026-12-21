#!/usr/bin/env python3
"""Run the headless GUT suite with the local or PATH Godot binary.

Usage:
    python3 godot/tools/checks/run_gut.py
    python3 godot/tools/checks/run_gut.py --test tests/unit/test_content.gd
    python3 godot/tools/checks/run_gut.py --test tests/unit/test_content.gd --name test_war_rally_pass

--test accepts a res:// path, a godot/... path, a path relative to godot/, or
an absolute path under godot/, and can be repeated. --name keeps only tests
whose name contains the given text; a filter that runs zero tests fails.
Focused runs (--test or --name) skip the GUTCheck coverage hooks so they do
not enforce the full-suite 80% coverage gate.

Set GODOT_BIN to override the binary. Returns non-zero when GUT fails,
finds no binary, reports broken/ignored test scripts, or leaks objects/resources
at exit.
"""

import argparse
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from godot_binary import GODOT_DIR, isolated_env, require_godot


def normalize_test(value):
    text = value.strip().replace("\\", "/")
    if text.startswith("res://"):
        text = text[len("res://"):]
    elif text.startswith("godot/"):
        text = text[len("godot/"):]
    path = (GODOT_DIR / text).resolve()
    try:
        rel = path.relative_to(GODOT_DIR.resolve()).as_posix()
    except ValueError:
        return None
    if not path.is_file() or not rel.endswith(".gd"):
        return None
    return "res://" + rel


def main():
    parser = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument(
        "--test",
        action="append",
        default=[],
        metavar="PATH",
        help="run only this GUT test script (res:// path or path under godot/); repeatable",
    )
    parser.add_argument(
        "--name",
        default="",
        metavar="TEXT",
        help="run only tests whose name contains TEXT",
    )
    args = parser.parse_args()

    tests = []
    for raw in args.test:
        normalized = normalize_test(raw)
        if normalized is None:
            print(f"Test script not found under godot/: {raw}", file=sys.stderr)
            return 1
        tests.append(normalized)
    name = args.name.strip()

    binary = require_godot()
    env = isolated_env()
    command = [
        binary, "--headless", "--path", str(GODOT_DIR),
        "-s", "res://addons/gut/gut_cmdln.gd", "-gexit",
    ]
    focused = bool(tests) or bool(name)
    if tests:
        command.append("-gdir=")
        command.extend(f"-gtest={test}" for test in tests)
    if name:
        command.append(f"-gunit_test_name={name}")
    if focused:
        command.extend(["-gpre_run_script=", "-gpost_run_script="])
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
        "GUT ERROR",
        "Nothing was run",
        "ObjectDB instances were leaked",
        "resources still in use",
    )
    problems = [
        line.strip()
        for line in combined.splitlines()
        if any(marker in line for marker in markers)
    ]
    if problems:
        print("GUT reported broken or ignored test scripts or exit leaks:", file=sys.stderr)
        for line in problems[:10]:
            print("  " + line, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
