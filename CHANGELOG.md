# Changelog

Notable development snapshots. Release archives are built by the `v*` tag workflow.

## Unreleased

### Campaign and content
- Added the War formation package: four rare War cards and three presence-only
  keywords, with original SVG art. Dread Vanguard (`110211`, cost 3, 5 HP,
  Melee 2 · Fear · Demoralize 1), Shieldwall Veteran (`110221`, cost 3, 5 HP,
  Melee 2 · Shield 1 · Aggro), Bloodied Champion (`110231`, cost 4, 6 HP,
  Melee 2 · Thrash 1 · Onslaught) and Trophy Plate (`21030`, cost 3 armor,
  4 durability, Spoils · Rally 1). Fear swaps the enemy front with the
  lowest-current-HP back-row unit after a surviving Melee hit (once per battle
  per unit); Onslaught grants one extra Melee attack after a Melee kill (once
  per round per unit); Spoils deals 1 damage to the enemy front for each living
  carrier when its owner sacrifices a card (ignores Shield and armor). The
  player pool is now 454 cards (War 75). In the 400-campaign Standard audit
  clears are 25/400 (6.25%) vs 23/400 (5.75%) and battle wins 4885/5260
  (92.9%) vs 4844/5221 (92.8%); War primary clears are 13/80 vs 8/80, and all
  five primary factions still clear. Follow-up War-only probes (160 campaigns)
  show the bot drafted Dread Vanguard 0 times and stripping Fear changed
  nothing (22/160 clears with and without); fixed-deck probes (800 games per
  build) put Dread Vanguard at 56.9% vs 48.0% for base War, with extra
  Rally+Counter items adding only about 1 point. See
  `godot/docs/PVE_ROGUELITE_PLAN.md`.
- Removed the `hunger` encounter power and c5's Hungering Dark. The Drowned
  Throne keeps its fixed eight-monster Fortune deck with no items and no
  scripted power. In the 400-campaign audit c5 losses fell from 73/322 (22.7%)
  to 4/322 (1.2%) with Hunger removed alone; clears rose from 26/400 (6.50%)
  to 29/400 (7.25%) before the roster changes below. The engine, encounter
  builder, route-screen notes and tests no longer support `hunger`.
- Mixed area-fit monsters into the remaining mono-melee campaign rosters: `e1`
  and `e2` now use `monsterIds` rosters (War guards plus Emberpeak Naughty Imp,
  Demon Dwarf, Butterbat, Lazydragon, Lava Ooze, Sharp Flake, Mad Dwarf or Rock
  Monster); `e3`/`e4` and the fixed `w4`/`w5`/`c3` decks swap some melee copies
  for extra-faction Magic, Reach or Ranged creatures. Every encounter now has
  at least three back-row-capable monsters and every pool has at least a quarter
  of its candidates. In the 400-campaign audit battle wins are 4844/5221
  (92.8%) vs 4756/5130 (92.7%) baseline and clears 23/400 (5.75%) vs 26/400
  (6.50%), because e1-e4 loss rates rise (5.2% / 10.6% / 12.6% / 23.1%) while
  c5 drops to 1.0% and e5 is 22.2%.
- Tuned the Act III boss (`e5`, Ember Colossus): Molten Core's Flame Wave now
  deals 1 damage instead of 2, and armor absorbs that damage first. The wave still
  ignores Shield and other attack defenses.
- Rebuilt the `e5` Ember Colossus guard pool. Half of the 12 candidates are now
  other-faction monsters that fit a magma chamber: Lava Ooze, Naughty Imp, Demon
  Dwarf, Rock Monster, Lazydragon and Butterbat. The boss draws 7 guards, so back-row
  Magic and Reach attackers take part instead of idle melee. Its equipment is much
  weaker: 4 items (was 5), item level 1 (was 3), cost at most 3 (was 4), and item
  score at most 210. Excalibur, Armor of Darkness and Protector can no longer appear.
  Campaign pools accept optional `monsterIds` and `itemMaxScore` fields.
- Reordered difficulty tiers so difficulty climbs faster: Tier 3 now starts timed
  enemy powers 1 round earlier, Tier 4 adds the -1 starting crystal, and Tier 5
  (Total Assault) gives all enemy deck creatures +1 HP (skirmishes included).
  Removed the Camp Rest card-removal penalty from tiers; Camp Rest stays a normal
  camp choice.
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
