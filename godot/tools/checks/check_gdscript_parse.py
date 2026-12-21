#!/usr/bin/env python3
"""Parse all GDScript files under godot/scripts and godot/tests with gdparse.

This mirrors the CI static syntax check. Requires gdtoolkit:
    python3 -m pip install --user "gdtoolkit==4.*"

Returns non-zero when gdparse is missing or any script fails to parse.
"""

import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def main():
    gdparse = shutil.which("gdparse")
    if gdparse is None:
        print(
            'gdparse not found. Install it with: python3 -m pip install --user "gdtoolkit==4.*"',
            file=sys.stderr,
        )
        return 1
    files = []
    for base in (ROOT / "godot" / "scripts", ROOT / "godot" / "tests"):
        files.extend(sorted(str(path) for path in base.rglob("*.gd")))
    if not files:
        print("No GDScript files found.", file=sys.stderr)
        return 1
    for start in range(0, len(files), 40):
        result = subprocess.run([gdparse, *files[start:start + 40]], cwd=ROOT)
        if result.returncode != 0:
            return result.returncode
    print(f"gdparse: {len(files)} GDScript files passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
