# Changelog

Notable development snapshots. Release archives are built by the `v*` tag workflow.

## Unreleased

### Campaign and content
- Completed the two-faction bridge set: ten cost-5 cards now cover all ten pairs
  of the five factions. New cards: Spoils Bombardier, Bastion Justicar, Gilded
  Thornseer, Blightroot Behemoth and Entropy Magister, each with lore and original
  SVG art (`190106`–`190110`).
- Added strict content checks for card `power_list` entries: only known fields,
  known power names, nonnegative integer values, valid `type` and `target_type`.
  Failures are caught by `BattleContent.validate_content`, GUT content tests and
  the static `check_godot_sanity.py` gate, which reads the shared `KNOWN_POWERS`
  list and also requires a dual-faction player card for every faction pair.
- Added per-run history and lifetime profile totals (profile schema v3):
  `defeats`, `total_rounds` and the newest 20 finished runs stored newest-first.
  A failed battle records or updates one entry; retrying and winning turns it into
  a `won` entry without duplicates. Version 2 and 1 profiles migrate safely.
- Added the home **Profile** screen: lifetime clears, defeats, rounds and
  discovered cards plus a scrollable recent-run list with result, warband, opening,
  tier, last node, progress and rounds.

## 0.3.0 — 2026-12-21 — Duo-faction starters and code-health pass

### Campaign and content
- Default Starter deck now uses two steps: pick a first faction, then a different
  partner faction. The partner adds 5 cards (3 creatures + 2 faction items) from
  explicit validated `duo.core` / `duo.partner` data in `factions.json`; the starter
  stays 10 creatures + 7 items. The 5 partner cards turn on the mixed deck bonus
  (+1 starting crystal) from battle 1. The second-step card tooltip lists the exact
  partner cards.
- Reward drafts stay open to all five factions, including War. Pack draft keeps its
  single faction pick and has its own heading. Corrupt or old saves clear stale
  partners and unknown primary factions safely.
- Added five difficulty tiers, per-run help options (Crystal +1, Camp Rest +1) and
  persistent card discovery with a Card Explorer screen (faction, neutral and dual
  filters; faction or crystal sort; undiscovered cards greyed out).
- Added five two-faction bridge cards: Briar Oathkeeper, Thornwrit Oracle,
  Ledger Sphinx, Mirage Corsair and Cinderbrand Reaver. The `c5` encounter uses a
  fixed deck. Balance and bot-run notes are in `godot/docs/PVE_ROGUELITE_PLAN.md`.
- Simulator adds `--duo cycle|solo` for starter comparisons.

### Code health and tooling
- Split large scripts per ADR-0006–0008: battle engine collaborators
  (`BattleCombatResolver`, `BattleDeploymentSystem`, `BattleEncounterSystem`,
  `BattleStatusSystem`), playback and interaction helpers (`BattleEventAnimator`,
  `BattleInteractionController`), `KeywordIconDrawer`, campaign helpers
  (`CampaignDraftSystem`, `CampaignPackSystem`, `CampaignEncounterBuilder`) and
  dedicated campaign screen scripts. `CardExplorer` backs the collection view.
- Updated architecture/design/UI guides and ADRs. Added the cross-platform
  `run_godot.py` launcher and `godot_binary.py` resolver, plus GDScript parse
  and simulator check tooling.
- Full gate: 327/327 tests pass, changed-line coverage 97.0% (2026-12-21).

## 0.2.0 — 2026-12-20
- Previous release baseline: versioned Windows/Linux release packaging and CI
  release workflow.
