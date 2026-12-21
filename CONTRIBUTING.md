# Contributing

Conventions and expectations for humans and AI coding agents working on Monster Battle
CCG. Read this with [`ARCHITECTURE.md`](ARCHITECTURE.md) (primary technical reference),
[`GAME_DESIGN.md`](GAME_DESIGN.md), [`UI_DESIGN.md`](UI_DESIGN.md) and
[`godot/README.md`](godot/README.md) (commands, full project map and reuse table).

## 1. Before you change anything

1. Read the owning section in [`ARCHITECTURE.md`](ARCHITECTURE.md#3-systems-and-ownership)
   and find the file in the reuse table in
   [`godot/README.md`](godot/README.md#reuse-before-you-write).
2. Identify the **owning system** for the change. Do not implement a rule in UI, a card
   value in GDScript, or a campaign transition in a menu script.
3. Respect the **current** boundaries in §2 below. Implemented splits are described in
   ADR-0006 (engine rule collaborators), ADR-0007 (playback animator, campaign session
   helpers and campaign screen builders) and ADR-0008 (battle interaction controller and
   keyword icon drawer); remaining proposals in
   [`ARCHITECTURE.md`](ARCHITECTURE.md#10-current-architecture-vs-proposed-improvements)
   are not implemented. Do not add files claiming to be those systems without a scoped
   decision.
4. Check whether the change affects gameplay rules, system ownership/dependencies,
   setup/launch/testing commands or UI flow. Update only the authoritative document(s)
   listed in §7. Add an ADR only for a significant architectural decision.
5. Make the smallest change that satisfies the request. Do not refactor unrelated code,
   rename unrelated symbols or rewrite documentation that the change does not affect.

## 2. Architectural boundaries (hard rules)

- **Core rules are headless and Node-free.** Scripts in `godot/scripts/core/` extend
  `RefCounted` and use no scene tree or runtime tweens. Battle rules (`battle_*` scripts)
  are deterministic and use no wall clock; `campaign_run_log.gd` reads the system clock
  only for its `started_at` metadata. The single core `Node` is `campaign_session.gd`
  (the `CampaignSession` autoload required to persist between scenes).
  `check_godot_sanity.py` enforces the `RefCounted` rule for core scripts other than that
  autoload.
- **`BattleEngine` owns battle state and public decisions.** Mutations happen inside
  engine `handle_*` methods, its `RefCounted` rule collaborators, or engine helpers
  invoked by `BattleAI`; every state change appends `cmd_battle_*` commands through
  `_push()`. The engine owns the facade and command stream; put rule changes in the
  owning collaborator (ADR-0006) and never cache a collaborator on the engine. Randomness
  uses the engine's seeded `RandomNumberGenerator`. No UI code or new core helper may use
  global RNG/time for rules.
- **UI sends intents and renders outcomes.** `main.gd`, `battle_interaction_controller.gd`,
  `battle_presenter.gd`, `battle_playback.gd`, `battle_event_animator.gd`, views,
  `campaign_menu.gd` and the campaign screen/widget builders must not mutate engine
  actors/slots or decide outcomes.
  They call `engine.handle_*` / `get_place_slots` / `can_play` and render engine commands
  and state. Every playback ends with `_sync_from_engine()`; keep that catch-up
  authoritative.
- **Command handlers live in `BattlePlayback` only.** Add handling for new
  `cmd_battle_*` packets in `battle_playback.gd`; nested attack events and motion visuals
  belong in `battle_event_animator.gd`, and reusable visual helpers in
  `BattleBoardView`, `BattleHudView`, `BattleEffects` or `BattleLog`. Do not add new
  forwarding wrappers to `battle_presenter.gd` unless they preserve the facade used by
  `main.gd`/tests.
- **No new scene-changing side effects in core.** `CampaignSession` owns cross-scene run
  state and persistence behind its public methods; menu/battle scripts call those methods
  and `get_tree().change_scene_to_file(...)`.
- **Content stays in `godot/data/*.json`.** Do not copy card stats, encounter decks,
  faction starters or effect prices into GDScript (rule constants in the owning core
  script are the exception, e.g. `IMMOLATION`, `MAX_ROUNDS`, `KIND_ALL_FLAG`). Do not
  hardcode card ids in the engine or UI.
- **Reuse before writing.** Search existing helpers (the table in
  [`godot/README.md`](godot/README.md#reuse-before-you-write)) before adding a function or
  file. Shared layout/palette constants live in `ui/battle/battle_layout.gd`; theme/widget
  builders in `ui/common/ui_factory.gd`; shared campaign widgets in
  `ui/campaign/campaign_widgets.gd`; keyword metadata in
  `ui/cards/keyword_symbols.gd`, icon drawing in `ui/cards/keyword_icon_drawer.gd`;
  JSON loading in `core/content_loader.gd`; fixtures in `tests/support/`.
- **No new dependencies without a decision.** The runtime has no third-party framework;
  Godot plugins are the vendored GUT and GUTCheck addons (`godot/addons/`). Python tools
  use the standard library. A new addon, package or service requires a clear need and an
  ADR (or an explicit decision from the maintainer).
- **Implemented split boundaries stay behind their facades.** Engine rule
  collaborators (`StatusSystem`, `CombatResolver`, `DeploymentSystem`,
  `EncounterSystem`) stay temporary `RefCounted` helpers (ADR-0006); campaign
  encounter/pool/scout and draft rules live in temporary `RefCounted`
  `CampaignEncounterBuilder`/`CampaignDraftSystem` helpers behind `CampaignSession`
  (ADR-0007); nested playback animation and all tween timing live in
  `BattleEventAnimator` behind `BattlePlayback`; campaign layouts live in per-screen
  builders and `CampaignWidgets` behind `CampaignMenu`; battle selection/input/actions
  live in `BattleInteractionController` behind `main.gd`'s facade, and icon drawing in
  `KeywordIconDrawer` behind `KeywordSymbols` wrappers (ADR-0008). New rules/visuals
  belong in the owning helper; keep facade methods and payloads stable, and do not cache
  helpers. `BattleController`, full `BattleModel` ownership, `BattleEvents`, narrowing
  `BattleAI` and optional campaign session persistence/run-flow splits remain proposals;
  start one only as a scoped architectural change with an ADR and tests.

## 3. Naming and script organization

- **Files:** `snake_case.gd` (for example `battle_engine.gd`, `card_view.gd`). Scene
  files live in `godot/scenes/` named `menu.tscn`/`main.tscn`; scripts live under
  `godot/scripts/{core,ui/...}` matching their layer. Tests are `test_*.gd` under
  `godot/tests/unit/` or `godot/tests/ui/`; shared fixtures under `godot/tests/support/`;
  headless simulations under `godot/tests/simulations/`; tools under
  `godot/tools/{checks,art,release}/`.
- **Script dependencies:** preload scripts with typed constants and literal `res://` paths
  (`const BattleEngine = preload("res://scripts/core/battle_engine.gd")`). Do not use
  `class_name` for cross-script coupling unless necessary; follow the existing preload
  pattern. `load()`, `preload()` and `ResourceLoader.load()` must use literal `res://`
  paths so the sanity checker can verify them. Data file paths passed as variables go
  through `content_loader.gd`/`CampaignSession`.
- **Functions/methods:** `snake_case`, verbs or clear actions (`handle_attack`,
  `get_place_slots`, `_apply_card_powers`). Use a leading underscore for script-private
  helpers. Every production function in `godot/scripts/` must declare an explicit return
  type (`-> void`, `-> int`, `-> Dictionary`, ...), including `static func`.
- **Variables/constants:** `snake_case` variables; `UPPER_SNAKE_CASE` constants
  (`MAX_ROUNDS`, `STARTING_CRYSTALS`, `BREAKER_ARMOR_MULTIPLIER`, `SUPPORTED_POWERS`).
  Put shared rule constants at the top of the owning core script and reuse them (campaign
  pool/scout constants in `campaign_encounter_builder.gd`, draft cadence/copy limits in
  `campaign_draft_system.gd`); keep UI palette/layout constants in
  `battle_layout.gd`/`ui_factory.gd` and screen copy in the owning screen builder.
- **Signals:** `snake_case` event names; past-tense/completed notifications
  (`card_selected`, `hand_dropped`, `playback_finished`, `enter_requested`,
  `rate_changed`). Connect and emit through direct Signal references
  (`button.pressed.connect(on_pressed)`, `.connect(_handler)`, `signal.emit(...)`), never
  string names.
- **Data keys:** match the JSON schemas and existing engine vocabulary:
  card fields `id`, `type`, `pool`, `kind`, `kind_list`, `level`, `cost`, `hp`, `score`,
  `art_key`, `power_list`; powers `{"name", "value", "target_type", "type"}`; status and
  command names use the existing lowercase strings (`diseased`, `cmd_battle_move`).
  Reuse existing names rather than inventing synonyms.
- **Tests:** `test_<behavior>.gd` files; GUT methods `func test_<description>() -> void`.
  Put fixtures/shared setup in `tests/support/`, not duplicated in each suite. Keep
  `tests/support/` out of GUT discovery (`.gutconfig.json` includes only `unit/` and
  `ui/` with `include_subdirs: false`).
- **UI paths:** UI scripts live in `godot/scripts/ui/{battle,campaign,cards,common}/`;
  do not add a new top-level UI folder without a decision. Battle layout building stays
  in `battle_screen_layout.gd`; selection/input/actions stay in
  `battle_interaction_controller.gd`; command handlers stay in `battle_playback.gd` with
  nested event visuals and tween timing in `battle_event_animator.gd`; campaign screens
  are built by the `campaign/campaign_*_screen.gd` builders over `campaign_widgets.gd`,
  routed by `campaign_menu.gd`; keyword metadata stays in `keyword_symbols.gd` and icon
  drawing in `keyword_icon_drawer.gd`.

## 4. GDScript style and type rules

`godot/tools/checks/check_godot_sanity.py` enforces the following on production scripts
under `godot/scripts/`:

- **Explicit return types** on every function, including `static func`.
- **Direct member access:** use typed property/method/signal access (`sprite.tint = color`,
  `obj.run()`); do not use `.set("x", ...)`, `.call("run")`, `Callable(self, "method")`,
  or string-based `.connect("pressed", ...)` / `emit_signal("...")`.
- **Literal resource paths** for `load()`, `preload()` and `ResourceLoader.load()`.
- **Core rule scripts extend `RefCounted`** (except `CampaignSession` autoload).
- Files must not mix tabs and spaces, have duplicate top-level functions, merge conflict
  markers or Python syntax errors in tracked tools. Use **tabs** for GDScript indentation
  (match the existing files).
- CI also runs `gdparse` from `gdtoolkit` as a syntax-only parse of `godot/scripts` and
  `godot/tests`; run it locally with `python3 godot/tools/checks/check_gdscript_parse.py`
  (install steps and the full naming table are in
  [`godot/README.md#linting-formatting-and-naming`](godot/README.md#linting-formatting-and-naming)).
  The quick command reference is in the root
  [`README.md`](README.md#useful-scripts-and-commands).

Additional expectations (not all machine-checked):

- Add type annotations to parameters, return values and important variables where
  practical (`func _on_hand_dropped(hand_index: int, side: String, pos: int, uid: String) -> void`).
  APIs with dynamic dictionaries (cards, commands) remain explicit about dictionary
  shapes in comments/helpers rather than unchecked property access.
- Keep scripts focused. If a script grows a new responsibility, move it to the owning
  collaborator or propose an extraction; do not grow `battle_presenter.gd` into a second
  monolith (follow `godot/docs/PRESENTER_ARCHITECTURE.md`).
- UI tweens stay in code; do not introduce Resources or `AnimationPlayer` for ad-hoc
  visual state unless motion becomes authored data (decision recorded in
  `godot/docs/PRESENTER_ARCHITECTURE.md`).
- Preserve existing comments that explain non-obvious rule order, Lua parity or edge
  cases. Update comments when behavior changes; delete stale ones.

## 5. Dependency management

- `godot/scripts/core/` may depend only on other core scripts (and Godot built-ins);
  never on `godot/scripts/ui/`, `main.gd`, scenes or nodes (except the `CampaignSession`
  autoload being a `Node`).
- `godot/scripts/ui/` may depend on core scripts for reading state and types and on
  shared card/common UI, but must not make rules decisions or mutate engine state.
- `campaign_session.gd` loads `campaign.json`, `factions.json` and `cards.json` with its
  own `_read` helper and creates temporary `RefCounted` helpers in
  `campaign_encounter_builder.gd`/`campaign_draft_system.gd`; battle content uses
  `content_loader.gd` + `battle_content.gd`. Do not bypass those loaders or duplicate
  validation.
- `godot/scripts/main.gd` and `campaign_menu.gd` are composition roots; keep their direct
  dependencies to engines/session helpers and UI collaborators. `main.gd` delegates
  selection/input/action routing to `BattleInteractionController`; `keyword_symbols.gd`
  delegates `icon_key`/`draw_icon` to `keyword_icon_drawer.gd`. Campaign screen builders
  and `campaign_widgets.gd` compose layouts and call menu action/lifecycle methods on the
  host; they never mutate run state.
- Adding a Godot addon/plugin, Python dependency, external asset or service is a
  long-lived decision: justify it, keep licences compatible (see
  `godot/docs/ART_ASSET_PLAN.md`), update `.gutcheck.json`/plugins/config if needed and
  record an ADR when it changes architecture or workflow.
- When moving/renaming scripts, update all preloads and literal paths; run the sanity
  checks and tests. Do not leave compatibility shims or duplicate files without a reason.

## 6. Error handling

- **Engine action API:** `handle_move`, `handle_sacrifice` and `handle_attack` return `""`
  on success or a stable error-code string (for example `battle_crystal_not_enough`,
  `battle_deploy_slot_full`, `battle_monster_kind_not_match`, `sacrifice_error`,
  `battle_is_null`, `extra_crystal_use_desc`). Do not `assert`/crash on invalid player
  input; validate in order and return an error without partial mutation. `handle_surrender`
  returns `""`/uses the same convention.
- **Error presentation:** UI code passes engine codes to `main._show_error(code)`;
  `battle_layout.gd:error_message(code)` only humanizes the string (replaces underscores
  with spaces, capitalizes the first letter, appends punctuation) — it is not a table of
  per-code player messages. Debug builds show an `AcceptDialog`; release builds only play
  the error sound. Do not add release popups for ordinary invalid actions.
- **Startup/content errors:** `ContentLoader.load_game_content` returns
  `{"ok": false, "error": ...}` on missing/invalid JSON or duplicate/missing card ids;
  `BattleContent.validate_content(cards, setup)` returns an `Array[String]` of errors.
  `main.gd` shows `BattleErrorScreen.show_error(message)` and aborts startup if either
  fails. Keep error messages actionable and avoid partial state.
- **Campaign persistence:** `CampaignSession` save failures set `save_error` (shown on
  the home screen) and clear it on the next successful save. Missing/invalid/version-
  mismatched saves are ignored on load; old save upgrades go through
  `_upgrade_saved_run`. Do not crash on malformed files or missing optional card fields.
  Public session transition methods guard on the current phase and return without
  changing state when an action is illegal (`choose_faction`, `choose_draft_faction`,
  `choose_camp_option`, `choose_recruit`, `remove_card`, `cancel_remove`, etc.).
- **Run log:** `CampaignRunLog` tolerates missing/corrupt files and wrong versions by
  returning an empty log; writes are bounded (`MAX_ENTRIES = 64`) and failures do not
  throw. Keep the schema version bump explicit if fields change.
- **Guards over crashes:** check nulls/empty arrays/dictionaries from JSON; keep card
  power loops tolerant of malformed entries as they are today, but prefer validation
  tests to hidden failures. Never let a missing UI node or asset crash the battle: card
  art has a procedural fallback (`CardIllustration` + `CardArtLibrary`).
- **Tools/tests:** command-line checks should print clear messages to stderr and exit
  non-zero on failure; tests must fail on errors, not skip (`fail_on_skipped: true`).
  Do not weaken assertions, add broad skips or suppress errors to make gates pass.

## 7. Testing requirements

The project uses GUT with GUTCheck coverage, plus static checks, hooks and CI.

- **Run the smallest relevant gate while working**, and before committing run:
  - `python3 godot/tools/checks/run_checks.py --tests` (duplicate gate, sanity gate,
    GUT, changed-line coverage), or the Make aliases:
  - `make godot-test` (headless GUT), `make godot-sanity` (static only),
    `make godot-coverage` (GUT + changed-line coverage), `make hooks` (enable
    `.githooks/pre-commit` and `.githooks/pre-push`; do once per clone).
  - Focused GUT run while iterating:
    `python3 godot/tools/checks/run_gut.py --test tests/unit/<file>.gd`
    (add `--name <text>` to keep matching test names; focused runs skip the
    coverage hooks and fail if no test runs). Run the full gate before commit.
- **Coverage gate:** `.gutcheck.json` instruments all of `res://scripts/` with an 80%
  overall target and `fail_on_skipped: true`; `check_changed_coverage.py` enforces **80%
  line coverage per changed file and in total** for the diff range (pre-commit checks
  staged; pre-push checks the whole pushed range; CI checks the PR/push base). New
  scripts/functions need tests that execute their changed lines. Changed files without
  LCOV records fail.
- **What to test where:**
  - Engine/rules/economy/statuses/combat/AI/scripted powers/validation → `tests/unit/`
    (extend `test_battle_engine.gd`, `test_content.gd`, `test_campaign_encounters.gd`).
    Use seeded engines and assert both state and emitted commands when behavior affects
    playback.
  - Campaign lifecycle/saves/drafts/camps/logs → `tests/unit/test_campaign_session.gd`.
  - Battle scene wiring/input/playback/layout/widgets/cards/keywords/SFX → `tests/ui/`
    (`test_main_scene.gd`, `test_battle_presenter.gd`, `test_drag_drop.gd`,
    `test_ui_components.gd`, `test_keyword_*.gd`, etc.). Use `tests/support/ui_support.gd`
    and `campaign_support.gd` to build fixtures and snapshot/restore the autoload.
  - Content/card/art/faction changes → unit content/faction/art tests plus
    `python3 godot/tools/checks/effect_cost_audit.py` for card cost changes. Keep
    card ids/pools/power names valid and art keys mapped.
  - Presentation changes → update/extend `test_battle_presenter.gd`,
    `test_battle_effects.gd`, `test_battle_layout.gd` or relevant UI suite; assert public
    contracts, not private fields buried in a monolith.
  - Engine/AI/encounter balance or campaign flow changes → run the headless bots as
    regressions: `tests/simulations/campaign_sim.gd` (`--mode smoke` for logic;
    `--mode full` for real balance and exits non-zero on a loss), `balance_sim.gd`,
    `economy_probe.gd`. They are not GUT tests (`-s` with Godot). CI runs short smoke
    invocations.
- **Hooks and CI behavior:** pre-commit runs staged checks + GUT + staged coverage and
  refuses unstaged/untracked changes under `godot/`; pre-push requires a clean `godot/`
  tree and checks committed coverage for the pushed range. Stage/commit deliberately;
  line coverage measures the committed/staged snapshot. CI (`.github/workflows/godot-test.yml`)
  runs duplicate/sanity checks, headless import, GUT, simulator smoke tests and
  changed-line coverage.
- **Duplication gate:** new copied files, identical top-level function bodies, copied
  4-line blocks (over thresholds) and new production functions reusing an existing
  function name in staged changes fail. Reuse/extract a helper. Only mark a genuinely
  intentional duplicate with `# dup-ok: <reason>` on the line above the function/block
  (or inside the function). Do not use it to bypass reuse.
- **Do not** add a test script for a routine documentation-only change. Do not run broad
  suites or browser/UI click-throughs unless the change or task calls for it; the focused
  unit/UI tests plus required gate are the standard check.

## 8. Documentation expectations and ongoing rules (Phase 4)

Documentation is part of the change, not a follow-up. Authoritative ownership:

| Document | Owns | Update when |
|---|---|---|
| [`README.md`](README.md) | Project summary, requirements, install/launch, main entry point, testing commands, top-level links | Setup, launch or testing instructions change, or a new top-level document is added. |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | **Primary technical reference:** directories, systems/ownership, scripts, dependencies, state ownership, communication, constraints, known debt, current vs proposed systems | System ownership, dependencies, interfaces, command/event flow or architectural constraints change; update known debt when resolved or discovered. |
| [`GAME_DESIGN.md`](GAME_DESIGN.md) | Implemented gameplay rules: phases, cards, targeting, combat, damage/armor, statuses, AI, encounter powers, campaign/victory rules | Gameplay behavior, content rules, enemy powers or campaign progression changes. Mark uncertain rules explicitly; never document intended behavior as implemented. |
| [`UI_DESIGN.md`](UI_DESIGN.md) | Scenes, layout, interaction, dragging/repositioning, target highlights, animation responsibilities, UI↔engine sync | UI flow, layout/interaction, visual synchronization, playback commands/events or presentation ownership changes. |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Conventions, boundaries, testing, error handling, documentation rules | Process/conventions or architectural boundaries change. |
| [`docs/decisions/`](docs/decisions/) | ADRs for significant long-lived decisions | A new significant architectural decision is made or an existing ADR's status changes. |
| [`godot/README.md`](godot/README.md) | Setup/commands, full project map, reuse table, GDScript conventions | Practical workflow, file layout, commands or reuse helpers change. |
| [`godot/docs/*.md`](godot/docs/) | Deep domain references (presenter, PvE plan, card/cost/finisher design, art, release, library research) | The corresponding domain changes; link to them instead of duplicating. |

**Required workflow for every change:**

1. Determine which system owns the feature (use `ARCHITECTURE.md` ownership tables).
2. Respect existing architectural boundaries; do not smuggle rules into UI or content
   literals into code.
3. Update documentation when responsibilities, interfaces, gameplay rules or dependencies
   change.
4. Update `README.md` only when setup, launch or testing instructions change.
5. Update `GAME_DESIGN.md` when gameplay behavior changes.
6. Update `ARCHITECTURE.md` when system ownership or dependencies change.
7. Add an ADR when introducing a significant architectural decision.
8. Keep documentation synchronized with actual implementation; verify referenced paths,
   script names, public methods and gameplay values before finishing.

**Avoid duplication:** each fact has one authoritative home; link to that section from
other docs (for example
[`GAME_DESIGN.md` §2](GAME_DESIGN.md#2-board-hand-and-deck-setup)). Do not rewrite every
document after a small code change. Read a doc before editing it and update only affected
sections.

### Architecture Decision Records (ADRs)

- Create an ADR for decisions with meaningful long-term consequences (for example:
  changing the core/UI boundary, adding an autoload/singleton, changing save/run-log
  formats or persistence, introducing a new dependency/addon, changing scene/UI
  composition, changing test/coverage gates, choosing a major engine or rules
  architecture). Ordinary implementation details and bug fixes do not need ADRs.
- File naming: `docs/decisions/NNNN-short-title.md` (next free number), listed in
  [`docs/decisions/README.md`](docs/decisions/README.md).
- Every ADR must contain: **Context**, **Decision**, **Alternatives considered**,
  **Consequences**, and **Current status** (e.g., Accepted, Superseded, Deprecated,
  Reverted). Record why the alternatives were not chosen and the tradeoffs accepted.
- Do not rewrite history: if a decision changes, add a new ADR that supersedes the old
  one and update the old ADR's status and link. Keep implemented decisions and proposed
  improvements clearly separated.

## 9. Review checklist

- [ ] Change lives in the owning layer; no rules in UI, no Node/tween/time in ref-counted
      core (except the existing `CampaignSession` autoload).
- [ ] Engine mutations emit the expected `cmd_battle_*` stream; playback handles any new
      command/event and final sync remains authoritative.
- [ ] Content edits are in JSON, validated, and cost-audited where relevant.
- [ ] Public functions have explicit return types; direct property/method/signal access;
      literal `res://` loads; no new duplicated code.
- [ ] Tests cover changed logic; `run_checks.py --tests` (or the relevant focused checks)
      and hooks/CI expectations pass; no weakened/skipped tests.
- [ ] Authoritative docs updated (only those affected); paths/function names/gameplay
      values verified; proposed items labelled as proposals; ADR added/updated if needed.
