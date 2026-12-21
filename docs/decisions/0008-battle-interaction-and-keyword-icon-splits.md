# ADR-0008: Battle interaction and keyword icon splits

## Context

After ADR-0006 and ADR-0007 split the engine, presenter playback, campaign
session and campaign screens, two large mixed-responsibility files remained:

- `main.gd` (~567 lines) was the battle composition root but also owned selection
  and sacrifice state, drag-end guards, keyboard shortcuts, move/sacrifice/end-turn
  submission and the equipment-replacement confirmation dialog. Review could not
  test or change input behavior without the whole scene lifecycle.
- `keyword_symbols.gd` (~578 lines) held keyword/status metadata, descriptions and
  active-value rules together with `STATUS_ICONS`, `icon_key`, `draw_icon` and
  every code-drawn vector helper.

The ADR-0007 audit also found small leaks from that pass: playback still owned one
sync tween and its own `_dur`, a forwarding `_crystal_float_anchor` wrapper,
`CampaignWidgets.scout_panel` reaching into `menu._show_card_detail`, duplicated
card-id normalization in the encounter builder, dead constants in the campaign
controller, and documentation that overstated how campaign builders call the menu.

Constraints stay unchanged: `main.gd` remains the battle scene composition root;
UI sends intents and never mutates engine state; helpers stay headless `RefCounted`
unless they are scene nodes (`BattleEventAnimator`); public presenter/main test
fixtures and all engine command payloads stay stable.

## Decision

- **Extract battle interaction from `main.gd` into `BattleInteractionController`.**
  Add `godot/scripts/ui/battle/battle_interaction_controller.gd` (`RefCounted`)
  created once in `main.gd._init()` with a host reference. It owns:
  - selection state, sacrifice arming and the saved pre-sacrifice status;
  - keyboard handling for N/F/Escape/Space and the drag-end selection guard;
  - hand/slot press, drag, drop and sacrifice input handlers;
  - legal-target check, equip-replace `ConfirmationDialog`, and submission of
    accepted move/sacrifice/end-turn/surrender intents through `host.engine.handle_*`.
  `main.gd` keeps content loading/validation, engine/battle lifecycle, settings and
  speed, rendering, layout/wiring, error popups and result/menu routing. It forwards
  `selected`, `sacrifice_armed`, `_status_before_sacrifice` and `_equip_confirm` as facade properties
  and keeps thin wrappers (`_on_hand_pressed`, `_on_slot_pressed`, `_on_hand_dropped`,
  `_toggle_sacrifice`, `_end_turn`, etc.) so presenter signals, layout callbacks and
  existing tests stay on the same API.
- **Extract keyword/status icon drawing into `KeywordIconDrawer`.** Add
  `godot/scripts/ui/cards/keyword_icon_drawer.gd` (`RefCounted`) owning
  `STATUS_ICONS`, `icon_key`, `draw_icon` and the private vector primitives.
  `keyword_symbols.gd` keeps metadata, descriptions, active/value rules, merged
  powers and status rows, and delegates `icon_key`/`draw_icon` through thin static
  wrappers so `KeywordIcon`, probes and tests keep the same `KeywordSymbols` API.
- **Finish the playback timing split.** Move the remaining sync fade-in tween into
  `BattleEventAnimator.fade_in_unit(unit)`, and remove `_dur` and the forwarding
  `_crystal_float_anchor` wrapper from `BattlePlayback`; playback calls
  `animator.crystal_float_anchor()` directly. All tween durations now live in the
  animator.
- **Clean up small coupling/duplication from ADR-0007.**
  - `CampaignWidgets.scout_panel` takes an `on_inspect: Callable` instead of reading
    `menu._show_card_detail`; callers pass the callback.
  - `CampaignEncounterBuilder` calls `session.card_id(raw)` instead of duplicating
    normalization; remove dead `GOLD`/`MUTED` constants from `campaign_menu.gd`.
  - Document campaign builders as reading session state and invoking menu
    actions/lifecycle methods via the menu host, not only Action Callables.

## Alternatives considered

- **Split `main.gd` by moving battle flow/results into a new controller node:**
  rejected for now; scene lifecycle, deferred layout wiring and `presenter.setup`
  must stay together at the composition root. Extracting only interaction state and
  handlers keeps layout/result flow reviewable without changing scene ownership.
- **Make `BattleInteractionController` own the engine or emit commands directly:**
  rejected; it calls `host.engine.handle_*` only for accepted intents, exactly like
  `main.gd` did, and delegates rendering/error/after-action callbacks to the host.
- **Leave keyword icons in `keyword_symbols.gd`:** rejected; metadata/description
  rules and vector drawing have separate reasons to change, and splitting cuts the
  file from ~578 to ~349 lines without changing the public static API.
- **Move icon drawing into a `Control`/node:** rejected; drawing is pure static
  CanvasItem calls with no state, so `RefCounted` with static helpers is simpler and
  testable headlessly.
- **Create a typed menu interface for campaign builders:** deferred; GDScript has no
  interface keyword, and a base class or callback bundle would touch every builder
  for little gain. Builders stay layout-focused and do not mutate run state; the host
  contract is documented and pinned by existing campaign UI tests.

## Consequences

- `main.gd` drops from ~567 to ~432 lines (including thin facade wrappers);
  `battle_interaction_controller.gd` is ~229 lines. Input/selection behavior is
  covered by existing `test_main_scene.gd` plus a boundary test for facade state.
- `keyword_symbols.gd` is ~349 lines (metadata/explanations/rules) and
  `keyword_icon_drawer.gd` is ~246 lines (icon mapping/drawing); icon coverage stays
  through the `KeywordSymbols` wrappers and a drawer/facade parity test.
- `battle_playback.gd` is ~389 lines with no tween or `_dur` ownership;
  `battle_event_animator.gd` is ~473 lines and owns all event/motion/sync tween
  timing including `fade_in_unit`.
- Existing command/event payloads, save/log formats, UI wording, menu navigation and
  public main/presenter test fields stay unchanged. No real-window visual review was
  done; screen layout and motion are covered only by headless tests.
- Remaining proposals: typed `BattleEvents`, `BattleController`/full `BattleModel`
  ownership, narrowing `BattleAI`, and optional extraction of campaign session
  persistence/run-flow helpers. Do not grow `main.gd` with new input state, put new
  icon drawing in `keyword_symbols.gd`, or add tween timing to `battle_playback.gd`.

## Current status

**Accepted — implemented.** See `godot/scripts/main.gd`,
`godot/scripts/ui/battle/battle_interaction_controller.gd`,
`godot/scripts/ui/cards/keyword_symbols.gd`,
`godot/scripts/ui/cards/keyword_icon_drawer.gd`,
`godot/scripts/ui/battle/battle_playback.gd`,
`godot/scripts/ui/battle/battle_event_animator.gd`,
`godot/scripts/ui/campaign/campaign_widgets.gd`, and
`godot/docs/PRESENTER_ARCHITECTURE.md`.
