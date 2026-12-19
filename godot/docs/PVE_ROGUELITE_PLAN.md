# PVE Plan — The Shadow Road (Godot)

Status: **decided** for structure, ready to implement in milestones below.

Goal per the design brief: an exciting PVE campaign / roguelite whose encounter
goal is **wipe out the enemy deck**.

## 1. Decision: hybrid — handcrafted acts + draft recruits

Three structures were considered:

| Option | Verdict |
|---|---|
| Pure roguelite run (branching map, permadeath, relics) | Great excitement, but throws away the authored pacing the Lua campaign already proves |
| Pure handcrafted campaign (fixed nodes, fixed rewards) | Easiest, but rewards feel solved after one clear |
| **Hybrid: authored acts/nodes + 3-card recruit draft after each win** | **Chosen** — easiest to build *because* `archive/legacy_lua/content/campaign_data.json` already models acts, node pools, scripted powers and recruit rewards, and the draft is the fun part of the Lua campaign |

Why this is the easiest path: the canonical Lua campaign data and its service
(`campaign_service.lua`) define the exact shape we need — regions, node types
(enemy pools by faction/level, fixed boss decks), scripted elite/boss powers,
and a first-clear recruit draft (skip for a bonus). The Godot engine already
speaks the same mechanics, so the campaign is *data + a map screen*, not new
rules.

## 2. The encounter goal: deck wipeout

Every encounter is won by **wiping out the enemy's monsters everywhere they
exist — draw pile, hand, and board** (the stock PvE model in
`offline_battle.lua:CheckGameOver`). You lose the moment your own forces hit
zero. This is implemented and locked by tests in `battle_engine.gd`.

Design consequences that make it exciting:

- **The wipeout meter is the drama.** Both bars show `N / START LEFT`. Every
  kill, sacrifice, and unsummon moves them. Games end with a visible
  countdown, not a slow commander-HP grind.
- **Sacrifice is a real decision.** Sacrificing your own monster (2 crystal)
  accelerates your economy but *literally lowers your wipeout meter* — you can
  lose by aggressive sacraficing. The Lua immolation economy becomes a
  risk/reward lever instead of a free mulligan.
- **No face damage means boards matter.** Attacks with no blocker whiff, so
  the fight is about breaking the front line (reach, thrash, trample, magic,
  consume spells) — every positional keyword earns its keep.
- **Stall protection.** `max_rounds` (50) tiebreaks on remaining forces, so
  a wall-vs-wall stalemate still resolves.

Bosses can later add the **hero-HP duel** variant from the Shadow Road
(commander HP, overkill carry-through, Gathering Power on turns 3/6/9) as a
second win condition layered on top; see milestone M4.

## 3. Run structure

```text
ACT I  Whispering Woods   (nature pool)   5 nodes: 3 skirmish → 1 elite → 1 boss
ACT II Sunken Caverns     (chaos pool)    5 nodes
ACT III Emberpeak         (war pool)      5 nodes
ACT IV Shadowspire        (balance pool)  5 nodes: elite → boss → FINAL
```

- **Node types**
  - *Skirmish* — standard faction deck from a level-banded pool
    (`pool: {kinds, lvMin, lvMax, size}` — same idea as the Lua campaign).
  - *Elite* — fixed deck + one scripted power (muster / bloodlust / hunger…).
  - *Boss* — fixed deck, scripted power, enlarged deck size (harder to wipe),
    later hero-HP duel.
  - *Camp* (between acts) — choose one of: heal the run, +1 max crystal for
    the next battle, or a bonus recruit.
- **Recruit draft after every victory** — pick 1 of 3 cards from the act's
  faction pool (or skip for a bolestone/run-heal). This is the Lua campaign's
  3-card recruit, verbatim in spirit; it is the single biggest excitement
  lever because every win changes your next fight.
- **Run persistence** — one JSON save (`user://run_save.json`): act, node,
  deck list, boons, cleared flags. Mirrors `campaign_service.lua`'s save
  block. Death/abandon = reset to Act I with a run summary (best node, cards
  seen).
- **Replayability knobs** — enemy pools are seeded per run; boss decks stay
  authored so the climax is always tuned.

## 4. Excitement beats (and how each is wired)

| Beat | Mechanic | Where |
|---|---|---|
| Early tension | 2 monsters + 2 items opening hand, 3 starting crystals, +3 crystals each new round, first deploy on turn 1 | `battle_engine.start()` |
| Constant choices | deploy vs equip vs consume vs **sacrifice** (once per turn) | `handle_move` / `handle_sacrifice` |
| Comeback feel | kill gives the killer +1 crystal; kill-target spells refill the board | `_damage_slot` |
| Escalation | scripted enemy powers fire at the start of the enemy turn | `_fire_enemy_power` |
| Countdown drama | wipeout meters tick down on every death | `forces_bar.gd` |
| Payoff | 3-card recruit draft after each win | M2 |
| Climax | boss node with authored deck + power; ENRAGE-style phase 2 | M3/M4 |
| Speed | every animation ≤0.22 s, FAST toggle, click-to-advance | `battle_presenter.gd` |

## 5. Content pipeline

Follow the repo's established generator pattern (JSON is canonical, code is
generated, never hand-edited twice):

```text
archive/legacy_lua/content/campaign_data.json  (Lua campaign — keep as-is for the APK)
godot/data/run_acts.json              ← NEW: act/node/draft definition
        │  godot/tools/export_run.py
        └─► godot/data/run_acts.gen.json   (validated copy the game loads)

archive/legacy_lua/csv_data/all_card_config.csv  ← already exported by
        │  godot/tools/export_cards.py (balance pass: see CARD_DESIGN.md)
        ├─► godot/data/cards_player.json (level-1 draftable pool)
        └─► godot/data/cards_enemy.json  (levels 2+, tokens, flags=0 bosses)
```

- Card pool: the full CSV pool is already exported — drafts and enemy pools
  draw from real factions/kinds, no hand-authoring of cards.
- Validation: `BattleEngine.validate_content` + a new run-schema validator;
  tests fail the build on unknown ids, wrong pile types, or a node whose pool
  cannot fill a deck.

## 6. Milestones

- **M0 — Engine parity (done)**: full Lua mechanics port, deck-wipeout win
  condition, seeded determinism, scripted-power framework (muster, plunder,
  bloodlust, overgrowth, hunger, flamewave), GUT suite, CI.
- **M1 — Battle feel**: presenter polish pass — sound hooks, screen shake on
  kills, improved log, mobile-safe layout. Acceptance: full battle playable
  end-to-end at FAST speed without visual drift (sync-from-engine audit).
- **M2 — Run scaffold**: `run_acts.json` schema + loader, act/node map
  screen (read-only list first), encounter launch from a node, recruit draft
  panel after victory, run save/load. Acceptance: play Act I end-to-end with
  a draft after each win; GUT tests for draft legality and save round-trip.
- **M3 — Encounter variety**: camp nodes, seeded faction pools, elite fixed
  decks, run boons (+crystal, heal, bonus recruit). Acceptance: two runs
  from the same seed produce identical node decks.
- **M4 — Boss climax**: hero-HP duel variant (overkill carry-through,
  Gathering Power, ENRAGE/ECLIPSE phase 2) as the boss-only ruleset layered
  on the wipeout core; campaign result summary. Acceptance: ported Lua
  campaign boss tests (`campaign_battle_test.lua` scenarios) replay green.

## 7. Balance levers

- **Deck size** = fight length under wipeout (skirmish 8–10 monsters, elite
  10–12, boss 12–14 + muster tokens).
- **lvMin/lvMax banding** per act keeps early nodes winnable with a starter
  deck of ~10 monsters / 7 items (current `battle_setup.json`).
- **Scripted powers** are the difficulty dial: one power per elite/boss, none
  on skirmishes (except the training battle's muster as a tutorial beat).
- Instrument first: log win rate, rounds, and remaining forces per node to
  `user://run_log.json` before any hand-tuning (same idea as
  `campaign_balance_diag.lua`).

## 8. Guardrails

- Rules stay in `scripts/core/` with zero Node dependencies; the map, drafts
  and saves are data + presentation only.
- One win condition source of truth: `check_game_over()`. New victory types
  (hero duels) extend it, never bypass it.
- Animations never decide rules; the presenter may drift, the final sync may
  not.
- No new card-specific code: every new behavior is a power id the engine
  already understands (or a new engine power with a rules test first).
