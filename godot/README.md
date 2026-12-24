# Monster Battle CCG — Godot 4 Client

A standalone, data-driven lane-battler client for the **full battle engine port**.
It ports the original Lua rules: crystal
economy, sacrifice/immolation, positional combat (front melee / back ranged /
magic), consume spells, statuses, shifting slots, scripted enemy powers, and a
**deck-wipeout win condition** (first side with zero monsters anywhere —
draw pile, hand, or board — loses). House rules: both sides start with 3
crystals and gain 3 more at the start of each new round (unspent crystals
carry over). Ending a turn with no creature on your board is a skipped turn:
the next card of your deck is sacrificed (monster pile first, then item pile,
then a creature from your hand, else any hand card). That card gives no
crystal, but the +3 round income still applies.

The campaign uses authored regions and bosses with a 3-card faction recruit
draft after each victory: open the recruit screen, preview any of the five
factions' three offers (crests and identity text included), then recruit one
card or skip to remove a card from your deck. Seven skirmish steps fork into a
main encounter or a tuned alternate encounter. Stored cards in the reserve never
count toward the deck limit; the deck editor swaps them in and out. After each
Act I–III boss victory draft, an inter-act camp offers **Rest** (remove up to
two cards), **Recruit** (bonus recruit draft), **Crystal** (+2 starting crystals
for the rest of the run) or **Forge** (+2 HP and -1 cost on all copies of one
owned card for the run). The Profile screen tracks permanent goals, faction
clears and titles. After the first Fangmaster Vex clear, an optional post-game
boss, the **Chromatic Hydra** (Melee 5, Rally 2, Immunity, 100 persistent HP),
can be challenged once per completed run from the RUN COMPLETE screen. The
active run log is written to `user://run_log.json` and is replaced whenever a
new campaign starts. See [`PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md).

## Start here

New to the codebase? Follow this path:

1. **Play it:** open `godot/` in Godot 4.7.x (or run `godot/open_editor.bat`)
   and press **F5**. `scenes/menu.tscn` is the main scene.
2. **Run the checks:** from the repo root, run `python3 godot/tools/checks/run_gut.py`
   or the full gate `python3 godot/tools/checks/run_checks.py --tests`. See
   [Commands](#commands) and the [useful scripts in the root README](../README.md#useful-scripts-and-commands).
3. **Follow one battle:** `scenes/main.tscn` -> `scripts/main.gd` (composition
   root) -> `scripts/ui/battle/battle_interaction_controller.gd` (input/actions) and
   `scripts/ui/battle/battle_presenter.gd` -> `battle_playback.gd` ->
   `battle_event_animator.gd` -> `scripts/core/battle_engine.gd`.
4. **Follow the campaign:** `scripts/ui/campaign/campaign_menu.gd` ->
   `campaign_*_screen.gd` / `campaign_widgets.gd` ->
   `scripts/core/campaign_session.gd` -> `campaign_encounter_builder.gd` /
   `campaign_draft_system.gd`; saves are `user://shadow_road.json` and
   the run log is `user://run_log.json`.
5. **Pick your task:** use [Where to change what](#where-to-change-what) and the
   [Project map](#project-map) below, and check
   [Reuse before you write](#reuse-before-you-write) before adding a helper.

The short repository overview is in the root [`README.md`](../README.md#repository-map).

## Where to change what

| Task | Start here | Checks and docs |
|---|---|---|
| Card stats, text, costs or art keys | `data/cards.json` | cost audit, unit content/card-art tests |
| Card rules or battle flow | `scripts/core/battle_engine.gd` facade plus `battle_status_system.gd`, `battle_combat_resolver.gd`, `battle_deployment_system.gd`, `battle_encounter_system.gd` | `tests/unit/test_battle_engine.gd`; keep core Node-free |
| Battle scene wiring or input | `scripts/main.gd`, `battle_interaction_controller.gd`, `battle_screen_layout.gd` | `tests/ui/test_main_scene.gd` |
| Battle presentation or animation | `scripts/ui/battle/` (`battle_presenter.gd`, `battle_playback.gd`, `battle_event_animator.gd`, views) | `tests/ui/test_battle_*.gd`; `docs/PRESENTER_ARCHITECTURE.md` |
| Campaign progression, saves, drafts, camps, discovery | `scripts/core/campaign_session.gd` facade, `campaign_encounter_builder.gd`, `campaign_draft_system.gd`, `card_explorer.gd` | `tests/unit/test_campaign_*.gd`, `tests/unit/test_card_explorer.gd`; `docs/PVE_ROGUELITE_PLAN.md` |
| Campaign menu, Card Explorer, route map, title backdrop | `scripts/ui/campaign/` (`campaign_menu.gd` controller, `campaign_*_screen.gd`, `campaign_widgets.gd`) | `tests/ui/test_campaign_factions.gd` |
| Card faces, keyword symbols, keyword icons, card art | `scripts/ui/cards/` (`keyword_symbols.gd` metadata, `keyword_icon_drawer.gd` drawing) | UI keyword tests, `tests/unit/test_card_art.gd` |
| Shared widgets, backdrop, SFX, theme | `scripts/ui/common/` | `tests/ui/test_ui_components.gd`, `test_sfx.gd` |
| Encounter definitions | `data/battle_setup.json`, `data/campaign.json` | `tests/unit/test_campaign_encounters.gd` |
| Factions and starter decks | `data/factions.json` | unit campaign tests, `tests/ui/test_campaign_factions.gd` |
| Card illustrations or backdrops | `tools/art/generate_*.py`, output in `art/` | `python3 godot/tools/checks/run_gut.py`; `docs/ART_ASSET_PLAN.md` |
| Balance numbers and probes | `tests/simulations/`, `../devtools/balance_lab.py` (parallel variants with data patches) | simulation sections below; `docs/FINISHER_DESIGN.md`; root [`README.md`](../README.md#balance-testing-and-debugging-devtools) |
| Release builds and packaging | `tools/release/` | `docs/RELEASE_PACKAGING.md` |
| Tests and fixtures | `tests/unit/`, `tests/ui/`, `tests/support/` | `tests/simulations/` are headless bots, not GUT tests |

## Run

Open this directory in Godot **4.7.2** (4.7.1 also works) and press F5 to
open the main menu.
Choose New campaign to enter The Shadow Road, Training battle to open the
standalone encounter, Card Explorer to browse the 454 player cards, Boss Dossier
to study each region's elite and boss variants, or Profile
to see lifetime totals, permanent goals, titles and recent run history. Card Explorer greys out cards you
have not discovered yet; cards become discovered when owned in a campaign
(starter, opening packs, recruit pick) or in Training battle. Filter pills cover
All, each faction, Neutral and Dual; sort pills cover Faction and Crystal.
Discoveries, clears, defeats, rounds, unlocked tiers and the 20 newest finished
runs live in the local profile (`user://shadow_road_profile.json`); campaign
progress and recruit choices are saved locally.
A new campaign with the default Starter deck starts with a two-step faction
picker: five crests explain each faction's identity (War, Fortune, Balance,
Nature, Chaos). Pick your first faction, then pick a different second faction.
The partner adds 5 cards from its starter (3 creatures and 2 faction items) to
your 10 first-faction cards and 2 shared items, keeping a full 10-creature,
7-item deck. Each faction's exact split lives in its `duo` block in
`factions.json` (`core` and `partner`); invalid duo data rejects the pick. The
second-step faction cards show a tooltip with the exact 5 partner card names.
The 5 partner cards turn on the mixed deck bonus, so every battle starts with 4
crystals. The first two creatures and two items become your first battle hand.
Pack draft keeps a single faction pick because it opens all five faction packs.
Reward drafts always offer all five faction tabs, including War,
so a duo start never locks you out of War cards. After a win,
the recruit screen lets you switch between all five factions to compare their
offer before taking a card; offers always include a creature and an item from
that faction and never offer a third copy of a card already in your deck.
Skipping the recruit lets you remove one card from your deck instead, and the
recruit screen shows the next encounter's act and faction. Recruits that would
push a pile past the battle deck limit move to your reserve instead; reserve
cards never count toward the deck limit, and **Edit deck** swaps cards between
deck and reserve. Seven skirmish steps fork into a main route or a tuned
alternate route; the route header shows **PATH FORK** pills and your pick is
saved with the run. After the Act I–III boss drafts, the camp screen offers
Rest, Recruit, Crystal or Forge (all copies of one owned card gain +2 HP and
cost 1 less for the run) before the next act begins. Campaign saves stay in
`user://shadow_road.json`; the current run log stays in `user://run_log.json`
and a new campaign deletes the previous log.
The final boss runs under the wipeout rules; `s4` fields Fangmaster Vex with
`plunder` ("Plunder"). After the first `s4` clear, the RUN COMPLETE screen shows
the Hydra status (`POST-GAME BOSS · CHROMATIC HYDRA · <hp> / 100 HP · <n> HEADS
REMAIN`) and offers **Challenge Chromatic Hydra** once per completed run. The Hydra
starts on the enemy front slot with Melee 5, Rally 2 and Immunity, summons one
colored head each enemy turn up to two, and keeps its HP on the profile across
runs (killing it marks it slain permanently; Hydra results only return to the
Shadow Road and never retry in place). The
deferred hero-health phase and its decision criteria are documented in
[`PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md#6-final-boss-decision-hero-health-phase). All card text is generated
from `data/cards.json`, and card illustrations
are original SVGs generated by `tools/art/generate_card_art.py` into `art/cards/`
(one per `art_key`, 197 keys covering both card pools, including the Hydra boss
and its five colored heads). `CardArtLibrary` loads
and caches them at runtime over the procedural illustration, which remains the
fallback for any missing or broken art. No third-party assets are required.
The title landscape and battle forest clearing are illustrated SVG backdrops
painted by Python scripts (`tools/art/generate_menu_art.py`,
`tools/art/generate_battle_art.py`), and icons, effects and battle atmosphere stay
code-built. Free asset sources, licence rules and the intake checklist are in
[`docs/ART_ASSET_PLAN.md`](docs/ART_ASSET_PLAN.md).

Faction readability: every card, unit panel and equipment tab uses its card's
faction colour for the whole border (war red, nature green, balance purple,
chaos gold, fortune blue, neutral silver, Hydra white). The card face names the faction
next to the card type (e.g. `CREATURE · WAR`), unit panels show the faction on
the powers line, and attached equipment colours its tab by the item's faction.

Controls: click a hand card to select it, then click a glowing slot, or drag
the card from hand to a glowing slot · click a deployed unit card, right-click
it, or click its **?** button to inspect its full detail · **Settings** sets battle speed,
monster HP/armor stats size (1×, 2× or 3×) and sound effects · **Space** ends the turn · **F** cycles battle speed
(the speed badge at the top shows the current rate) ·
**Sacrifice** arm-then-pick for immolation (pick a hand card or one of your
creatures) · **Esc** clears a selection · **N** starts a new training battle
and rematches from the result screen. After a campaign win, **Continue
campaign** opens the faction recruit screen; after a normal campaign loss it opens
the RUN ENDED screen, where **Retry encounter** returns to the route map. A campaign
timeout loss shows "Time limit reached" and its **Retry encounter** button restarts
the same encounter in place. Training timeout losses use the same **Retry encounter**
label for the rematch action. A timeout win when the player outnumbers the enemy or
ties counts as a campaign win.

Keyword symbols: card faces and unit panels show a compact symbol (and value)
for each keyword instead of spelling its name. Right-click a hand or draft
card, click a deployed unit card (or right-click it), click a card in the
equipment popup, or click the **?** button on a unit panel to open the full
keyword explanation. Card symbols are code-drawn, so no external icon library
or licence is needed.

## Commands

```sh
# audit card costs after editing godot/data/cards.json (run from repo root)
python3 godot/tools/checks/effect_cost_audit.py

# repaint the illustrated backdrops (title landscape + battle clearing)
python3 godot/tools/art/generate_menu_art.py
python3 godot/tools/art/generate_battle_art.py

# regenerate original card illustrations for every art_key (-> art/cards/*.svg)
python3 godot/tools/art/generate_card_art.py

# after a fresh checkout, import once first if assets are not imported:
python3 godot/tools/run_godot.py --headless --path godot --import

# run the full gate: duplicate + sanity checks, GUT tests, changed-line coverage
python3 godot/tools/checks/run_checks.py --tests

# run GUT tests headlessly (from the repo root; uses bundled/PATH Godot)
python3 godot/tools/checks/run_gut.py
# or: make godot-test

# run one GUT test file, or one test by name (focused runs skip coverage hooks)
python3 godot/tools/checks/run_gut.py --test tests/unit/test_content.gd
python3 godot/tools/checks/run_gut.py --test tests/unit/test_content.gd --name test_war_rally_pass

# fast duplicate-code and Godot project sanity checks (no engine required)
python3 godot/tools/checks/run_checks.py
# or: make godot-sanity

# enable the repository Git hooks once per clone
make hooks

# GUT tests + 80% line coverage gate on changed GDScript lines
make godot-coverage

# open the editor / run the game (Windows launchers: open_editor.bat, play.bat)
python3 godot/tools/run_godot.py --editor --path godot
python3 godot/tools/run_godot.py --path godot

# headless simulator smoke runs
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/campaign_sim.gd -- --mode smoke --runs 1
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/economy_probe.gd -- --seeds 1
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/balance_sim.gd -- --seeds 1 --deck-mode fixed

# parallel balance lab: many data-override variants at once (run from repo root)
# logs + patched data copies go to devtools/runs/<run-id>/, real data/ is untouched
python3 devtools/balance_lab.py run devtools/jobs.example.json
python3 devtools/balance_lab.py list
python3 devtools/balance_lab.py clean

# raw release builds only -> dist/ (needs Godot export templates)
./godot/tools/release/export_builds.sh
make export

# export, stamp Windows metadata, and build archives + SHA256SUMS
python3 godot/tools/release/package_release.py
make release

# optional GDScript syntax parse, same files as CI (needs gdtoolkit; see below)
python3 godot/tools/checks/check_gdscript_parse.py
```

`godot/tools/run_godot.py` passes every argument to Godot and finds the binary in
this order: `GODOT_BIN`, the bundled Windows binaries under `tools/`, then
`godot`/`godot4` on `PATH`; it keeps user data under `godot/.userdata`. The Windows
launchers `open_editor.bat`, `play.bat` and `tools/run_godot.bat` use the same
order. If `godot` is on `PATH`, the same arguments work directly.
`run_gut.py --test` accepts a `res://` path, a `godot/...` path, a path relative
to `godot/`, or an absolute path under `godot/`, and can be repeated. `--name`
keeps only tests whose name contains the text; a filter that runs zero tests
fails. Focused runs (`--test` or `--name`) skip the GUTCheck coverage hooks so
they do not apply the full-suite 80% coverage gate. `make godot-test` uses
`tools/checks/run_gut.py`, which finds the bundled Windows binary, `GODOT_BIN`
or `godot` on `PATH` and fails when GUT reports a broken or ignored test script.
`.gutconfig.json` discovers the GUT suites in `tests/unit/` and `tests/ui/`; shared
fixtures live in `tests/support/`, and headless bots live in `tests/simulations/` (run with
`-s`, not discovered by GUT). CI runs the duplicate check,
Godot sanity checks, shell syntax checks, the same headless test runner,
short simulator smoke runs, a fixed-seed campaign balance gate and the 80%
changed-line coverage check via `.github/workflows/godot-test.yml`.
`check_changed_coverage.py` enforces 80% line coverage per changed file and
in total. The pre-commit hook diffs the staged index against HEAD; the
pre-push hook measures the whole pushed range from the merge-base with the
remote branch (or with `origin/main` for a new branch), so every pushed
commit is checked. Set `COVERAGE_BASE=<commit>` or `--base` to override.

## Linting, formatting and naming

The project has no ESLint/Black-style separate linter or formatter in the gate.
`run_checks.py` runs the project lint: `check_godot_sanity.py` (scene, data,
resource, JSON and art invariants; literal `res://` paths; explicit return types;
direct typed access; signal references; `RefCounted` core rules; no mixed tab/space
indentation; duplicate top-level functions) and `check_duplication.py` (copied
files, functions and blocks). Card edits also run `effect_cost_audit.py`. CI
(`.github/workflows/godot-test.yml`) runs `gdparse` from `gdtoolkit` as a
syntax-only check and `sh -n` on shell scripts:

```sh
# optional local syntax parse of godot/scripts and godot/tests (needs gdtoolkit;
# the full gate does not need it)
python3 -m pip install --user "gdtoolkit==4.*"
python3 godot/tools/checks/check_gdscript_parse.py

# shell script syntax check (CI runs sh -n on these three files)
for script in godot/tools/release/export_builds.sh .githooks/pre-commit .githooks/pre-push; do
  sh -n "$script"
done
```

`check_gdscript_parse.py` runs `gdparse` over the same two trees as CI.
`gdtoolkit` is used only for that syntax parse; the project does not run or
enforce `gdlint` or `gdformat` (ADR-0005), so do not reformat unrelated files.
Godot's built-in GDScript warnings appear in the script editor status bar and
are configured in **Project Settings → Debug → GDScript**; the project sets no
custom warning levels. Naming and type rules are in
[`CONTRIBUTING.md` §3-§4](../CONTRIBUTING.md#3-naming-and-script-organization)
and [GDScript conventions](#gdscript-conventions) below.

| Item | Convention | Example |
|---|---|---|
| Files | `snake_case.gd` | `battle_engine.gd`, `card_view.gd` |
| Scripts / classes | Preload constant, PascalCase when needed | `const BattleEngine = preload("res://scripts/core/battle_engine.gd")` |
| Functions | `snake_case`, leading `_` for private | `handle_attack`, `_apply_card_powers` |
| Variables | `snake_case` | `hand_index`, `crystal_count` |
| Constants | `UPPER_SNAKE_CASE` | `MAX_ROUNDS`, `STARTING_CRYSTALS` |
| Signals | `snake_case`, past tense | `card_selected`, `playback_finished` |
| Tests | `test_<behavior>.gd`, `func test_<description>() -> void` | `tests/unit/test_content.gd` |
| Indentation | Tabs (project convention) | no mixed tabs and spaces |
| Types | Explicit return types and typed parameters/fields | `func run() -> void`, `hand_index: int` |

## Export

`export_presets.cfg` defines release presets for **Windows Desktop** and
**Linux** (x86_64). `icon.svg` is the project icon and `icon.ico` is the
Windows executable icon; the root `VERSION` file is the single version
source. Install matching Godot 4.7.x export templates (Editor → **Manage
Export Templates**) and get `rcedit` for Windows metadata (put it at the
ignored `godot/tools/editor_data/rcedit.exe` or set `RCEDIT_PATH`), then run
from the repository root:

```sh
./godot/tools/release/export_builds.sh                 # raw builds -> dist/
python3 godot/tools/release/package_release.py         # archives -> dist/release/
python3 godot/tools/release/package_release.py --targets linux
python3 godot/tools/release/package_release.py --skip-export
make release                                   # full packager
```

`export_builds.sh` writes `dist/windows/MonsterBattleCCG.exe` and
`dist/linux/MonsterBattleCCG.x86_64`; the packager syncs `VERSION` into
`project.godot` and the Windows preset, stamps the Windows exe icon and
version metadata, and writes versioned `.zip`/`.tar.gz` archives (with
`README.txt` and `LICENSE`) plus `SHA256SUMS` into `dist/release/`.
`GODOT_BIN` overrides the editor binary; `dist/` is untracked. Builds are
unsigned; there is no APK target. `.github/workflows/release.yml` runs the
packager on `v*` tags or manual dispatch and attaches the artifacts to the
release. See [`docs/RELEASE_PACKAGING.md`](docs/RELEASE_PACKAGING.md).

## Project map

The tree below starts at `godot/`; other paths in this guide are relative
to `godot/` unless they start with `godot/` or `../`. For tasks by feature,
see [Where to change what](#where-to-change-what).

```text
godot/
  README.md                  # this guide: setup, commands, architecture, file ownership
  project.godot              # project config; main scene is scenes/menu.tscn
  open_editor.bat / play.bat # Windows launchers (bundled or PATH Godot)
  export_presets.cfg         # Windows Desktop + Linux release presets
  icon.svg / icon.ico        # project icon and Windows executable icon
  .gutconfig.json            # GUT discovery: tests/unit + tests/ui
  .gutcheck.json             # coverage instrumentation for scripts/
  scenes/
    menu.tscn                # campaign menu / title scene (entry point)
    main.tscn                # battle scene; root node runs scripts/main.gd
  data/
    cards.json               # canonical card database: 454 player + 862 enemy cards
    campaign.json            # The Shadow Road acts, encounters, powers and tokens
    battle_setup.json        # training encounter setup and enemy scripted power
    factions.json            # faction identities, crests and starter decks
    effect_costs.json        # effect price table used by the cost audit and tests
  art/
    shadow_road_title.svg    # illustrated title landscape
    forest_arena.svg         # illustrated battle clearing
    cards/*.svg              # 177 original card illustrations, one per art_key
  docs/
    ART_ASSET_PLAN.md        # asset sourcing/licences and card art design
    CARD_DESIGN.md           # card pool rules, checks and keyword status
    DESIGN_ARCHIVE.md        # retired powers, too-broken designs, parked ideas
    EFFECT_COST_DESIGN.md    # effect CV table, chassis values, upgrade formula
    FINISHER_DESIGN.md       # 6-cost finishers and crystal-economy probe results
    LIBRARY_RESEARCH.md      # evaluated libraries, addons and testing choices
    PRESENTER_ARCHITECTURE.md # battle presenter split and UI patterns
    PVE_ROGUELITE_PLAN.md    # Shadow Road structure, balance, camps and milestones
    RELEASE_PACKAGING.md     # export status and release packaging checklist
  scripts/
    main.gd                  # battle scene composition root: load, flow, results, layout/presenter wiring
    core/                    # rules and state; no Node UI, testable headlessly
      battle_engine.gd       # facade: state, flow, command stream, facade helpers
      battle_combat_resolver.gd   # attacks, damage/heal, consume-card powers
      battle_status_system.gd     # statuses, auras, durations, immunity
      battle_deployment_system.gd # moves, equipment, consume gating, targets
      battle_encounter_system.gd  # scripted enemy powers, tokens, warding hook
      battle_ai.gd           # enemy and simulation preparation AI
      battle_content.gd      # card + encounter validation shared with tests
      battle_model.gd        # Actor/Slot/side data, power/status constants
      campaign_session.gd    # campaign autoload/facade: run state, camps, saves, profile/run history
      card_explorer.gd       # pure Card Explorer player-pool filter/sort helper
      campaign_boss_dossier.gd # pure region boss dossier builder (powers, tips, key cards)
      campaign_encounter_builder.gd # temporary encounter/pool/scout builder
      campaign_draft_system.gd # temporary deterministic draft-offer helper
      campaign_pack_system.gd # temporary deterministic opening-pack generator
      campaign_run_log.gd    # bounded, versioned run-log persistence
      content_loader.gd      # JSON config loading and card-index validation
    ui/
      battle/                # battle scene views and presentation collaborators
        battle_presenter.gd  # composition root, facade and input signal wiring
        battle_interaction_controller.gd # selection/input/shortcuts/equip confirm/actions for main.gd
        battle_playback.gd   # queued engine command handlers, sync and signals
        battle_event_animator.gd # nested event/lunge/motion visuals and timing
        battle_board_view.gd # unit views, slot geometry and board tweens
        battle_hud_view.gd   # hand, totals, crystal and status HUD state
        battle_hand_view.gd  # fanned hand layout, hover lift and inspect signal
        battle_log.gd        # battle log widget and line wording
        battle_effects.gd    # shake, particles, floaters, banner, ghost/projectile helpers
        battle_result_overlay.gd # victory/defeat panel, stats and result buttons
        battle_error_screen.gd   # startup content-error screen
        battle_layout.gd     # shared layout constants, palette and pure UI helpers
        battle_screen_layout.gd # battle widget construction and placement for main.gd
        lane_slot.gd         # lane cell, click/drop signals and target glow
        unit_view.gd         # board monster view: stats, statuses, attached items
        forces_bar.gd        # wipeout meter (forces remaining) per side
        crystal_gem.gd       # crystal counter beside the hand
      campaign/              # title and campaign flow views
        campaign_menu.gd     # campaign controller: phase routing, actions and popups
        campaign_screen.gd   # RefCounted base for campaign screen builders
        campaign_home_screen.gd # home and run-end screen builders
        campaign_faction_screen.gd # faction picker builder
        campaign_route_screen.gd # route map, path fork pills, route power notes and enemy scout builder
        campaign_draft_screen.gd # recruit/bonus draft builder
        campaign_remove_screen.gd # deck-thinning/remove builder (deck plus reserve)
        campaign_camp_screen.gd # inter-act camp builder
        campaign_forge_screen.gd # Forge camp card picker
        campaign_explorer_screen.gd # home Card Explorer (discovery grey, filter/sort, paging)
        campaign_boss_dossier_screen.gd # region boss dossier (tabs, variants, power tips, key cards)
        campaign_profile_screen.gd # home Profile: totals, title, goals and recent run history
        campaign_widgets.gd  # shared labels, title actions, faction/camp/scout widgets
        route_map.gd         # animated act route with the ENTER prompt
        title_action.gd      # title menu command button
        title_backdrop.gd    # title landscape parallax and drifting motes
      cards/                 # card and keyword presentation shared by all screens
        card_view.gd         # draggable card button (symbols, drag payload, inspect)
        card_illustration.gd # procedural portrait drawn in the card frame
        card_art_library.gd  # SVG card art cache and overlay
        card_detail_popup.gd # full keyword/equipment explanation popup
        card_tilt.gdshader   # subtle tilt shader for card views
        keyword_symbols.gd   # keyword metadata, explanations, active/value rules
        keyword_icon_drawer.gd # icon-key mapping and code-drawn keyword shapes
        keyword_icon.gd      # one drawn keyword symbol control
        keyword_strip.gd     # compact symbol row for cards and unit panels
      common/                # shared widgets, audio and theming
        battle_table.gd      # shared illustrated arena backdrop (battle + campaign menu)
        faction_emblem.gd    # code-drawn faction crest medallions
        playback_settings.gd # battle speed, monster stats size and sound dialog
        sfx.gd               # procedural sound effects (no audio assets)
        ui_factory.gd        # Theme and widget builders (styleboxes, labels, buttons)
  tests/
    unit/                    # GUT rules/data suites
      test_battle_engine.gd  # economy, combat, statuses, powers
      test_content.gd        # loader validation and setup/deck integrity
      test_campaign_session.gd # faction start, route, saves, drafts, camps
      test_campaign_encounters.gd # encounter pools, limits and boss flags
      test_card_explorer.gd  # Card Explorer filters, counts, faction/crystal sort
      test_card_art.gd       # every art_key has valid SVG; loader/overlay fallback
    ui/                      # GUT scene/UI suites
      test_main_scene.gd     # content errors, shortcuts, drag guards, campaign routing
      test_battle_presenter.gd # playback, board/HUD collaborators, facade wiring
      test_battle_layout.gd  # hand fan fit, hover clearance, route map prompt
      test_battle_effects.gd # shake, particles, floaters, banner, ghosts/projectiles
      test_ui_components.gd  # hand view, result overlay, error screen, bars/map/settings
      test_drag_drop.gd      # configure, drag payload, click-to-move
      test_equipment_view.gd # equipped item banner on unit panels
      test_campaign_factions.gd # crests, starter decks, picker, explorer and camp UI
      test_crystal_gem.gd    # crystal value, font fit, bounds
      test_sfx.gd            # synthesized sounds and persisted toggle
      test_faction_borders.gd # faction border colours, labels, arena backdrop
      test_keyword_symbols.gd # keyword symbols, explanations, popup, unit panel
      test_keyword_ui_wiring.gd # hand/draft popup and battle log panel wiring
    support/                 # shared fixtures (not discovered by GUT)
      content_test.gd        # GUT base that loads starter cards/setup for suites
      support.gd             # content fixture, card builder and probe deck helpers
      true_power.gd          # True Power deck strength and enemy value ladder rules
      ui_support.gd          # shared UnitView and battle UI fixtures
      campaign_support.gd    # snapshot/restore CampaignSession around UI tests
      support_draw_probe.gd  # helper that draws every keyword symbol
    simulations/             # headless scripts run with `-s` (not GUT tests)
      balance_sim.gd         # AI-vs-AI balance simulator (mono, crafted, p2w)
      campaign_sim.gd        # campaign bot (smoke and full balance modes)
      economy_probe.gd       # crystal-flow and finisher-cost probe
      power_probe.gd         # True Power ladder probe: max 10M+10I enemy, value ladder
      sixth_monster_probe.gd # 5M+5I -> 6M+6I brute-force step probe per enemy monster
      equipment_swap_probe.gd # equal-cost enemy equipment swap probe in fixed 5M+5I
      starter_size_probe.gd  # Act I starter-size probe: speed, variance, clear rate
  tools/
    checks/                  # local/CI quality gates and card-cost audit
      run_checks.py          # duplicate/sanity checks, plus GUT + coverage with --tests
      run_gut.py             # headless GUT runner; --test/--name filter suites or tests
      check_duplication.py   # duplicate file/function/block gate
      check_godot_sanity.py  # project/scene/resource/JSON/art/convention checks
      check_gdscript_parse.py # optional gdparse syntax parse (same files as CI)
      check_changed_coverage.py # 80% changed-line gate from coverage.lcov
      effect_cost.py         # shared CV math (build_cv, effective_cost, upgrade_cost)
      effect_cost_audit.py   # card cost audit against data/effect_costs.json
    art/                     # SVG generators
      generate_menu_art.py   # title landscape -> art/shadow_road_title.svg
      generate_battle_art.py # battle clearing -> art/forest_arena.svg
      generate_card_art.py   # card illustrations -> art/cards/<art_key>.svg
      artgen/                # storybook vector motif package used by card art
    release/                 # export and packaging helpers
      export_builds.sh       # raw Windows/Linux export -> dist/
      package_release.py     # versioned archives, rcedit metadata, SHA256SUMS
        godot_binary.py        # shared binary lookup and isolated userdata for Python tools
    run_godot.py           # cross-platform Godot runner wrapper (same lookup as .bat)
    run_godot.bat          # shared Windows launcher (bundled, GODOT_BIN or PATH)
../devtools/               # debugging tools, not part of the game or the export
  balance_lab.py           # parallel balance runner: data patches, logs, summary, clean
  jobs.example.json        # sample jobs file for balance_lab.py
  runs/                    # generated run folders (Git-ignored; `clean` deletes them)
```

Coverage: `.gutcheck.json` instruments all scripts under `godot/scripts/`
(test files and addons are excluded) and enforces an 80% line gate on the
whole instrumented set. `make godot-coverage` also runs
`tools/checks/check_changed_coverage.py` to check that at least 80% of changed
executable lines are covered in every changed file and in total. The
pre-commit and pre-push hooks run this gate automatically. Override the
comparison base with `make godot-coverage COVERAGE_BASE=<commit>`.

Campaign simulation: `tests/simulations/campaign_sim.gd` is a headless campaign bot. It
plays real `CampaignSession` runs with the battle AI on both sides and no
scene, window or animation, so a full campaign can be smoke-tested in
seconds. From the repo root run `make godot-campaign-sim` (default: one run
per faction), or run
`python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/campaign_sim.gd -- --faction all --runs 1`.
To run many `campaign_sim.gd` (or other simulator) variants at the same time with
`godot/data/` overrides, use `python3 devtools/balance_lab.py run <jobs.json>` from the
repo root. It copies data per job, sets `MB_DATA_DIR` (data folder) and `MB_USERDATA`
(private `user://` folder) for each task, writes logs under `devtools/runs/<run-id>/`
and never edits the real data files. See
[`../README.md`](../README.md#balance-testing-and-debugging-devtools).
The default `--mode smoke` shortens each enemy deck to 1 monster, removes
its items and scripted power, so every node is reached quickly for logic
checks (not a balance result). `--mode full` uses the real encounter and
fails on a loss.
Other options: `--faction all|war|fortune|balance|nature|chaos`, `--runs N`,
`--seed N`, `--duo cycle|solo` (starter opening: `cycle` picks a partner faction
for each run and evens out all four partners per primary; `solo` runs the old
mono-faction starter), `--draft pick|skip|random` (skip also thins the deck and
keeps a small deck, so a campaign can still lose; `random` picks a seeded random
legal card from your starter faction tabs, or the primary tab only with
`--probe mono-draft`), `--bonus N`, `--elite-extra N`,
`--reward-every N`, `--camp rest|recruit|crystal|forge|cycle`, `--route
first|seeded|alternate` (main route, seeded fork pick, or alternate branch),
`--min-clear N` (exit 0 only when at least N% of campaigns clear; exit 1
otherwise), `--verbose` for one line per battle with the resolved variant name,
and `--stats 1` for a per-node variant win/loss summary at the end. `cycle`
uses Forge, Crystal, then Recruit across the three camps; Rest stays available
through `--camp rest` and the camp screen. The script drives the session
through its public phase and reward APIs, prints battles, wins, losses, rounds,
camp choices and elapsed time, reloads the save file into a fresh session to
check it, and exits non-zero on a logic error or a failed gate. On the current
data, the fixed-seed gate
`--mode full --opening starter --faction all --runs 10 --seed 20261219 --route seeded --camp cycle --min-clear 5`
(50 campaigns) clears 4/50 campaigns (8.0%) and wins 499/545 battles (91.6%,
46 losses), 7,445 rounds; CI runs this gate. `--camp forge` over 50 seeded
campaigns on seed 20261224 clears 2/50 (4.0%). The bot stops at the first loss.
Before this camp balance pass, the latest 400-campaign Standard audit
(`--camp cycle --draft pick`, seeds 20261219-20261222) cleared 17/400 campaigns
(4.25%) with 3373/3756 battle wins (89.80%); regular skirmish losses sit on the
5/6/7/8/9/10/11/12/15% ladder. The Crystal camp now grants +2 starting crystals
and the Forge/Crystal/Recruit cycle restores the seed-20261219 gate to 4/50
(8.0%). See [`docs/PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md) for camp
policy probes, branching route and Forge results, and balance history.

Balance simulation: `tests/simulations/balance_sim.gd` runs headless AI-vs-AI games with
mono-faction decks (both sides use the battle AI). From the repo root run:
`python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/balance_sim.gd -- --seeds 20 --deck-mode random`
`random` draws a fresh deck each game and is the primary faction sample;
`--deck-mode fixed` plays one hand-picked example deck per faction (illustrative
only, not a balance estimate). Mono decks use faction-specific gear only
(neutral all-kind gear is excluded). The script prints faction win rates,
head-to-head results, side bias, and the fixed deck lists.

Deck-building check: `--deck-mode crafted` plays the hand-built `CRAFTED_DECK`
(Balance magic core: two copies each of its five chosen monsters, Staff Of
Flight x2, Ebony Staff, Armor Of Darkness x2, Potion and Dragon'S Tear) against
fresh random mono-faction decks from both side assignments. Random decks sample
10 distinct monsters, 3 random equips and 2 random armors from the faction
pool, so crafted's 2-copy limit and chosen gear are the deckbuilding edge. Run:
`python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/balance_sim.gd -- --seeds 100 --deck-mode crafted`.
On the current card data and default base seed, `--seeds 100` gives 81.0%
same-faction (162W-38L, 1 timeout) and 89.2% against all random mono-factions
(892W-108L, 7 timeouts); the mode exits non-zero if the same-faction winrate
is not above 50%. The fixed
example decks are not optimized lists; crafted mode is the hand-built-vs-random
check.

Crystal-economy probe: run
`python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/economy_probe.gd -- --seeds 25`
to print per-round crystal buckets for cheap and random decks,
the Sabershark comparison, and cost-5/6/7 boss castability. See
`docs/FINISHER_DESIGN.md` for the results and the implemented per-faction
6-cost finishers.

True Power probe: `tests/simulations/power_probe.gd` measures real deck strength
without reading card rarity or score. The max enemy deck fills 10 monsters + 10
items with balanced combat-stat/cost picks (`DECK_COST_WEIGHT = 0.25`). Enemy
value runs 0..100 (`0, 17, 33, 50, 67, 83, 100`): value 0 is a 4M+4I cut of the
same max deck, each step adds one monster and one item, and value 100 is the
full 10M+10I deck. True Power is the win rate in AI-vs-AI battles against a
fixed five-deck benchmark (one mono-faction 7M+7I enemy deck per faction), with
both sides played. Run
`python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/power_probe.gd -- --seeds 12 --battle-seeds 40`
(`--seeds` and `--battle-seeds` are seeds per side, `--base-seed N` changes the
base seed). On the current data with `--seeds 20 --battle-seeds 50`, the value
ladder True Power is 0.0%, 18.5%, 29.5%, 52.0%, 69.5%, 76.0%, 87.0% from value
0 to 100. Balance starter has True Power 62.5%; it wins 98% vs value 0, 85% vs
17, 58% vs 33, 54% vs 50, 12% vs 67, 7% vs 83, and 6% vs 100 directly. Its
equivalent enemy value is 51.6/100 by direct 50% win rate and 60.2/100 by True
Power match. A 60-seed basis run gives 0.0%, 18.8%, 31.2%, 55.0%, 72.5%, 74.0%,
87.3% and Balance starter 63.5%. Enemy Eagle Archer and Admiral Eagle copies
are capped at Rally 2, the L4 Hexed Admiral `110074` (formerly Admiral Eagle)
caps Charge at 2 and has Hexed (magic attacks deal double damage to it), and
Aeon L4 costs 3, has Unhealable (no healing) and has no Mshield (removed in
the latest pass). Aeon L4 cost 3 moved it out of
the Chaos benchmark and Bloglodyte L4 `150024` took its place, which raises all
True Power values versus the old benchmark. Hexed Admiral L4 `110074`, Eagle
Archer L4 `110194` and Aeon L4 `150154` are `elite`-reserved: random campaign
pools skip them, e4 elites field both L4 eagles and the s4 final boss fixed
deck includes Aeon L4; True Power keeps them in its ladder pool. Six enemy
equipment cards are also `elite`-reserved from the equal-cost 5M+5I swap pass:
Shield `220172`, Rock Armor `220252`, Short Bow `320022`, Crossbow `320242`,
Molten Crossbow `320301` and Staff of Flight `350252`. The s4 Fangmaster Vex
final deck fields the five Fortune items and s3 Blue Dragon already fields Staff
of Flight.
The `c4` alternate Lazydragon now matches Ember Colossus's 7-creature + 4-item
shape (`supportValueBudget` 800, `maxMonsters` 7) with level-1 items Light Tiara
`22018`, Captains Shield `22021`, neutral Wooden Bracers `26029` and Crossbow
`32024`; its 400-campaign losses rise from 4/164 (2.4%) to 19/164 (11.6%).
Shield `220172` and Rock Armor `220252` now have no durability and carry
Decay 1 (`Shield 2 · Mshield 1 · Decay 1`); Decay is a value keyword that
destroys its equipped item after the stated number of turns counted at the start
of its controller's preparation. Decay 1 protects for one round (the opponent's
next turn), then breaks at the start of its controller's next preparation. The
Fortune True Power benchmark replaces Rock Armor
with Metal Cap `220022`, so compare True Power values only within runs from the
same benchmark. On the
300-seed 6M+6I elite screen Hexed Admiral L4 is 48.3% (52.9% before Hexed), Aeon
L4 is 53.4% (59.9% before Mshield removal); Eagle Archer L4 is 60.6% and the
base is 16.9%. See `docs/TO_UPDATE_LIST.md` sections 9-14.
Monster combat
rating prices Rally exponentially (0.35 * (2^Rally - 1)) while item rating
stays linear. See `docs/TO_UPDATE_LIST.md` for the top-10 outlier pass, Eagle
Rally pass, Aeon cost and Charge follow-up, elite reservation and comparison,
elite weakness keyword pass, Aeon L4 Mshield removal, equal-cost equipment swap
pass, Elite-vs-Boss comparison pass, Disease rule check, fixed-deck basis and brute-force list. This
is a simulation probe; the campaign wiring above is separate from the probe.
Each result prints
timeouts and average rounds. A timeout is the engine's round-50 rule: the player
wins by outnumbering the enemy or tying (survived), while fewer monsters loses
the encounter and offers **Retry encounter** in a campaign. Timeouts are counted
in the win rate and show `Time limit reached` in the battle result. Direct win rates
can move up or down between rungs because matchups are not
transitive; True Power is the ladder rating. Seed count changes the estimate,
so use more seeds for stable readings.

Starter-size probe: `tests/simulations/starter_size_probe.gd` plays Act I (w1..w5)
with smaller subsets of the real starter deck and the same seeds/partners, using
duo cycle by default or `--duo solo`. It prints Act I clear rate, first-three
clear rate, round mean/SD/P90, timeouts and rounds to clear. Run:
`python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/starter_size_probe.gd -- --seeds 20`
(`--sizes 5x5,6x6,7x7,8x7,9x7,10x7`, `--trim prefix|score`, `--faction F`,
`--base-seed N`). Before the 2026-12-24 W4 Vanguard / W5 seeded boss pass, with
20 runs per faction (100 runs, duo cycle, prefix trim), Act I clear rate is 41% at 5M+5I, 64% at 6M+6I, 72% at
7M+7I, 75% at 8M+7I, 77% at 9M+7I and 92% at the full 10M+7I starter.
Rounds to clear the first three fights stay at 23.4-24.8 for every size, and
Act I clear rounds stay at 45.0-48.9, so smaller starts do not make wins
faster. They add losses, long stalls and timeouts: Act I clear-round SD is
12.7-17.1 for cuts vs 11.0 for the current starter, and 7M+ cuts have P90 69-81
vs 59. Solo gives the same pattern (33% / 62% / 92% for 5M+5I / 7M+7I /
10M+7I). The alternate score trim (keep the highest-score solo/primary cards)
gives the same 20-seed result: Act I clear 54% / 70% / 75% / 92% for 5M+5I /
7M+7I / 8M+7I / 10M+7I, with clean first-three rounds 23.3-23.8 and Act I clear
rounds 45.0-47.3. The probe also prints per-faction clear rates. It measures
Act I only; later acts and smaller enemy decks are not tested. Keep the 10M+7I
starter; trimmed decks are test subsets, not proposed live starters.

Mr. Pay to Win check: add `--deck-mode p2w --p2w-deck all --opponents random`
(or `--opponents fixed`) to play the legendary two-faction decks against the
mono field from both sides. Decks: `all_legendary` (Balance + War, only epic
cards, up to 2 copies), `legendary_core` (one copy of each unique Balance + War
legendary monster plus strong fillers), and `war_fortune` (all-legendary War +
Fortune weapon deck). The report includes the same-seed mono baseline and
non-timeout win rates; add `--baseline 0` to skip the baseline run.

## Reuse before you write

Search this table and the codebase before adding a function or file. If the
logic already exists, call the existing helper instead of copying it.

| Need | Shared helper |
|---|---|
| Labels, panel styles, theme, faction colours/names, card type names | `scripts/ui/common/ui_factory.gd` (`quiet_label`, `action_button`) |
| Hand fan math, palette constants, playback/result/error helpers | `scripts/ui/battle/battle_layout.gd` |
| Fanned hand widget: four card slots, hover lift and inspect signal | `scripts/ui/battle/battle_hand_view.gd` |
| Battle presentation facade, input signals, shared speed and public fields | `scripts/ui/battle/battle_presenter.gd` |
| Battle selection/input state, shortcuts, equip confirmation and action routing | `scripts/ui/battle/battle_interaction_controller.gd` |
| Battle command queue, command handlers, sync and playback signals | `scripts/ui/battle/battle_playback.gd` |
| Nested attack event/motion visuals, lunge state and event timing | `scripts/ui/battle/battle_event_animator.gd` (`playback.animator`) |
| Battle board unit views, slot geometry, spawn/kill/compact/shift tweens | `scripts/ui/battle/battle_board_view.gd` |
| Battle HUD state/render: hand, totals, crystals, status | `scripts/ui/battle/battle_hud_view.gd` |
| Battle log widget, 8-line cap and line wording | `scripts/ui/battle/battle_log.gd` |
| Campaign run state, save/reload, camps, discovery and session facade | `scripts/core/campaign_session.gd` |
| Card Explorer player-pool filter/sort (factions, neutral, dual, crystal) | `scripts/core/card_explorer.gd` |
| Region boss dossier data (elites, bosses, variants, powers, tips, key cards) | `scripts/core/campaign_boss_dossier.gd`, `campaign_boss_dossier_screen.gd` |
| Seeded encounter decks, pool legality and enemy scout preview | `scripts/core/campaign_encounter_builder.gd` (`CampaignEncounterBuilder`) |
| Deterministic draft offers, copy limits and neutral cadence | `scripts/core/campaign_draft_system.gd` (`CampaignDraftSystem`) |
| Campaign menu controller, phase routing and screen builders | `scripts/ui/campaign/campaign_menu.gd`, `campaign_*_screen.gd` |
| Shared campaign widgets, enemy scout panel, faction cards/tabs | `scripts/ui/campaign/campaign_widgets.gd` |
| Battle feedback: shake, particles, floaters, action cues, banner, ghost/projectile | `scripts/ui/battle/battle_effects.gd` |
| Result overlay, stats and primary/menu signals | `scripts/ui/battle/battle_result_overlay.gd` |
| Enemy/simulation preparation AI | `scripts/core/battle_ai.gd` (`prep`) |
| Battle facade, state and command stream | `scripts/core/battle_engine.gd` (`start`, `handle_*`, `take_commands`) |
| Combat resolution: attacks, damage/heal, consume-card powers | `scripts/core/battle_combat_resolver.gd` (`BattleCombatResolver`) |
| Statuses, auras, durations and immunity | `scripts/core/battle_status_system.gd` (`BattleStatusSystem`) |
| Deployment, equipment, consume gating, legal targets | `scripts/core/battle_deployment_system.gd` (`BattleDeploymentSystem`) |
| Scripted enemy powers, tokens and Warding hook | `scripts/core/battle_encounter_system.gd` (`BattleEncounterSystem`) |
| Card + encounter validation | `scripts/core/battle_content.gd` (`validate_content`) |
| Keyword metadata, explanations, values, merged powers, status rows | `scripts/ui/cards/keyword_symbols.gd` (`merge_powers`, `status_items`) |
| Keyword/status icon mapping and vector drawing | `scripts/ui/cards/keyword_icon_drawer.gd` (`KeywordSymbols.icon_key`/`draw_icon` facade) |
| Card/unit detail popup lifecycle | `scripts/ui/cards/card_detail_popup.gd` (`open`, `replace`, `replace_owned`, `dismiss`) |
| SVG card art loading, cache and overlay | `scripts/ui/cards/card_art_library.gd` |
| Card type/status constants and deterministic shuffle | `scripts/core/battle_model.gd` (`shuffle_in_place`) |
| JSON game data loading and validation | `scripts/core/content_loader.gd` |
| Content fixture, test card builder, probe deck helpers, file cleanup | `tests/support/support.gd` |
| Save/restore campaign autoload state in UI tests | `tests/support/campaign_support.gd` |
| Effective cost math; art palette/geometry helpers | `tools/checks/effect_cost.py`; `tools/art/artgen/common.py` |
| GUT suite content base; unit panel and battle UI fixtures | `tests/support/content_test.gd`; `tests/support/ui_support.gd` |

The presenter split and its composition rules are described in
[`docs/PRESENTER_ARCHITECTURE.md`](docs/PRESENTER_ARCHITECTURE.md).

Rules:
- Run `git grep "func name"` or read the table before writing a helper that
  looks general; put shared logic in the owner module from this table.
- Keep content values in `data/*.json`, not copied into GDScript.
- `make hooks` enables `.githooks/pre-commit` (staged duplicate + sanity
  check, GUT, and 80% staged changed-line coverage via
  `tools/checks/run_checks.py --staged --tests`) and `.githooks/pre-push` (full
  scan + GUT + 80% committed changed-line coverage for the whole pushed
  range). Pre-commit refuses unstaged/untracked changes under `godot/`;
  pre-push requires a clean `godot/` tree and refuses to check a branch
  that is not checked out. Set `COVERAGE_BASE=<commit>`, `PYTHON`, or
  `GODOT_BIN` if needed.
- New code that copies an existing block, function body, or production
  function name fails pre-commit, and the full scan also rejects copied
  4-line blocks across files. Mark a real intentional duplicate with
  `# dup-ok: <reason>` above it, or as the first
  line inside a function to exempt that function.
- Add nested event/motion visuals and tween timing to `battle_event_animator.gd`, command
  handlers to `battle_playback.gd`, selection/input/equip-confirm behavior to
  `battle_interaction_controller.gd`, campaign encounter/draft rules to their session
  helper, campaign layouts to `campaign_*_screen.gd` builders over `campaign_widgets.gd`,
  and icon drawing to `keyword_icon_drawer.gd`.
- Run `make godot-sanity` before a manual commit if hooks are not enabled.

### GDScript conventions

`check_godot_sanity.py` enforces these rules on production scripts:

- Every production function in `godot/scripts/` declares an explicit return
  type (`-> void`, `-> int`, etc.), including `static func` helpers.
- Access typed properties and methods directly (`sprite.tint = color`,
  `obj.run()`), not through string names (`.set("tint", ...)`, `.call("run")`).
  Bind callbacks with direct `Callable` references instead of
  `Callable(self, "method")`.
- Connect and emit signals through Signal references
  (`button.pressed.connect(on_pressed)`), not string signal names.
- `load()`, `preload()` and `ResourceLoader.load()` take literal `res://`
  paths so resources are checked by the sanity scanner; pass data paths to
  `content_loader.gd`.
- Core rule scripts in `scripts/core/` extend `RefCounted` and do not depend
  on nodes. `campaign_session.gd` (the `CampaignSession` autoload) is the one
  exception, because it stores run state and signals between scenes.

Recommended patterns (not auto-checked):

- Put shared rule constants at the top of the owning core script
  (`BREAKER_ARMOR_MULTIPLIER` and `COUNTER_DAMAGE_RATIO` in
  `battle_combat_resolver.gd`; `OVERGROWTH_DOUBLE_ROUND` and `OVERGROWTH_MAX_SAPLINGS`
  in `battle_encounter_system.gd`; deck/pool/scout tunables in
  `campaign_encounter_builder.gd`, draft cadence/copy limits in
  `campaign_draft_system.gd`, route power notes in `campaign_route_screen.gd`) and
  reuse them instead of repeating literals or seed formulas. UI layout and palette
  constants stay in `battle_layout.gd`; card type names come from `Model.TYPE_*`. Use
  `CampaignSession.battle_seed(run_seed, node_index)` for campaign battle seeds so the
  session, UI and simulator stay in sync.


## Design boundaries

- Rules stay in `scripts/core/` with **no Node dependencies** so they are
  testable headlessly. All core scripts extend `RefCounted`; the only core
  autoload is `campaign_session.gd`, which owns cross-scene run state and
  save/load signals. `battle_engine.gd` is a pure facade and state machine driven by
  input commands and returning UI command packets; it delegates status, combat,
  deployment and encounter rules to temporary `RefCounted` collaborators (ADR-0006),
  and campaign encounter/draft rules to temporary helpers `campaign_encounter_builder.gd`
  and `campaign_draft_system.gd` (ADR-0007). AI (`battle_ai.gd`) and validation
  (`battle_content.gd`) are separate helpers around that state machine.
- Main scene scripts stay thin composition roots: `main.gd` owns content
  loading, lifecycle, settings/results and presenter/layout wiring; selection, shortcuts
  and action routing live in `BattleInteractionController`, and layout construction lives
  in `battle_screen_layout.gd`. Campaign log persistence lives in the `RefCounted`
  helper `campaign_run_log.gd`; `campaign_menu.gd` routes phases over
  `campaign_*_screen.gd` builders and `campaign_widgets.gd`, which call menu
  action/lifecycle methods and never mutate run state. Keyword metadata lives in
  `keyword_symbols.gd`; icon drawing lives in `keyword_icon_drawer.gd`.
- UI (`scripts/ui/`, `main.gd`) never decides outcomes — it sends intents to
  the engine and animates what the engine emits. Every playback ends with a
  sync from engine state; nested event visuals and all tween timing stay in
  `battle_event_animator.gd` and never mutate engine state.
- Campaign tests and tools use the public session API (`phase()`,
  `current_node()`, `draft_offers_for()`, `enemy_deck_for()`,
  `decline_reward()`, `open_bonus_draft()`, `camp_after_node()`) instead of
  reaching into run or draft internals.
- Content is data: cards come from `data/cards.json`; encounters from
  `battle_setup.json`. The runner does not hardcode card ids.
