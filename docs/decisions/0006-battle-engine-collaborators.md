# ADR-0006: Battle engine collaborators and facade

## Context

`BattleEngine` grew to about 1,218 lines and mixed state, deployment, consume-card powers,
combat, statuses, scripted encounter powers, AI orchestration and command emission. The
known-debt review documented four proposed rule boundaries in `ARCHITECTURE.md` §10:
`StatusSystem`, `CombatResolver`, `DeploymentSystem` and `EncounterSystem`. The leak fix
in ADR-0001 and the quality gate in ADR-0005 make object ownership and exit-time leaks
part of the same design: any extracted helper must stay `RefCounted`, must not use the
scene tree or wall clock, and must not form a reference cycle with the engine.

## Decision

- Extract four focused `RefCounted` collaborators under `godot/scripts/core/`:
  - `battle_combat_resolver.gd` (`BattleCombatResolver`): consume-card power resolution,
    attack phases, strikes, damage/heal, deaths, regeneration and on-hit reactions.
  - `battle_status_system.gd` (`BattleStatusSystem`): status-producing consume powers,
    disease immunity/application, aura recalculation, round-buff clearing and status
    duration expiry.
  - `battle_deployment_system.gd` (`BattleDeploymentSystem`): move/equip/consume requests,
    consume gating, legal drop targets, `can_play` and slot insertion/shifting.
  - `battle_encounter_system.gd` (`BattleEncounterSystem`): scripted enemy powers, token
    summoning, below-half tracking and the Warding incoming-damage modifier.
- Keep `battle_engine.gd` as the public facade and single source of battle state. It keeps
  `start`, `handle_*`, `can_play`, `get_place_slots`, `check_game_over`, `take_commands`
  and the public fields/constants used by UI, AI, tests and simulators. Thin wrappers
  such as `_deploy_monster`, `_equip_item`, `_apply_card_powers`, `_damage_slot`,
  `_run_attack_phase`, `_fire_enemy_power`, `_count_tokens` and `_summon_token` preserve
  existing AI and test hooks.
- Instantiate each collaborator per call through `_combat()`, `_deployment()`,
  `_encounter()` and `_status()`. The engine never stores a collaborator. A collaborator
  may hold a strong reference to the engine while a call runs (the same pattern as
  `BattleAI`), and command/event payloads are unchanged.
- Use explicit calls for cross-system rules instead of copying them:
  - `BattleCombatResolver.apply_control_power` delegates status powers to
    `BattleStatusSystem.apply_status_power`; `after_hit` uses `apply_disease`.
  - `BattleCombatResolver.run_attack_phase` calls
    `BattleStatusSystem.prepare_attack_auras` and `advance_attack_statuses`.
  - `BattleCombatResolver.damage_slot` calls
    `BattleEncounterSystem.reduce_incoming_damage` for the Warding rule.
- Keep `BattleController`, full `BattleModel` ownership, `BattleEvents` and narrowing
  `BattleAI` as proposals. The engine still owns flow, state, deck setup, sacrifice,
  empty-board punishment, AI prep and command emission. ADR-0007 implemented the
  playback/animator and campaign helper/screen splits, and ADR-0008 implemented the
  battle interaction controller and keyword icon splits; typed command/event definitions
  remain future work.

## Alternatives considered

- **Keep the single large engine:** rejected; the mixed responsibilities and rule
  coupling were the documented debt this change targets.
- **Cache helper instances on the engine:** rejected; helpers hold a strong engine
  reference, so an engine-side cache would restore the `RefCounted` cycle and exit-time
  ObjectDB leaks that ADR-0001 fixed.
- **Move to `BattleController`/`BattleModel` ownership in the same change:** rejected as a
  big-bang rewrite. It would touch UI fields, AI hooks, tests and simulators before the
  command/event payloads have typed definitions. The documented order extracts the rule
  systems first.
- **Use signals, Resources or a generic event bus for cross-system calls:** rejected for
  the same reasons as ADR-0001: direct deterministic calls and one ordered command buffer
  are simpler and testable headlessly.

## Consequences

- `battle_engine.gd` shrinks from about 1,218 lines to about 536 lines and remains the
  facade/orchestrator; rule changes now have a clear owning collaborator.
- The four collaborators are plain `RefCounted` scripts with no scene or wall-clock
  dependency. Existing engine tests and seeded simulations exercise them through the
  unchanged facade, including command parity, damage order, status timing, deployment
  errors and encounter powers.
- Ownership stays acyclic: the engine owns actors, slots and RNG; `Slot.actor` remains a
  weak backlink; collaborators and `BattleAI` are temporary strong references to the
  engine and are not cached. New unit tests pin fresh `RefCounted` helper instances, the
  Warding hook and a seeded golden command-stream contract (types, order and payloads).
- Rules still use untyped string-keyed dictionaries; `BattleEngine` still holds flow,
  setup and command emission; `BattleAI` still calls engine facade helpers. Those are
  deliberate incremental boundaries, not a claim that the full §10 target is finished.
  ADR-0007 and ADR-0008 cover the separate presentation/interaction/campaign splits and
  leave the engine collaborators behind the same `BattleEngine` facade.
- Do not add a cached collaborator field to `BattleEngine` without changing this ADR and
  the leak gate. Put new combat/status/deployment/encounter rules in the owning system,
  and add engine facade methods only when another layer needs a stable entry point.

## Current status

**Accepted — implemented.** See `godot/scripts/core/battle_engine.gd`,
`battle_combat_resolver.gd`, `battle_status_system.gd`, `battle_deployment_system.gd`,
`battle_encounter_system.gd`, `tests/unit/test_battle_engine.gd`, and
ADR-0001/ADR-0005/ADR-0007/ADR-0008.
