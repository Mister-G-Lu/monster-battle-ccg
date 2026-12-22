# PVE Plan — The Shadow Road (Godot)

Status: **M0–M6 implemented (M4 uses option A, the wipeout-only final boss).
Inter-act camps, camp boons, the persistent run log, optional difficulty tiers,
per-run help options, the persistent clear/discovery/run-history profile, the `c5`
fixed-deck fix, two-faction starter decks, the Card Explorer, the home Profile
screen and all ten two-faction bridge cards are live.**

Goal: an exciting PVE campaign whose encounter goal is **wipe out the enemy
deck**, with authored acts and a recruit draft after every victory.

## 1. What exists today

The hybrid structure below is live in `godot/` and covered by the GUT suite:

- **Authored acts and nodes** in `godot/data/campaign.json`: four regions
  (Whispering Woods, Sunken Caverns, Emberpeak, Shadowspire), nineteen nodes.
  Skirmish nodes generate a seeded faction deck from a level/cost/score band
  with capped items; elite and boss nodes use fixed `deckIds` (including any
  authored item cards, with no random item fallback); tokens live in the same
  file.
- **Route map** (`scripts/ui/campaign/route_map.gd`): beat-by-beat act path with the
  active node, cleared nodes and an ENTER prompt.
- **Duo-faction starter decks** (`data/factions.json`, `campaign_session.gd`):
  starter mode asks for a first faction, then a second (`choose_primary_faction`
  -> `choose_secondary_faction`), and builds a 10-creature/7-item deck from the
  primary's explicit `duo.core` (7 creatures + 3 faction items), the partner's
  explicit `duo.partner` (3 creatures + 2 faction items) and the 2 shared items.
  Duo data is validated against the faction starter (counts, pool, type, no
  duplicate inside a group); missing or invalid duo data rejects the pick. The
  secondary screen tooltip lists the exact 5 partner cards. The deck stays 17
  cards and the 15 + 15
  recruit cap stays unchanged. Every solo starter still mixes melee, ranged and
  magic answers across its monsters and items; monsters use at least two attack
  types (no type above 80%), items add at least two attack choices (no type above
  70%), no attack type exceeds 70% of all attacking cards, and the opening 2
  monsters + 2 items show at least two attack types including a non-melee option
  (covered by `test_starter_decks_offer_varied_attack_choices`). The 5 partner
  cards meet `MIXED_DECK_MIN_CARDS`, so a duo starter begins every battle with 4
  crystals (base 3 + mixed bonus 1). `clear_primary_faction` returns to step 1;
  old saves without `secondary_faction` load as solo warbands; the simulator's
  `--duo solo` reproduces the old mono starter. Pack draft keeps one faction pick
  because it already opens all five faction packs.
- **Pack draft opening (optional alternate opening)** (`campaign_pack_system.gd`,
  `campaign_deck_screen.gd`): the faction picker toggles **Starter deck** / **Pack
  draft** (`run.opening`; starter is still the default). Pack draft opens one seeded
  pack per faction: the chosen faction pack gives 4 monsters + 4 items (3 faction items
  + 1 neutral gear), each other pack gives 3 monsters + 3 items (2 faction items +
  1 neutral gear), for 32 cards (16 monsters + 16 items). Every card is player-pool,
  cost ≤ 4, and at most 2 copies across all packs; each pack has one faction equip, one
  faction armor, one neutral `all` non-consume gear, at least one monster costing ≤ 2
  and at least two monster attack types. Cards go to `run.reserve`; the build screen
  requires 10 monsters + 10 items (10/10 build cap; **Auto-build** fills the top 10 by
  card score). The route gains **View deck** (a read-only current-deck popup on the
  route, reward and camp screens) and **Edit deck** (phase `deck`) in both opening
  modes. The editor cap is 12 monsters + 12 items in pack mode
  (`MAX_DECK_MONSTERS`/`MAX_DECK_ITEMS`) and 15 + 15 for starter decks; **Auto-build**
  (in the build screen and the editor) refills to the cap; pack recruit picks go to the
  reserve, and Camp Rest removal searches the deck then the reserve and keeps the last
  monster in the deck. Starter decks grow with
  recruit picks up to 15 monsters + 15 items (`STARTER_MAX_MONSTERS`/`STARTER_MAX_ITEMS`);
  a pick for a full pile finishes the reward without adding the card.
- **Recruit draft after each win** (`campaign_draft_system.gd`, `campaign_draft_screen.gd`
  with `campaign_session.gd` facade):
  preview all five factions' three offers, recruit one card, or skip the recruit
  (the reward ends with the deck unchanged). Offers are deterministic for the save. Every fifth
  draft (run nodes 3, 8, 13 and 18) one shared neutral `all` armor or equip
  card fills the third slot on every faction tab (two-copy limit), marked
  `NEUTRAL GEAR AVAILABLE`; the seed only picks which neutral card.
  Neutral consumes stay out of the draft.
- **Mixed deck bonus** (`campaign_session.gd`): a battle deck with at least 4 cards
  that add a real faction other than the starter faction starts every battle with +1
  crystal (`MIXED_DECK_MIN_CARDS` = 4, `MIXED_DECK_CRYSTAL_BONUS` = 1). Neutral `all`
  cards do not count; a dual-faction bridge card counts once. Only `run.deck` counts
  (pack reserve cards do not). The bonus stacks with camp Crystal boons and the Crystal
  help option, and is computed from the deck, so it needs no save field. It is shown on
  the faction picker, the draft, the route summary (`Mixed deck +1`) and the camp
  starting-crystal line. A duo starter already holds 5 partner cards, so its bonus is
  active from battle 1; pack decks are mixed by construction and get the same bonus.
  Reward drafts are never limited to the starter's two factions: all five tabs,
  including War, stay open for every pick.
- **Inter-act camps and boons** (`campaign_session.gd`, `campaign_camp_screen.gd`):
  after the victory draft that opens Acts II, III and IV (node indices 5,
  10 and 15) the run enters a camp. Each camp offers one choice: Rest
  (remove up to `camp_rest_removals()` cards: base 2, +1 with the Camp Rest
  help option), Recruit (bonus recruit draft; backing out
  returns to the camp) or Crystal (+1 starting crystal for the rest of the
  run, applied only to the player's side). A camp does not consume a route
  node.
- **Optional difficulty tiers, help options and profile**
  (`campaign_session.gd`, `campaign_faction_screen.gd`, `campaign.json`
  `difficultyTiers`): five cumulative tiers unlock one at a time on campaign
  completion and are stored in `user://shadow_road_profile.json` (schema version 3:
  `version`, `clears`, `best_tier_cleared`, `highest_tier_unlocked`,
  `discovered_cards`, `defeats`, `total_rounds`, `run_history`). Version 2
  profiles keep discoveries and load an empty history; version 1 profiles migrate
  with empty discoveries and an empty history. `run_history` keeps the newest 20
  finished runs (newest first): `run_seed`, `faction`, `secondary_faction`,
  `opening`, `tier`, `result` (`won`/`failed`), `cleared_nodes`, `total_nodes`,
  `last_node`, `last_node_name`, `rounds`, `ended_at`. A lost battle writes or
  updates one `failed` entry; retrying and losing again updates that same entry;
  finishing the run turns it into `won`. `defeats` counts lost battles and
  `total_rounds` counts rounds from every finished battle, so lifetime totals stay
  accurate after history trims. Tier 1 adds +1 HP
  to elite deck monsters, Tier 2 also +1 HP to bosses, Tier 3 starts timed
  enemy powers 1 round earlier (warding is passive and unchanged; overgrowth
  reaches two Saplings one round sooner), Tier 4 starts each battle with 1
  less crystal and Tier 5 also adds +1 HP to skirmish deck monsters (so all
  enemy deck creatures have +1 HP). Difficulty tiers never change Camp Rest.
  Help options are
  per-run toggles on the faction screen, not permanent stats: Crystal +1
  (start every battle with 1 more crystal) and Camp Rest +1 (remove 1 more
  card at Camp Rest). Help never changes the profile or tier unlocks. The
  run-end screen shows best clear and next unlocked tier.
  Card discovery (`discover_cards`) records player-pool ids on faction choice
  (starter cards), pack opening (all pack cards), recruit picks and Training
  battle entry; discoveries persist across clears. The home **Card Explorer**
  shows only player cards, greys undiscovered cards and filters/sorts by faction
  (`any`, War/Fortune/Balance/Nature/Chaos, neutral, dual) and crystal cost
  (`core/card_explorer.gd`). The home **Profile** button opens a record screen
  with lifetime clears, defeats, rounds and discoveries, plus the recent run rows
  newest first in a compact scroll (`campaign_profile_screen.gd`).
- **Run log** (`user://run_log.json`, schema version 1): every run writes
  battle (with rounds), recruit, remove and camp events; reward and camp
  events record the source battle node. The active log is
  capped at 64 entries and is deleted and rewritten when a new run starts,
  so old runs cannot pile up.
- **Run save** (`user://shadow_road.json`, schema version 1): route, deck,
  opening hand, opening mode, pack reserve/opening packs, draft phase, camp phase,
  selected `tier`, `help` toggles and retry state survive a reload. The profile is
  stored separately in `user://shadow_road_profile.json` (schema version 3; version 2
  loads with discoveries kept and an empty history, and version 1 loads with
  clears/tier kept and empty discoveries and history).
- **Scripted encounter powers** in `battle_encounter_system.gd` (called through the
  `battle_engine.gd` facade): `muster`, `plunder`, `bloodlust`, `overgrowth`,
  `flamewave`, `warding` and `toll`. An optional `round_shift` (Tiers 3-5 set 1) moves
  their first trigger round earlier; `warding` is passive and unchanged.
- **Content**: 454 player cards and 1,117 enemy cards in a single canonical
  `godot/data/cards.json`. Random enemy pools skip tokens and `flags: 0`
  rule-breakers; every non-Fortune enemy equipment card is reachable in a pool
  or fixed deck. `c5` is now a fixed Fortune monster deck, so Fortune enemy
  equipment has no campaign pool. Enemy non-consume cards carry only active keywords.
  Disease is live: Diseased units get -1 Melee, Ranged and Magic strength for
  2 rounds; consume `Disease` and `Disease All` apply it too. Five cost-5
  ten cost-5 two-faction bridge monsters (`190101`-`190110`) cover all ten faction
  pairs and are draft-only because packs cap at cost 4; they show in both parent
  recruit tabs with one two-copy limit. Card validation rejects unknown or
  malformed `power_list` entries (unknown fields/names, non-integer values,
  bad type or target_type) in `BattleContent.validate_content` and
  `check_godot_sanity.py`; the static gate also requires a dual-faction player
  card for every faction pair. See `CARD_DESIGN.md`.

## 2. Encounter goal: deck wipeout

Every encounter is won by **wiping out the enemy's monsters everywhere they
exist — draw pile, hand and board**. You lose the moment your own forces hit
zero. This is implemented and locked by battle engine tests through the
`battle_engine.gd` facade.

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
ACT I   Whispering Woods  (nature pool, 3 skirmish -> elite -> boss) -> camp
ACT II  Sunken Caverns    (chaos/fortune pools, 3 skirmish -> elite -> boss) -> camp
ACT III Emberpeak         (war pool, 3 skirmish -> elite -> boss) -> camp
ACT IV  Shadowspire       (balance pool, 2 skirmish -> elite -> final boss)
```

The camp opens after the victory recruit for the Act boss, before the first
node of the next act.

Implemented node types:

- **Skirmish** — seeded faction deck from `pool` (`kinds`, level band, cost
  cap, optional `maxScore` outlier cap, size, and item caps/count), with an
  optional opening-deploy limit. An optional non-empty `monsterIds` list draws
  monsters only from those exact card ids and skips the other monster caps;
  items still follow `kinds` and the item caps, which include optional
  `itemMaxScore`. Pools without `monsterIds` draw monsters that fit the pool
  faction; neutral `all` items and consume cards are always legal, but
  equip/armor must match a pool monster kind. Tokens and `flags: 0` cards never
  enter random pools; `w3` allows item level 3/cost 4, so Nature enemy gear is
  reachable. Acts II and III use fixed late-skirmish decks for `c3` and `e3`
  (no scripted power); `e5` keeps a seeded pool with power `flamewave` (see the
  2026-12-22 roster/equipment redesign below), and `c5` is a fixed
  eight-monster Fortune deck with no items and no scripted power (the 2026-12-20
  c5 fix kept the fixed deck; `hunger` was removed on 2026-12-22). The route
  screen shows a visual
  `ENEMY SCOUT` of up to three actual cards from the exact seeded enemy deck
  (two creatures plus one item, or three creatures when the deck has no
  items) as clickable `CardView`s before the player enters the encounter.
  The recruit draft header names only the next encounter and act, with a
  `SCOUT ENEMY` button that opens the same visual scout in a popup.
- **Elite** — fixed deck (monsters plus any authored items in `deckIds`,
  each equip/armor matching a deck monster faction) and one scripted power;
  no random items are added.
- **Boss** — scripted power and boss card; the final node has `final: true`.
  Act I (`w5`), Act II (`c5`: eight Fortune monsters, 59 HP, no items) and
  Act IV (`s4`) bosses use fixed decks; Act III boss `e5` keeps a seeded pool
  with power `flamewave`, a curated 12-card roster (6 War guards and 6
  magma-fit monsters from the other four factions) that draws 7 guards, and
  weaker items. The `c5` fix replaced its random Fortune pool with the fixed
  monster deck to lower Act II arrival loss.
- **Camp** — between acts after the boss victory recruit: Rest (remove up to
  `camp_rest_removals()` cards), Recruit (bonus draft) or Crystal (+1 starting
  crystal for the rest of the run).
- **Recruit draft** — after every victory, with deterministic offers and the
  skip-to-thin alternative.
- **Retry** — a loss marks the run failed but does not advance the node;
  **Retry encounter** returns to the route map at the same node. Retry keeps
  the same battle seed, so the enemy roster and draw order repeat; a loss is
  learnable, not a shuffle reroll.

Not implemented yet:

- No additional meta-progression beyond the profile's clear count, difficulty
  tier unlocks and card discovery. Help options are per-run toggles and never change
  permanent stats; `run.boons` still stores only `start_crystals`.

## 4. Content pipeline

`godot/data/cards.json` is the single card source. `campaign.json` is the
single campaign source (`schemaVersion`, starter collection, tokens, regions
and nodes). There is no generated `run_acts` copy and no exporter: edit the
two JSON files directly, then run:

```sh
python3 godot/tools/checks/run_checks.py --tests
```

`campaign_session.gd` (with `campaign_encounter_builder.gd` for enemy decks, pools
and scout previews) validates node decks, pools and faction starters when it
loads a run; `test_campaign_session.gd`, `test_campaign_encounters.gd`,
`test_campaign_factions.gd` and `tests/simulations/campaign_sim.gd` cover the flow.

## 5. Milestones

| Milestone | Status | Notes |
|---|---|---|
| **M0 — Engine parity** | Done | Full battle rules, deck-wipeout win condition, seeded determinism, scripted powers, GUT suite, CI. |
| **M1 — Battle feel** | Done | Presenter animations, sound hooks, shake, log, fast mode, settings dialog, hand fan layout. |
| **M2 — Run scaffold** | Done | `campaign.json`, route map, encounter launch, five-faction starter picker, optional pack-draft opening with deck build/editor, recruit draft, deck thinning, save/reload, retry. |
| **M3 — Encounter variety** | Done | Seeded pools, fixed elite/boss decks, scripted powers (muster, plunder, bloodlust, overgrowth, flamewave, warding, toll), opening-deploy limits, inter-act camps (rest/recruit/crystal), camp boons and the persistent run log. |
| **M4 — Boss climax** | Done (option A) | `s4` uses the wipeout-compatible `toll` power: Umbral Toll drain from enemy turn 3 and ECLIPSE Wraithguard below half starting monsters. Hero-health phase B remains deferred behind the gate below. |
| **M5 — Faction variety and code health** | Done (v0.3.0, 2026-12-21) | Two-faction starter decks with explicit duo data; reward drafts stay open to all five factions; Card Explorer and card discovery; five two-faction bridge cards; difficulty tiers, help options and profile; ADR-0006–0008 helper splits. |
| **M6 — Complete bridge set and run history** | Done (unreleased, 2026-12-21) | Five new bridge cards (`190106`–`190110`) complete all ten faction pairs; strict card power-key validation in runtime and sanity checks; profile schema v3 with lifetime defeats/rounds, 20-run history and the home Profile screen. |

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

1. **Playtest signal:** `tests/simulations/campaign_sim.gd` in full mode (real decks, not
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

- **Deck size** under wipeout controls fight length (skirmish 6–8 monsters
  plus 3–5 capped items; fixed elites/bosses 8–20 monsters plus authored
  items and scripted summons).
- **Level/cost/score bands** keep early nodes winnable with a faction starter
  deck; `maxScore` keeps 640–800-score outlier monsters out of regular
  skirmish pools.
- **Scripted powers** are the difficulty dial: one per elite/boss, none on
  skirmishes (except the tutorial training battle's muster). Overgrowth
  grows at most two Saplings per battle; Flamewave and Toll trigger their
  phase change when the enemy holds fewer than half its starting monsters.
- Measure before tuning: `make godot-campaign-sim ARGS="--mode full --runs 5"`
  and the `tests/simulations/campaign_sim.gd` report (battles, wins, losses, rounds).

**Balance baseline (2026-12-19, latest equipment/enemy and RNG pass):**
`tests/simulations/campaign_sim.gd --mode full --runs 20` (20 campaigns per faction,
100 total, default seed; the bot stops at the first loss and does not use
retry) cleared 21/100 campaigns and won 1164/1243 battles (93.6%, 79 losses),
17,195 rounds total. Clears by faction: war 7, balance 6, fortune 2,
nature 5, chaos 1. The previous run with an every-fourth-draft neutral
cadence gave 20/100 clears and 1143/1223 wins (93.5%, 80 losses), 16,862
rounds (war 8, balance 7, fortune 2, nature 2, chaos 1). The run before the
fixed neutral cadence and previews gave 26/100 clears and 1156/1230 wins
(94.0%, 74 losses), 17,019 rounds (war 12, balance 9, fortune 2, nature 2,
chaos 1). Observed deltas from 26 to 21 clears: War 12 -> 7, Balance 9 -> 6,
Fortune 2 -> 2, Nature 2 -> 5, Chaos 1 -> 1. The cadence replaces some
third faction offers with neutral gear and changes seeded draft offers; the
score-based bot can pick weaker neutral gear, and previews do not change
battle math. Every fifth draft keeps four predictable neutral beats per run
with fewer replacements than every fourth; the small bot drop is accepted
for removing the neutral roll. The run before deterministic monster
keywords and armor gave 32/100 clears and 1179/1247 wins (94.5%, 68 losses),
17,200 rounds (war 14, balance 11, fortune 3, nature 2, chaos 2). The earlier baseline was 27/100 clears and 1182/1255 wins (94.2%, 73
losses), 17,436 rounds (war 10, balance 9, nature 4, fortune 3, chaos 1).
Nature clears fell from 4 to 2 in the equipment pass: the Hunters Bow
starter fix (`34009`, cost 2 -> 3) and the richer `w3` enemy item pool both
land on Nature runs, so watch Nature in the next tuning pass. Before the
encounter pass the bot cleared
1/50 campaigns (282/331 battles won, 10 runs per faction); skipping every
draft gave 0/50 clears. That pointed at encounters, not reward generosity,
so the draft stayed at three offers across all five factions while the
encounter side was fixed: Act II–IV pools had been missing cost/item caps,
fixed-deck encounters were silently drawing 6 uncapped random items, pooled and fixed
items ignored faction legality, and several fixed decks were too large or too
strong. Pool items now respect their caps, `maxScore` and monster-kind
legality; fixed decks keep authored items only and every authored equip/armor
matches a deck monster. Act III pools/decks were retuned (e1–e2 war pools at
lv3–4, upgraded e4 items and a larger e4/e5 monster core) and one weak Chaos
starter card was swapped to Aeon (150151). Most Act II–IV nodes then sat
around 86–95% on the bot's path; Act III's e2/e3/e5 checkpoints sat at
89–91%, while e1/e4 remained retry-light. Drafts remain strong: skip-and-thin
still trades a card for deck thinning. The option B gate stays unmet: in the
150-campaign sample below, 106 of 116 losses happen before the final boss,
and the final boss was won 34 of 44 times reached (77.3%).

The 2026-12-19 equipment/enemy pass added the shared neutral gear third offer,
removed 28 unreachable cost-5/6 enemy items, raised the `w3`/`c3` item caps
so all 608 remaining enemy equipment cards are reachable, normalized enemy
armor/equipment and three level-4 Balance monsters across the five factions
(see `CARD_DESIGN.md`), and normalized four player legacy discounts. The
cost table and helper now price `crystal` cards (previously uncounted; enemy
gear is outside the player-pool audit counts), and random enemy pools skip
tokens and boss/rule-breaker cards. A follow-up removed coin flips from
monster keywords for both sides: Counter returns half the melee hit (rounded
up), Thrash hits the front-most back-row unit, and Aggro ties go to the first
eligible slot. Armor's 25% ranged block was removed, so armor always absorbs
ranged damage normally. Enemy cards are upgraded copies of player cards, so
they keep the same deterministic rules instead of asymmetric chance. The
same pass made neutral gear appear on a fixed every-fifth-draft cadence
instead of a 25% roll and added route enemy scouting, now shown as a visual
three-card sneak peek from the seeded deck instead of a text roster or deck
name. See `CARD_DESIGN.md` for the full randomness decisions.

### Reward and difficulty pacing (2026-12-20, before camps and the boss swap)

Before camps, the only run reward was one recruit draft after each victory:
pick one of up
to 15 visible cards (three per faction tab, with the neutral gear cadence)
or skip to remove a card. A full run therefore adds at most 18 cards to the
17-card starter (35 cards; the final victory ends the run before a draft).
There is no gold or experience track.

**Difficulty curve, 30 campaigns per faction (150 total, `--verbose`):**

| Act | Battles | Wins | Win rate | Avg rounds |
|---|---|---|---|---|
| I — Whispering Woods | 727 | 707 | 97.2% | 10.0 |
| II — Sunken Caverns | 546 | 507 | 92.9% | 12.7 |
| III — Emberpeak | 404 | 373 | 92.3% | 18.5 |
| IV — Shadowspire | 204 | 178 | 87.3% | 22.9 |

The run cleared 34/150 campaigns (22.7%; war 9, balance 11, fortune 4,
nature 6, chaos 4). The final boss was won 34 of 44 times reached (77.3%).
Win rate falls and battle length rises each act, so the overall escalation
is sensible. Within acts the curve is a sawtooth: the later skirmishes are
the spikes (`w3` 92.7%, `c3` 88.9%, `e3` 85.5%, `s2` 85.2%), then the fixed
elite and boss are breathers (`w4` 99.3%, `c4` 96.9%, `c5` 97.8%, `e4`
97.2%, `s3` 95.7%). The `e4` elite is long (26.3 rounds, 20 monsters) but
rarely lost; `e5` is 87.0% and the final `s4` is the real gate.

**Reward-rate probe** (`tests/simulations/campaign_sim.gd --mode full --runs 10`,
default seeds, 50 campaigns per row; `--reward-every 2`, `--elite-extra 1`,
`--bonus 1`, or `--draft skip`):

| Reward rule | Cards added | Clears | Battle wins | Final boss |
|---|---|---|---|---|
| Old rule before camps: 1 pick per win | 18 | 9/50 | 553/594 (93.1%) | 9/12 (75.0%) |
| Half: pick every 2nd win | 9 | 3/50 | 403/450 (89.6%) | 3/3 (only 3 reached) |
| +1 pick after each elite/boss | 25 | 25/50 | 717/742 (96.6%) | 25/28 (89.3%) |
| 2 picks per win | 36 | 29/50 | 753/774 (97.3%) | 29/30 (96.7%) |
| Always skip (thinning only) | 0 | 0/50 | 239/289 (82.7%) | none reached |

These pre-camp rows are historical: they were measured before camps, the
neutral-gear cadence and the Act II–III boss swap. The simulator cleanup now
applies `--bonus` and `--elite-extra` by reopening the draft through
`open_bonus_draft()`, so the two bonus rows were not re-run against the
current build; use the camp-policy table below for current balance.
All rows use the same seeds and the first 10 runs per faction of the longer
sample above. Card `score` is only a rough budget proxy, not measured combat
power: a draft adds a card worth about 300 score, so player decks outscore
the `s4` deck (3,040) well before the end, yet the baseline final boss is
still held to 75% by its toll/ECLIPSE power. The win-rate table is the real
evidence. Adding an extra card at every elite/boss (+7 cards) or doubling
picks raises clears from 18% to 50% or 58% and the final boss from 75% to
89% or 97%.

**Decision (before camps):** keep one draft pick per victory and no extra
elite/boss rewards. Rewards already outpace raw enemy deck budgets after
Act I, and the fixed elites/bosses are breathers rather than difficulty
spikes, so extra rewards would land before the final boss and remove its
challenge. Fewer rewards fail to reach the late acts. That decision
applied before camps; the current camp and boss-swap measurements follow
below.

### Camp rewards and Act II–III boss swap (2026-12-20, before the c5 fix)

Camps open after each Act I–III boss victory recruit (node indices 5, 10,
15). Rest removes up to two cards (`CAMP_REST_REMOVALS`); backing out before
cutting a card returns to camp, while cutting at least one turns the button
into Finish rest and commits the reward so no second camp boon can be claimed.
Recruit opens a bonus draft (backing out returns to camp), and Crystal adds
+1 starting crystal for the rest of the run
(`run.boons.start_crystals`); `battle_engine.start` applies the bonus only
to the player. The run log (`user://run_log.json`) records battle, recruit,
remove and camp events for the current run, caps at 64 entries, and is
replaced when a new campaign starts. `tests/simulations/campaign_sim.gd --camp
rest|recruit|crystal|cycle` measures the choices (`cycle` picks crystal,
recruit, rest in order); `--opening starter|pack|both` compares the two openings with
the same seeds. The simulator uses only public session helpers
(including `phase()`, `camp_after_node()`, `decline_reward()` and
`open_bonus_draft()`) and reloads the save into a fresh session to verify
persistence.

The earlier sim showed a sawtooth: Act II and III late skirmishes (`c3`
83.8%, `e3` 88.5% under camp runs) were harder than the following fixed-deck
bosses (`c5` 100%, `e5` 95.2%). The swap moved the late-skirmish pools to
`c5`/`e5` (keeping the `hunger`/`flamewave` powers) and the fixed boss decks
to `c3`/`e3` (no scripted power). Bosses are now the spikes (`c5` 45–71%,
`e5` 55–87% across policies), while `c3`/`e3` are 100% breathers before
them. Act I, Act IV and the final boss are unchanged.

**Camp policy with the boss swap (`--mode full --runs 10 --camp ...`, 50
campaigns per row, same seeds):**

| Camp policy | Clears | Battle wins | `c5` boss | `e5` boss | Final boss `s4` |
|---|---|---|---|---|---|
| `cycle` (crystal, recruit, rest) | 7/50 | 551/594 (92.8%) | 25/35 (71.4%) | 13/21 (61.9%) | 7/8 (87.5%) |
| `crystal` | 9/50 | 577/618 (93.4%) | 25/35 (71.4%) | 17/24 (70.8%) | 9/12 (75.0%) |
| `recruit` | 11/50 | 529/568 (93.1%) | 21/33 (63.6%) | 13/15 (86.7%) | 11/12 (91.7%) |
| `rest` | 3/50 | 440/487 (90.3%) | 14/26 (53.8%) | 6/11 (54.5%) | 3/6 (50.0%) |

**Decision:** the swap fixes the late-skirmish spike and boss-breather
inversion in Acts II and III, and the camps restore player power without
trivialising the run: crystal and recruit camps clear at 9–11/50 (near the
old 18–23% range); `cycle` clears 7/50 and `rest` 3/50. Crystal clears by
faction were war 4, fortune 2, balance 2, nature 0, chaos 1; recruit clears
were war 5, fortune 1, balance 3, nature 0, chaos 2; cycle cleared war 3 and
balance 4; rest cleared war 2 and balance 1. Rest remains the weakest bot
choice even after removing two cards (thinning rarely outpaces a bonus
card); keep it as the low-power option for thin decks, not the default.
These are bot runs with 10 campaigns per faction, not human playtests.

### c5 fix, help options and difficulty tiers (2026-12-20, legacy War-first simulator ties)

All rows below are bot runs, not human playtests: `tests/simulations/campaign_sim.gd
--mode full --opening starter --faction all --seed 20261219 --camp cycle --draft pick`.
The base comparison uses 50 campaigns per faction (250 runs). "Arrival loss" is losses
at a node divided by runs that reached that node (clears, later losses, or the node's
own losses). These c5, help and tier tables predate the 2026-12-21 simulator tie-break
fix below; they remain historical legacy-tie results and overstate War's clear share. The
tie-fair baseline and War probe are at the end of this section.

**c5 fix:** the old `c5` used a random Fortune pool with items. The new `c5` uses the
fixed eight-monster Fortune deck `120133, 120073, 120064, 120104, 120054, 120044,
120014, 120024` (59 HP, no items) and keeps power `hunger` (removed on
2026-12-22; see below).

| `c5` version | Clears | Battle wins | `c5` arrival loss | `e5` arrival loss |
|---|---|---|---|---|
| Old random Fortune pool (250 runs) | 22/250 (8.8%) | 2687/2915 (92.2%) | 88/166 (53.0%) | 28/80 (35.0%) |
| Fixed Fortune monster deck (250 runs) | 26/250 (10.4%) | 2928/3152 (92.9%) | 45/149 (30.2%) | 45/114 (39.5%) |

The fixed deck cuts `c5` arrival loss from 53.0% to 30.2% and raises clears from 8.8%
to 10.4%. `c5` is still one of the two hardest nodes (`e5` 45 losses, `c5` 45 losses in
the new baseline). More runs reach `e5` now (114 vs 80), so its loss count rises even
though its arrival loss changes less. The `c5` deck also removes the campaign's only
Fortune-kind pool, so Fortune enemy equipment is no longer reachable.

**Help options (250 runs each, fixed `c5`, tier 0):**

| Help | Clears | Battle wins | `c5` arrival loss | `e5` arrival loss | Clears by faction |
|---|---|---|---|---|---|
| none (baseline) | 26/250 (10.4%) | 2928/3152 (92.9%) | 45/149 (30.2%) | 45/114 (39.5%) | war 19, fortune 2, balance 2, nature 2, chaos 1 |
| Crystal +1 | 24/250 (9.6%) | 2903/3129 (92.8%) | 44/152 (28.9%) | 39/109 (35.8%) | war 17, fortune 1, balance 5, nature 1, chaos 0 |
| Camp Rest +1 | 21/250 (8.4%) | 2921/3150 (92.7%) | 45/149 (30.2%) | 45/114 (39.5%) | war 13, fortune 2, balance 3, nature 2, chaos 1 |
| both | 25/250 (10.0%) | 2894/3119 (92.8%) | 44/152 (28.9%) | 39/109 (35.8%) | war 13, fortune 3, balance 5, nature 4, chaos 0 |

**Answer on +1 crystal:** Crystal +1 does not raise the clear rate in these runs
(24/250 vs 26/250 without help, a 0.8-point drop within sample noise). It slightly
lowers `c5` arrival loss (30.2% to 28.9%) and `e5` arrival loss (39.5% to 35.8%),
but does not make the full run measurably easier for the bot. Camp Rest +1 also does
not raise clears (21/250). Both options are still available as optional per-run help
and never change the profile or unlock tiers.

*Historical ladder (different simulator policy; replaced by the 2026-12-22 retune at the end of this section). These rows are not directly comparable to the newer table.*

**Difficulty tiers (150 runs each, 30 per faction, no help, fixed `c5`):**

| Tier | Clears | Battle wins | `c5` arrival loss | `e5` arrival loss |
|---|---|---|---|---|
| 0 Standard (250-run baseline) | 26/250 (10.4%) | 2928/3152 (92.9%) | 45/149 (30.2%) | 45/114 (39.5%) |
| 1 Hardened Elite | 14/150 (9.3%) | 1686/1822 (92.5%) | 23/84 (27.4%) | 22/60 (36.7%) |
| 2 Iron Bosses | 9/150 (6.0%) | 1575/1716 (91.8%) | 37/84 (44.0%) | 21/48 (43.8%) |
| 3 Lean Camps | 8/150 (5.3%) | 1562/1704 (91.7%) | 37/84 (44.0%) | 21/48 (43.8%) |
| 4 Scarce Start | 3/150 (2.0%) | 1476/1623 (91.0%) | 37/79 (46.8%) | 15/43 (34.9%) |
| 5 Early Powers | 3/150 (2.0%) | 1425/1572 (90.6%) | 46/85 (54.1%) | 10/35 (28.6%) |

Clears follow the intended ladder: 10.4% at Standard, 9.3% at Tier 1, 6.0% at Tier 2,
5.3% at Tier 3, and 2.0% at Tiers 4 and 5. Tier 1 clears came from war 12, fortune 1
and balance 1; every Tier 2-5 clear was war. Tier 2 and Tier 3 are close in these bot
runs because Camp Rest is only one of three camp choices in the cycle policy. The +1
boss HP and the crystal penalty are the largest steps; Tier 5 raises `c5` arrival loss
to 54.1% through the earlier `hunger` trigger. Every tier still clears at least once,
so no tier is unwinnable. The simulator writes a temporary unlocked profile for
`--tier N`; normal play unlocks Tier N only after clearing Tier N-1.

**Tie-fair simulator baseline and War probe (2026-12-21):** `_best_offer()` in
`campaign_sim.gd` now breaks equal-score offers with a seeded pick from the run seed,
node and score. Before, it scanned factions in fixed order (War first) and kept the
first card on equal scores, so every score tie favored War. The legacy rule remains
reproducible with `--probe legacy-ties`.

Tie-fair baseline (`--mode full --opening starter --faction all --seed 20261219 --camp
cycle --draft pick --help none --runs 50`, 250 runs):

| Run set | Clears | Battle wins | `c5` arrival loss | `e5` arrival loss | Clears by faction |
|---|---|---|---|---|---|
| Tie-fair (current bot) | 15/250 (6.0%) | 2746/2981 (92.1%) | 48/178 (27.0%) | 40/103 (38.8%) | war 14, nature 1 |
| Legacy War-first ties (previous 250-run baseline) | 26/250 (10.4%) | 2928/3152 (92.9%) | 45/149 (30.2%) | 45/114 (39.5%) | war 19, fortune 2, balance 2, nature 2, chaos 1 |

The tie rule inflated the old clear count (26 vs 15 of 250) and gave War extra picks, but
War still holds 14 of the 15 tie-fair clears. A first 50 runs (10 per faction, same
options with `--runs 10`) compare the analysis probes; the options are documented in the
simulator header:

| Probe (`--probe ...`) | What it changes | Clears | Battle wins | Rounds |
|---|---|---|---|---|
| none | tie-fair baseline | 3/50 (war 3) | 519/566 (91.7%) | 7176 |
| `no-reach` | removes Reach from the 7 War player cards | 1/50 (nature 1; war 0/10) | 522/571 (91.4%) | 7328 |
| `no-rally` | removes Rally from the 36 War player items | 1/50 (war 1) | 487/536 (90.9%) | 6925 |
| `mono-draft` | offers only the starter faction tab | 2/50 (war 2) | 441/489 (90.2%) | 5392 |
| `legacy-ties` | old War-first score ties | 5/50 (war 4, fortune 1) | 571/616 (92.7%) | 7890 |

**Post-bridge snapshot (2026-12-21):** after the first five two-faction bridge
cards joined the draft pool, the same 50-run command (`--runs 10`) cleared 4/50
campaigns (war 4; fortune, balance, nature and chaos 0), with 646/692 battles
won (93.3%) and 9,033 rounds. The tie-fair tables above were recorded before
those cards existed, so seed-matched offer sequences shift slightly; this is a
directional bot check, not a human playtest. The five remaining bridges
(`190106`–`190110`) completed the set after this snapshot, so rerun the bot
before comparing numbers.

**Why War still clears more:**

- **Reach is the clearest driver.** The 2026-12-20 back-row pass added Reach to five War
  player cards (Lost Explorer `110041`, Headless `110061`, Red Dragon `110091`, Twinaxe
  `110101`, Long Spear `31019`). That brought War to seven player-pool Reach cards,
  including older Heavy Gloves (`21004`) and Obsidian Spear (`31031`). War's starter has
  3 Reach sources; the other starters have 0-1, and their pools have 0-1 Reach monsters
  against War's 4. Removing Reach from War's current cards removed all War clears in the
  50-run probe (0/10 against 3/10) and cut the total from 3/50 to 1/50. This probe keeps
  the pass's stat trades (Headless, Twinaxe, Lost Explorer and Red Dragon do not get
  their old Melee/Shield points back) and also removes Reach from the two older items, so
  it is directional, not an exact replay of the old deck.
- **Rally is a smaller but real factor.** War has Rally on 36/47 player items (starter:
  4 items and 3 monsters) against Fortune 4/57, Balance 11/55, Nature 5/58 and Chaos
  3/49. Removing Rally from War items lowered battle wins (487/536 vs 519/566) and left
  War with 1 clear in 10; Reach removal was more decisive for full clears.
- **Late boss powers punish slower decks.** Other factions lose heavily at `c5`/`e5`
  (tie-fair 250-run failures: Balance `e5` 19 and `c5` 13; Nature `c5` 11 and `e5` 6;
  Chaos `c5` 15 and `e5` 5; Fortune `e4` 11, `w5` 9 and `c5` 6). War's Reach and Rally
  attacks end fights sooner, before Hunger, Flamewave and Toll/Eclipse take over.
- **No War-first ties now.** In the first 50 runs the old tie rule gave 5 clears
  (war 4, fortune 1) against 3 (war 3) with seeded ties; mono-faction drafts gave 2
  (war 2). War's lead does not depend on the simulator tie order, but the old 250-run
  baseline overstates its size.

These are bot runs, not human playtests. The AI favors proactive attacks; the earlier
20-seed random-deck balance sim had Balance (65.6%) above War (59.4%), and reactive kits
(Thorns, Counter, Reflect, Regenerate, Disease, Disarm) may do better in human hands.

**Balance pass (2026-12-21):** after the probes above, War's Reach package was trimmed,
its Rally items were eased, and the mixed deck bonus was added:

- `110041` Lost Explorer and `110101` Twinaxe lost Reach and got Melee 2 back; Reach
  melee now stays on Headless (`110061`) and Red Dragon (`110091`). War's starter has one
  Reach monster (Headless) plus Long Spear instead of two monsters plus Long Spear.
- War Rally 2 items went from 8 to 2: Heavy Gloves, Protector, Ring of Mages and
  Excalibur now carry Rally 1; Ring of Poison is Thorns 2 · Rally 1; Combat Staff is
  Magic 2 · Counter · Rally 1; Spiked Helmet is Magic 1 · Rally 2; Captains Shield stays
  Rally 2 · Shield 1. Every card stays inside the +1.5 CV tolerance and the design rules
  still pass.
- **New starter 50-run snapshot** (same seed/options): 3/50 campaigns cleared (war 2,
  fortune 1), 629/676 battles won (93.0%), 8,763 rounds. War no longer takes every clear
  and its starter clear rate fell from 4/10 to 2/10 in this sample. The mixed deck bonus
  gave every mixed bot deck +1 starting crystal after four second-faction cards joined
  the deck.
- The faction picker, draft and route now explain the mixed deck bonus: mix 4 cards from
  another faction into your battle deck for +1 starting crystal each battle.

### Pack-draft A/B test (2026-12-20)

`tests/simulations/campaign_sim.gd --opening starter|pack|both` runs the same base
seeds and factions for each opening (`both` runs starter then pack). The pack bot opens
packs, builds 10M+10I, and opens the route deck editor + auto-build after every reward;
the editor cap is also 10M+10I, so pack can swap cards with the reserve but cannot grow
past 10 + 10. The starter bot takes recruit picks into its deck while the pile is below
15; at 15 + 15 it picks a fitting offer or skips to thin. Command used:
`--mode full --runs 10 --opening both` (50 campaigns per row, camp `cycle`, draft
`pick`; bot runs, not human playtests).

| Opening | Clears | Battle wins | Total battles | Rounds | Avg rounds/battle |
|---|---|---|---|---|---|
| `starter` (15+15 cap) | 4/50 (8%) | 516/562 (91.8%) | 562 | 6945 | 12.4 |
| `pack` (10 build, 10+10 cap) | 0/50 (0%) | 413/463 (89.2%) | 463 | 4776 | 10.3 |

Starter clears were all war (4); its four clear decks ended at 15M/15I. Pack never
reached Act IV: failures were `c5` 19, `c1` 10, `c4` 7, `e4` 5, `e3` 3, then 2 or fewer
elsewhere. **A 10 + 10 pack deck is still not winnable in these bot runs, even with
starter capped at 15 + 15.** The starter cap does not change pack encounters (pack
runs use the same seeded nodes and enemy decks), so pack at 10 + 10 keeps its earlier
0/50 result.

**Cap history (same base seeds; bot runs, not human playtests):**

| Rule | Clears | Battle wins |
|---|---|---|
| Starter, uncapped (earlier run) | 6/50 (12%) | 557/601 (92.7%) |
| Starter, 15+15 cap (current) | 4/50 (8%) | 516/562 (91.8%) |
| Pack, fixed 10+10 cap | 0/50 (0%) | 413/463 (89.2%) |
| Pack, 12+12 editor cap | 2/50 (4%) | 481/529 (90.9%) |
| Pack, 14+14 editor cap | 3/50 (6%) | 610/657 (92.8%) |
| Pack, 20+20 editor cap | 23/50 (46%) | 790/817 (96.7%) |
| Pack, 14+14 editor cap + mixed bonus (2026-12-21) | 6/50 (12%) | 728/772 (94.3%) |
| Pack, 12+12 editor cap + mixed bonus (2026-12-21, current) | 3/50 (6%) | 605/652 (92.8%) |

The matching 2026-12-21 starter run (15+15 cap + mixed bonus) cleared 3/50 (6%) with
629/676 battles won (93.0%); the pack run cleared fortune 1 and balance 2, while the
starter run cleared war 2 and fortune 1.

**Decision (updated 2026-12-21): keep pack mode and use the 12 + 12 editor cap.**
Pack at 10 + 10 was not winnable (0/50, never Act IV); the 14 + 14 editor cap alone
reached 3/50, and with the mixed bonus it reached 6/50. Pack decks are mixed by
construction, so they get the +1 crystal bonus from the first battle; at 14 + 14 that
made pack easier than the starter (6/50 against 3/50). Lowering the editor cap to
12 + 12 and adding the **Auto-build** button to the deck editor brings pack level with
the starter: the same 50-campaign command cleared **3/50** pack campaigns (605/652
battles won, 92.8%, 8,159 rounds) and **3/50** starter campaigns (629/676 battles won,
93.0%, 8,763 rounds). These are 50-run bot results, so small gaps are directional.
Pack is no longer an unwinnable experiment, so it stays as an optional opening instead
of being removed; the 10 + 10 cap and the old "pack is not winnable" conclusion are
retired.

### Duo-faction starter experiment (2026-12-21)

**Question:** the five mono-faction starters replay the same 15 faction cards every
run (plus the same Potion and Dragon's Tear). Are they too boring, and does mixing 5
cards from a second starter improve variety without breaking balance?

**Starter audit (bot-run context):** every starter has the same 10-creature + 7-item
shape, but the attack mix is lopsided: War has 8 melee / 3 ranged / 1 magic cards,
Fortune 4 / 6 / 2, Balance 4 / 1 / 8, Nature 7 / 1 / 4, Chaos 7 / 1 / 5 (attack
powers on all starter cards, items included). The first 100 solo campaigns cleared
10 times (war 7, fortune 2, balance 1; 1,229/1,319 battles won, 93.2%). The first
50 cleared 3 times (war 2, fortune 1). So the starters are functional, but runs repeat
one fixed package and War still takes most bot clears.

**Variants tested** (same seeds, `--mode full --opening starter --draft pick --camp
cycle --seed 20261219 --duo cycle` against `--duo solo`, 50 campaigns = 10 per
faction). These 50 campaigns are the first half of the paired 100-campaign sample
below, not a second independent sample:

| Starter rule | Clears | Battle wins | Rounds | Clears by primary faction |
|---|---|---|---|---|
| Solo (current mono starter) | 3/50 (6%) | 629/676 (93.0%) | 8,763 | war 2, fortune 1 |
| Add 5 (22 cards: full primary + partner 3M+2I) | 7/50 (14%) | 647/690 (93.8%) | 8,538 | war 4, fortune 1, balance 2 |
| Swap 5 (17 cards: primary 10 + partner 5 + shared 2) | 5/50 (10%) | 593/638 (92.9%) | 8,267 | war 1, fortune 2, balance 1, nature 1 |

The add-5 variant cleared more but kept War dominant and started at 13M/9I, leaving
only 2 creature slots under the 15 + 15 recruit cap (so most later monster drafts were
dead picks). The swap-5 variant kept the deck at 10M+7I and the cap unchanged, and
spread clears across four primary factions.

**Paired 100-campaign check (`--runs 20`, same seeds):**

| Starter rule | Clears | Battle wins | Rounds | Clears by primary faction |
|---|---|---|---|---|
| Solo (`--duo solo`) | 10/100 (10%) | 1,229/1,319 (93.2%) | 17,397 | war 7, fortune 2, balance 1 |
| Swap-5 duo (`--duo cycle`) | 9/100 (9%) | 1,181/1,272 (92.9%) | 16,761 | fortune 6, war 1, balance 1, nature 1 |

The paired 100-campaign sample shows the clear rate is close (10% solo vs 9% duo)
and battle wins are close (93.2% vs 92.9%), while War-led clears fall from 7 to 1
and Fortune-led clears rise from 2 to 6. Duo clears spread across four primary
factions instead of three. Chaos had no clear in this sample (the bot's Chaos picks
remain weak); this is a small directional bot sample, not a human playtest.

**Independent 100-campaign check (`--runs 20 --seed 20261220`, same options):**

| Starter rule | Clears | Battle wins | Rounds | Clears by primary faction |
|---|---|---|---|---|
| Solo (`--duo solo`) | 13/100 (13%) | 1,229/1,316 (93.4%) | 16,836 | war 11, fortune 2 |
| Swap-5 duo (`--duo cycle`) | 12/100 (12%) | 1,240/1,328 (93.4%) | 17,233 | war 4, fortune 4, chaos 2, balance 1, nature 1 |

Both 100-campaign checks give the same direction: clear rate and battle win rate
stay close, War-led clears drop (7 -> 1 and 11 -> 4), and duo clears spread wider
(four primary factions in the first check, all five in the second). The bot still
picks Chaos poorly in some runs, but duo Chaos clears rose from 0 to 2 on the second
seed. These are small bot samples, not a human playtest.

**Decision (2026-12-21): ship the swap-5 duo starter as the default starter opening.**
- Step 1 picks the first faction, Step 2 picks any other faction as partner. Each
  faction's `duo` block in `factions.json` names the exact split: `core` has 7
  creatures + 3 faction items, `partner` has 3 creatures + 2 faction items; the 2
  shared items come from the primary starter. Deck size is still 10 creatures + 7
  items.
- Every duo deck holds 5 partner cards, so the existing mixed deck bonus (+1 starting
  crystal) is active from the first battle. That makes the duo deck stronger in raw
  crystals but balances against losing 5 primary cards; the two 100-run clear rates
  are close to solo (9% vs 10%, and 12% vs 13%).
- Reward drafts stay open: all five faction tabs, including War, are offered every
  time. The picker and draft say so, and tests cover a Fortune + Nature run drafting
  and recruiting a War card.
- Pack draft keeps its single faction pick because it already opens one pack per
  faction (all five factions in the 32-card pool). Its picker heading says
  `CHOOSE YOUR PACK FACTION` / `Pick your pack faction`; the two-step picker
  applies to the default Starter deck opening.
- `campaign_sim.gd --duo cycle|solo` (default `cycle`) lets future balance passes
  compare duo and old mono starters on the same seeds.

### Difficulty tier escalation retune (2026-12-22)

**Problem:** the 2026-12-20 ladder had a dead step. Tier 3 (Lean Camps) only
changed Camp Rest's removal count, and removing cards is weak because useful
draft picks are easy to find. A 2026-12-22 bot audit (4 seeds x 20 runs x 5
factions = 400 campaigns per tier; default duo starter, best-score draft, camp
cycle, no help) measured old clears of 7.2% / 4.5% / 3.8% / 3.8% / 2.2% / 1.5%
and battle wins of 92.7% / 92.1% / 91.6% / 91.6% / 90.9% / 90.8% from Standard
to Tier 5. Tier 4 was also weaker than the older mono-starter table: every duo
starter has the mixed-deck +1 crystal, so -1 crystal takes the player from 4
to 3 (equal to the enemy) instead of from 3 to 2.

**Change:** tiers no longer touch Camp Rest. Tier 3 is now Early Powers
(`power_shift: 1`), Tier 4 is Scarce Start (`start_crystal_delta: -1` on top
of Tier 3), and Tier 5 is Total Assault (`skirmish_hp: 1` on top, so every
enemy deck creature has +1 HP). Tier 1 and Tier 2 keep elite/boss +1 HP.
Camp Rest stays a normal camp choice at 2 removals (+1 with its help option).

**Result (same 400-campaign setup, after the e5 roster/equipment redesign below):**

| Tier | Rule added | Clears | Battle wins | Avg rounds |
|---|---|---|---|---|
| 0 Standard | none | 26/400 (6.50%) | 4756/5130 (92.7%) | 13.40 |
| 1 Hardened Elite | elite +1 HP | 18/400 (4.50%) | 4541/4923 (92.2%) | 13.51 |
| 2 Iron Bosses | boss +1 HP | 13/400 (3.25%) | 4255/4642 (91.7%) | 13.29 |
| 3 Early Powers | timed enemy powers 1 round earlier | 10/400 (2.5%) | 4108/4498 (91.3%) | 13.19 |
| 4 Scarce Start | -1 starting crystal | 10/400 (2.5%) | 3946/4336 (91.0%) | 13.10 |
| 5 Total Assault | skirmish +1 HP (all enemy creatures +1 HP) | 7/400 (1.75%) | 3694/4087 (90.4%) | 13.67 |

Battle wins fall at every step (92.7% -> 90.4%). Tier 3's earlier powers lower
boss battle wins from 78.5% (Tier 2) to 75.7% (Tier 3): c5 falls from 62.5% to
52.6% and s4 from 48.1% to 38.5%, while e5 is noisy (67.4% -> 73.2%). Tier 4's
crystal cut lowers battle wins from 91.3% to 91.0%. Tier 5's skirmish HP cut
lowers skirmish battle wins from 95.0% to 93.5% and lengthens fights (13.67
rounds). Every tier still clears in the sample (Tier 5: 7/400). Single-step
clear gaps sit inside sampling noise at 400 runs, so the smooth battle-win and
node-level numbers are the better signal. These are bot runs, not human
playtests; the bot stops at its first loss. Just before the e5 roster/equipment
redesign (only the Flame Wave retune applied), the same audit gave clears of
29 / 19 / 17 / 10 / 6 / 3 and battle wins of 92.8% / 92.3% / 91.8% / 91.3% /
90.9% / 90.2%. The earlier pre-Flame-Wave audit gave clears of
29 / 18 / 15 / 7 / 6 / 4 and battle wins of 92.7% / 92.1% / 91.6% / 91.1% /
90.8% / 90.2%.

**Fixed vs pooled encounters:** the campaign already handcrafts 9 of 19 nodes
(all four elites, three bosses, and fixed skirmishes c3/e3); the other 10 use
seeded pools. The Standard 400-run audit did not show pooled decks as the
source of the pacing problems: the free nodes include fixed c3 (0/336 losses)
and e3 (3/216) as well as pooled w1/w2 (0/400 each), while pooled e2, s1, s2,
e5 and fixed c5, s4 hold the losses. Keep the hybrid: fixed decks give set
pieces and bosses a known shape, seeded pools give run-to-run variety, and the
route scout plus seeded retry make pooled fights learnable. Convert individual
outlier nodes only if a specific fight needs a hand-tuned identity.

### e5 Molten Core retune (2026-12-22)

**Problem:** in the same Standard 400-run audit, `e5` (Ember Colossus) was the
deadliest node by losses and arrival loss rate: 78 of 184 arrivals lost
(42.4%), 21.0% of all failed runs (next: c5 73 losses, s2 32.5%). Molten Core's
Flame Wave dealt 2 damage to every player board unit on enemy turns 3, 6, 9...
and ignored armor, which punished every wide board.

**Change:** Flame Wave now deals **1** damage and applies **armor first**.
`BattleCombatResolver.damage_slot` takes an optional `armor_first` flag;
`fire_flamewave` passes it. `hunger` used to bypass armor; the power was removed
on 2026-12-22. Shield, Mshield, Reflect and Warding still do not reduce Flame
Wave.

**Result (same 400-campaign Standard setup):**

| Metric | Before | After |
|---|---|---|
| e5 arrivals | 184 | 184 |
| e5 losses | 78 (42.4%) | 42 (22.8%) |
| e5 share of all failed runs | 21.0% | 11.3% |
| Act IV arrivals | 106 | 142 |
| s4 arrivals / losses | 41 / 12 | 49 / 20 |
| Clears | 29/400 (7.25%) | 29/400 (7.25%) |
| Battle wins | 4684/5055 (92.7%) | 4771/5142 (92.8%) |

All nodes before e5 have identical results, so the seed set matches. The 36
runs that now pass e5 fail later in Act IV instead (`s1` 36 losses, `s2` 35,
`s3` 22, `s4` 20); Act IV is the next wall. At that point the boss still had a
seeded 8-creature war-only pool and Enrage; the pool was redesigned next (below).

After rerunning Tiers 1-5 on the same seeds (before the roster/equipment
redesign below): e5 loss rates were 23.0% / 30.2% / 33.0% / 33.3% / 34.1%
(Tiers 1-5; Tier 3 was 60.7% and Tier 5 was 56.0% before). Clears were
19 / 17 / 10 / 6 / 3 of 400 and battle wins 92.3% / 91.8% / 91.3% / 90.9% /
90.2%. At Tier 3 and Tier 5 the top walls were c5 (35.4% / 32.5% of failed
runs) and Act IV, not e5 (9.5% / 7.8%).

### e5 mixed-faction guard pool and weaker equipment (2026-12-22)

**Problem:** every `e5` pool candidate was a War melee creature. Back-row slots
(positions 1 and 2) need Magic, Ranged or Reach to attack, so the AI placed
melee creatures there that could not fight and only the front slot attacked.
The item pool was also too strong: 298 eligible items reached Melee/Ranged 4,
armor 8 HP, Rally/Thrash 3 and Shield 3, including Excalibur (`310292`), Armor
of Darkness (`210262`) and Protector (`210272`).

**Change:**
- `campaign_encounter_builder.gd` accepts two new optional pool fields:
  `monsterIds` (a non-empty list draws monsters only from those exact ids and
  skips the other monster caps) and `itemMaxScore` (an item score cap beside
  `itemMaxLevel`/`itemMaxCost`). Both have unit tests.
- `e5` authors 12 `monsterIds`: six War guards (Triglodite, Gloat, Barrier
  Knight, Wolf Rider, Lost Explorer, Headless) plus six non-War monsters that
  fit a magma chamber: Chaos Lava Ooze (`150044`), Naughty Imp (`150184`) and
  Demon Dwarf (`150084`); Balance Rock Monster (`130092`, level 2); Fortune
  Lazydragon (`120091`, level 1); Nature Butterbat (`140044`). Naughty Imp,
  Demon Dwarf and Lazydragon attack with Magic; Butterbat has Reach. Four of
  the twelve candidates can fight from the back row, so a seeded 7-card deck
  averages 2.3 of them and the back row has a real job. `kinds` stays `["war"]`
  for the item filter: War-only gear wears only on the six War guards, neutral
  gear fits any guard, and consume cards are cast by any faction.
- The boss draws **7** guards (was 8). With 8 guards in the new mixed roster, a
  400-run audit gave 75/184 e5 losses (40.8%): real back-row attackers sharply
  raised the boss's active damage. A 6-guard check on 200 campaigns gave 14/95
  (14.7%); 7 guards gave 22/95 (23.2%) before the final 400-run audit.
- Equipment is much weaker: 4 items (was 5), `itemMaxLevel: 1` (was 3),
  `itemMaxCost: 3` (was 4), `itemMaxScore: 210`. Eligible items fall from 298 to
  64 (32 armor, 23 equip, 9 consume). Top bonuses are Melee/Ranged 2 (was 4),
  Magic 1 (was 3), armor 5 HP (was 8), Rally/Thrash/Shield 2 (was 3).
  Excalibur, Armor of Darkness and Protector no longer meet the caps at any
  level, so none can appear.

**Result (same 400-campaign Standard setup):**

| Metric | Before | After |
|---|---|---|
| e5 arrivals | 184 | 184 |
| e5 losses | 42 (22.8%) | 46 (25.0%) |
| e5 share of all failed runs | 11.3% | 12.3% |
| Act IV arrivals | 142 | 138 |
| s4 arrivals / losses | 49 / 20 | 47 / 21 |
| Clears | 29/400 (7.25%) | 26/400 (6.50%) |
| Battle wins | 4771/5142 (92.8%) | 4756/5130 (92.7%) |

All nodes before e5 have identical results, so the seed set matches. The e5
loss rate stays close to the previous boss (25.0% vs 22.8%; c5 is 22.7%). The
redesign keeps e5 as a real boss fight while removing idle back-row melee and
top-tier gear. Across Tiers 1-5 the e5 loss rates are 28.0% / 32.6% / 26.8% /
31.5% / 28.6%; c5 holds the most losses in every tier.

### Hunger removal and mixed-faction rosters (2026-12-22)

**Problem:** c5's `hunger` power ("Hungering Dark") made every player board
creature lose 1 HP from enemy turn 4, bypassing armor. It was the biggest single
loss source in the 400-campaign audit (73/322 losses, 22.7%). Separately, most
other encounters fielded mono-melee enemy decks. Back-row slots need Magic,
Ranged or Reach to attack, so melee creatures in positions 1 and 2 sat idle while
only the front slot attacked.

**Change:**
- Removed `hunger` from the game: c5's `power` block, `fire_hunger` and its
  dispatch in `battle_encounter_system.gd`, the power map in
  `campaign_encounter_builder.gd` (`SUPPORTED_POWERS`,
  `ROUND_SHIFT_POWERS`, `POWER_SHIFT_LABELS`), the route-screen `POWER_NOTES`
  hint and the hunger tests. The Drowned Throne keeps its title, description and
  fixed eight-monster Fortune deck with no items and no scripted power.
- Mixed area-fit rosters so every encounter can attack from the back row. The
  rule enforced by `test_campaign_encounters.gd` is at least three
  back-row-capable monsters in every fixed deck and at least a quarter of the
  candidates in every seeded pool:
  - `e1` pool (`monsterIds`, 12 candidates, size 7): six War guards plus Naughty
    Imp (`150183`), Mad Dwarf (`150193`), Butterbat (`140043`), Lazydragon
    (`120091`), Lava Ooze (`150044`) and Sharp Flake (`130013`). Four can attack
    from the back row.
  - `e2` pool (`monsterIds`, 13 candidates, size 8): seven War guards plus
    Naughty Imp (`150182`), Demon Dwarf (`150082`), Butterbat (`140043`),
    Lazydragon (`120091`), Lava Ooze (`150043`) and Rock Monster (`130091`).
    Four can attack from the back row.
  - `e3` fixed deck (16 monsters): 13 War guards plus Butterbat (`140043`),
    Naughty Imp (`150182`) and Sharp Flake (`130012`); three back-row attackers.
  - `e4` fixed deck (20 monsters): 16 War guards plus Butterbat (`140043`),
    Naughty Imp (`150182`), Furryspider (`140062`) and Rock Monster (`130091`);
    three back-row attackers.
  - `w4` swapped one Gerbip and one Butterbat for Eelectric (`140102`) and
    Naughty Imp (`150182`); `w5` swapped one Mushrhum for Naughty Imp (`150183`);
    `c3` swapped one Staglamite, one Skeleton and one Big Pliers for Fortune Tux
    Shooter (`120043`), Dust Maiden (`120023`) and Flying Carpet (`120103`).
    `e5` keeps its earlier mixed guard pool.
- An earlier mix with five back-row attackers (including level-4 Magic) in `e3`
  and six in `e4` overcorrected: the audit fell to 4/400 clears with `e3` at
  149/219 losses (68.0%) and `e4` at 56/70 (80.0%). Lower-level extras and
  three back-row attackers per fixed deck restore a normal ramp.

**Result (same 400-campaign Standard setup as the e5 audit: 4 seeds x 20 runs x
5 primary factions, opening starter, `--camp cycle --draft pick`, same seeds):**

| Stage | Clears | Battle wins | c5 losses | e5 losses | Avg rounds |
|---|---|---|---|---|---|
| Baseline (Hunger on c5, old rosters) | 26/400 (6.50%) | 4756/5130 (92.7%) | 73/322 (22.7%) | 46/184 (25.0%) | 13.4 |
| Hunger removed only | 29/400 (7.25%) | 5087/5458 (93.2%) | 4/322 (1.2%) | 63/223 (28.3%) | 13.73 |
| Hunger removed + mixed rosters | 23/400 (5.75%) | 4844/5221 (92.8%) | 3/312 (1.0%) | 39/176 (22.2%) | 13.0 |

| Node | Baseline | Hunger removed only | Hunger removed + mixed rosters |
|---|---|---|---|
| `w4` | 6/383 (1.6%) | 6/383 (1.6%) | 18/383 (4.7%) |
| `w5` | 12/377 (3.2%) | 12/377 (3.2%) | 9/365 (2.5%) |
| `c3` | 0/336 (0.0%) | 0/336 (0.0%) | 4/329 (1.2%) |
| `c5` | 73/322 (22.7%) | 4/322 (1.2%) | 3/312 (1.0%) |
| `e1` | 5/249 (2.0%) | 9/318 (2.8%) | 16/309 (5.2%) |
| `e2` | 28/244 (11.5%) | 41/309 (13.3%) | 31/293 (10.6%) |
| `e3` | 3/216 (1.4%) | 4/268 (1.5%) | 33/262 (12.6%) |
| `e4` | 29/213 (13.6%) | 41/264 (15.5%) | 53/229 (23.1%) |
| `e5` | 46/184 (25.0%) | 63/223 (28.3%) | 39/176 (22.2%) |
| `s1` | 35/138 (25.4%) | 44/160 (27.5%) | 40/137 (29.2%) |
| `s2` | 35/103 (34.0%) | 38/116 (32.8%) | 31/97 (32.0%) |
| `s3` | 21/68 (30.9%) | 24/78 (30.8%) | 26/66 (39.4%) |
| `s4` | 21/47 (44.7%) | 25/54 (46.3%) | 17/40 (42.5%) |

**What changed in losses:**
- Hunger removal alone moves the c5 wall: losses fall from 73 to 4 (-69) and
  c5 goes from the largest single loss source to 1.2%. Of those 69 extra c5
  survivors, 47 lose across e1-e5, 19 lose in Act IV and 3 become clears, so
  clears rise only from 26 to 29 (+3) and battle wins from 92.7% to 93.2%.
- With mixed rosters, Act III is no longer a breather after c5: e1-e4 loss
  rates rise from 2.0% / 11.5% / 1.4% / 13.6% to 5.2% / 10.6% / 12.6% / 23.1%,
  while c5 stays low at 1.0% and e5 is 22.2%. Act IV remains the main wall
  (s1 29.2%, s2 32.0%, s3 39.4%, s4 42.5%). Overall clears settle at 23/400
  (5.75%), slightly below the 26/400 baseline, because Act III now takes losses
  that the old mono-melee decks gave away.
- Primary-faction clears in the final run: War 8, Fortune 5, Balance 5, Nature
  3, Chaos 2.

### War formation package (2026-12-22)

**Problem:** War's melee-first pool could not pull a low-HP enemy back-row
unit into reach without spending a consume card, and sacrifice was mostly an
economy move. The package adds three presence-only keywords and four rare War
cards (details in `CARD_DESIGN.md`): Dread Vanguard (Fear), Shieldwall Veteran
(Aggro), Bloodied Champion (Onslaught) and Trophy Plate (Spoils). All four can
enter cost-4-capped packs and recruit drafts; starter decks are unchanged.

**Result (same 400-campaign Standard setup: 4 seeds x 20 runs x 5 primary
factions, opening starter, `--camp cycle --draft pick`, same seeds):**

| Metric | Before War package | After War package |
|---|---|---|
| Clears | 23/400 (5.75%) | 25/400 (6.25%) |
| Battle wins | 4844/5221 (92.8%) | 4885/5260 (92.9%) |
| Avg rounds per battle | 13.0 | 12.9 |
| War primary clears | 8/80 (10.0%) | 13/80 (16.3%) |
| Fortune / Balance / Nature / Chaos clears | 5 / 5 / 3 / 2 | 6 / 1 / 3 / 2 |
| Per-seed clears (100 each) | - | 8 / 10 / 4 / 3 |
| Per-seed battle wins | - | 92.8% / 93.2% / 92.8% / 92.7% |

**What changed:** Fear resolves after Thrash/Trample on a surviving Melee hit
and swaps the enemy front with the lowest-current-HP occupied back-row slot
(earlier slot on ties), once per battle per unit. Onslaught grants one
immediate extra Melee attack against the enemy front after a Melee kill, once
per round per unit; it refreshes in `prepare_attack_auras`. Spoils deals 1
damage to the enemy front for each living carrier when its owner sacrifices a
card, through the source-less `others` path that ignores Shield, Mshield,
Reflect, armor and Warding; the sacrificed carrier itself does not trigger and
the forced empty-board penalty does not trigger Spoils. Aggro redirects enemy
ranged fire to the first Aggro unit in slot order.

**Read:** total clears move by +2/400 and battle wins by +0.1 points, within
sampling noise at this sample size; all five primary factions still clear.
War primary clears rise from 8/80 to 13/80 (35% to 52% of all clears) in this
run, but a follow-up War-only probe (8 seeds x 20 runs = 160 campaigns,
seeds 20261219-20261226, same setup) shows the bot drafted Dread Vanguard 0
times and stripping Fear changed nothing: 22/160 clears and 2046/2184 battle
wins both with and without Fear. The 13/80 result is therefore a draft-offer
sequence shift from the larger pool, not proof of Fear power. In the same
probe, removing Rally from War items cut clears to 15/160, removing Rally
from all War cards cut them to 2/160, and removing Rally only from the three
Rally+Counter items left 22/160. The bot drafted Trophy Plate twice and Monk
Armor twice.

A fixed-deck probe (War fixed deck against the four other faction fixed decks,
100 seeds x 2 sides = 800 games per build) gives Dread Vanguard replacing
Lost Explorer 56.9% wins vs 48.0% for base War; Dread Vanguard without Fear
(Demoralize only) is 52.0%, and adding Balance Ring plus Monk Armor to the
Fear build gives 57.9% (about +1 point, noise). Item Rally is worth about 7-9
points in this probe, and the Fear gain is about the same with or without item
Rally (no meaningful Rally/Fear stacking). In its own 50-seed
`balance_sim.gd --deck-mode fixed` sample War is 52.0% cross-faction and
Balance is 76.5%, so Dread Vanguard is a real upgrade over Lost Explorer but
does not push Rally or War past the historical range. Rally, especially
monster Rally, remains War's main campaign lever to watch. No retune was
needed because every card stays inside the +1.5 CV tolerance and the effect
budget. Reproduce the card probes with `campaign_sim.gd --probe no-fear`,
`no-rally-all` or `no-rally-counter`.

## 8. Guardrails

- Rules stay in `scripts/core/` with zero Node dependencies; the map, drafts
  and saves are data plus presentation only.
- One win-condition source of truth: `check_game_over()`. Any new victory
  type extends it and never bypasses it.
- Animations never decide rules; the presenter may drift, the final sync may
  not.
- No new card-specific code: every new behaviour is a power id the engine
  already understands, or a new engine power with a rules test first.
