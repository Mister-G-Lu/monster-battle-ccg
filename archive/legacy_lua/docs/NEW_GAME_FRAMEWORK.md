# A clean framework for a small, polished lane-battler

## Recommendation

Build a **new, standalone game in Godot 4 using typed GDScript**, with the battle rules as a small, deterministic, headless-testable module. Treat the decompiled app as a reference for the *feel and presentation targets*, not as the foundation of the new runtime.

This is a good fit for a card-and-lane game because Godot supplies a mature 2D renderer, animation timelines, shaders, particles, audio, UI layout, mobile input, and native Android packaging without requiring a network service or a reconstructed legacy client. Keep the initial project Android-first. GDScript keeps the project inspectable and avoids making web support depend on a second gameplay implementation. If browser play becomes a firm requirement, prove the Godot web export with a tiny battle prototype before committing to it; do not build a parallel rules engine.

**Do not start by recreating the campaign, collection, shop, login, or old battle protocol.** First build one complete, debuggable battle. Add a campaign only after that battle is repeatable and stable.

## What I found in this repository

The project is no longer a small offline patch. It is a compatibility stack around a decompiled Cocos2d-x/LuaJIT game:

- `src/manager/offline_battle.lua` is 1,572 lines and combines turn flow, card validation, combat, status/effect handling, commander damage, scripted campaign powers, event emission, and AI decisions.
- `src/logic/battle.lua` is 1,713 lines of client-side command-queue and animation orchestration. Its watchdogs exist because missing animation callbacks or a stuck standby/turn transition can otherwise lock the player out.
- `src/manager/offline_server.lua` is 1,886 lines and preserves the old request/response contract; `campaign_service.lua` adds another 456 lines of campaign and save behavior.
- The AI is intentionally simple, not a tactical planner: it sacrifices expensive unaffordable cards, deploys the cheapest affordable monster, equips the first compatible target, and uses healing consumables. That can make it look active without making good lane decisions.
- The effective battle path is coupled to old card/config formats, the server command stream, client event playback, and UI callbacks. A change can be locally correct and still break a later stage of that chain.
- There are two partially competing product descriptions. `README.md` and `web/` describe a playable WASM/browser build, while `docs/ENGINE_STRATEGY.md` and `docs/CONSOLIDATION_PLAN.md` say the web shell was removed and Android is the only client. Those descriptions should not be used as the architecture spec for a new game.
- I ran `make verify`. It currently stops at static checks because Chinese characters are present in `src/modules/chest/open_chest_panel.lua` and `src/modules/world/world_panel.lua`. LuaJIT and the web dependencies are not installed in this workspace, so I could not run the Lua/WASM suites here. This is a project baseline issue, not proof that the battle tests fail.

There is valuable work to learn from—especially the native battle presentation, explicit encounter data, battle simulations, and regression tests—but preserving the legacy protocol and its presentation callbacks is the part that makes debugging unusually expensive.

## Minimal game specification (first playable)

Freeze a deliberately small ruleset before implementation. Suggested starting point:

- One player, one AI opponent, one encounter, one win/loss result.
- Two commanders with fixed HP; first to zero loses.
- Three lanes. Each side has at most one creature in each lane.
- A creature card has only stable ID, name, art key, cost, attack, and health. Start with no equipment, consumables, card collection, leveling, or nested power scripting.
- Draw from a small deck into a fixed-size hand. Gain a predictable amount of resource per turn.
- During the play phase, deploy a creature into an empty lane if affordable. Resolve combat in a documented order: each surviving creature attacks the opposing creature in its lane; if that lane is empty, it damages the opposing commander.
- End when a commander reaches zero or a hard turn limit is reached. The turn-limit outcome must be explicit, not an accidental hang or stalemate.
- Introduce at most a few declarative keywords after this is tested (for example, Guard and one on-play effect). Every keyword must have a rules test and a clear visual/log representation before it is used in campaign content.

Keep these as design choices, not hidden implementation assumptions. For example, whether a creature can attack the turn it is deployed and whether both lane attacks resolve simultaneously should be written in the rules document and locked by tests.

## Proposed project boundaries

```text
new-game/
  project.godot
  scenes/
    battle/Battle.tscn
    battle/Lane.tscn
    cards/CardView.tscn
    ui/DebugPanel.tscn
  scripts/
    domain/       # BattleState, CardDef, PlayerState, Action, BattleEvent
    rules/        # validate_action, apply_action, resolve_combat, invariants
    ai/           # choose_action(state, legal_actions, seed)
    app/          # BattleSession, campaign/save orchestration
    presentation/ # scene controllers; render snapshots and animate events
  data/
    cards_player.json
    cards_enemy.json
    encounters.json
  art/            # source files plus attribution/license manifest
  tests/
    rules/        # headless scenario and invariant tests
    ai/           # deterministic decision fixtures
    presentation/ # small UI/input smoke tests
```

Rules code should use plain data objects (`RefCounted`/typed classes) and must **not** depend on a `Node`, scene tree, animation callback, global singleton, wall clock, or network API. Godot scenes own rendering and input; they call an application-facing action method and display the resulting state/events. This is a modular monolith—no backend, ECS, event bus framework, or plugin architecture is necessary for the first game.

### Card data, not card-specific code

Define and validate a small card schema, e.g.:

```json
{
  "id": "thorn_scout",
  "name": "Thorn Scout",
  "art": "cards/thorn_scout",
  "cost": 1,
  "attack": 1,
  "health": 2,
  "keywords": []
}
```

Load data once at startup, validate required fields and unique IDs, and fail with a useful content error rather than silently substituting a card. Keep card definitions separate from mutable in-battle card instances. Do not copy all 1,595 legacy records into the new schema; curate a small original starter set and add content only when the rules support it.

## The battle contract: actions in, state/events out

Make the core API small and explicit:

```text
start_battle(encounter, seed) -> BattleState
legal_actions(state) -> Action[]
apply_action(state, action) -> {state, events} | RuleError
```

All changes to the battle state go through `apply_action`. It rejects invalid actions without partially changing the state. Combat and effects produce ordered, plain-data events such as `CardDrawn`, `CreaturePlayed`, `AttackDeclared`, `DamageApplied`, `CreatureDefeated`, `CommanderDamaged`, and `BattleEnded`. The renderer may animate or skip those events, but animations never determine the rules result.

Use a seeded random generator passed through the rules/AI boundary. Never call ambient `math.random()` inside gameplay rules. Given the same encounter, seed, and action list, the simulation must produce the same final state and event log. This is the foundation for reproducible bugs and reliable AI tests.

## Debuggability as a feature

Ship a developer mode in the first prototype, not after the first bug:

- Show turn, phase, active side, resource, hand, lane occupancy, current HP, and legal actions in an overlay.
- Display a readable combat/event log with an action index and reason for rejected actions.
- Record seed + player actions + encounter ID. A **Replay this battle** button should reproduce the same state/event sequence.
- Support stepping through one action/event at a time, pausing animation playback, and instantly completing animations.
- Add state invariants after every action: valid phase, nonnegative resource, unique card instance IDs, lane capacity, valid HP, and consistent winner/game-over state.
- On rule errors, report a structured error (`invalid_phase`, `lane_occupied`, `insufficient_resource`) rather than a generic failure.
- Keep visual state derived from the latest battle state. If animation playback is interrupted, resync the board from that state instead of trying to infer gameplay from what finished animating.

The AI should call the exact same legal-action and action-application functions as the player. Start with a readable policy (score legal actions by lane value, lethal threat, survivability, and resource use), and log its selected action plus the scoring factors. Add smarter policy only when a fixture demonstrates a specific weakness. Do not give the AI hidden rules or privileged state.

## High-quality graphics without high-complexity rules

A small rules core does not require placeholder visuals. Put visual sophistication in data-driven presentation:

- Compose cards from a reusable frame, illustration, faction treatment, typography, cost/stat badges, and keyword icon layer.
- Use a high-resolution battle board with distinct lane depth, commander portraits, readable health/resource HUD, and responsive hand layout.
- Use Godot `AnimationPlayer`/tweens for card motion, lane attacks, damage numbers, hit flashes, and result transitions; add particles, shader-based glows, and layered backgrounds as presentation effects only.
- Make the same card/attack event drive the same animation regardless of whether the action came from the player, AI, or replay.
- Establish an art import pipeline with fixed texture sizes, atlas grouping, naming rules, and a manifest mapping `art` keys to assets. Keep asset origin, ownership, and license in that manifest. Reuse extracted original art only if its rights and intended distribution are clear; visual reference does not require copying the old game's assets.
- Test on the target phone aspect ratios early. Card legibility, touch targets, and lane spacing are more important than adding more effects.

This keeps the rendering layer free to be polished while the battle rules remain small enough to inspect and test.

## Build order and acceptance gates

1. **Rules notebook and schema** — agree on the v1 rules above; validate a handful of sample card/encounter records. No campaign map yet.
2. **Headless vertical slice** — implement one battle from seed to result with a scripted player and AI. Acceptance: repeatable replay, invalid-action tests, state invariants, and no Godot scene dependency in the rules tests.
3. **Graybox Godot presentation** — hand, three lanes, commander HUD, input, end-turn, result screen. Acceptance: every UI action maps to one legal action; board can resync from state after animations are skipped.
4. **AI baseline** — add tactical fixtures (empty lane lethal, block a lethal attack, avoid wasting a card, choose between contested lanes). Acceptance: deterministic choices and explanations for those fixtures.
5. **Visual pass** — card frame/art, backgrounds, transitions, VFX, sound. Acceptance: animation on/off produces identical battle results; mobile readability pass.
6. **Tiny encounter pack** — add encounters as data; no branching campaign or progression until multiple battles are stable. Then add only the progression feature that a tested play loop needs.
7. **Ship/debug loop** — package Android, collect seed/action replay on a bug report, and run headless rule tests in CI on every change.

## What to retain from this repository—and what not to

**Retain as references:** the commander-HP duel concept, three-slot board, hand/deck/resource loop, curated encounter ideas, art direction references, and the existing battle regression cases where their behavior matches the new rules.

**Do not carry into the new runtime:** Cocos-to-offline-server protocol emulation, old protobuf-shaped command payloads, patched login/account/network flow, decompiled client battle queue, watchdog-driven synchronization, legacy card CSV as the new canonical schema, or a second copy of the old engine in another language. Port a rule only when it is explicitly selected for v1 and covered by a new test.

The goal is not a smaller imitation of every subsystem. It is one authoritative rules module, one renderer, one simple AI boundary, and a replayable battle loop that can be debugged without an Android device or the original game's server contract.
