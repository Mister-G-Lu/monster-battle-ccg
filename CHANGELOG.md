# Changelog

Notable development snapshots. Release archives are built by the `v*` tag workflow.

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
