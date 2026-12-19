# PVE Plan — The Shadow Road (Godot)

Status: **M0–M2 implemented; M3 partly implemented; M4 (final boss phase) is
behind a decision gate.**

Goal: an exciting PVE campaign whose encounter goal is **wipe out the enemy
deck**, with authored acts and a recruit draft after every victory.

## 1. What exists today

The hybrid structure below is live in `godot/` and covered by the GUT suite:

- **Authored acts and nodes** in `godot/data/campaign.json`: four regions
  (Whispering Woods, Sunken Caverns, Emberpeak, Shadowspire), nineteen nodes.
  Skirmish nodes generate a seeded faction deck from a level/cost band; elite
  and boss nodes use fixed `deckIds`; tokens live in the same file.
- **Route map** (`scripts/ui/route_map.gd`): beat-by-beat act path with the
  active node, cleared nodes and an ENTER prompt.
- **Faction starter decks** (`data/factions.json`): pick one of five factions,
  get its 10-creature/7-item deck and matching opening hand.
- **Recruit draft after each win** (`campaign_session.gd`, `campaign_menu.gd`):
  preview all five factions' three offers, recruit one card, or skip to remove
  a card from the deck. Offers are deterministic for the save.
- **Run save** (`user://shadow_road.json`, schema version 1): route, deck,
  opening hand, draft phase and retry state survive a reload.
- **Scripted encounter powers** in `battle_engine.gd`: `muster`, `plunder`,
  `bloodlust`, `overgrowth`, `hunger`, `flamewave`, `warding` and `toll`.
- **Content**: 440 player cards and 1,145 enemy cards in a single canonical
  `godot/data/cards.json`. Enemy non-consume cards carry only active keywords;
  see `CARD_DESIGN.md`.

## 2. Encounter goal: deck wipeout

Every encounter is won by **wiping out the enemy's monsters everywhere they
exist — draw pile, hand and board**. You lose the moment your own forces hit
zero. This is implemented and locked by tests in `battle_engine.gd`.

Design consequences:

- **The wipeout meter is the drama.** Both bars show `N / START LEFT`; every
  kill, sacrifice and unsummon moves them.
- **Sacrifice is a real decision.** Sacrificing your own monster accelerates
  your economy but lowers your wipeout meter.
- **No face damage means boards matter.** Unblocked attacks whiff, so the
  fight is about breaking the front line with reach, thrash, trample, magic
  and consume spells.
- **Stall protection.** `max_rounds` (50) resolves stalemates.

## 3. Run structure

```text
ACT I   Whispering Woods  (nature pool, 3 skirmish -> elite -> boss)
ACT II  Sunken Caverns    (chaos/fortune pools, 3 skirmish -> elite -> boss)
ACT III Emberpeak         (war pool, 3 skirmish -> elite -> boss)
ACT IV  Shadowspire       (balance pool, 2 skirmish -> elite -> final boss)
```

Implemented node types:

- **Skirmish** — seeded faction deck from `pool` (`kinds`, level band, cost
  cap, size, item count), with an optional opening-deploy limit.
- **Elite** — fixed deck plus one scripted power.
- **Boss** — fixed deck, scripted power and boss card; the final node has
  `final: true`.
- **Recruit draft** — after every victory, with deterministic offers and the
  skip-to-thin alternative.
- **Retry** — a loss marks the run failed but does not advance the node;
  **Retry encounter** returns to the route map at the same node.

Planned or not yet implemented:

- **Camp nodes** (rest / bonus recruit / crystal boon) between acts.
- **Run boons** and inter-act rewards.
- **Persistent run log** for balance telemetry (`user://run_log.json` is not
  written yet; balance work uses `tests/campaign_sim.gd`).

## 4. Content pipeline

`godot/data/cards.json` is the single card source. `campaign.json` is the
single campaign source (`schemaVersion`, starter collection, tokens, regions
and nodes). There is no generated `run_acts` copy and no exporter: edit the
two JSON files directly, then run:

```sh
python3 godot/tools/run_checks.py --tests
```

`campaign_session.gd` validates node decks, pools and faction starters when it
loads a run; `test_campaign_session.gd`, `test_campaign_encounters.gd`,
`test_campaign_factions.gd` and `tests/campaign_sim.gd` cover the flow.

## 5. Milestones

| Milestone | Status | Notes |
|---|---|---|
| **M0 — Engine parity** | Done | Full battle rules, deck-wipeout win condition, seeded determinism, scripted powers, GUT suite, CI. |
| **M1 — Battle feel** | Done | Presenter animations, sound hooks, shake, log, fast mode, settings dialog, hand fan layout. |
| **M2 — Run scaffold** | Done | `campaign.json`, route map, encounter launch, five-faction starter picker, recruit draft, deck thinning, save/reload, retry. |
| **M3 — Encounter variety** | Partial | Implemented: seeded pools, fixed elite/boss decks, scripted powers (muster, plunder, bloodlust, overgrowth, hunger, flamewave, warding, toll), opening-deploy limits. Not yet: camp nodes, run boons. |
| **M4 — Boss climax** | Done (option A) | `s4` uses the wipeout-compatible `toll` power: Umbral Toll drain from enemy turn 3 and ECLIPSE Wraithguard below half starting monsters. Hero-health phase B remains deferred behind the gate below. |

## 6. Final boss decision: hero-health phase

The current release uses **option A: wipeout-only final boss**. `s4` keeps
the wipeout win condition and uses a wipeout-compatible `toll` power adapted
from the old hero-duel draft:

- **Umbral Toll:** from enemy turn 3, drains 1 HP from the player's front
  creature and heals the enemy's most wounded creature 1 HP.
- **ECLIPSE:** once the enemy holds fewer than half of its starting
  monsters (deck + hand + board), it summons up to two Wraithguard (2/2).

Because wipeout mode has no hero HP, "below half HP" means fewer than
half of the starting monster count for both `toll` and `flamewave`. The
hero-health phase remains deferred; revisit option B only if the gate
below passes.

| Option | What it means | Cost | Recommendation |
|---|---|---|---|
| **A. Wipeout-only final boss** | Keep the current `s4` encounter with the wipeout-compatible `toll` power (drain + ECLIPSE), with wipeout as the win condition | Done; reuses the deck, Wraithguard token and ECLIPSE trigger | **Current release** |
| **B. Boss-only hero-health phase** | Add a boss-only phase with hero HP, overkill carry-through and scripted boss triggers, switched on by a node flag | Medium: new win-condition state, presenter HUD, save/result handling, dedicated tests | **Prototype only after the gate below passes** |
| **C. Full hero-duel campaign rules** | Replace wipeout with hero duels across the campaign | High; breaks the game's core identity | Not recommended |

### Decision gate for option B

Keep option A unless **both** product and technical conditions are met:

1. **Playtest signal:** `tests/campaign_sim.gd` in full mode (real decks, not
   smoke decks) and manual playtests show the final boss is the weak point —
   for example the final boss win rate is outside a 45–65% target band after
   players reach it, or final fights end too quickly (median under 5 rounds)
   or feel decided before the boss's `toll`/ECLIPSE triggers matter.
2. **Clear fantasy:** playtesters ask for a boss-health bar or a distinct
   final-boss climax, not just a harder deck. If the problem is only
   difficulty, tune `s4` deck size, `toll` timing or ECLIPSE first.
3. **Technical readiness:** define hero HP and its loss condition before
   coding, keep `check_game_over()` as the single win-condition source, and
   add engine tests for hero damage, overkill carry-through, ECLIPSE and a
   save/reload result before any presenter work.

Option B stays deferred for this release. If the gate passes later, build
it behind a `hero_phase` node flag so non-boss encounters and all existing
wipeout tests stay unchanged. Acceptance for option B: a full campaign
simulation reaches the final boss and resolves it; unit tests cover hero
HP, carry-through, the phase transition and the wipeout fallback; the
result screen reports the same fields for both variants.

## 7. Balance levers

- **Deck size** under wipeout controls fight length (skirmish ~5–9, elite
  12, boss 9–10 fixed cards + scripted summons).
- **Level/cost bands** keep early nodes winnable with a faction starter deck.
- **Scripted powers** are the difficulty dial: one per elite/boss, none on
  skirmishes (except the tutorial training battle's muster). Overgrowth
  grows at most two Saplings per battle; Flamewave and Toll trigger their
  phase change when the enemy holds fewer than half its starting monsters.
- Measure before tuning: `make godot-campaign-sim ARGS="--mode full --runs 5"`
  and the `tests/campaign_sim.gd` report (battles, wins, losses, rounds).

## 8. Guardrails

- Rules stay in `scripts/core/` with zero Node dependencies; the map, drafts
  and saves are data plus presentation only.
- One win-condition source of truth: `check_game_over()`. Any new victory
  type extends it and never bypasses it.
- Animations never decide rules; the presenter may drift, the final sync may
  not.
- No new card-specific code: every new behaviour is a power id the engine
  already understands, or a new engine power with a rules test first.
