#!/usr/bin/env python3
"""Check line coverage of changed GDScript lines from coverage.lcov.

Usage (from the repo root, after a GUT run with GUTCheck enabled):
    python3 godot/tools/check_changed_coverage.py [--base COMMIT] [--threshold 80]

The base is --base if given, else COVERAGE_BASE, else HEAD~1. Every changed
file with added lines must have an LCOV record, and each changed file plus
the total must meet the threshold.
"""

import argparse
import collections
import fnmatch
import json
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


def gutcheck_excluded_patterns(root):
    config_path = os.path.join(root, "godot", ".gutcheck.json")
    if not os.path.exists(config_path):
        return []
    with open(config_path, encoding="utf-8") as handle:
        config = json.load(handle)
    patterns = []
    for pattern in config.get("exclude_patterns", []):
        pattern = str(pattern)
        if pattern.startswith("res://"):
            pattern = "godot/" + pattern[len("res://"):]
        patterns.append(pattern)
    return patterns


def is_excluded(relative, patterns):
    return any(fnmatch.fnmatch(relative, pattern) for pattern in patterns)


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
            if not current.endswith(".gd"):
                current = None
        elif line.startswith("@@") and current:
            match = re.search(r"\+(\d+)(?:,(\d+))?", line)
            if match:
                start = int(match.group(1))
                count = int(match.group(2) or 1)
                for number in range(start, start + count):
                    added[current].add(number)
    # Untracked .gd files are not in git diff; treat every line as changed so
    # a new script without coverage cannot pass silently.
    untracked = subprocess.check_output(
        ["git", "ls-files", "--others", "--exclude-standard", "--", paths],
        cwd=root,
        text=True,
    )
    for relative in untracked.splitlines():
        if not relative.endswith(".gd"):
            continue
        full_path = os.path.join(root, relative)
        if not os.path.exists(full_path):
            continue
        with open(full_path, encoding="utf-8", errors="ignore") as handle:
            line_count = sum(1 for _ in handle)
        added[relative].update(range(1, line_count + 1))
    return added


def resolve_base(root, explicit=None):
    if explicit:
        return explicit
    env_base = os.environ.get("COVERAGE_BASE", "").strip()
    if env_base:
        return env_base
    result = subprocess.run(
        ["git", "rev-parse", "--verify", "--quiet", "HEAD~1"],
        cwd=root, capture_output=True, text=True,
    )
    if result.returncode == 0 and result.stdout.strip():
        return "HEAD~1"
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", default=None, help="Git commit to diff against (default: COVERAGE_BASE, else HEAD~1)")
    parser.add_argument("--threshold", type=float, default=80.0, help="Minimum coverage percent")
    parser.add_argument("--lcov", default="godot/coverage.lcov", help="Path to the LCOV report")
    parser.add_argument("--paths", default="godot/scripts", help="Git paths to measure")
    args = parser.parse_args()

    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    lcov_path = args.lcov if os.path.isabs(args.lcov) else os.path.join(root, args.lcov)
    if not os.path.exists(lcov_path):
        print(f"Coverage report not found: {lcov_path}", file=sys.stderr)
        return 1
    base = resolve_base(root, args.base)
    if not base:
        print("No coverage base commit found (pass --base or set COVERAGE_BASE).", file=sys.stderr)
        return 1
    try:
        added = changed_lines(root, base, args.paths)
    except subprocess.CalledProcessError as error:
        print(f"git diff failed for base {base}: {error}", file=sys.stderr)
        return 1
    excluded = gutcheck_excluded_patterns(root)
    added = {path: lines for path, lines in added.items() if not is_excluded(path, excluded)}

    coverage = parse_lcov(lcov_path)
    total = 0
    hit = 0
    failures = []
    for path in sorted(added):
        lines = added[path]
        if not lines:
            continue
        if path not in coverage:
            failures.append(f"{path}: changed file has no coverage record (not instrumented?)")
            print(failures[-1])
            continue
        file_coverage = coverage[path]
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
            if percent < args.threshold:
                failures.append(f"{path}: {percent:.1f}% is below target {args.threshold:.1f}%")

    if total == 0 and not failures:
        print("No changed executable lines found.")
        return 0
    if total > 0:
        percent = 100.0 * hit / total
        print(f"Changed-line coverage: {hit}/{total} = {percent:.1f}% (target {args.threshold:.1f}%)")
        if percent < args.threshold:
            failures.append(f"total changed-line coverage {percent:.1f}% is below target {args.threshold:.1f}%")
    for failure in failures:
        print(f"FAIL: {failure}", file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
