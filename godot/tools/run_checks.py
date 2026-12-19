#!/usr/bin/env python3
"""Run the repository quality gates in one place.

Usage:
    python3 godot/tools/run_checks.py              # full duplicate + sanity scan
    python3 godot/tools/run_checks.py --staged     # staged duplicate + sanity scan
    python3 godot/tools/run_checks.py --tests      # plus GUT and changed-line coverage

Coverage uses --base, then COVERAGE_BASE, then HEAD~1.
"""

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--staged", action="store_true", help="check only staged source changes")
    parser.add_argument("--tests", action="store_true", help="run GUT and changed-line coverage")
    parser.add_argument("--coverage-base", default=None, help="git commit for the coverage diff")
    args = parser.parse_args()

    commands = [
        [sys.executable, "godot/tools/check_duplication.py"]
        + (["--staged"] if args.staged else []),
        [sys.executable, "godot/tools/check_godot_sanity.py"],
    ]
    if args.tests:
        commands.append([sys.executable, "godot/tools/run_gut.py"])
        coverage = [sys.executable, "godot/tools/check_changed_coverage.py"]
        if args.coverage_base:
            coverage += ["--base", args.coverage_base]
        commands.append(coverage)
    for command in commands:
        result = subprocess.run(command, cwd=ROOT)
        if result.returncode != 0:
            return result.returncode
    return 0


if __name__ == "__main__":
    sys.exit(main())
