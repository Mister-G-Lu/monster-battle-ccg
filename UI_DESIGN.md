# UI Design

This document describes the **implemented UI**: scene organization, layout, interaction,
target highlighting, animation responsibilities and UI↔engine synchronization.
Architecture and proposed UI-controller/animator extractions are in
[`ARCHITECTURE.md`](ARCHITECTURE.md#10-current-architecture-vs-proposed-improvements);
battle presentation details are in
[`godot/docs/PRESENTER_ARCHITECTURE.md`](godot/docs/PRESENTER_ARCHITECTURE.md).

Source files: `godot/scripts/main.gd`, `godot/scripts/ui/battle/*`,
`godot/scripts/ui/campaign/*`, `godot/scripts/ui/cards/*`,
`godot/scripts/ui/common/*`, `godot/scenes/menu.tscn`, `godot/scenes/main.tscn`.

## 1. Scene organization

The project has **two scenes**, each a single full-screen `Control` root with a script.
Everything inside is constructed in code:

| Scene | Root node / script | Purpose |
|---|---|---|
| `godot/scenes/menu.tscn` | `CampaignMenu` → `ui/campaign/campaign_menu.gd` | Project main scene. Title/home, faction picker, route map, recruit draft, deck thinning, camp, run end. |
| `godot/scenes/main.tscn` | `LaneBattle` → `main.gd` | Battle screen for training and campaign encounters. |

### Campaign menu (`menu.tscn`)

`campaign_menu.gd:_ready()` builds a fixed visual stack:

```text
CampaignMenu (Control, full rect)
├── BattleTable (shared illustrated forest backdrop)
├── TitleBackdrop (title landscape parallax/motes, shown on menu screens)
├── ColorRect veil (dimming layer; alpha/color changes per screen)
└── MarginContainer (100px left/right, 68px top/bottom)
    └── VBoxContainer body (alignment/separation set per screen)
        └── screen widgets (rebuilt by _clear() on each navigation)
```

On ready: if `CampaignSession.return_to_route` is true, it clears the flag and jumps to
the phase screen (`_show_route()`); otherwise it shows the home screen. `_clear()`
removes all body children, dismisses the new-campaign confirmation and keyword popup,
and hides the title backdrop. `_begin_screen()` re-shows backdrop, sets veil color and
body spacing.

Phase routing (`_show_route`) uses `CampaignSession.phase()`:

| Phase | Screen | Main content/actions |
|---|---|---|
| `faction` | Faction picker | Five faction cards/crests (War, Fortune, Balance, Nature, Chaos) with identity/keywords/starter preview; choose a faction to start the run. |
| `route` | Route map (`_show_route_map`) | Act heading, step count, custom-drawn `RouteMap` with act nodes/ENTER button, current node type/enemy name/description, power note (`POWER_NOTES`), exact seeded enemy creature/item preview, warband roster sizes, **Enter encounter** and **Main menu**. |
| `draft` | Recruit draft | Header (`VICTORY / RECRUIT` or `CAMP / BONUS RECRUIT`) and next encounter scout; five faction tabs; selected faction identity/tagline; three `CardView` offers; neutral badge when neutral gear is present; **Skip & remove a card** or **Back to camp**. |
| `remove` | Remove card | Heading and blurb (skipped recruit thinning vs camp Rest), scrollable 5-column grid of `CardView`s from `deck_card_ids()`, **Keep warband / Back to camp / Finish rest**. |
| `camp` | Camp | Interlude heading, current crystal boon, three option panels (Rest, Recruit, Crystal), **Main menu**. |
| `failed` / `complete` | Run end | `RUN ENDED` + **Retry encounter** / **Main menu**, or `RUN COMPLETE` + **Main menu**. |

Home (`_show_home`) shows the title block, **Continue campaign** (only if
`CampaignSession.has_run()` and phase is an active run phase), **New campaign**
(confirmation dialog if an active run exists), **Training battle**, and **Settings**.
The first available action receives focus. `CampaignSession.save_error` is shown in red
under the home content when set.

### Battle screen (`main.tscn`)

`main.gd:_ready()` sets the theme, loads content, builds the layout with
`BattleScreenLayout.build(...)`, adds `BattlePresenter` as a child, and starts a battle
deferred. `BattleScreenLayout` adds widgets to the root `Control`; `BattlePresenter`
creates its `Playback` and `BoardView` child nodes and owns `BattleEffects`/`BattleLog`
as `RefCounted` collaborators. Transient popups, confirmation dialogs, the result
overlay and the content-error screen are added to the root as needed.

Battle structure by ownership:

```text
LaneBattle (Control, main.gd)
├── BattleTable (backdrop, full rect)
├── Labels/buttons created by battle_screen_layout.gd:
│   enemy info, enemy/player captions, round, settings, speed badge, status,
│   sacrifice button, end turn button, hidden surrender button
├── CrystalGem (player crystal hexagon)
├── BattleLogPanel (built by BattleLog.build_panel, placed right side)
├── BoardLayer (Control, full rect, mouse_filter IGNORE)
│   ├── banner_host (built by BattleEffects.build_banner)
│   ├── terrain HBox rows with 3 LaneSlot controls per side
│   └── UnitView nodes spawned by BattleBoardView for deployed units
├── CardFan (BattleHandView, 4 CardView children)
├── BattlePresenter (Node, added in _ready)
│   ├── Playback (BattlePlayback Node)
│   └── BoardView (BattleBoardView Node)
│   (BattleEffects and BattleLog are RefCounted helpers held by presenter)
└── dynamic popups/dialogs: CardDetailPopup, ConfirmationDialog (equip replace),
    AcceptDialog (settings, debug errors), BattleResultOverlay, error screen
```

## 2. Battlefield layout

Layout is code-driven with anchor/span coordinates in
`ui/battle/battle_screen_layout.gd`; colors, palette and hand-fan math live in
`ui/battle/battle_layout.gd`. The viewport is 1600×900 with `canvas_items` stretch.

| Widget | Anchor (left, top) | Span (width, height) | Notes |
|---|---|---|---|
| Enemy info (`ENEMY · N MONSTERS · N EQUIP · N OTHER`) | 0.035, 0.025 | 0.36, 0.05 | Updated from engine enemy totals in sync. |
| Round label (`ROUND NN / 50`) | 0.42, 0.035 | 0.16, 0.035 | Centered. |
| Settings button | 0.615, 0.025 | 0.10, 0.045 | Opens `PlaybackSettings` dialog. |
| Speed badge (`SPEED ×N`) | 0.725, 0.025 | 0.15, 0.045 | Gold when rate ≠ 1.0. |
| Status label | 0.28, 0.075 | 0.44, 0.03 | Turn/action/error hints. |
| Enemy caption | 0.115, 0.145 | 0.18, 0.035 | Enemy name in campaign, `OPPONENT` otherwise. |
| Enemy terrain row | 0.105, 0.18 | 0.79, 0.20 | Three `LaneSlot` pads. |
| Player caption | 0.115, 0.41 | 0.22, 0.035 | `YOUR CREATURES`. |
| Player terrain row | 0.105, 0.44 | 0.79, 0.20 | Three `LaneSlot` pads. |
| Crystal gem | 0.865, 0.70 | 0.115, 0.21 | Player crystals. |
| Battle log | 0.90, 0.105 | 0.095, 0.575 | Right strip; 8-line cap. |
| Hand (`CardFan`) | 0.08, 0.635 | 0.84, 0.345 | Four fanned `CardView`s. |
| Sacrifice button | 0.035, 0.93 | 0.10, 0.052 | Arm/cancel sacrifice mode. |
| End turn button | 0.87, 0.925 | 0.105, 0.06 | `END TURN →`. |

**Terrain order:** the engine uses 0-based slots where **0 is front** and **1/2 are back
row**. The row is built in visual order `[pos 1, pos 0, pos 2]`; `frames[side]` is
re-indexed to engine position. Visually: back-left = slot 1, center = slot 0 (front),
back-right = slot 2. Diagonal ranged targeting (slot 1 ↔ enemy slot 2, slot 2 ↔ enemy
slot 1) therefore crosses the board diagonally. Both rows are centered `HBoxContainer`s
with 28px separation; each slot has 156px minimum height.

**Unit views:** `BattleBoardView.spawn_unit` creates a `UnitView` in `BoardLayer` above the
slot frames. Each panel shows faction-coloured border, portrait art, name, attack/HP/armor
stats, HP bar, keyword symbol strip, status symbols, an equipped-item tab (opens an
equipment popup with inspectable card) and a `?` keyword-detail button. Units are
positioned from slot frame geometry (`unit_origin`/`unit_position`) and tweens are
relative to those origins, so overlays do not affect layout containers.

**Backdrop and theme:** `ui/common/battle_table.gd` draws the shared illustrated forest
backdrop (`art/forest_arena.svg`) with light shafts/fireflies and is also used by the
campaign menu. `ui/common/ui_factory.gd` supplies the dark theme, styleboxes, labels,
buttons and faction colors/names; card faces use parchment surfaces with faction-coloured
borders. The hand fan uses `Layout.hand_layout` to fit four cards in the hand anchor with
rotation, hover scale `1.08`, hover lift `18px`, and hover z-index 40.

## 3. Card interaction

### Selection and click-to-play

- `BattleHudView.render_hand(engine, selected, targets, interactive, sacrifice_mode, frames)`
  configures each `CardView` with card data, selected flag, playability and affordability.
  A card is playable when `interactive`, affordable (`cost <= crystals`) and
  `engine.can_play(index)`; in sacrifice mode all held cards are marked selectable
  regardless of cost/targets. Unaffordable cards are dimmed via modulate.
- `CardView` is a `Button` with its face rendered into a `SubViewport` and displayed with
  a subtle tilt shader (`card_tilt.gdshader`) responding to hover. Left click emits
  `card_selected(hand_index)`.
- `main._on_hand_pressed(index)`: ignored while input is locked; if sacrifice mode is
  armed, immediately submits a hand sacrifice; otherwise toggles selection (`selected =
  index if selected != index else -1`) and re-renders with target highlights.
- With a card selected, clicking a legal `LaneSlot` emits `slot_clicked(side, pos)` →
  `main._on_slot_pressed` → `_try_move(selected, side, pos)`. Illegal clicks show an
  error; an illegal drop is rejected earlier by slot drop data.

### Dragging and repositioning

- `CardView._get_drag_data` returns `{"kind": "battle_card", "hand_index": ..., "card_uid": ...}`
  and emits `card_drag_started(hand_index)` (not when the card is disabled or has no
  uid). The drag preview reuses the rendered card face texture at full size and keeps the
  grab point under the pointer.
- `main._on_hand_drag` sets `selected` and calls `presenter.set_targets(engine.get_place_slots(index))`
  to highlight legal targets **without rebuilding the hand mid-drag**.
- `LaneSlot._can_drop_data` accepts only payloads with `kind == "battle_card"` when the
  slot is `targetable`; `_drop_data` emits `card_dropped(hand_index, side, pos, card_uid)`.
- `main._on_hand_dropped` verifies the hand card's current uid matches the dragged uid
  (error "That card changed while dragging; try again." otherwise), then calls
  `_try_move`. If a drag is released outside a legal slot,
  `NOTIFICATION_DRAG_END` clears the selection when input is unlocked and sacrifice mode
  is not armed.
- **Repositioning on the board:** there is no free dragging of deployed units. Placement
  is deterministic by engine rules: deploying a monster into an occupied own slot shifts
  residents right; deaths, sacrifices and unsummons compact slots left; a consume `swap`
  swaps front/back; equipment attaches to an existing own monster and replaces any
  previous item. `main._try_move` checks engine legal targets, and if a player equip/armor
  would overwrite an existing item (`_item_being_replaced`), it shows a
  `ConfirmationDialog` ("Replace equipment?") before committing; cancel clears the
  selection.

### Inspection and detail popups

- **Right-click** any hand/draft/remove `CardView` → `inspect_requested(card)`:
  - Hand: `BattleHandView` forwards `detail_requested(card)` to `main._show_card_detail`.
  - Campaign screens connect directly to `_show_card_detail`.
- Clicking a card inside a unit's equipment popup or the `?` button on a `UnitView` opens
  the same `CardDetailPopup` with full keyword/status explanations, symbols, values and
  equipment data. `CardDetailPopup.replace(existing, parent, card)` closes/discards the
  previous popup and opens a new one; `_reset_battle_state()` dismisses it on restart.
- On card faces, keyword symbols replace full names; values are shown only when
  meaningful (`KeywordSymbols.uses_value`). The detail popup shows merged powers,
  statuses, descriptions and active/inactive notes (for example `cleave`/`flying` are
  marked inactive).

### Sacrifice mode

- `Sacrifice` button (bottom-left) toggles `sacrifice_armed` when input is unlocked and
  `engine.own.is_sacrifice` is true. While armed, the button text becomes
  `CANCEL SACRIFICE`, its label turns gold, the status text changes to "Choose one of
  your creatures or cards to sacrifice." and `_render_ui` marks all occupied own slots as
  targetable (and all hand cards selectable).
- Clicking a hand card calls `engine.handle_sacrifice({"is_hand": true, "pos": index})`;
  clicking an own occupied slot calls `engine.handle_sacrifice({"is_hand": false, "pos": pos})`.
  Enemy slots and empty slots are not accepted. **Esc** cancels selection/sacrifice mode
  and restores the previous status text. Input is locked during playback.

### Keyboard shortcuts, settings and errors

- `main._unhandled_key_input` handles pressed non-echo keys when `engine != null`:
  - **Space** — end turn (`_end_turn`, calls `engine.handle_attack()`).
  - **F** — cycle playback speed via `Layout.next_playback_rate`, save rate, update badge.
  - **N** — start a new training battle only when not in a campaign battle.
  - **Esc** — cancel selection and sacrifice mode.
- **Settings**: `PlaybackSettings` dialog offers rates `0.5, 0.75, 1.0, 1.5, 2.0, 2.5`
  and a sound-effects toggle; both persist to `user://playback_settings.cfg`. In battle,
  selecting a rate calls `main._set_playback_rate(rate)`, which sets
  `presenter.speed = 1.0 / rate` (higher rate = faster playback). The dialog is available
  from the campaign home screen and the battle top bar.
- **Action errors:** engine `handle_*` calls return `""` on success or a string error
  code. `main._show_error(code)` always plays the `"error"` SFX; in debug builds
  (`OS.is_debug_build()`) it also opens an `AcceptDialog` titled "Action not available"
  with text from `Layout.error_message(code)`. Release builds skip the popup.
- **Startup content errors:** missing/invalid JSON or failed
  `BattleContent.validate_content` replaces the battle UI with
  `BattleErrorScreen.show_error(message)`.
- **Surrender:** `main._surrender()` calls `engine.handle_surrender()` and `_after_action()`,
  but the layout creates the surrender button with `visible = false` and no visible
  control is wired to it today.

## 4. Legal-target highlighting

- `BattleEngine.get_place_slots(hand_pos)` computes legal targets using **player
  perspective** (`own` = player side, `enemy` = enemy side):
  - returns empty lists if the card is missing, unaffordable, or (for consume) a lone
    `crystal` power;
  - **monster:** every position `0..first empty own slot`;
  - **equip/armor:** occupied own slots where every set bit of the card's `kind` is in
    the monster's `kind`, or when the card has the `all` flag (64);
  - **consume:** occupied, non-immune targets on the side(s) allowed by the **first
    power's** `target_type` (`own`, `enemy`, or `all` for both).
- When a card is selected, `BattleHudView.render_hand` calls `set_targets(targets)` which
  sets `LaneSlot.set_targetable(pos in list)` on every player/enemy frame. `LaneSlot._draw`
  lifts the pad, brightens its fill and draws its position mark (`MELEE` for slot 0,
  `RANGED` for 1/2) in gold when targetable; `_can_drop_data` requires `targetable`.
- During drag, only the glow is updated (`presenter.set_targets`) and the hand is left
  intact. During command playback `interactive` is false, so the hand is non-interactive
  and all target highlights clear (targets are passed only when `selected >= 0` and
  interactive). After playback finishes, `_render_ui(not engine.is_over)` re-evaluates
  playability and target highlights from the engine.
- For sacrifice mode, `_render_ui` synthesizes targets `{"own": occupied own slots,
  "enemy": []}` and highlights those pads; hand cards become selectable via
  `sacrifice_mode`.

## 5. Animation responsibilities and command playback

| Component | Type | Owns |
|---|---|---|
| `BattlePlayback` | `Node` child of presenter | Command queue, `_playing`/`busy`, lunge tracking (`_returning`), all `cmd_battle_*` handlers, attack event playback, SFX calls, timing scaled by `speed`, final engine sync, emits `playback_finished`/`battle_over`. |
| `BattleEffects` | `RefCounted` helper | Shake, nudge, bursts/particles, flash/pulse, action cues, floating numbers, ghost card, projectiles, banners. Creates tweens/timers on its host node and scales durations by its own `speed`. |
| `BattleBoardView` | `Node` child of presenter | `units`, slot layout/geometry, `UnitView` spawn/kill/compact/swap/remove, board movement tweens; emits `unit_shifted`/`unit_removed`. |
| `BattleHudView` | `RefCounted` helper | Hand card faces, HUD totals/crystals/round/status, target highlights, crystal pulse tween. |
| `BattleHandView` + `CardView` | `Control`s | Fan layout, hover tweens, inspect signal, card scale/tilt shader; no rules or selection decisions. |
| `BattleLog` | `RefCounted` helper | Log panel and wording, 8-line cap; no animations or speed scaling. |
| `main.gd` | `Control` root | Flow/input/selection/result routing and layout wiring; never animates engine outcome directly. |

### Playback sequence

`main` calls `presenter.enqueue(engine.take_commands())` after `engine.start()` and after
each accepted player action (`_after_action`). `BattlePlayback.enqueue`:
- if commands are empty, immediately emits `playback_finished`;
- otherwise appends to `_queue`, sets `_playing = true`, `busy = true`, and starts
  `_drain()`;
- `_drain()` pops one command at a time and `await _play_command(cmd)` sequentially; when
  empty it clears busy flags, runs `_sync_from_engine()` and emits `playback_finished`.
- `presenter.busy` forwards `playback.busy`; `main._input_locked()` returns true while
  busy or game over, which disables buttons, cards and shortcuts that check it.

Command handlers in `_play_command`:
- `cmd_battle_start`: sets status subtitle (`Battle joined` fallback).
- `cmd_battle_init`: builds both hands (explicit `hand_pos`), monster totals + crystal
  counts, renders hand/crystals; sets crystals to `STARTING_CRYSTALS` for initial display.
- `cmd_battle_round`: updates `ROUND %02d / %02d` (denominator from `engine.opts.get("max_rounds", 50)`; note the engine timeout check uses hardcoded `BattleEngine.MAX_ROUNDS = 50`, see `GAME_DESIGN.md` §1).
- `cmd_battle_prepa`: syncs crystals, sets turn status/log/banner/SFX; player prep shows
  deploy/equip instruction on round 1 and play instruction later.
- `cmd_battle_phase`: shows `YOUR ATTACK` / `ENEMY ATTACK` banner and status when a side
  has attackers.
- `cmd_battle_move`: syncs crystals, logs card, animates deploy (hand card flies to slot
  for player; enemy drops in) with resident shift mirroring engine slot shifting, or
  attaches equip/armor/consume with ghost/pulse effects, sets the hand slot to
  `new_card`.
- `cmd_battle_punish`: updates hand/total mirror, logs the forced sacrifice, shows red
  `-1 CARD` floater and `HAND PENALTY` / `DECK PENALTY` banner.
- `cmd_battle_discard`: syncs crystals, logs sacrificed card/unit, replaces hand card or
  kills/compacts board unit, and updates the monster-total mirror (final sync restores
  authoritative totals when a replacement draw keeps the total unchanged).
- `cmd_battle_attack`: iterates `event_list`; melee `anim` events pair with lunge logic
  (`_begin_lunge` for melee, followed by damage landing, return tween), other events go
  through `_play_event`, then `_return_lungers` finishes any pending returns.
- `cmd_battle_sync`: rebuilds hands, monster totals, crystals and board units from
  `sync_actor_list` (used after scripted token summons/board buffs); new units fade/scale
  in.
- `cmd_battle_over`: waits, logs result, banner (`VICTORY`/`DEFEAT` etc.), then emits
  `battle_over(winner)`; `playback_finished` follows after drain.

### Attack event feedback

`_play_event` handles engine event types:
- `anim`: action cue/log; `melee` waits briefly (real lunge handled in `_apply_attack`),
  `ranged` plays a projectile, `magic` pulses/flashes caster/target, `heal`/`heal_all`
  pulses green, other powers flash target/caster (thorns/counter/reflect/chance/etc.).
- `damage`: subtracts from displayed HP, red flash/nudge, floating `-N`, SFX and screen
  shake for `value >= 4`; schedules lunge returns.
- `heal`: adds displayed HP (no cap applied in playback; engine event value is already
  the actual healed amount), green flash/floater/SFX.
- `armor`: adjusts displayed armor; detaches item if armor reaches 0; blue floater.
- `dead`: logs, bursts particles, SFX/shake, kills/removes the unit view, adjusts
  monster total, compacts slots.
- `status`: adds status symbol/round to unit view and shows purple label.
- `crystal`: adjusts HUD crystals, renders crystals, float/SFX for player.
- `destroy`: detaches item/clears armor and shows `SHATTERED` feedback.
- `unsummon`: fades/slides out unit, clears slot, compacts and adjusts monster total +1
  (engine total is unchanged; corrected by final sync — see §6).
- `swap`: swaps unit views in board and tweens positions.
- `armor_block` (presentation-only today): shows `BLOCKED`; not emitted by the current
  engine. Unknown event types wait briefly.

**Timing and speed:** `BattlePlayback._dur(base)` multiplies durations by `speed`; speed
is set from the UI as `1.0 / display_rate`, so a 2× UI rate halves durations. `Speed`
propagates to `BattlePlayback`, `BattleBoardView`, `BattleHudView` and `BattleEffects`
via `BattlePresenter.speed` setter. Pausing/stopping playback (`presenter.pause_playback`)
clears pending commands and resets transient effects (used by tests/UI cleanup).

### Result flow

- On `playback_finished`, `main._playback_finished()` re-renders (`interactive =
  not engine.is_over`), then if `engine.is_over` calls `_finish_battle_ui()`: disables
  buttons, snapshots `_result_title` from setup before the campaign advances, calls
  `CampaignSession.finish_battle(engine.win_user_id == engine.own.user_id, engine.round)`
  for campaign battles, and shows `BattleResultOverlay`.
- Overlay stats come from `engine.round` and `presenter.totals` after sync. The kicker
  uses `Layout.result_kicker(campaign_battle, _result_title, current_node.name)`.
- Training overlay primary button is **Rematch** (`_rematch()` restarts the battle in
  place with a new random seed); campaign overlay primary is **Continue campaign** on
  win or **Continue** on loss and routes to `menu.tscn`. **Main menu** routes to
  `menu.tscn`; for campaign battles `_leave_to_menu()` clears
  `CampaignSession.return_to_route` so the menu opens home instead of the route screen.
  Campaign `finish_battle` set `return_to_route = true`, so **Continue** opens the route
  dispatcher (draft/camp/complete after a win, failed screen after a loss).

## 6. Visual state synchronization

Two layers exist, with different authority:

1. **Authoritative battle state** — `BattleEngine` actors, slots, hand and command buffer.
   It changes synchronously when `main` calls `handle_*`.
2. **Visual mirrors** — `BattlePlayback` + `BattleHudView` + `BattleBoardView`:
   - `hud.hand_cards` (`{"player": [4], "enemy": [4]}`), `hud.totals`,
     `hud.crystals`, round/status labels, enemy info label;
   - `board.units` (`{"player": [3], "enemy": [3]}` of `UnitView`s), slot frames and
     targetable flags;
   - card face configuration, item tabs, unit HP/armor/status displays.

Playback updates mirrors incrementally as commands/events animate. At the end of every
drain, **`BattlePlayback._sync_from_engine()` is the authoritative catch-up**:
- `hud.update_enemy_info(engine)` recomputes the enemy info label from enemy totals;
- for each side, copies the actor's 4 hand cards via `_store_hand` into HUD snapshots,
  sets monster total and crystal count from the actor;
- for each board position, compares the `UnitView` uid with the engine slot monster
  uid: frees/replaces mismatched views with `spawn_unit`, or updates existing
  hp/armor/item/statuses and snaps unit position to slot origin;
- frees/clears extra views for empty engine slots, renders crystals, prunes orphans and
  updates the round label.
- Any visual drift during playback (such as the temporary +1 HUD total for `unsummon`)
  is repaired here; playback input is locked until the sync completes and
  `playback_finished` is emitted.

After `playback_finished`, `main` calls `presenter.render_hand(...)` with fresh engine
state (`can_play`, affordability, targets) and `sync_hover_with_pointer(true)` so hover
state re-syncs when the pointer rests on a card that was disabled during playback.

**Synchronization boundaries to keep:**
- Engine never waits for animations or reads UI state; it emits commands synchronously.
- UI never sends mutations to engine actors/slots; it only calls `handle_*` and queries
  targeting/display data. `BattleHudView.update_enemy_info` and playback's
  `_sync_from_engine` only read engine state.
- If adding a new command/event, add its handler to `BattlePlayback` (not views or
  `main`) and ensure either its incremental mirror updates are correct or they are
  covered by the final sync. `BattleBoardView.unit_shifted`/`unit_removed` exist so
  playback can keep lunge return targets valid without accessing board internals.
- `BattleHandView` hover state is UI-local; `main` resets it on `_after_action` and
  resyncs it after playback.

## 7. Shared visual and audio components

- **Cards and art:** `CardArtLibrary` resolves `res://art/cards/<art_key>.svg`, caches
  textures and overlays them on `CardIllustration` (procedural fallback if missing/broken).
  `CardView` uses a `SubViewport` face, tilt shader and `KeywordStrip`; `UnitView` uses the
  same art/keyword pieces for deployed units and equipment popups.
- **Keyword UI:** `KeywordSymbols` owns names, descriptions, active-value rules, status
  rows and drawn icons; `KeywordIcon`/`KeywordStrip` render compact rows on card faces and
  unit panels; `CardDetailPopup` renders full explanations. Updates to keyword behavior
  should update engine, metadata and tests together (see `CONTRIBUTING.md`).
- **Campaign widgets:** `RouteMap` custom-draws a carved-seal trail with cleared/active/
  upcoming states and an invisible focusable ENTER button positioned over the active node;
  it emits `enter_requested` on press. `FactionEmblem` draws code-built crests per
  faction. `TitleBackdrop` parallaxes the generated `shadow_road_title.svg` with drifting
  motes; `TitleAction` is the carved stone button used across campaign screens.
- **Audio and preferences:** `Sfx` synthesises all WAVs in code (`click`, `select`,
  `deploy`, `equip`, `spell`, `melee`, `ranged`, `magic`, `hit`, `heal`, `status`,
  `crystal`, `death`, `turn`, `error`, etc.); `PlaybackSettings` persists speed and sound
  toggle in `user://playback_settings.cfg`.
- **Theme/colors:** `UIFactory.dark_theme()`, panel/text/gold palette constants in
  `ui_factory.gd` and `battle_layout.gd`; faction colours: war red, nature green, balance
  purple, chaos gold, fortune blue, neutral silver. Every card border, unit panel and
  equipment tab uses its card's faction colour.

## 8. UI boundaries and non-goals

- The UI does not compute combat outcomes, costs, card targeting rules or campaign
  progression; those belong to `BattleEngine`/`BattleModel` and `CampaignSession`.
- `main.gd` validates drops against `engine.get_place_slots` before calling engine
  methods, but the engine remains the final validator and returns error codes.
- New animation/visual helpers go in `BattleEffects`, `BattleBoardView`, `BattleHudView`
  or `BattlePlayback` handlers; new shared widgets/theme helpers go in `ui/common/` and
  `ui_factory.gd`; layout constants and pure UI helpers go in `battle_layout.gd`.
- Proposed splits (UI controllers, BattleAnimator) and the rationale are in
  [`ARCHITECTURE.md`](ARCHITECTURE.md#10-current-architecture-vs-proposed-improvements).
  They are not implemented; do not introduce or document them as existing modules.
