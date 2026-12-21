# ADR-0007: Presentation and campaign helper splits

## Context

After ADR-0006, the remaining largest scripts mixed several responsibilities that
`ARCHITECTURE.md` §8 and §10 already listed as debt:

- `battle_playback.gd` (~789 lines) owned the command queue, every `cmd_battle_*`
  handler, nested attack event animation, lunge state, deploy/attach/swap/dead
  tweens, SFX and end-of-queue engine sync.
- `campaign_session.gd` (~764 lines) mixed run lifecycle and persistence with seeded
  encounter/pool construction, the enemy scout and deterministic draft offers.
- `campaign_menu.gd` (~781 lines) was the campaign controller, phase router, popup
  owner and the widget builder for every campaign screen in one file.

The project's constraints stay the same: core helpers are `RefCounted` and never
touch the scene tree; `CampaignSession` remains the single core `Node` autoload; UI
sends intents and renders outcomes; `BattlePlayback` stays the only owner of
`cmd_battle_*` command handlers and the one-sync-at-drain catch-up rule. Public
test/session/menu entry points and command payloads must stay stable.

## Decision

- **Split battle playback into synchronizer and event animator.** Add
  `godot/scripts/ui/battle/battle_event_animator.gd` (`BattleEventAnimator`, a `Node`
  child of `BattlePlayback`) that owns nested attack event playback, lunge state, and
  deploy/attach/swap/dead/unsummon/destroy visuals, plus speed-scaled `wait`/`_dur`.
  `battle_playback.gd` keeps the command queue, all `cmd_battle_*` handlers, HUD/board
  state updates, end-of-queue `_sync_from_engine()` and `playback_finished`/`battle_over`
  signals. It forwards `speed` to the animator and calls it for event/motion work.
  Tests drive nested visual handlers through `playback.animator`.
- **Split campaign session helpers behind the autoload facade.** Add temporary
  `RefCounted` collaborators under `godot/scripts/core/`:
  - `campaign_encounter_builder.gd` (`CampaignEncounterBuilder`): seeded enemy deck
    and pool legality, encounter setup composition, `SUPPORTED_POWERS` gating and
    deterministic enemy scout preview.
  - `campaign_draft_system.gd` (`CampaignDraftSystem`): deterministic faction draft
    offers, copy limits, neutral-gear cadence and draft seed stride helpers.
  `CampaignSession` creates each with `_encounters()`/`_drafts()` per call and never
  caches them, so its strong session reference stays acyclic. `CampaignSession` keeps
  run lifecycle, saves/schema upgrades, camps, retries, run-log events and the public
  facade methods/constants; command/event and save/log formats are unchanged.
- **Turn the campaign menu into a controller over per-screen builders.** `campaign_menu.gd`
  keeps the backdrop/body stack, phase routing, menu actions, confirmation/popup
  lifecycle and `CampaignSession` calls. New helpers:
  - `campaign_screen.gd` (`RefCounted` base) holds the menu host reference;
  - `campaign_home_screen.gd` builds home + run-end screens;
  - `campaign_faction_screen.gd`, `campaign_route_screen.gd`,
    `campaign_draft_screen.gd`, `campaign_remove_screen.gd` and
    `campaign_camp_screen.gd` build one phase each;
  - `campaign_widgets.gd` holds shared labels/title actions, faction cards/tabs, camp
    choices, draft hover and the enemy scout row/header/panel.
  Builders read `CampaignSession` state for display and invoke menu action/lifecycle
  methods on the `CampaignMenu` host; they do not mutate run state or decide campaign
  transitions.
- **Keep remaining proposals open:** typed `BattleEvents`, `BattleController`/full
  `BattleModel` ownership, narrowing `BattleAI`, and optional campaign session
  persistence/run-flow helpers. ADR-0008 later implemented the battle interaction
  controller and keyword icon drawer splits.

## Alternatives considered

- **Extract one generic "screen builder" or leave `campaign_menu.gd` as one file:**
  rejected; a single builder would only move the monolith, while leaving it keeps
  layout and controller concerns coupled. Per-screen builders are small, testable and
  match the existing code-driven UI composition pattern (ADR-0004).
- **Move command handlers into the event animator or sync from the animator:** rejected;
  `BattlePlayback` must remain the single command-handler owner and authoritative
  catch-up point (CONTRIBUTING hard rule). The animator only sequences visuals and
  never mutates engine state.
- **Cache helper instances on `CampaignSession` or let builders call the session
  directly for transitions:** rejected for the same leak/cycle and boundary reasons as
  ADR-0006; helpers stay temporary and UI builders invoke menu action/lifecycle
  methods on the host.
- **Start typed command/event schemas in the same change:** rejected as a larger
  cross-cutting protocol change. Keeping payloads unchanged lets the existing seeded
  command-stream and presenter tests pin parity; typed `BattleEvents` remains the next
  core proposal.

## Consequences

- `battle_playback.gd` is about 389 lines and `battle_event_animator.gd` about 473
  after the ADR-0008 timing cleanup; command handling and visual sequencing have
  separate owners, while existing playback tests still pass (with isolated visual
  assertions routed through `playback.animator`).
- `campaign_session.gd` is about 580 lines and stays the public autoload API; encounter
  and draft rules live in ~162-line and ~116-line `RefCounted` helpers, both covered by
  existing session/encounter tests through the facade.
- `campaign_menu.gd` is about 290 lines; each screen builder is under ~115 lines and
  shared campaign widgets have one owner. Existing menu tests keep calling the same
  screen methods and inspecting `menu.body`.
- Existing command/event payloads, save/log formats, UI wording and menu navigation are
  unchanged. Intermediate HUD drift noted for unsummon/punish remains reconciled by the
  end-of-playback sync (out of scope here).
- Do not add nested event visuals to `battle_playback.gd`, new campaign encounter/draft
  rules to `campaign_session.gd`, or new campaign layouts to `campaign_menu.gd`; extend
  the owning helper instead.

## Current status

**Accepted — implemented.** See `godot/scripts/ui/battle/battle_playback.gd`,
`battle_event_animator.gd`, `godot/scripts/core/campaign_session.gd`,
`campaign_encounter_builder.gd`, `campaign_draft_system.gd`,
`godot/scripts/ui/campaign/campaign_menu.gd`, the `campaign_*_screen.gd` /
`campaign_widgets.gd` helpers, `godot/docs/PRESENTER_ARCHITECTURE.md` and `UI_DESIGN.md`.
ADR-0008 extends the presentation split with `BattleInteractionController` and
`KeywordIconDrawer`, and moves the remaining playback tween/timing into
`BattleEventAnimator`.
