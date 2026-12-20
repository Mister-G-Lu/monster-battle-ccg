# ADR-0004: Code-driven UI and presenter composition root

## Context

The battle screen has many coupled visual surfaces (board slots/units, hand fan, HUD,
battle log, effects, banners, result overlay) and the campaign menu has several modes
(home, faction picker, route map, draft, remove, camp, run end). The battle presentation
originally lived in one large presenter node (~1,188 lines) owning board views, HUD
dictionaries, effects, the command queue and every animation handler. Godot supports
authoring scenes in `.tscn` files, scripting node trees in code, Resources, signals and
`AnimationPlayer`/`AnimationTree`. The project needs fast headless tests, small diffs and
runtime tweens that match the tabletop feel, without adding an editor/art pipeline.

## Decision

- Keep the two Godot scenes as minimal single-root `Control` scenes with a script; build
  all child widgets and screens in code:
  - `godot/scripts/ui/battle/battle_screen_layout.gd` constructs and anchors battle
    widgets and returns references for `main.gd` to wire.
  - `godot/scripts/ui/campaign/campaign_menu.gd` builds all campaign screens into one
    `VBoxContainer` body and swaps content per phase.
- Split battle presentation under a composition-root `BattlePresenter` (`Node`) with a
  stable facade used by `main.gd` and tests. Helpers own the work:
  - `BattlePlayback` (`Node`): command queue, handlers, playback timing and final sync;
  - `BattleBoardView` (`Node`): unit views, slot geometry, board tweens;
  - `BattleHudView` (`RefCounted`): HUD state/render and target glow;
  - `BattleHandView` (`Control`) + `CardView` (`Button`): fan, hover, inspect, drag payload;
  - `BattleEffects` (`RefCounted`): reusable tween/particle/banner/ghost/projectile helpers
    with an explicit `speed` scale;
  - `BattleLog` (`RefCounted`): log panel and wording.
- Use **signals for notifications** (input/selected/dropped, playback finished/battle
  over, route enter, rate changed) and **direct method calls from parents to helpers**.
  Views report intent upward; `main.gd` owns battle flow/input and calls the engine.
- Keep runtime tweens in code; do not add custom Resources or `AnimationPlayer` for
  ad-hoc visual state. Shared layout/palette constants and pure UI helpers live in
  `ui/battle/battle_layout.gd`; theme/widget builders in `ui/common/ui_factory.gd`;
  code-drawn keyword icons in `ui/cards/keyword_symbols.gd`; generated SVG art via
  `CardArtLibrary` with procedural fallback.
- Test public presenter/collaborator contracts (`presenter.playback`,
  `presenter.board_view`, `presenter.hud`, `presenter.effects`, `presenter.battle_log`)
  rather than private fields of a monolith.

## Alternatives considered

- **Author the full battle/campaign UI as `.tscn` node trees in the editor:** rejected at
  the time; it would create large scene files with node paths to keep in sync across
  branches and complicate headless widget tests. The current layout is deterministic code
  with anchor/span constants. Revisit only if visual authoring becomes a bottleneck.
- **One large presenter/campaign script:** rejected; the presenter split already reduced a
  1,188-line node into focused collaborators (`godot/docs/PRESENTER_ARCHITECTURE.md`).
- **Custom Resources/AnimationPlayer for animations and presenter configuration:**
  rejected for ad-hoc runtime state; Resources are suited to authored data, not mutable
  per-frame UI state. Tween-based feedback preserved the existing feel.
- **Global UI event bus:** rejected; direct signals plus the engine command stream are
  explicit and traceable for a single active screen.

## Consequences

- Scenes stay small and merge-friendly; layout and theme are reviewable in code and
  covered by headless UI tests. No binary assets are required: SVGs, keyword icons and
  SFX are generated/synthesised.
- Presentation still has a broad facade (`BattlePresenter` forwards layout/HUD fields and
  `speed` to collaborators for `main.gd`/tests), and `BattlePlayback` is large
  (~789 lines) and repeats some rules/display logic. `main.gd` still mixes flow, selection,
  modal dialogs and error presentation; `campaign_menu.gd` builds every campaign screen.
- Proposed future splits (UI controllers, BattleAnimator) and migration constraints are
  listed in `ARCHITECTURE.md` §10; they are not part of this decision's current
  implementation.
- Changes to runtime tweens or layout should respect the existing helper ownership and
  fix/update tests and docs in the same change.

## Current status

**Accepted — implemented.** See `godot/scenes/menu.tscn`, `main.tscn`,
`godot/scripts/main.gd`, `godot/scripts/ui/`, and
`godot/docs/PRESENTER_ARCHITECTURE.md`.
