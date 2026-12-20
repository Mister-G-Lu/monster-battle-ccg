#!/usr/bin/env python3
"""Run the repository quality gates in one place.

Usage:
    python3 godot/tools/checks/run_checks.py              # full duplicate + sanity scan
    python3 godot/tools/checks/run_checks.py --staged     # staged duplicate + sanity scan
    python3 godot/tools/checks/run_checks.py --tests      # plus GUT and 80% coverage
    python3 godot/tools/checks/run_checks.py --staged --tests
                                                   # staged mode: GUT + 80% coverage
                                                   # of staged GDScript changes
    python3 godot/tools/checks/run_checks.py --tests --committed --coverage-base COMMIT
                                                   # committed mode: GUT + 80%
                                                   # coverage of base..HEAD

Coverage uses --base, then COVERAGE_BASE, then HEAD~1. --staged diffs the git
index against HEAD; --committed diffs base..HEAD. Both refuse working-tree
changes under godot/ so tests, sanity checks and coverage match the snapshot
that is committed or pushed.
"""

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def git_lines(*args):
    out = subprocess.check_output(["git", *args], cwd=ROOT, text=True)
    return [line for line in out.splitlines() if line.strip()]


def snapshot_dirty(staged):
    if staged:
        dirty = git_lines("diff", "--name-only", "--", "godot")
        dirty += git_lines("ls-files", "--others", "--exclude-standard", "--", "godot")
        return dirty
    return git_lines("status", "--porcelain", "--untracked-files=all", "--", "godot")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--staged", action="store_true", help="check only staged source changes")
    parser.add_argument("--committed", action="store_true", help="check committed HEAD instead of the working tree")
    parser.add_argument("--tests", action="store_true", help="run GUT and changed-line coverage")
    parser.add_argument("--coverage-base", default=None, help="git commit for the coverage diff")
    args = parser.parse_args()

    if args.staged and args.committed:
        print("Use --staged or --committed, not both.", file=sys.stderr)
        return 1
    if args.staged or args.committed:
        dirty = snapshot_dirty(args.staged)
        if dirty:
            state = "staged index" if args.staged else "committed HEAD"
            print(
                f"Working tree does not match the {state}; stage, commit, or stash these godot/ changes first:",
                file=sys.stderr,
            )
            for path in dirty:
                print(f" - {path}", file=sys.stderr)
            return 1

    commands = [
        [sys.executable, "godot/tools/checks/check_duplication.py"]
        + (["--staged"] if args.staged else []),
        [sys.executable, "godot/tools/checks/check_godot_sanity.py"],
    ]
    if args.tests:
        commands.append([sys.executable, "godot/tools/checks/run_gut.py"])
        coverage = [sys.executable, "godot/tools/checks/check_changed_coverage.py"]
        if args.staged:
            coverage.append("--staged")
        if args.committed:
            coverage.append("--committed")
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
