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
card or skip to remove a card from your deck. After each Act I–III boss
victory draft, an inter-act camp offers **Rest** (remove up to two cards),
**Recruit** (bonus recruit draft) or **Crystal** (+1 starting crystal for the
rest of the run). The active run log is written to `user://run_log.json`
and is replaced whenever a new campaign starts. See
[`PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md).

## Start here

New to the codebase? Follow this path:

1. **Play it:** open `godot/` in Godot 4.7.x (or run `godot/open_editor.bat`)
   and press **F5**. `scenes/menu.tscn` is the main scene.
2. **Run the checks:** from the repo root, run `make godot-test` or
   `python3 godot/tools/checks/run_checks.py --tests`. See [Commands](#commands).
3. **Follow one battle:** `scenes/main.tscn` -> `scripts/main.gd` (composition
   root) -> `scripts/ui/battle/battle_presenter.gd` ->
   `scripts/ui/battle/battle_playback.gd` -> `scripts/core/battle_engine.gd`.
4. **Follow the campaign:** `scripts/ui/campaign/campaign_menu.gd` ->
   `scripts/core/campaign_session.gd`; saves are `user://shadow_road.json` and
   the run log is `user://run_log.json`.
5. **Pick your task:** use [Where to change what](#where-to-change-what) and the
   [Project map](#project-map) below, and check
   [Reuse before you write](#reuse-before-you-write) before adding a helper.

The short repository overview is in the root [`README.md`](../README.md#repository-map).

## Where to change what

| Task | Start here | Checks and docs |
|---|---|---|
| Card stats, text, costs or art keys | `data/cards.json` | cost audit, unit content/card-art tests |
| Card rules or battle flow | `scripts/core/battle_engine.gd` | `tests/unit/test_battle_engine.gd`; keep core Node-free |
| Battle scene wiring or input | `scripts/main.gd`, `scripts/ui/battle/battle_screen_layout.gd` | `tests/ui/test_main_scene.gd` |
| Battle presentation or animation | `scripts/ui/battle/` (`battle_presenter.gd`, `battle_playback.gd`, views) | `tests/ui/test_battle_*.gd`; `docs/PRESENTER_ARCHITECTURE.md` |
| Campaign progression, saves, drafts, camps | `scripts/core/campaign_session.gd`, `campaign_run_log.gd` | `tests/unit/test_campaign_*.gd`; `docs/PVE_ROGUELITE_PLAN.md` |
| Campaign menu, route map, title backdrop | `scripts/ui/campaign/` | `tests/ui/test_campaign_factions.gd` |
| Card faces, keyword symbols, card art | `scripts/ui/cards/` | UI keyword tests, `tests/unit/test_card_art.gd` |
| Shared widgets, backdrop, SFX, theme | `scripts/ui/common/` | `tests/ui/test_ui_components.gd`, `test_sfx.gd` |
| Encounter definitions | `data/battle_setup.json`, `data/campaign.json` | `tests/unit/test_campaign_encounters.gd` |
| Factions and starter decks | `data/factions.json` | unit campaign tests, `tests/ui/test_campaign_factions.gd` |
| Card illustrations or backdrops | `tools/art/generate_*.py`, output in `art/` | `make godot-test`; `docs/ART_ASSET_PLAN.md` |
| Balance numbers and probes | `tests/simulations/` | simulation sections below; `docs/FINISHER_DESIGN.md` |
| Release builds and packaging | `tools/release/` | `docs/RELEASE_PACKAGING.md` |
| Tests and fixtures | `tests/unit/`, `tests/ui/`, `tests/support/` | `tests/simulations/` are headless bots, not GUT tests |

## Run

Open this directory in Godot **4.7.2** (4.7.1 also works) and press F5 to
open the main menu.
Choose New campaign to enter The Shadow Road, or Training battle to open the
standalone encounter. Campaign progress and recruit choices are saved locally.
A new campaign starts with the faction picker: five crests explain each
faction's identity (War, Fortune, Balance, Nature, Chaos) and choosing one
starts a full 10-creature, 7-item starter deck in that faction's colours. The
first two creatures and two items become your first battle hand. After a win,
the recruit screen lets you switch between all five factions to compare their
offer before taking a card; offers always include a creature and an item from
that faction and never offer a third copy of a card already in your deck.
Skipping the recruit lets you remove one card from your deck instead, and the
recruit screen shows the next encounter's act and faction. After the Act
I–III boss drafts, the camp screen offers Rest, Recruit or Crystal before
the next act begins. Campaign saves stay in `user://shadow_road.json`; the
current run log stays in `user://run_log.json` and a new campaign deletes
the previous log.
The final boss runs under the wipeout rules with its wipeout-compatible `toll`
power (Umbral Toll drain and ECLIPSE Wraithguard). The deferred hero-health
phase and its decision criteria are documented in
[`PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md#6-final-boss-decision-hero-health-phase). All card text is generated
from `data/cards.json`, and card illustrations
are original SVGs generated by `tools/art/generate_card_art.py` into `art/cards/`
(one per `art_key`, 177 keys covering both card pools). `CardArtLibrary` loads
and caches them at runtime over the procedural illustration, which remains the
fallback for any missing or broken art. No third-party assets are required.
The title landscape and battle forest clearing are illustrated SVG backdrops
painted by Python scripts (`tools/art/generate_menu_art.py`,
`tools/art/generate_battle_art.py`), and icons, effects and battle atmosphere stay
code-built. Free asset sources, licence rules and the intake checklist are in
[`docs/ART_ASSET_PLAN.md`](docs/ART_ASSET_PLAN.md).

Faction readability: every card, unit panel and equipment tab uses its card's
faction colour for the whole border (war red, nature green, balance purple,
chaos gold, fortune blue, neutral silver). The card face names the faction
next to the card type (e.g. `CREATURE · WAR`), unit panels show the faction on
the powers line, and attached equipment colours its tab by the item's faction.

Controls: click a hand card to select it, then click a glowing slot, or drag
the card from hand to a glowing slot · **Settings** sets battle speed and
toggles sound effects · **Space** ends the turn · **F** cycles battle speed
(the speed badge at the top shows the current rate) ·
**Sacrifice** arm-then-pick for immolation (pick a hand card or one of your
creatures) · **Esc** clears a selection · **N** starts a new training battle
and rematches from the result screen. After a campaign win, **Continue
campaign** opens the faction recruit screen; after a campaign loss it opens
the RUN ENDED screen, where **Retry encounter** returns to the route map.

Keyword symbols: card faces and unit panels show a compact symbol (and value)
for each keyword instead of spelling its name. Right-click a hand or draft
card, click a card in the equipment popup, or click the **?** button on a unit
panel to open the full keyword explanation. Card symbols are code-drawn, so no
external icon library or licence is needed.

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
godot --headless --path godot --import >/dev/null 2>&1

# run GUT tests headlessly (from the repo root; uses bundled/PATH Godot)
python3 godot/tools/checks/run_gut.py
# or: make godot-test

# enable the repository Git hooks once per clone
make hooks

# fast duplicate-code and Godot project sanity checks (no engine required)
make godot-sanity

# run GUT tests + check 80% line coverage on changed GDScript lines
make godot-coverage

# raw release builds only -> dist/ (needs Godot export templates)
./godot/tools/release/export_builds.sh
make export

# export, stamp Windows metadata, and build archives + SHA256SUMS
python3 godot/tools/release/package_release.py
make release

# static syntax check (no engine required)
find godot/scripts godot/tests -name '*.gd' -print0 | xargs -0 gdparse
```

`make godot-test` uses `tools/checks/run_gut.py`, which finds the bundled Windows
binary or `godot` on `PATH` (override with `GODOT_BIN`) and fails when GUT
reports a broken or ignored test script. `.gutconfig.json` discovers the GUT
suites in `tests/unit/` and `tests/ui/`; shared fixtures live in
`tests/support/`, and headless bots live in `tests/simulations/` (run with
`-s`, not discovered by GUT). CI runs the duplicate check,
Godot sanity checks, shell syntax checks, the same headless test runner,
short simulator smoke runs, and the 80% changed-line coverage check via
`.github/workflows/godot-test.yml`.
`check_changed_coverage.py` enforces 80% line coverage per changed file and
in total. The pre-commit hook diffs the staged index against HEAD; the
pre-push hook measures the whole pushed range from the merge-base with the
remote branch (or with `origin/main` for a new branch), so every pushed
commit is checked. Set `COVERAGE_BASE=<commit>` or `--base` to override.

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
    cards.json               # canonical card database: 440 player + 1,117 enemy cards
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
    EFFECT_COST_DESIGN.md    # effect CV table, chassis values, upgrade formula
    FINISHER_DESIGN.md       # 6-cost finishers and crystal-economy probe results
    LIBRARY_RESEARCH.md      # evaluated libraries, addons and testing choices
    PRESENTER_ARCHITECTURE.md # battle presenter split and UI patterns
    PVE_ROGUELITE_PLAN.md    # Shadow Road structure, balance, camps and milestones
    RELEASE_PACKAGING.md     # export status and release packaging checklist
  scripts/
    main.gd                  # battle scene composition root: load, flow, input, presenter wiring
    core/                    # rules and state; no Node UI, testable headlessly
      battle_engine.gd       # full battle rules state machine
      battle_ai.gd           # enemy and simulation preparation AI
      battle_content.gd      # card + encounter validation shared with tests
      battle_model.gd        # Actor/Slot/side data, power/status constants
      campaign_session.gd    # campaign autoload: run state, encounters, drafts, camps, saves
      campaign_run_log.gd    # bounded, versioned run-log persistence
      content_loader.gd      # JSON config loading and card-index validation
    ui/
      battle/                # battle scene views and presentation collaborators
        battle_presenter.gd  # composition root, facade and input signal wiring
        battle_playback.gd   # queued engine command playback and sync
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
        unit_view.gd         # board monster view: hp, statuses, attached items
        forces_bar.gd        # wipeout meter (forces remaining) per side
        crystal_gem.gd       # crystal counter beside the hand
      campaign/              # title and campaign flow views
        campaign_menu.gd     # title, faction picker, route map, recruit/camp/thinning screens
        route_map.gd         # animated act route with the ENTER prompt
        title_action.gd      # title menu command button
        title_backdrop.gd    # title landscape parallax and drifting motes
      cards/                 # card and keyword presentation shared by all screens
        card_view.gd         # draggable card button (symbols, drag payload, inspect)
        card_illustration.gd # procedural portrait drawn in the card frame
        card_art_library.gd  # SVG card art cache and overlay
        card_detail_popup.gd # full keyword/equipment explanation popup
        card_tilt.gdshader   # subtle tilt shader for card views
        keyword_symbols.gd   # keyword metadata, explanations and icons
        keyword_icon.gd      # one drawn keyword symbol control
        keyword_strip.gd     # compact symbol row for cards and unit panels
      common/                # shared widgets, audio and theming
        battle_table.gd      # shared illustrated arena backdrop (battle + campaign menu)
        faction_emblem.gd    # code-drawn faction crest medallions
        playback_settings.gd # battle speed and sound toggle dialog
        sfx.gd               # procedural sound effects (no audio assets)
        ui_factory.gd        # Theme and widget builders (styleboxes, labels, buttons)
  tests/
    unit/                    # GUT rules/data suites
      test_battle_engine.gd  # economy, combat, statuses, powers
      test_content.gd        # loader validation and setup/deck integrity
      test_campaign_session.gd # faction start, route, saves, drafts, camps
      test_campaign_encounters.gd # encounter pools, limits and boss flags
      test_card_art.gd       # every art_key has valid SVG; loader/overlay fallback
    ui/                      # GUT scene/UI suites
      test_main_scene.gd     # content errors, shortcuts, drag guards, campaign routing
      test_battle_presenter.gd # playback, board/HUD collaborators, facade wiring
      test_battle_layout.gd  # hand fan fit, hover clearance, route map prompt
      test_battle_effects.gd # shake, particles, floaters, banner, ghosts/projectiles
      test_ui_components.gd  # hand view, result overlay, error screen, bars/map/settings
      test_drag_drop.gd      # configure, drag payload, click-to-move
      test_equipment_view.gd # equipped item banner on unit panels
      test_campaign_factions.gd # crests, starter decks, picker and camp UI
      test_crystal_gem.gd    # crystal value, font fit, bounds
      test_sfx.gd            # synthesized sounds and persisted toggle
      test_faction_borders.gd # faction border colours, labels, arena backdrop
      test_keyword_symbols.gd # keyword symbols, explanations, popup, unit panel
      test_keyword_ui_wiring.gd # hand/draft popup and battle log panel wiring
    support/                 # shared fixtures (not discovered by GUT)
      content_test.gd        # GUT base that loads starter cards/setup for suites
      support.gd             # content fixture, card builder and probe deck helpers
      ui_support.gd          # shared UnitView and battle UI fixtures
      campaign_support.gd    # snapshot/restore CampaignSession around UI tests
      support_draw_probe.gd  # helper that draws every keyword symbol
    simulations/             # headless scripts run with `-s` (not GUT tests)
      balance_sim.gd         # AI-vs-AI balance simulator (mono, crafted, p2w)
      campaign_sim.gd        # campaign bot (smoke and full balance modes)
      economy_probe.gd       # crystal-flow and finisher-cost probe
  tools/
    checks/                  # local/CI quality gates and card-cost audit
      run_checks.py          # duplicate/sanity checks, plus GUT + coverage with --tests
      run_gut.py             # headless GUT runner (bundled or PATH Godot binary)
      check_duplication.py   # duplicate file/function/block gate
      check_godot_sanity.py  # project/scene/resource/JSON/art/convention checks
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
    run_godot.bat            # shared Windows launcher (bundled, GODOT_BIN or PATH)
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
per faction), or from `godot/` run
`godot --headless --path . -s res://tests/simulations/campaign_sim.gd -- --faction all --runs 1` (use your Godot 4.7.x binary or `GODOT_BIN`).
The default `--mode smoke` shortens each enemy deck to 1 monster, removes
its items and scripted power, so every node is reached quickly for logic
checks (not a balance result). `--mode full` uses the real encounter and
fails on a loss.
Other options: `--faction all|war|fortune|balance|nature|chaos`, `--runs N`,
`--seed N`, `--draft pick|skip` (skip also thins the deck and keeps a small
deck, so a campaign can still lose), `--bonus N`, `--elite-extra N`,
`--reward-every N`, `--camp rest|recruit|crystal|cycle`, and `--verbose`
for one line per battle. The script drives the session through its public
phase and reward APIs, prints battles, wins, losses, rounds, camp choices
and elapsed time, reloads the save file into a fresh session to check it,
and exits non-zero on a logic error or a lost campaign. On the current
data, `--mode full --runs 20` clears 21/100 campaigns and wins 1164/1243
battles (93.6%, 79 losses), 17,195 rounds; the bot stops at the first loss.
See [`docs/PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md) for camp
policy probes and balance history.

Balance simulation: `tests/simulations/balance_sim.gd` runs headless AI-vs-AI games with
mono-faction decks (both sides use the battle AI). From `godot/` run:
`godot --headless --path . -s res://tests/simulations/balance_sim.gd -- --seeds 20 --deck-mode random`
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
`godot --headless --path . -s res://tests/simulations/balance_sim.gd -- --seeds 100 --deck-mode crafted`.
On the current card data and default base seed, `--seeds 100` gives 81.0%
same-faction (162W-38L, 1 timeout) and 89.2% against all random mono-factions
(892W-108L, 7 timeouts); the mode exits non-zero if the same-faction winrate
is not above 50%. The fixed
example decks are not optimized lists; crafted mode is the hand-built-vs-random
check.

Crystal-economy probe: run `tests/simulations/economy_probe.gd` with
`-- --seeds 25` to print per-round crystal buckets for cheap and random decks,
the Sabershark comparison, and cost-5/6/7 boss castability. See
`docs/FINISHER_DESIGN.md` for the results and the implemented per-faction
6-cost finishers.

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
| Battle command queue, command handlers, lunge logic and event playback | `scripts/ui/battle/battle_playback.gd` |
| Battle board unit views, slot geometry, spawn/kill/compact/shift tweens | `scripts/ui/battle/battle_board_view.gd` |
| Battle HUD state/render: hand, totals, crystals, status | `scripts/ui/battle/battle_hud_view.gd` |
| Battle log widget, 8-line cap and line wording | `scripts/ui/battle/battle_log.gd` |
| Campaign run state, encounter decks, draft/skip/remove and save | `scripts/core/campaign_session.gd` |
| Battle feedback: shake, particles, floaters, action cues, banner, ghost/projectile | `scripts/ui/battle/battle_effects.gd` |
| Result overlay, stats and primary/menu signals | `scripts/ui/battle/battle_result_overlay.gd` |
| Enemy/simulation preparation AI | `scripts/core/battle_ai.gd` (`prep`) |
| Card + encounter validation | `scripts/core/battle_content.gd` (`validate_content`) |
| Keyword metadata, explanations, values, merged powers, status rows, icons | `scripts/ui/cards/keyword_symbols.gd` (`merge_powers`, `status_items`) |
| Card/unit detail popup lifecycle | `scripts/ui/cards/card_detail_popup.gd` (`open`, `replace`, `dismiss`) |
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
  (`BREAKER_ARMOR_MULTIPLIER`, `COUNTER_DAMAGE_RATIO`, `OVERGROWTH_DOUBLE_ROUND`
  in `battle_engine.gd`; deck, pool and seed tunables in `campaign_session.gd`)
  and reuse them instead of repeating literals or seed formulas. UI layout and
  palette constants stay in `battle_layout.gd`; card type names come from
  `Model.TYPE_*`. Use `CampaignSession.battle_seed(run_seed, node_index)` for
  campaign battle seeds so the session, UI and simulator stay in sync.


## Design boundaries

- Rules stay in `scripts/core/` with **no Node dependencies** so they are
  testable headlessly. All core scripts extend `RefCounted`; the only core
  autoload is `campaign_session.gd`, which owns cross-scene run state and
  save/load signals. `battle_engine.gd` is a pure state machine driven by
  input commands and returning UI command packets. AI (`battle_ai.gd`) and
  validation (`battle_content.gd`) are separate helpers around that state
  machine.
- Main scene scripts stay thin composition roots: `main.gd` owns content
  loading, flow, input and presenter wiring only; layout construction lives in
  `battle_screen_layout.gd`. Campaign log persistence lives in the
  `RefCounted` helper `campaign_run_log.gd`.
- UI (`scripts/ui/`, `main.gd`) never decides outcomes — it sends intents to
  the engine and animates what the engine emits. Every playback ends with a
  sync from engine state.
- Campaign tests and tools use the public session API (`phase()`,
  `current_node()`, `draft_offers_for()`, `enemy_deck_for()`,
  `decline_reward()`, `open_bonus_draft()`, `camp_after_node()`) instead of
  reaching into run or draft internals.
- Content is data: cards come from `data/cards.json`; encounters from
  `battle_setup.json`. The runner does not hardcode card ids.
