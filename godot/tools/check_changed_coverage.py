#!/usr/bin/env python3
"""Check line coverage of changed GDScript lines from coverage.lcov.

Usage (from the repo root, after a GUT run with GUTCheck enabled):
    python3 godot/tools/check_changed_coverage.py [--base COMMIT] [--threshold 80]

The default base is the commit before the keyword-symbol feature. Pass
--base to measure a different change set.
"""

import argparse
import collections
import os
import re
import subprocess
import sys


def parse_lcov(path):
    coverage = {}
    current = None
    with open(path, encoding="utf-8", errors="ignore") as handle:
        for raw in handle:
            line = raw.strip()
            if line.startswith("SF:"):
                current = line[3:].replace("\\", "/")
                marker = current.find("godot/")
                if marker >= 0:
                    current = current[marker:]
                coverage[current] = {}
            elif line.startswith("DA:") and current:
                parts = line[3:].split(",")
                if len(parts) >= 2:
                    coverage[current][int(parts[0])] = int(parts[1])
    return coverage


def changed_lines(root, base, paths):
    diff = subprocess.check_output(
        ["git", "diff", "-U0", base, "--", paths],
        cwd=root,
        text=True,
    )
    added = collections.defaultdict(set)
    current = None
    for line in diff.splitlines():
        if line.startswith("+++ b/"):
            current = line[6:]
        elif line.startswith("@@") and current:
            match = re.search(r"\+(\d+)(?:,(\d+))?", line)
            if match:
                start = int(match.group(1))
                count = int(match.group(2) or 1)
                for number in range(start, start + count):
                    added[current].add(number)
    return added


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", default="aafcaaf", help="Git commit to diff against")
    parser.add_argument("--threshold", type=float, default=80.0, help="Minimum changed-line coverage percent")
    parser.add_argument("--lcov", default="godot/coverage.lcov", help="Path to the LCOV report")
    parser.add_argument("--paths", default="godot/scripts", help="Git paths to measure")
    args = parser.parse_args()

    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    lcov_path = args.lcov if os.path.isabs(args.lcov) else os.path.join(root, args.lcov)
    if not os.path.exists(lcov_path):
        print(f"Coverage report not found: {lcov_path}", file=sys.stderr)
        return 1
    try:
        added = changed_lines(root, args.base, args.paths)
    except subprocess.CalledProcessError as error:
        print(f"git diff failed for base {args.base}: {error}", file=sys.stderr)
        return 1

    coverage = parse_lcov(lcov_path)
    total = 0
    hit = 0
    for path in sorted(added):
        lines = added[path]
        file_coverage = coverage.get(path, {})
        executable = [line for line in sorted(lines) if line in file_coverage]
        covered = [line for line in executable if file_coverage[line] > 0]
        total += len(executable)
        hit += len(covered)
        if executable:
            percent = 100.0 * len(covered) / len(executable)
            print(f"{path}: {len(covered)}/{len(executable)} changed lines ({percent:.1f}%)")
            missed = [line for line in executable if file_coverage[line] == 0]
            if missed:
                print(f"  missed: {missed}")

    if total == 0:
        print("No changed executable lines found.")
        return 0
    percent = 100.0 * hit / total
    print(f"Changed-line coverage: {hit}/{total} = {percent:.1f}% (target {args.threshold:.1f}%)")
    return 0 if percent >= args.threshold else 1


if __name__ == "__main__":
    sys.exit(main())
