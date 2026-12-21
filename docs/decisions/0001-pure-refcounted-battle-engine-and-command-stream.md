# ADR-0001: Pure RefCounted battle engine and command stream

## Context

The game is a Godot port of lane-battler rules originally implemented in Lua. The battle
needs to be testable and simulatable without a scene tree (headless GUT tests, campaign
and balance bots), reproducible from a seed, and visually animated with ordered feedback
(movement, attacks, damage, deaths, banners) without letting presentation state decide
outcomes. Godot nodes, tweens and wall-clock timing make rules difficult to test and
replay if they are mixed into UI code.

## Decision

- Implement the battle rules in `godot/scripts/core/battle_engine.gd` as a plain
  `RefCounted` object. It owns actors, slots, hands/draw piles, crystals, round, statuses,
  RNG, enemy power state and game-over state.
- Mutations happen synchronously inside `handle_move`, `handle_sacrifice`, `handle_attack`
  and `handle_surrender` (plus engine helpers called by `BattleAI`). Each mutation appends
  string-keyed command packets `{"cmd": "cmd_battle_*", "data": {...}}` to an internal
  buffer; `take_commands()` returns a deep copy and clears it.
- Use one seeded `RandomNumberGenerator` per battle and `BattleModel.shuffle_in_place`
  for deterministic shuffles. Same seed plus action sequence must produce the same
  state/command stream.
- Keep `BattleModel` (data classes/status helpers), `BattleAI` (decision heuristic) and
  `BattleContent` (validation) as separate `RefCounted` core scripts. `CampaignSession`
  is the only core `Node`/autoload, because it must survive scene changes.
- Keep rule families in focused `RefCounted` collaborators behind the `BattleEngine`
  facade (ADR-0006): `BattleStatusSystem`, `BattleCombatResolver`,
  `BattleDeploymentSystem` and `BattleEncounterSystem`. The engine creates them per call
  and never stores them.
- Keep `RefCounted` ownership acyclic: owners hold strong references, while backlinks
  are weak. `Actor.battle_slot` strongly owns its `Slot` entries and `Slot.actor` is a
  weak backlink; `BattleEngine` does not cache `BattleAI` or the rule-system
  collaborators because they hold a strong engine reference while a call runs.
- The UI (`main.gd` → `BattlePresenter` → `BattlePlayback`) never mutates engine state.
  It sends intents to the engine, replays commands sequentially with tweens, and runs a
  final `_sync_from_engine()` catch-up when the queue drains. Engine state is
  authoritative; visual drift is repaired rather than fed back.

## Alternatives considered

- **Rules inside battle scene nodes/Control with per-event signals:** rejected because
  headless tests and simulators would need a scene tree, and rule state would be coupled
  to node lifetimes and animation timing.
- **State-only queries without a command stream (UI derives deltas by diffing state):**
  rejected because ordered feedback (attack order, deaths, status changes, banners)
  would be lost or re-derived from state, and presentation would need to duplicate rule
  sequencing.
- **Event bus/autoload for battle events:** rejected as unnecessary indirection for one
  active battle; direct calls and a single ordered command buffer are simpler and
  deterministic.
- **Authoritative rules in Godot Resources/custom objects with signals:** rejected; plain
  dictionaries/arrays matched the data-driven JSON model and kept runtime setup simple.

## Consequences

- Battle rules, AI and campaign simulations run headlessly and deterministically; seeded
  replay tests exist in `test_battle_engine.gd` and simulations.
- Core object ownership stays acyclic so headless runs exit cleanly. Breaking the
  `Slot.actor` weak backlink or caching `BattleAI` or a rule-system collaborator on
  `BattleEngine` restores exit-time ObjectDB leaks, and `run_gut.py` fails on those leak
  warnings.
- UI animation order and engine state cannot diverge permanently, thanks to the final
  catch-up sync; input is locked while playback is busy.
- The engine facade delegates combat, status, deployment and encounter rules to focused
  collaborators (ADR-0006). `BattleEngine` still owns state, flow, setup, sacrifice,
  empty-board punishment, AI prep and command emission. Command/event dictionaries remain
  untyped, so payload knowledge is repeated in `BattlePlayback`, `BattleAI`, tests and
  presentation.
- `BattlePlayback` reads some engine fields and duplicates display formulas; some
  intermediate visual deltas (for example `unsummon` monster total) are corrected only at
  the end-of-queue sync. Remaining typed event definitions and further extractions are
  discussed in `ARCHITECTURE.md` §10 as proposals, not implemented systems.

## Current status

**Accepted — implemented.** See `godot/scripts/core/battle_engine.gd`,
`battle_model.gd`, `battle_ai.gd`, the collaborator scripts in ADR-0006,
`godot/scripts/ui/battle/battle_playback.gd`, and `tests/unit/test_battle_engine.gd`.
