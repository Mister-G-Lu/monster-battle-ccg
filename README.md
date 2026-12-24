# Monster Battle CCG

Monster Battle CCG is a standalone, data-driven lane-battler built with **Godot 4.7**.
Build a deck, deploy creatures and equipment into three lanes, cast consume spells, and
win by **wiping out every enemy monster** in the enemy draw pile, hand and board.
The game contains a training battle, the Card Explorer collection and the four-act
campaign **The Shadow Road** (two-faction starter decks, recruit drafts, deck thinning,
inter-act camps, local save files and a run log). Current development version: **0.3.0**
(see [CHANGELOG.md](CHANGELOG.md)).

The Godot client is the only release target. Legacy Lua, CSV, archive and APK files
are not in the current tree. Earlier Git history retains the legacy archive.

## Requirements

- **Godot 4.7.x** (CI uses 4.7.2; 4.7.1 also works). Use Godot 4.7.x for development.
- **Python 3** for content checks, coverage checks, art generation and release packaging.
- Git for hooks, changed-line coverage and repository checks.

## Install and launch

Clone the repository, then open `godot/` in Godot 4.7.x and press **F5**. On Windows,
`godot/open_editor.bat` opens the editor and `godot/play.bat` runs the game from a
terminal. From the repository root:

```sh
python3 godot/tools/run_godot.py --path godot
```

`godot/tools/run_godot.py` passes all arguments to Godot and tries `GODOT_BIN`, the
bundled Windows binaries under `godot/tools/`, then `godot` on `PATH`. The Windows
launchers `open_editor.bat`, `play.bat` and `tools/run_godot.bat` use the same order.

- **Main entry point:** `godot/scenes/menu.tscn` (project main scene; campaign menu and
  title screen).
- **Battle scene:** `godot/scenes/main.tscn`.
- **Autoload:** `CampaignSession` (`godot/scripts/core/campaign_session.gd`).
- **Local data:** campaign saves are written to `user://shadow_road.json`; the active
  run log is `user://run_log.json` (replaced when a new campaign starts); the persistent
  profile with discoveries, lifetime totals and the 20 newest runs is
  `user://shadow_road_profile.json`.

## Useful scripts and commands

Run commands from the repository root. The Python commands work on Windows, Linux and
macOS. `make` targets are optional shortcuts for the same checks.

| Task | Command |
|---|---|
| Run the full gate (recommended before commit) | `python3 godot/tools/checks/run_checks.py --tests` |
| Run all GUT tests only | `python3 godot/tools/checks/run_gut.py` |
| Run one test file | `python3 godot/tools/checks/run_gut.py --test tests/unit/test_content.gd` |
| Run one test by name | `python3 godot/tools/checks/run_gut.py --test tests/unit/test_content.gd --name test_player_pool_design_rules` |
| Fast static checks only (no Godot binary) | `python3 godot/tools/checks/run_checks.py` |
| Audit card costs after card edits | `python3 godot/tools/checks/effect_cost_audit.py` |
| Run a campaign bot smoke test | `python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/campaign_sim.gd -- --mode smoke --runs 1` |
| Run parallel balance variants (any data override) | `python3 devtools/balance_lab.py run devtools/jobs.example.json` |
| List or delete balance test runs | `python3 devtools/balance_lab.py list` / `python3 devtools/balance_lab.py clean` |
| Optional GDScript syntax parse (needs gdtoolkit) | `python3 godot/tools/checks/check_gdscript_parse.py` |
| Open the project in the Godot editor | `python3 godot/tools/run_godot.py --editor --path godot` (or `godot/open_editor.bat` on Windows) |
| Run the game | `python3 godot/tools/run_godot.py --path godot` (or `godot/play.bat` on Windows) |
| Import assets after a fresh checkout | `python3 godot/tools/run_godot.py --headless --path godot --import` |
| Enable Git hooks once per clone | `git config core.hooksPath .githooks` (or `make hooks`) |

`run_godot.py` and `run_gut.py` find `GODOT_BIN`, the bundled Windows Godot binary,
or `godot` on `PATH`, so they work without Godot on `PATH`. `run_godot.py` keeps
user data under `godot/.userdata`. If `godot` is on `PATH`, you can call it directly
with the same arguments.

The full gate runs the duplicate-code check, project sanity checks, all GUT tests and
the **80% line coverage gate on changed GDScript files and in total**. Focused GUT runs
(`--test` or `--name`) skip the coverage hooks. GUT discovers `godot/tests/unit/` and
`godot/tests/ui/` only; shared fixtures live in `godot/tests/support/` and headless
simulators live in `godot/tests/simulations/`. See
[`godot/README.md#commands`](godot/README.md#commands) for every command, flag and
simulator option.

### Linting, formatting and naming

There is no ESLint/Black-style linter or formatter in the gate. The project lint is
`check_godot_sanity.py` (scenes, JSON data, art keys, literal `res://` paths, explicit
return types, direct typed access, signal references, `RefCounted` core rules, no
mixed tab/space indentation) plus `check_duplication.py` (copied files, functions and
blocks); the full gate runs both. Card edits also run `effect_cost_audit.py`.

CI parses `godot/scripts` and `godot/tests` with `gdparse` from `gdtoolkit`. To run
it locally: `python3 -m pip install --user "gdtoolkit==4.*"`, then
`python3 godot/tools/checks/check_gdscript_parse.py`. `gdtoolkit` also includes
`gdlint` and `gdformat`, but the project does not run or enforce them
(see [ADR-0005](docs/decisions/0005-automated-quality-gates.md)). Godot's built-in
GDScript warnings show in the editor script status bar
(**Project Settings → Debug → GDScript**).

Naming and type rules: [CONTRIBUTING.md §3](CONTRIBUTING.md#3-naming-and-script-organization)
and [§4](CONTRIBUTING.md#4-gdscript-style-and-type-rules). The full convention table
and lint details are in
[godot/README.md#linting-formatting-and-naming](godot/README.md#linting-formatting-and-naming).

## Balance testing and debugging (`devtools/`)

Agents: see [`AGENTS.md`](AGENTS.md) for the short balance-work rule list.

`devtools/` holds debugging tools that are not part of the game. The main tool is
`devtools/balance_lab.py`: it runs many balance variants of the headless campaign bot at
the same time and never edits the real `godot/data/` files.

```sh
# run every job in a jobs file (default workers: from CPU cores and free RAM)
python3 devtools/balance_lab.py run devtools/jobs.example.json
python3 devtools/balance_lab.py run my_jobs.json --workers 6 --run-id red_try1
python3 devtools/balance_lab.py list               # show runs and their last line
python3 devtools/balance_lab.py clean              # delete all runs
python3 devtools/balance_lab.py clean red_try1     # delete one run
```

- **Jobs file:** `devtools/jobs.example.json` is a working sample. Top-level `args`,
  `seeds`, `workers` are defaults; each job has `name`, optional `args`, `seeds` and
  `patches`. A patch is `{"file", "path", "op", "value"}` with `op` = `set`, `merge` or
  `delete`. Paths select any part of any `godot/data/*.json`, for example
  `regions[].nodes[id=e4].bossChoices[enemyName=Red Dragon].bossDeck` or a card in
  `cards.json`. `[]` or `[*]` means every element; `[field=value]` picks matching
  elements. Updates to `data/cards.json` are verified with `effect_cost_audit.py`.
- **One run folder:** every run lives in `devtools/runs/<run-id>/` (ignored by Git).
  `data/<job>/` holds the patched data copy, `logs/<job>__<seed>.log` the raw sim
  output, `userdata/<job>__<seed>/` the private `user://` folder, plus `summary.txt`
  and `results.json`. Deleting the folder removes everything; `clean` does the same.
- **For agents:** start a run in the background, then read `devtools/runs/<run-id>/summary.txt`.
  The last line is `RUN_DONE exit=0` or `RUN_DONE exit=1`; no polling loop is needed.
  Exit code is 1 when any task fails.
- **Hooks used by the lab (defaults unchanged):** env `MB_DATA_DIR` makes
  `campaign_session.gd` and `tests/support/support.gd` read `campaign.json`,
  `cards.json`, `factions.json` and `battle_setup.json` from another folder; env
  `MB_USERDATA` in `godot/tools/godot_binary.py` moves `user://` to another folder.
  Set them by hand to debug any simulator run against a patched data copy.

## Documentation

| Document | Purpose |
|---|---|
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Primary technical reference: systems, ownership, state, dependencies, commands, known debt, proposed boundaries. |
| [`GAME_DESIGN.md`](GAME_DESIGN.md) | Implemented rules: phases, cards, deployment, combat, damage, statuses, enemy powers, campaign flow. |
| [`UI_DESIGN.md`](UI_DESIGN.md) | Scenes, battlefield layout, input, target highlighting, animation playback and visual synchronization. |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Conventions, architectural boundaries, testing, documentation rules and ongoing maintenance expectations. |
| [`CHANGELOG.md`](CHANGELOG.md) | Development snapshots and version highlights. |
| [`docs/decisions/`](docs/decisions/) | Architecture Decision Records for significant long-lived decisions. |
| [`godot/README.md`](godot/README.md) | Setup, commands, full project map, reuse table and GDScript conventions. |
| [`godot/docs/`](godot/docs/) | Detailed domain docs: `PRESENTER_ARCHITECTURE.md`, `PVE_ROGUELITE_PLAN.md`, `CARD_DESIGN.md`, `DESIGN_ARCHIVE.md`, `EFFECT_COST_DESIGN.md`, `FINISHER_DESIGN.md`, `ART_ASSET_PLAN.md`, `RELEASE_PACKAGING.md`, `LIBRARY_RESEARCH.md`. |

## Content, builds and checks

- **One card source:** `godot/data/cards.json` holds 454 player cards and 862 enemy
  cards, each tagged with its `pool`. Campaign and encounter data live in
  `godot/data/campaign.json`, `battle_setup.json`, `factions.json` and
  `effect_costs.json`. After card edits, run
  `python3 godot/tools/checks/effect_cost_audit.py` and
  `python3 godot/tools/checks/run_gut.py`.
- **Repository map:** `godot/scripts/core/` (rules and campaign state),
  `godot/scripts/ui/` (`battle/`, `campaign/`, `cards/`, `common/`),
  `godot/scenes/` (two scene roots), `godot/data/`, `godot/art/`, `godot/tests/` and
  `godot/tools/` (`checks/`, `art/`, `release/`), plus `devtools/` for debugging tools
  that are not part of the game (`balance_lab.py`). See
  [`godot/README.md#project-map`](godot/README.md#project-map).
- **Release:** presets for Windows Desktop and Linux (x86_64) are in
  `godot/export_presets.cfg`; version `0.3.0` lives in `VERSION`. Run
  `python3 godot/tools/release/package_release.py` or `make release`. Builds are
  unsigned; see [`godot/docs/RELEASE_PACKAGING.md`](godot/docs/RELEASE_PACKAGING.md).
- **CI and hooks:** `.github/workflows/godot-test.yml` runs duplicate/sanity checks,
  GUT tests, headless simulator smoke tests and changed-line coverage. The pre-commit
  and pre-push hooks live in `.githooks/`.

## License

This project is released under the [MIT License](LICENSE). All code and generated art
in this repository are original to the project. It is inspired by the lane-battler rules
of *English Card Battle* by mu77.
