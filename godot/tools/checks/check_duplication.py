#!/usr/bin/env python3
"""Catch copied code before it lands in the repo.

Usage:
    python3 godot/tools/checks/check_duplication.py            # scan the live tree
    python3 godot/tools/checks/check_duplication.py --staged   # check staged changes

Full scan checks tracked and untracked source files for byte-identical files,
top-level functions with the same body, and 4-line code blocks copied between
files. Staged mode checks only new/changed code against the staged index:
copied 4-line blocks, copied function bodies, and new production functions
that reuse an existing name. Staged renames are compared with their old path
so moving a file does not make every function look new.

Intentional duplicates can be marked with a comment on the line above:
    # dup-ok: <reason>
Use `# dup-ok: <reason>` above a Python function or line.
"""

import argparse
import difflib
import hashlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOURCE_EXTENSIONS = {".gd", ".py"}
EXCLUDED_PARTS = {
    ".git", ".freebuff", ".godot", ".userdata", "addons", "build", "dist",
    "data", "editor_data", "__pycache__", "_sc_",
}
EXCLUDED_PREFIXES = ("godot/art/",)
PRODUCTION_PREFIXES = ("godot/scripts/", "godot/tools/")
MIN_FUNC_LINES = 3
MIN_FUNC_CHARS = 90
BLOCK_LINES = 4
BLOCK_CHARS = 100
LIFECYCLE_NAMES = {
    "_init", "_ready", "_process", "_physics_process", "_enter_tree",
    "_exit_tree", "_input", "_unhandled_input", "_unhandled_key_input",
    "_gui_input", "_notification", "_draw", "_get_drag_data",
    "_can_drop_data", "_drop_data", "_make_custom_tooltip", "_to_string",
    "configure", "before_each", "after_each", "before_all", "after_all",
    "main",
}
DUP_OK = re.compile(r"(?:#|//)\s*dup-ok\b", re.IGNORECASE)
STRING_RE = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')
GD_FUNC_RE = re.compile(r"^(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(")
PY_FUNC_RE = re.compile(r"^(?:async\s+)?def\s+([A-Za-z_]\w*)\s*\(")
HUNK_RE = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")
DECL_RE = re.compile(
    r"^(?:extends |class_name |import |from \S+ import |use |require\(|"
    r"const \w+(?:: [^=]+)? :?= (?:preload|load)\(|const \w+(?:: [^=]+)? := [A-Za-z_][\w.]*$)"
)


def git_bytes(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def is_source_path(rel):
    path = Path(rel)
    if path.suffix.lower() not in SOURCE_EXTENSIONS:
        return False
    if set(path.parts) & EXCLUDED_PARTS:
        return False
    normalized = rel.replace("\\", "/")
    if any(normalized.startswith(prefix) for prefix in EXCLUDED_PREFIXES):
        return False
    return True


def worktree_source_files():
    tracked = git_bytes("ls-files", "-z").decode("utf-8", errors="ignore")
    untracked = git_bytes(
        "ls-files", "-z", "--others", "--exclude-standard"
    ).decode("utf-8", errors="ignore")
    files = []
    for rel in (*tracked.split("\0"), *untracked.split("\0")):
        if rel and is_source_path(rel) and (ROOT / rel).is_file():
            files.append(rel)
    return sorted(set(files))


def index_source_files():
    raw = git_bytes("ls-files", "-z", "--cached").decode("utf-8", errors="ignore")
    return sorted({rel for rel in raw.split("\0") if rel and is_source_path(rel)})


def read_worktree(rel):
    try:
        return (ROOT / rel).read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return None


def read_git(rev, rel):
    result = subprocess.run(
        ["git", "show", f"{rev}:{rel}"], cwd=ROOT,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    )
    if result.returncode != 0:
        return None
    return result.stdout.decode("utf-8", errors="ignore")


def normalize_line(raw):
    line = raw.strip()
    if not line or line.startswith(("#", "//")):
        return None
    line = re.sub(r"\s+", " ", line)
    line = STRING_RE.sub(lambda m: m.group(0)[0] + "S" + m.group(0)[0], line)
    return line


def has_dup_ok(raw_lines, index):
    for probe in (index - 1, index):
        if 0 <= probe < len(raw_lines) and DUP_OK.search(raw_lines[probe]):
            return True
    return False


def extract_functions(rel, text):
    lines = text.splitlines()
    suffix = Path(rel).suffix.lower()
    if suffix == ".gd":
        header_re = GD_FUNC_RE
    elif suffix == ".py":
        header_re = PY_FUNC_RE
    else:
        return []
    functions = []
    i = 0
    while i < len(lines):
        match = header_re.match(lines[i])
        if not match:
            i += 1
            continue
        name = match.group(1)
        header_end = i
        depth = 0
        probe = i
        while probe < len(lines):
            code_part = lines[probe].split("#", 1)[0]
            depth += code_part.count("(") - code_part.count(")")
            header_end = probe
            if depth <= 0 and lines[probe].rstrip().endswith(":"):
                break
            probe += 1
        end = header_end + 1
        while end < len(lines):
            nxt = lines[end]
            if nxt.strip() and not nxt[0].isspace() and not nxt.startswith(("#", "//")):
                break
            end += 1
        body = []
        for raw in lines[header_end + 1:end]:
            normalized = normalize_line(raw)
            if normalized:
                body.append(normalized)
        suppressed = has_dup_ok(lines, i)
        for raw in lines[header_end + 1:min(end, header_end + 4)]:
            if DUP_OK.search(raw):
                suppressed = True
        if len(body) >= MIN_FUNC_LINES and sum(len(x) for x in body) >= MIN_FUNC_CHARS:
            functions.append({
                "file": rel,
                "name": name,
                "start": i + 1,
                "end": end,
                "body": tuple(body),
                "suppressed": suppressed,
            })
        i = max(end, i + 1)
    return functions


def code_lines(text):
    result = []
    for number, raw in enumerate(text.splitlines(), 1):
        normalized = normalize_line(raw)
        if normalized:
            result.append((number, normalized, raw))
    return result


def is_boilerplate(block):
    return sum(1 for line in block if DECL_RE.match(line)) >= 3


def block_windows(rel, text, raw_lines=None):
    suffix = Path(rel).suffix.lower()
    if suffix not in SOURCE_EXTENSIONS:
        return []
    lines = raw_lines if raw_lines is not None else text.splitlines()
    entries = code_lines(text)
    windows = []
    for i in range(len(entries) - BLOCK_LINES + 1):
        chunk = entries[i:i + BLOCK_LINES]
        normalized = tuple(item[1] for item in chunk)
        if sum(len(x) for x in normalized) < BLOCK_CHARS or is_boilerplate(normalized):
            continue
        start_line = chunk[0][0]
        if has_dup_ok(lines, start_line - 1):
            continue
        source_lines = tuple(item[0] for item in chunk)
        windows.append((normalized, start_line, source_lines))
    suppressed = [
        (fn["start"], fn["end"]) for fn in extract_functions(rel, text) if fn["suppressed"]
    ]
    if suppressed:
        windows = [
            window for window in windows
            if not any(start <= window[1] <= end for start, end in suppressed)
        ]
    return windows


def is_production(rel):
    return rel.startswith(PRODUCTION_PREFIXES)


def added_lines_by_file(renames):
    # Do not path-limit this diff: git can only detect a rename when it sees
    # both the deleted old path and the added new path in the same diff.
    args = ["git", "diff", "--cached", "-M", "--unified=0", "--no-color", "--diff-filter=ACMR"]
    diff = subprocess.check_output(args, cwd=ROOT).decode("utf-8", errors="ignore")
    added = {}
    current = None
    for line in diff.splitlines():
        if line.startswith("+++ b/"):
            current = line[6:]
            added.setdefault(current, set())
        elif line.startswith("@@") and current:
            match = HUNK_RE.match(line)
            if match:
                start = int(match.group(1))
                count = int(match.group(2) or 1)
                added[current].update(range(start, start + count))
    # Fallback moves (same basename, below git's similarity threshold) appear
    # as delete + add in the diff. Compare old and new text so unchanged lines
    # are not treated as new code.
    for rel, old_rel in renames.items():
        old_text = read_git("HEAD", old_rel)
        new_text = read_git("", rel)
        if old_text is None or new_text is None:
            continue
        numbers = set()
        matcher = difflib.SequenceMatcher(None, old_text.splitlines(), new_text.splitlines())
        for tag, _i1, _i2, j1, j2 in matcher.get_opcodes():
            if tag in ("insert", "replace"):
                numbers.update(range(j1 + 1, j2 + 1))
        added[rel] = numbers
    return added


def staged_rename_map():
    raw = git_bytes(
        "diff", "--cached", "-M", "--name-status", "-z"
    ).decode("utf-8", errors="ignore")
    parts = raw.split("\0")
    renames = {}
    added_paths = []
    deleted_paths = []
    index = 0
    while index < len(parts):
        status = parts[index]
        if not status:
            index += 1
            continue
        if status[0] in ("R", "C"):
            old = parts[index + 1] if index + 1 < len(parts) else ""
            new = parts[index + 2] if index + 2 < len(parts) else ""
            if old and new:
                renames[new] = old
            index += 3
        else:
            path = parts[index + 1] if index + 1 < len(parts) else ""
            if status[0] == "A" and path:
                added_paths.append(path)
            elif status[0] == "D" and path:
                deleted_paths.append(path)
            index += 2
    # A moved file that changed too much for git's rename heuristic still
    # shares its basename with one deleted path. Treat that unique pair as a
    # move so staged mode checks only real edits instead of the whole file.
    used_old = set(renames.values())
    deleted_by_name = {}
    for old in deleted_paths:
        if is_source_path(old) and old not in used_old:
            deleted_by_name.setdefault(Path(old).name, []).append(old)
    for new in added_paths:
        if new in renames or not is_source_path(new):
            continue
        candidates = [
            old for old in deleted_by_name.get(Path(new).name, [])
            if old not in used_old
        ]
        if len(candidates) == 1:
            renames[new] = candidates[0]
            used_old.add(candidates[0])
    return renames


def content_digest(text):
    return hashlib.sha256(text.encode("utf-8", errors="ignore")).hexdigest()


def format_functions(functions):
    return ", ".join(f"{fn['file']}:{fn['start']} ({fn['name']})" for fn in functions[:3])


def scan_all():
    issues = []
    files = worktree_source_files()
    contents = {}
    for rel in files:
        text = read_worktree(rel)
        if text is not None:
            contents[rel] = text

    by_digest = {}
    for rel, text in contents.items():
        if not text.strip():
            continue
        by_digest.setdefault(content_digest(text), []).append(rel)
    for group in by_digest.values():
        if len(group) > 1:
            issues.append("duplicate file content: " + " | ".join(sorted(group)))

    by_body = {}
    for rel, text in contents.items():
        for fn in extract_functions(rel, text):
            by_body.setdefault(fn["body"], []).append(fn)
    for group in by_body.values():
        locations = {(fn["file"], fn["start"]) for fn in group}
        if len(locations) < 2 or any(fn["suppressed"] for fn in group):
            continue
        issues.append("duplicate function body: " + format_functions(group))

    windows = {}
    for rel, text in contents.items():
        for normalized, start_line, _source_lines in block_windows(rel, text):
            windows.setdefault(normalized, []).append((rel, start_line))
    block_pairs = {}
    for group in windows.values():
        by_file = {}
        for rel, line in group:
            by_file.setdefault(rel, []).append(line)
        files = sorted(by_file)
        for i in range(len(files)):
            for j in range(i + 1, len(files)):
                key = (files[i], files[j])
                block_pairs.setdefault(key, set()).update(by_file[files[i]])
    for (left, right), left_lines in sorted(block_pairs.items()):
        issues.append(
            f"duplicate code blocks: {left}:{min(left_lines)} copies {right}"
        )

    print(f"Scanned {len(contents)} source files.")
    return issues


def scan_staged():
    issues = []
    raw = git_bytes(
        "diff", "--cached", "-M", "--name-only", "--diff-filter=ACMR", "-z"
    ).decode("utf-8", errors="ignore")
    staged_files = sorted(
        rel for rel in raw.split("\0")
        if rel and is_source_path(rel) and (ROOT / rel).is_file()
    )
    if not staged_files:
        print("No staged source changes to check.")
        return issues

    staged_set = set(staged_files)
    renames = staged_rename_map()
    added = added_lines_by_file(renames)
    head_contents = {
        rel: read_git("HEAD", renames.get(rel, rel)) for rel in staged_files
    }

    # Compare against the index tree, not the worktree, so partially staged
    # changes are checked exactly as they will be committed.
    current = {}
    for rel in index_source_files():
        text = read_git("", rel)
        if text is not None:
            current[rel] = text
    staged = {rel: current[rel] for rel in staged_files if rel in current}
    staged_files = sorted(staged)

    # 1. Exact file copies in the staged tree.
    current_digests = {}
    for rel, text in current.items():
        if text.strip():
            current_digests.setdefault(content_digest(text), []).append(rel)
    for group in current_digests.values():
        if len(group) > 1 and any(rel in staged_set for rel in group):
            issues.append("duplicate file content: " + " | ".join(sorted(group)))

    # 2. New/changed functions compared against the staged tree.
    current_functions = []
    for rel, text in current.items():
        current_functions.extend(extract_functions(rel, text))
    current_by_body = {}
    current_by_name = {}
    for fn in current_functions:
        current_by_body.setdefault(fn["body"], []).append(fn)
        current_by_name.setdefault(fn["name"], []).append(fn)

    staged_new_functions = []
    for rel in staged_files:
        text = staged.get(rel)
        if text is None:
            continue
        head_text = head_contents.get(rel) or ""
        head_by_name = {fn["name"]: fn["body"] for fn in extract_functions(rel, head_text)}
        for fn in extract_functions(rel, text):
            if fn["suppressed"]:
                continue
            if fn["name"] in head_by_name and head_by_name[fn["name"]] == fn["body"]:
                continue
            staged_new_functions.append(fn)

    for fn in staged_new_functions:
        for other in current_by_body.get(fn["body"], []):
            if other["file"] == fn["file"] and other["name"] == fn["name"]:
                continue
            if is_production(fn["file"]) or is_production(other["file"]):
                issues.append(
                    f"new function {fn['file']}:{fn['start']} ({fn['name']}) copies "
                    f"{other['file']}:{other['start']} ({other['name']}); reuse the existing helper"
                )
                break
        if is_production(fn["file"]) and fn["name"] not in LIFECYCLE_NAMES:
            existing = [
                other for other in current_by_name.get(fn["name"], [])
                if other["file"] != fn["file"] and is_production(other["file"])
            ]
            if existing:
                issues.append(
                    f"new function {fn['file']}:{fn['start']} reuses name '{fn['name']}' "
                    f"from {existing[0]['file']}:{existing[0]['start']}; reuse it or rename"
                )

    for name in {fn["name"] for fn in staged_new_functions if is_production(fn["file"])}:
        group = [fn for fn in staged_new_functions if fn["name"] == name and is_production(fn["file"])]
        distinct_files = sorted({fn["file"] for fn in group})
        if len(distinct_files) > 1 and name not in LIFECYCLE_NAMES:
            issues.append(f"new function name '{name}' is defined in several staged files: {', '.join(distinct_files)}")

    # 3. New code blocks compared against the staged tree.
    current_windows = {}
    for rel, text in current.items():
        for normalized, start_line, _source_lines in block_windows(rel, text):
            current_windows.setdefault(normalized, []).append({
                "file": rel,
                "line": start_line,
            })

    last_reported = {}
    for rel in staged_files:
        text = staged.get(rel)
        if text is None:
            continue
        file_added = added.get(rel, set())
        if not file_added:
            continue
        suppressed_ranges = [
            (fn["start"], fn["end"]) for fn in extract_functions(rel, text) if fn["suppressed"]
        ]
        for normalized, start_line, source_lines in block_windows(rel, text):
            if not any(line_no in file_added for line_no in source_lines):
                continue
            if any(start <= start_line <= end for start, end in suppressed_ranges):
                continue
            match = None
            for entry in current_windows.get(normalized, []):
                if entry["file"] == rel and abs(entry["line"] - start_line) < BLOCK_LINES:
                    continue
                match = entry
                break
            if match is None:
                continue
            last = last_reported.get(rel)
            if last is not None and start_line <= last + BLOCK_LINES - 1:
                continue
            last_reported[rel] = start_line
            other_is_new = match["file"] in staged_set and head_contents.get(match["file"]) is None
            label = "staged" if other_is_new else "existing"
            issues.append(
                f"new code at {rel}:{start_line} copies {label} block at "
                f"{match['file']}:{match['line']}; call the existing helper or code instead"
            )

    print(f"Checked {len(staged_files)} staged source file(s).")
    return issues


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--staged", action="store_true", help="check only staged source changes")
    args = parser.parse_args()
    issues = scan_staged() if args.staged else scan_all()
    if issues:
        print(f"\nDUPLICATION CHECK FAILED ({len(issues)} issue(s)):", file=sys.stderr)
        for issue in issues:
            print(f" - {issue}", file=sys.stderr)
        print("Reuse the existing helper, or add `# dup-ok: <reason>` above an intentional copy.", file=sys.stderr)
        return 1
    print("Duplication check passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
