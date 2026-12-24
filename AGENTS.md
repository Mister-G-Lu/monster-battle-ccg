# Agent notes for this repository

Read `README.md` first. This file gives the basic logic for common tasks.
Find exact paths and flags at run time; folders and file names may move.

## Find things first (do not trust old paths)

- Look before you run: use file search (glob) for `AGENTS.md`, `README.md`,
  `devtools/*balance*`, `**/*balance*.py`, `tests/simulations/*.gd` and
  `godot/data/*.json`. If a path below does not exist, search for the new one.
- Read the tool's own help before you build a command:
  `python3 <balance_lab> --help` and `python3 <balance_lab> run --help`,
  or read the top of the script. Also read the sample jobs file next to it.
- Data files are the `*.json` files the sim and `campaign_session.gd` read
  (look for the data folder constant or env hook in that script). Check the real
  paths there instead of assuming names.

## Balance tests, tuning and sim runs -> use the parallel balance lab

When the user mentions balancing, tuning, or testing campaign/enemy/card numbers,
**do not** edit the real data files in place and **do not** run the sim one
variant and one seed at a time in a loop. The parallel lab is faster and safe.

Basic logic:

1. Make a jobs file (copy the sample jobs file in the same folder as the lab).
   Each job is one variant: a `name`, optional sim `args`, `seeds`, and
   `patches` (`file`, `path`, `op` = `set`/`merge`/`delete`, `value`).
   Patch paths select any part of any data JSON by key, list index `[N]`,
   all elements `[]` / `[*]`, or a match like `[field=value]`. Read the sample
   and the script to confirm the exact syntax.
2. Run from the repo root, in the background for long runs:
   `python3 <balance_lab> run <jobs-file> --run-id <short-name>`
   Workers default from CPU cores and free RAM; override with `--workers N`
   or `"workers"` in the jobs file.
3. Read the run folder's `summary.txt` directly. Its last line says
   `RUN_DONE exit=0` or `RUN_DONE exit=1`. Do not write polling loops or wait
   for marker lines in the sim output. Raw logs are in the run folder's `logs/`.
4. Keep logs if the user needs them. Otherwise delete the run with
   `python3 <balance_lab> clean <run-id>` (or `clean` for all runs).

Key facts that should stay true:

- The lab copies data per job and sets env hooks per task: one for the data
  folder (`MB_DATA_DIR`; check `campaign_session.gd` and `tests/support/support.gd`)
  and one for the private `user://` folder (`MB_USERDATA`; check
  `godot/tools/godot_binary.py`). Look up the current hook names in those files.
- The lab already keeps sim output unbuffered and logs each task. Do not add
  exit-marker hacks to the sim for this.
- The lab never edits the real data files. After a result is worth keeping,
  apply the change to the real data (or ask the user), then run the normal
  checks (`python3 godot/tools/checks/run_checks.py --tests`).
- Sim files and game data may change. To find which sim file and args a job
  needs, read the sim's own `--help` / header and the sample jobs file.

Other task entry points: `README.md` ("Useful scripts and commands",
"Balance testing and debugging") and `godot/README.md` ("Where to change what").
