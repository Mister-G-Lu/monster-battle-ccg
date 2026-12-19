# Monster Battle CCG

Monster Battle CCG is a standalone, data-driven lane-battler built with
**Godot 4.7**. Build a deck, deploy creatures and equipment into three lanes,
cast consume spells, and win by **wiping out every enemy monster** in the
enemy draw pile, hand and board. The game includes a training battle and a
four-act campaign, **The Shadow Road**, with faction starter decks, a recruit
draft after each victory, deck thinning and local save files.

The Godot client is the only release target. Legacy Lua, CSV, archive and APK
build files are not part of this repository.

## Play

The project targets the Godot **4.7** line (CI uses 4.7.2; 4.7.1 also works).
Download Godot 4.7.x, or use the bundled Windows binary in `godot/tools/` if
it is present.

- Double-click [`godot/open_editor.bat`](godot/open_editor.bat) to open the
  project in the editor, then press **F5** to play.
- Double-click [`godot/play.bat`](godot/play.bat) to open the campaign menu or
  the training battle.
- From any terminal: `godot --path godot` (or set `GODOT_BIN` to the Godot
  executable; the launchers check `GODOT_BIN`, bundled binaries in
  `godot/tools/`, then `godot` on `PATH`).

The launchers keep Godot settings and logs in the ignored `godot/.userdata/`
folder. See [`godot/README.md`](godot/README.md) for controls, commands and
architecture.

In battle, open **Settings** to change battle speed and turn sound effects on
or off. Training battles end with a **Rematch** button, and a lost campaign
encounter can be retried from the route map. Every card, unit and equipment
tab shows its faction colour around the border (war red, nature green,
balance purple, chaos gold, fortune blue, neutral silver), and the battle
backdrop is an illustrated forest clearing. Every card has an original
generated SVG illustration in `godot/art/cards/`; the free-asset sourcing and
licence plan is in [`godot/docs/ART_ASSET_PLAN.md`](godot/docs/ART_ASSET_PLAN.md).

## One data source

`godot/data/cards.json` is the single canonical card database: 440 player
cards and 1,145 enemy cards, each tagged with its `pool`. Edit it directly.
The other Godot content files are `battle_setup.json`, `campaign.json`,
`factions.json`, and `effect_costs.json`. Run
`python3 godot/tools/effect_cost_audit.py` and `make godot-test` after card
changes. The card design and enemy-pool cleanup rules are documented in
[`godot/docs/CARD_DESIGN.md`](godot/docs/CARD_DESIGN.md).

## Export release builds

Release presets for **Windows Desktop** (x86_64) and **Linux** (x86_64) are
in [`godot/export_presets.cfg`](godot/export_presets.cfg). Install the matching
Godot 4.7.x export templates once (Editor → **Manage Export Templates**), then
run from the repository root:

```sh
./godot/tools/export_builds.sh          # both targets -> dist/
./godot/tools/export_builds.sh linux    # only Linux
make export                             # same as exporting both targets
```

Builds are written to `dist/windows/MonsterBattleCCG.exe` and
`dist/linux/MonsterBattleCCG.x86_64`; `dist/` is ignored by Git. Set
`GODOT_BIN` if Godot is not found automatically. Exports are unsigned, and
Android/APK packaging is not supported. Future packaging ideas (icons,
signing, archives, CI) are collected in
[`godot/docs/RELEASE_PACKAGING.md`](godot/docs/RELEASE_PACKAGING.md).

## Checks and hooks

Shared helpers live in the Godot modules listed at
[`godot/README.md`](godot/README.md#reuse-before-you-write).

Run `make hooks` once per clone. The pre-commit hook runs the staged duplicate
and sanity checks, the GUT tests, and the 80% changed-line coverage gate on
staged GDScript; it refuses unstaged changes under `godot/` so the checks
match the commit. The pre-push hook requires a clean `godot/` tree and
enforces 80% changed-line coverage across every commit in the push range. CI
runs the same checks on push and pull requests.

`python3 godot/tools/run_checks.py --tests` runs the full local gate.

## License

This project is released under the [MIT License](LICENSE). All code and
generated art in this repository are original to the project. It is inspired
by the lane-battler rules of *English Card Battle* by mu77.
