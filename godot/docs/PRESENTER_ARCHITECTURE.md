# Battle Presenter Architecture

The battle presenter started as one 1,188-line node that owned the board unit
views, HUD dictionaries, effect wrappers, command queue and every animation
handler. The split below follows Godot's scene/script composition guidance:
one node is the composition root, direct references go to helpers that do the
work, and signals report events back up.

## Pattern research

Godot documentation and community guidance reviewed for this refactor:

- **Scene organization / scenes versus scripts**: prefer small nodes or
  helpers with one job over one large script; a scene can be composed in code
  or in `.tscn` files. Keep authored data in Resources, not runtime view state.
- **Signals**: use signals for notifications (input, playback finished, battle
  over) and direct method calls for the parent to command a helper.
- **Resources**: good for authored configuration, not for mutable per-frame UI
  state. No custom Resource was added here.
- **Tween / AnimationPlayer / AnimationTree**: Tween is the right tool for
  short runtime feedback; AnimationPlayer/Tree are better for authored clips.
  Keeping the existing Tween-based feedback avoided a large art/animation
  pipeline change.
- **Containers**: board geometry and target masks remain explicit Controls in
  the existing scene so the layout math stays unchanged.
- **Testing**: test public contracts and collaborator boundaries, not private
  fields buried in a monolith. Tests now drive `presenter.playback`,
  `presenter.playback.animator`, `presenter.board_view`, `presenter.hud`,
  `presenter.effects` and `presenter.battle_log` directly.

## Current structure

| File | Responsibility | Owns |
|---|---|---|
| `scripts/ui/battle/battle_presenter.gd` | Composition root and stable facade | Child nodes, input signal forwarding, `speed`, public HUD/board properties, `setup`, `enqueue`, `pause_playback` |
| `scripts/ui/battle/battle_playback.gd` | Sequential command player and synchronizer | Command queue, busy/playing state, all `cmd_battle_*` handlers, HUD/board mirror updates, engine catch-up sync, playback/battle-over signals, `EventAnimator` child |
| `scripts/ui/battle/battle_event_animator.gd` | Nested event and motion animator (child of playback) | Attack event playback, lunge state, deploy/attach/swap/dead/unsummon tweens, destroy feedback, sync `fade_in_unit`, event effects/SFX, all speed-scaled `wait`/`_dur` timing and crystal float anchor |
| `scripts/ui/battle/battle_interaction_controller.gd` | Interaction helper owned by `main.gd` | Selection/sacrifice state, drag/key guards, keyboard shortcuts, equip-replace confirmation and accepted move/sacrifice/end-turn/surrender routing through the host engine |
| `scripts/ui/battle/battle_board_view.gd` | Board view model | `board_layer`, `frames`, `units`, unit spawn/kill/compact/shift, geometry helpers, `unit_shifted`/`unit_removed` signals |
| `scripts/ui/battle/battle_hud_view.gd` | HUD state and rendering | Hand cards, totals, crystals, status widgets, hand/target rendering |
| `scripts/ui/battle/battle_log.gd` | Battle log widget and wording | panel builder, `log_box`, clear, 8-line cap, log formatters (`line`, `turn`, `card_played`, `attack`, `result`, ...) |
| `scripts/ui/battle/battle_effects.gd` | Feedback effects | Shake, particles, floaters, banner, ghosts, projectiles, its own `speed` scale |

`main.gd` is the battle scene composition root; `battle_screen_layout.gd`
builds the screen widgets and placement it wires up, and
`battle_interaction_controller.gd` owns the scene's selection, sacrifice, shortcut and
equip-confirmation behavior behind `main.gd` facade properties and wrappers. Existing tests keep
the same presenter fields and signals
(`hand_cards`, `totals`, `crystals`, `units`, `board_layer`, `frames`,
`hand_buttons`, `crystal_host`, labels, `setup`, `enqueue`, `render_hand`,
`set_targets`, `set_status`). Those properties forward to the owning helper.
`frames` lives only in `BattleBoardView` and is passed into HUD render and
target calls, so the board and HUD never hold divergent copies. HUD state
changes go through HUD setters, board swaps and clears use board helpers,
and `speed` propagates to playback (which forwards it to its `EventAnimator` child),
board view, HUD and effects. `BattleLog`
builds the visible `BattleLogPanel`, clears it between battles and formats
the outcome banner/log line; `battle_screen_layout.gd` places the panel in
the right strip beside the board, and `presenter.log_box` forwards to
`battle_log`. The log
is plain text state with no speed scale.

## Data flow

1. `main.gd` delegates input/selection to `BattleInteractionController`; accepted
   player intents go to the engine and engine commands pass to `presenter.enqueue()`.
2. `BattlePlayback` drains the queue one command at a time. Its handlers update
   the HUD/board mirrors and call board, HUD, effects and log helpers directly;
   nested attack events and motion tweens run through its `EventAnimator` child
   (`playback.animator`). Board movement emits `unit_shifted` or `unit_removed`;
   the animator keeps lunge return targets in step without reaching into the
   board node.
3. When the queue empties, playback runs `_sync_from_engine()` once. Engine
   state is authoritative, so visual drift cannot change game rules.
4. Playback emits `battle_over` and `playback_finished`; the presenter forwards
   them as its public signals.

## Rules for future changes

- Add new battle visuals to `BattleBoardView`, `BattleHudView` or
  `BattleEffects`, nested attack-event/motion visuals to `BattleEventAnimator`,
  and log wording (including result lines) or log-box changes to `BattleLog`,
  instead of growing `battle_presenter.gd`.
- Add command handlers only to `BattlePlayback`; keep the one-sync-at-drain
  catch-up rule. Keep all tween/wait timing in `BattleEventAnimator`; playback and
  the interaction helper never mutate engine state directly.
- Do not add forwarding wrappers or compatibility aliases for effects. Call
  `effects.*` directly and give effects an explicit `speed` value.
- Tests for new playback behavior should use the public presenter enqueue path
  where possible, or the owning collaborator (`playback`, `playback.animator`,
  `board_view`, `hud`, `effects`, `battle_log`) for isolated visual assertions.
- Keep battle selection/input/equip-confirm state in `battle_interaction_controller.gd`;
  add presenter signals/wiring in `main.gd` and preserve the existing `main.gd` facade
  properties/wrappers used by `test_main_scene.gd`.
- Keep runtime tweens in code. Introduce Resources or AnimationPlayer only if
  motion or presenter configuration becomes authored data, not for ad-hoc
  state.
- Follow the project-wide GDScript rules listed in
  [`../README.md`](../README.md#gdscript-conventions):
  explicit return types, typed property/method access, direct `Callable` and
  `Signal` references, and literal `load()` paths. `check_godot_sanity.py`
  rejects violations in production scripts.
