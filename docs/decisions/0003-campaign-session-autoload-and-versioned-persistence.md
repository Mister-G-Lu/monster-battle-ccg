# ADR-0003: CampaignSession autoload and versioned persistence

## Context

The Shadow Road campaign spans two scenes (`menu.tscn` campaign UI and `main.tscn` battle)
and must survive scene changes and application restarts: route progress, seed, deck,
opening hand, recruit draft, deck-thinning/remove state, camp choices, boons, difficulty
tier, per-run help toggles and failed retry state. The project also needs persistent
campaign-clear progress (unlocked difficulty tiers), a bounded per-run event log for
debugging/telemetry and deterministic encounter/draft generation shared by UI, tests and
headless campaign simulations. Tests must not touch the player's real save, log or
profile files.

## Decision

- Use a single Godot **autoload** `CampaignSession` (`res://scripts/core/campaign_session.gd`,
  a `Node`) to own cross-scene campaign state: loaded `campaign`, `factions`/`faction_by_id`
  and `cards`, the `run` dictionary, and runtime flow flags `battle_active` and
  `return_to_route`.
- Expose phase transitions and queries through public methods (`new_run`, `phase`,
  `choose_faction`, `draft_offers_for`, `choose_draft_faction`, `current_draft_offers`,
  `encounter`, `enemy_preview`, `enemy_deck_for`, `camp_after_node`,
  `camp_due_after_reward`, `choose_camp_option`, `finish_battle`, `retry_current`,
  `choose_recruit`, `skip_recruit`, `remove_card`, `cancel_remove`, `decline_reward`,
  `open_bonus_draft`, `starting_crystal_bonus`, etc.). Guard invalid phase calls without
  throwing.
- Persist the active run as versioned JSON at `user://shadow_road.json` (`RUN_VERSION = 1`);
  upgrade legacy fields in `_upgrade_saved_run` (old `"opening"` phase restarts at faction
  choice; missing faction/draft/camp fields are defaulted; `tier` is clamped to unlocked
  tiers, `rounds` is normalized nonnegative, `rounds_recorded` is clamped to `rounds`,
  and `help` booleans/`profile_recorded` are normalized). Ignore missing, malformed or
  wrong-version saves on load. Save failures set `save_error` and clear on a later
  successful save. Old completed saves without `profile_recorded` earn their profile clear
  once on load; a failed profile write leaves the run unrecorded so a later load retries.
- Persist the active run log through the separate `RefCounted` helper
  `campaign_run_log.gd` at `user://run_log.json` (`VERSION = 1`, `MAX_ENTRIES = 64`):
  reset/replace on each new run, append bounded entries, update faction, tolerate
  corrupt/wrong-version files. Persist the campaign profile separately at
  `user://shadow_road_profile.json` (`PROFILE_VERSION = 3`): `clears`,
  `best_tier_cleared` (starts at -1), `highest_tier_unlocked` (starts at 0, clamped to
  `tier_count()`), `discovered_cards`, `defeats`, `total_rounds` and `run_history`
  (newest 20 finished runs, newest-first, matched by seed + faction pair so retries
  update one entry; `won` on clear, `failed` on a lost battle). Version 2 profiles
  load discoveries with an empty history; version 1 profiles migrate with empty
  discoveries and history. Discoveries, defeats, rounds and history entries commit on
  their matching events; the run keeps any uncounted finished-battle rounds until a
  profile write succeeds, so a failed profile write can retry without losing them.
  Help options never change the profile. Public `save_path`, `run_log_path` and
  `profile_path` are overridable.
- Derive deterministic seeds with shared helpers/constants
  (`battle_seed(run_seed, node_index) = run_seed + node_index * 1009`, draft stride/salt
  constants in `campaign_draft_system.gd`, `Model.shuffle_in_place`) so
  `CampaignSession`, the battle scene and `tests/simulations/campaign_sim.gd` replay the
  same encounter/draft offers. The session facade keeps the public wrappers/constant
  aliases and delegates encounter construction and draft offers to temporary helpers
  (ADR-0007).
- Runtime flags drive scene routing: `campaign_menu.gd` opens the route dispatcher when
  `return_to_route` is set; `main.gd` calls `CampaignSession.finish_battle(won, rounds)`
  before showing the result overlay; training clears `battle_active`. A campaign timeout
  loss's **Retry encounter** overlay action calls `retry_current()`, restores
  `battle_active`, and restarts the encounter in place.

## Alternatives considered

- **Keep run state in the menu scene and pass it to battle via scene changes:** rejected;
  Godot scene changes destroy the previous scene, so state would need to be serialized
  manually between every scene and would be lost on app restart.
- **A plain RefCounted singleton passed around manually:** avoided because Godot's
  autoload gives one lifecycle-managed instance across scenes; the remaining core scripts
  stay `RefCounted` and Node-free.
- **Separate managers for route, draft, camp, save and log:** cleaner in isolation, but
  more autoloads/wiring for a small game and would change many tests; deferred as a
  possible future split rather than introduced now.
- **Save each screen's state separately or store in a binary resource:** rejected for
  simplicity, transparent JSON diffs/debugging and the existing versioned JSON approach.

## Consequences

- Campaign progress survives scene switches and reloads with straightforward JSON files;
  campaign logic is testable headlessly through the autoload and shared helpers.
- `CampaignSession` is the autoload facade for persistence, schema upgrades, run
  transitions, camps and log calls (ADR-0007). Encounter/pool/scout generation lives in
  the temporary `RefCounted` `CampaignEncounterBuilder`, and draft offers/copy
  limits/neutral cadence in `CampaignDraftSystem`. `campaign_menu.gd` is a controller
  over per-screen builders and `campaign_widgets.gd`, which read loaded data maps for
  rendering and invoke menu actions for transitions.
- Schema changes require explicit version/upgrade handling and tests; runtime flags
  `battle_active`/`return_to_route` are process-local and are not part of the saved `run`.
- Save/log errors are surfaced through `save_error`/tolerated reads rather than crashes;
  tests use `tests/support/campaign_support.gd` to snapshot/restore autoload state and
  override file paths.

## Current status

**Accepted — implemented.** See `godot/scripts/core/campaign_session.gd`,
`campaign_encounter_builder.gd`, `campaign_draft_system.gd`, `campaign_run_log.gd`,
`godot/tests/unit/test_campaign_session.gd`, and `godot/docs/PVE_ROGUELITE_PLAN.md`.
