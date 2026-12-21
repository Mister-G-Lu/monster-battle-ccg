#!/usr/bin/env python3
"""Run the bundled, GODOT_BIN or PATH Godot binary with the given arguments.

Usage (from the repo root):
    python3 godot/tools/run_godot.py --editor --path godot
    python3 godot/tools/run_godot.py --path godot
    python3 godot/tools/run_godot.py --headless --path godot --import
    python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/campaign_sim.gd -- --mode smoke --runs 1

The lookup order matches godot/tools/run_godot.bat: GODOT_BIN, the bundled
Windows binaries under godot/tools/, then godot or godot4 on PATH. User data
and temporary files stay under godot/.userdata.
"""

import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from godot_binary import isolated_env, require_godot


def main():
    binary = require_godot()
    return subprocess.run([binary, *sys.argv[1:]], env=isolated_env()).returncode


if __name__ == "__main__":
    sys.exit(main())
