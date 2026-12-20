# Monster Battle CCG

Monster Battle CCG is a standalone, data-driven lane-battler built with **Godot 4.7**.
Build a deck, deploy creatures and equipment into three lanes, cast consume spells, and
win by **wiping out every enemy monster** in the enemy draw pile, hand and board.
The game contains a training battle and the four-act campaign **The Shadow Road**
(five faction starter decks, recruit drafts, deck thinning, inter-act camps, local
save files and a run log).

The Godot client is the only release target. Legacy Lua, CSV, archive and APK files
are not part of this repository.

## Requirements

- **Godot 4.7.x** (CI uses 4.7.2; 4.7.1 also works). Use Godot 4.7.x for development.
- **Python 3** for content checks, coverage checks, art generation and release packaging.
- Git for hooks, changed-line coverage and repository checks.

## Install and launch

Clone the repository, then open `godot/` in Godot 4.7.x and press **F5**. On Windows,
`godot/open_editor.bat` opens the editor and `godot/play.bat` runs the game from a
terminal. From any terminal:

```sh
godot --path godot
```

Set `GODOT_BIN` to override the Godot executable. The launchers try `GODOT_BIN`, the
bundled binary under `godot/tools/` (if present), then `godot` on `PATH`.

- **Main entry point:** `godot/scenes/menu.tscn` (project main scene; campaign menu and
  title screen).
- **Battle scene:** `godot/scenes/main.tscn`.
- **Autoload:** `CampaignSession` (`godot/scripts/core/campaign_session.gd`).
- **Local data:** campaign saves are written to `user://shadow_road.json`; the active
  run log is `user://run_log.json` (replaced when a new campaign starts).

## Testing

Run commands from the repository root. Enable repository hooks once per clone with
`make hooks`.

```sh
# full local gate: duplicate check, Godot sanity checks, GUT tests, changed-line coverage
python3 godot/tools/checks/run_checks.py --tests

# headless GUT tests only (tests/unit and tests/ui)
make godot-test

# fast static checks only (no Godot binary)
make godot-sanity

# optional headless campaign bot (smoke or full mode)
make godot-campaign-sim ARGS="--mode smoke --runs 1"
```

GUT discovers `godot/tests/unit/` and `godot/tests/ui/` only. Shared fixtures live in
`godot/tests/support/`; headless simulators live in `godot/tests/simulations/`.
`godot/tools/checks/run_checks.py --tests` also enforces **80% line coverage on changed
GDScript files and in total**. See [`CONTRIBUTING.md`](CONTRIBUTING.md) and
[`godot/README.md`](godot/README.md#commands) for details.

## Documentation

| Document | Purpose |
|---|---|
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Primary technical reference: systems, ownership, state, dependencies, commands, known debt, proposed boundaries. |
| [`GAME_DESIGN.md`](GAME_DESIGN.md) | Implemented rules: phases, cards, deployment, combat, damage, statuses, enemy powers, campaign flow. |
| [`UI_DESIGN.md`](UI_DESIGN.md) | Scenes, battlefield layout, input, target highlighting, animation playback and visual synchronization. |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Conventions, architectural boundaries, testing, documentation rules and ongoing maintenance expectations. |
| [`docs/decisions/`](docs/decisions/) | Architecture Decision Records for significant long-lived decisions. |
| [`godot/README.md`](godot/README.md) | Setup, commands, full project map, reuse table and GDScript conventions. |
| [`godot/docs/`](godot/docs/) | Detailed domain docs: `PRESENTER_ARCHITECTURE.md`, `PVE_ROGUELITE_PLAN.md`, `CARD_DESIGN.md`, `EFFECT_COST_DESIGN.md`, `FINISHER_DESIGN.md`, `ART_ASSET_PLAN.md`, `RELEASE_PACKAGING.md`, `LIBRARY_RESEARCH.md`. |

## Content, builds and checks

- **One card source:** `godot/data/cards.json` holds 440 player cards and 1,117 enemy
  cards, each tagged with its `pool`. Campaign and encounter data live in
  `godot/data/campaign.json`, `battle_setup.json`, `factions.json` and
  `effect_costs.json`. After card edits, run
  `python3 godot/tools/checks/effect_cost_audit.py` and `make godot-test`.
- **Repository map:** `godot/scripts/core/` (rules and campaign state),
  `godot/scripts/ui/` (`battle/`, `campaign/`, `cards/`, `common/`),
  `godot/scenes/` (two scene roots), `godot/data/`, `godot/art/`, `godot/tests/` and
  `godot/tools/` (`checks/`, `art/`, `release/`). See
  [`godot/README.md#project-map`](godot/README.md#project-map).
- **Release:** presets for Windows Desktop and Linux (x86_64) are in
  `godot/export_presets.cfg`; version `0.2.0` lives in `VERSION`. Run
  `python3 godot/tools/release/package_release.py` or `make release`. Builds are
  unsigned; see [`godot/docs/RELEASE_PACKAGING.md`](godot/docs/RELEASE_PACKAGING.md).
- **CI and hooks:** `.github/workflows/godot-test.yml` runs duplicate/sanity checks,
  GUT tests, headless simulator smoke tests and changed-line coverage. The pre-commit
  and pre-push hooks live in `.githooks/`.

## License

This project is released under the [MIT License](LICENSE). All code and generated art
in this repository are original to the project. It is inspired by the lane-battler rules
of *English Card Battle* by mu77.
