# PVE Plan — The Shadow Road (Godot)

Status: **M0–M6 implemented (M4 uses option A, the wipeout-only final boss).
Inter-act camps, camp boons, the persistent run log, optional difficulty tiers,
per-run help options, the persistent clear/discovery/run-history profile, the `c5`
fixed-deck fix, the 2026-12-24 Boarlord regular / Hollow King–Verdant boss swap,
the W4 Vanguard / W5 seeded boss pass, the regular skirmish difficulty ramp, two-faction starter decks, the Card Explorer, the home Profile
screen and all ten two-faction bridge cards are live.**

Goal: an exciting PVE campaign whose encounter goal is **wipe out the enemy
deck**, with authored acts and a recruit draft after every victory.

## 1. What exists today

The hybrid structure below is live in `godot/` and covered by the GUT suite:

- **Authored acts and nodes** in `godot/data/campaign.json`: four regions
  (Whispering Woods, Sunken Caverns, Emberpeak, Shadowspire), nineteen nodes.
  Skirmish nodes generate a seeded faction deck from a level/cost/score band
  with capped items; elite and boss nodes use fixed `deckIds`, seeded pools, or
  seeded `bossChoices` (which may supply hand-built `bossDeck` lists); tokens
  live in the same file.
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
  help option), Recruit (bonus recruit draft; backing out returns to the camp),
  Crystal (+2 starting crystals for the rest of the run, applied only to the
  player's side) or Forge (+2 HP and -1 cost on every copy of one owned card).
  A camp does not consume a route node.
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
  enemy deck creatures have +1 HP). Tiers never field level 5–8 cards; every
  enemy monster is level 1–4 (the 220 level 5–8 monsters were removed on
  2026-12-22). Difficulty tiers never change Camp Rest.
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
  newest first in a compact scroll (`campaign_profile_screen.gd`). The home
  **Boss Dossier** button and the route header **BOSS DOSSIER** button open the
  region boss dossier (`core/campaign_boss_dossier.gd`,
  `campaign_boss_dossier_screen.gd`): four region tabs group every Elite and Boss
  variant, with its power, counter tip, deck summary and key
  cards; opened from the route it starts on the current act and resolved variant
  and returns there (`Back to route`).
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
  `flamewave` and `warding`. An optional `round_shift` (Tiers 3-5 set 1) moves
  their first trigger round earlier; `warding` is passive and unchanged.
- **Content**: 454 player cards and 862 enemy cards in a single canonical
  `godot/data/cards.json`. Enemy monsters end at level 4: all 220 level 5–8
  monsters were removed and Shadow Sovereign (now `e5`) uses level-4 Kingmushrhum
  `140154`. Random enemy
  pools skip tokens, `bossOnly` cards, `elite` cards and `flags: 0` rule-breakers; every
  non-Fortune enemy equipment card is reachable in a pool or fixed deck. `w4` is
  the fixed Boarlord's Vanguard elite, and elite nodes `c4`, `e4`, `s3` resolve
  seeded `bossChoices`; `e4` and `s3` use
  hand-built `bossDeck` lists (fixed boss, fixed elite core, fixed items,
  value-budgeted support) and `c4`'s Ember Colossus uses a seeded pool, as
  documented in `GAME_DESIGN.md` and the 2026-12-22 audits below. `bossOnly`
  covers all enemy copies of Frosty, Murble, Fishmon, Kamicron, Red Dragon, Blue
  Dragon, Lazydragon and Archmage; their level-1 player copies stay draftable.
  `elite` marks three level-4 enemy monsters (`110074` Hexed Admiral, `110194`
  Eagle Archer, `150154` Aeon) and six enemy equipment cards (Shield `220172`,
  Rock Armor `220252`, Short Bow `320022`, Crossbow `320242`, Molten Crossbow
  `320301`, Staff of Flight `350252`); the `s4` final boss Vex deck includes
  Aeon L4 and the five reserved Fortune items, `e4` elites field the L4 eagles,
  and s3 Blue Dragon fields Staff of Flight. Random pools skip all elite cards. Hexed
  Admiral L4 has `hexed` (magic attacks deal double damage), Aeon L4 has
  `unhealable` (no healing), and Shield `220172` / Rock Armor `220252` have
  no durability and `Decay 1` (`Shield 2 · Mshield 1 · Decay 1`).
  `w5` seeds two fixed-deck bosses: Hollow King (eight Fortune monsters plus
  Fortune armor Monk Armor `22011`, no power) and Boarlord Gruff (all-level-4
  8M deck plus Nature armor Plain Clothes `240011`, `muster`); `c5` is a fixed
  Nature/Chaos deck with three Nature items, so Fortune enemy equipment still
  has no campaign pool. Enemy non-consume cards carry only active keywords.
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
- **Stall protection.** At round 50 the player wins if their remaining monster
  total is greater than or equal to the enemy's (outnumber or tie/survival).
  With fewer monsters the battle is lost and the player retries the encounter;
  the result shows `Time limit reached`.

## 3. Run structure

```text
ACT I   Whispering Woods  (nature + fixed decks, 3 skirmish -> elite -> seeded boss) -> camp
ACT II  Sunken Caverns    (chaos + fixed decks, 3 skirmish -> elite -> boss) -> camp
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
  (no scripted power); `c4`'s Ember Colossus keeps a seeded pool with power
  `flamewave` (see the 2026-12-22 roster/equipment redesign below), `w4` is the
  Boarlord's Vanguard elite (fixed 8M deck, `muster`), `w5` is the seeded
  two-boss node (Hollow King fixed 8M Fortune deck plus Monk Armor, no power;
  Boarlord Gruff fixed 8M deck plus Plain Clothes and `muster`), and `c5`
  is the fixed Verdant Tyrant Nature/Chaos deck with three items and `overgrowth`
  (the 2026-12-20 c5 fix kept the fixed deck; `hunger` was removed on
  2026-12-22, and Hollow King moved to `w5` on 2026-12-24). The route
  screen shows a visual
  `ENEMY SCOUT` of up to three actual cards from the exact seeded enemy deck
  (two creatures plus one item, or three creatures when the deck has no
  items) as clickable `CardView`s before the player enters the encounter.
  The recruit draft header names only the next encounter and act, with a
  `SCOUT ENEMY` button that opens the same visual scout in a popup.
- **Elite** — an authored enemy with one scripted power: either a fixed deck
  (monsters plus any authored items in `deckIds`, each equip/armor matching a
  deck monster faction; no random items), a seeded pool (as `c4`'s Ember
  Colossus), or a seeded choice (as Lazydragon on `c4`).
- **Boss** — boss card; most bosses also have a scripted power, and the final
  node has `final: true`. Act I (`w5`: seeded choices Hollow King, fixed 8M+1I
  Fortune deck with Monk Armor `22011`, no power, or Boarlord Gruff, fixed
  8M+1I all-level-4 deck with Plain Clothes `240011`, `muster`), Act II (`c5`:
  Verdant Tyrant, fixed 8M+3I deck, `overgrowth`), Act III (`e5`: Shadow
  Sovereign, fixed 9M+3I deck, no scripted power) and Act IV (`s4`: Fangmaster
  Vex, fixed 11M+5I deck, `plunder`, final) use fixed decks. The `c4` elite Ember Colossus keeps a seeded pool with power
  `flamewave`, a curated 12-card roster (6 War guards and 6 magma-fit monsters
  from the other four factions) that draws 7 guards, and weaker items. The
  2026-12-20 c5 fix replaced its random Fortune pool with a fixed deck;
  Hollow King moved from `c5` to `w5` on 2026-12-24 and Verdant Tyrant moved
  from `w5` to `c5`; the later W4 Vanguard / W5 seeded boss pass made `w4` an
  elite and `w5` a seeded two-boss node.
- **Branching skirmishes** — seven skirmish steps (`w2`, `w3`, `c2`, `c3`, `e2`,
  `e3`, `s2`) author one alternate node in `branch` (`w2b` ... `s2b`; 26 node
  definitions total). Alternates reuse tuned skirmish pools and HP/exp budgets; the
  choice saves in `run.route_path` and resolves consistently for route preview,
  scout, battle and retry.
- **Camp** — between acts after the boss victory recruit: Rest (remove up to
  `camp_rest_removals()` cards), Recruit (bonus draft), Crystal (+2 starting
  crystals for the rest of the run) or Forge (+2 HP and -1 cost on all copies
  of one owned creature, equip or armor card for the rest of the run).
- **Recruit draft** — after every victory, with deterministic offers and the
  skip-to-thin alternative.
- **Retry** — a loss marks the run failed but does not advance the node;
  **Retry encounter** returns to the route map at the same node. Retry keeps
  the same battle seed, so the enemy roster and draw order repeat; a loss is
  learnable, not a shuffle reroll. A timeout loss offers **Retry encounter**
  directly on the result overlay and restarts the same encounter in place.

Not implemented yet:

- No other meta-progression beyond the six permanent goals/titles,
  `faction_clears`, difficulty tier unlocks and card discovery. Help options are
  per-run toggles and never change permanent stats; `run.boons` stores only
  `start_crystals`.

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
| **M3 — Encounter variety** | Done | Seeded pools, fixed elite/boss decks, scripted powers (muster, plunder, bloodlust, overgrowth, flamewave, warding), opening-deploy limits, inter-act camps (rest/recruit/crystal), camp boons and the persistent run log. |
| **M4 — Boss climax** | Done (option A) | `s4` uses wipeout-only rules with Fangmaster Vex's fixed deck and `plunder`; Shadow Sovereign moved to `e5` with no scripted power, and the old Umbral Toll power was removed on 2026-12-23. Hero-health phase B remains deferred behind the gate below. |
| **M5 — Faction variety and code health** | Done (v0.3.0, 2026-12-21) | Two-faction starter decks with explicit duo data; reward drafts stay open to all five factions; Card Explorer and card discovery; five two-faction bridge cards; difficulty tiers, help options and profile; ADR-0006–0008 helper splits. |
| **M6 — Complete bridge set and run history** | Done (unreleased, 2026-12-21) | Five new bridge cards (`190106`–`190110`) complete all ten faction pairs; strict card power-key validation in runtime and sanity checks; profile schema v3 with lifetime defeats/rounds, 20-run history and the home Profile screen. |

## 6. Final boss decision: hero-health phase

The current release uses **option A: wipeout-only final boss**. `s4` keeps
the wipeout win condition and fields Fangmaster Vex with its fixed deck and
`plunder` power. Shadow Sovereign moved up to `e5` with no scripted power;
its old adapted hero-duel power, `toll` (Umbral Toll drain from enemy turn 3
and ECLIPSE Wraithguard below half), was removed on 2026-12-23.

Because wipeout mode has no hero HP, "below half HP" means fewer than
half of the starting monster count for `flamewave` (the remaining
below-half power). The hero-health phase remains deferred; revisit option
B only if the gate below passes.

| Option | What it means | Cost | Recommendation |
|---|---|---|---|
| **A. Wipeout-only final boss** | Keep the current `s4` encounter (Fangmaster Vex, fixed deck, `plunder`) with wipeout as the win condition | Done; simpler final boss; old toll/ECLIPSE hooks removed | **Current release** |
| **B. Boss-only hero-health phase** | Add a boss-only phase with hero HP, overkill carry-through and scripted boss triggers, switched on by a node flag | Medium: new win-condition state, presenter HUD, save/result handling, dedicated tests | **Prototype only after the gate below passes** |
| **C. Full hero-duel campaign rules** | Replace wipeout with hero duels across the campaign | High; breaks the game's core identity | Not recommended |

### Decision gate for option B

Keep option A unless **both** product and technical conditions are met:

1. **Playtest signal:** `tests/simulations/campaign_sim.gd` in full mode (real decks, not
   smoke decks) and manual playtests show the final boss is the weak point —
   for example the final boss win rate is outside a 45–65% target band after
   players reach it, or final fights end too quickly (median under 5 rounds)
   or feel decided before the boss's deck and items matter.
2. **Clear fantasy:** playtesters ask for a boss-health bar or a distinct
   final-boss climax, not just a harder deck. If the problem is only
   difficulty, tune `s4` deck size, items, or power first.
3. **Technical readiness:** define hero HP and its loss condition before
   coding, keep `check_game_over()` as the single win-condition source, and
   add engine tests for hero damage, overkill carry-through and a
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
- **Scripted powers** are the difficulty dial: one per elite and most bosses
  (Hollow King and Shadow Sovereign have none), none on skirmishes (except the
  tutorial training battle's muster). Overgrowth
  grows at most two Saplings per battle; Flamewave triggers its phase
  change when the enemy holds fewer than half its starting monsters.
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
the `s4` deck (3,040) well before the end, yet in this pre-removal baseline
the final boss was still held to 75% by its toll/ECLIPSE power. The win-rate
table is the real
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
  attacks end fights sooner, before the old late-boss powers took over.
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

**Fixed vs pooled encounters (pre-rotation, 2026-12-22):** the campaign then
handcrafted 9 of 19 nodes (all four elites, three bosses, and fixed skirmishes
c3/e3); the other 10 used seeded pools. The 2026-12-23 boss rotation moved the
seeded pool from `e5` to `c4` and the fixed final deck from `s4` to `e5`. The
Standard 400-run audit did not show pooled decks as the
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
  Flying Carpet (`120103`, level 3); Nature Butterbat (`140044`). Naughty Imp
  and Demon Dwarf attack with Magic; Butterbat has Reach; Flying Carpet has
  Ranged 2 and Reach. Four of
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
    Imp (`150183`), Mad Dwarf (`150193`), Butterbat (`140043`), Flying Carpet
    (`120103`), Lava Ooze (`150044`) and Sharp Flake (`130013`). Four can attack
    from the back row.
  - `e2` pool (`monsterIds`, 13 candidates, size 8): seven War guards plus
    Naughty Imp (`150182`), Demon Dwarf (`150082`), Butterbat (`140043`),
    Flying Carpet (`120103`), Lava Ooze (`150043`) and Rock Monster (`130091`).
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
    `e5` keeps its earlier mixed guard pool (now on `c4` Ember Colossus after
    the 2026-12-23 boss rotation).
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

### Broken-gear removal and randomized sub-boss decks (2026-12-22)

**Problem:** The audit found 35 enemy gear copies that broke encounter damage
limits (27 attack-4 weapons, plus 8 Infectious Armor enemy copies), and the four
named bosses (Frosty, Murble, Fishmon, Kamicron) could
either appear in ordinary pools or had no authored boss encounter. Easy acts
also lacked a real sub-boss test before their boss.

**Change:**
- Deleted all 35 cards from `godot/data/cards.json`: Battle Axe (`310222`,
  `320222`, `330222`, `340222`, `350222`, `360222`), Long Sword (`310072`,
  `320072`, `340072`, `350072`, `360072`), Obsidian Spear (`310312`,
  `320312`, `330312`, `340312`, `350312`), Twilight (`310272`, `320272`,
  `340272`, `350272`, `360272`), Molten Crossbow (`310302`, `320302`, `330302`,
  `340302`, `350302`, `360302`) and Infectious Armor (`210281`, `210282`,
  `230281`, `230282`, `240281`, `240282`, `260281`, `260282`). `cards.json` now
  dropped from 1,571 to 1,536 cards at that audit (454 player, 1,082 enemy;
  now 1,316 after the level 5–8 removal below). Shared SVG art stays because
  every removed `art_key` is still used by other copies.
- Marked all 22 enemy copies of Frosty, Murble, Fishmon and Kamicron with
  `bossOnly: true`; `_is_pool_drawable` skips them, including inside
  `monsterIds` allowlists. Their only campaign appearance is through `s3`/`e4`.
- Added `bossChoices` on `e4` and `s3`. `CampaignEncounterBuilder.resolve_node()`
  picks one choice with `battle_seed(run_seed, node_index)`, and
  `CampaignSession.current_node()` returns the merged node without the choice
  list, so route text, scout preview, battle and retry see the same variant.
  `e4` keeps Flamehide Alpha or adds Kamicron; `s3` keeps Vault Sentinel or adds
  Frosty, Murble or Fishmon (uniform per list). Every `s3` choice keeps the
  passive `warding` power so tier and UI rules do not change.
- Added `bossDeck`: fixed `bossId` + `lieutenants` + `items` first, then a seeded
  shuffle of `supportMonsterIds` that adds unique monsters while support score
  fits `supportValueBudget` and total monsters fit `maxMonsters`. Final cores:
  - `e4` Kamicron (`110124`): `110073` Admiral Eagle and `110193` Eagle Archer,
    budget 300, cap 6, item `210072`.
  - `s3` Frosty (`130064`): `130024` Ghostshield and `130014` Sharp Flake, budget
    900, cap 9, no items.
  - `s3` Murble (`130114`): `130044` Snakecharmer and `130034` Bookworm, budget
    900, cap 9, no items.
  - `s3` Fishmon (`130194`): `130043` Snakecharmer and `130023` Ghostshield,
    budget 900, cap 9, no items.
- Kamicron tuning: the first build used level-4 eagle lieutenants, budget 1000
  and two items, and lost 78/84 (92.9%) of its e4 fights (Rally 4 on every
  creature plus Antimagic 2). A 120-campaign check with level-3 eagles and
  budget 400 was 21/41 (51.2%), then budget 300 with one item reached the final
  range.
- Back-row floors: raw pools and fixed decks keep the earlier three-monster
  floor; resolved sub-boss decks keep at least two fixed back-row core units
  (Kamicron's Admiral Eagle and Eagle Archer; three magic back-row units for
  each Balance boss) and at least a quarter of the fielded deck, even when
  support draws only front-row cards.
- **Sub-boss placement:** no new nodes were needed. Every act already puts its
  elite immediately before the real boss (`w4→w5`, `c4→c5`, `e4→e5`, `s3→s4`);
  `e4` and `s3` now use the randomized boss decks above. Acts I and II remain the
easy part of the campaign (see table), but their elite-before-boss structure
  is already present.

**Result (same 400-campaign Standard setup as earlier audits: 4 seeds x 20 runs x
5 primary factions, opening starter, `--camp cycle --draft pick`, same seeds):**

| Metric | Before | After |
|---|---|---|
| Clears | 25/400 (6.25%) | 29/400 (7.25%) |
| Battle wins | 4885/5260 (92.87%) | 4893/5264 (92.95%) |
| Avg rounds per battle | 12.89 | 12.66 |
| Per-seed clears (100 each) | 8 / 10 / 4 / 3 | 10 / 9 / 5 / 5 |
| `e4` losses | 64/241 (26.6%) | 75/238 (31.5%) |
| `e5` losses | 36/177 (20.3%) | 38/163 (23.3%) |
| `s1` losses | 39/141 (27.7%) | 18/125 (14.4%) |
| `s2` losses | 30/102 (29.4%) | 22/107 (20.6%) |
| `s3` losses | 26/72 (36.1%) | 35/85 (41.2%) |
| `s4` losses | 21/46 (45.7%) | 21/50 (42.0%) |

| Sub-boss node | Variant | Battles | Losses |
|---|---|---|---|
| `e4` | Flamehide Alpha | 123 | 31 (25.2%) |
| `e4` | Kamicron | 115 | 44 (38.3%) |
| `s3` | Vault Sentinel | 26 | 11 (42.3%) |
| `s3` | Frosty | 20 | 9 (45.0%) |
| `s3` | Murble | 17 | 7 (41.2%) |
| `s3` | Fishmon | 22 | 8 (36.4%) |

**What changed in losses:**
- `e4` rises from 26.6% to 31.5% because Kamicron (38.3%) is harder than
  Flamehide Alpha (25.2%); both variants are in a useful boss range.
- Removing Frosty, Murble and Fishmon from `s1`/`s2` random pools drops `s1`
  from 27.7% to 14.4% and `s2` from 29.4% to 20.6%, while `s3` rises from 36.1%
  to 41.2%. All four `s3` variants sit between 36.4% and 45.0%, so the sub-boss
  draw is balanced.
- Early nodes `w1` and `w2` remain 0%, and `w3`/`w4`/`w5` are 3.5%/3.9%/3.0%,
  `c2`/`c3`/`c4`/`c5` are 2.7%/1.8%/2.5%/1.3%; Act I/II are still very easy.
  The 35-card removal shifts seeded pool draws slightly, so early numbers move
  by 1-3 losses without a systemic change.
- Overall clears rise by 4/400 because Act IV entry losses fall more than `e4`
  and `e5` losses rise. `s4` stays the largest single wall (42.0%).

### Level 5–8 removal, dragon/Archmage bosses and boss dossier (2026-12-22)

**Problem:** `cards.json` still held 220 enemy monsters at levels 5–8, even though
the campaign runs at enemy levels 2–4 and difficulty tiers are rule modifiers, not
higher-level monsters. Only `s4` used a level-5 card (`140155` Kingmushrhum); the
rest were unreachable upgrades and outliers. The task also asked to add Red Dragon,
Blue Dragon, Lazydragon and Archmage as random sub-bosses (boss-only copies) and
to add a region boss dossier so players can study bosses, powers, tips and key
cards.

**Change:**
- Deleted all 220 level 5–8 enemy monsters. `cards.json` is now 1,316 cards (454
  player, 862 enemy): 289 enemy monsters (285 at levels 2–4, three level-1 tokens
  and level-1 Triglodite Brute), 280 equips and 293 armors. Every card is level 1–4;
  all 220 cards shared art keys with lower-level copies, and `Gerbip king` (`149018`)
  was the only removed name with no remaining card. `s4` now uses level-4 Kingmushrhum
  `140154`.
- Marked the 12 enemy copies (levels 2–4) of Red Dragon, Blue Dragon, Lazydragon and
  Archmage `bossOnly` (player level-1 copies remain draftable). Replaced level-1
  Lazydragon `120091` with Flying Carpet `120103` in the `e1`/`e2`/`e5` `monsterIds`
  allowlists.
- Added random sub-boss choices with authored `bossDeck`s:
  - `c4` Lazydragon (`120094`): lieutenants Tux Shooter `120043` and Notarat `120033`,
    budget 700, cap 8, no items, `plunder` "Hoard Toll".
  - `e4` Red Dragon (`110094`): lieutenants Admiral Eagle `110073` and Eagle Archer
    `110193`, budget 300, cap 6, no items, `bloodlust` "Inferno Roar".
  - `s3` Blue Dragon (`150144`): lieutenants Naughty Imp `150184` and Sky Drake
    `150104`, budget 1500, cap 8, 15 Chaos magic-caster supports, item Staff of Flight
    `350252`, `warding` "Storm Ward".
  - `s3` Archmage (`130154`): lieutenants Snakecharmer `130044` and Fishcat `130054`,
    budget 600, cap 8, no items, `warding` "Arcane Ward".
- Tuning probe: the first budget 300 / 200 / 300 / 300 pass gave Lazydragon 0/157,
  Red Dragon 14/103 (13.6%), Blue Dragon 0/25 and Archmage 4/13 (30.8%) losses. A
  200-campaign mid-pass with budget 700/cap 8 for Lazydragon and 300/cap 6 for Red
  Dragon gave 3/89 (3.4%) and 13/55 (23.6%); Archmage 600/cap 8 gave 4/7. Blue
  Dragon still went 0/22 even after adding Sky Drake, Staff of Flight and cap 8
  because its originally melee-heavy support pool often left back-row slots idle;
  switching support to 15 Chaos magic casters with budget 1500 brought it to 2/22
  (9.1%) in the final audit.
- Added the Region Boss Dossier: `core/campaign_boss_dossier.gd` builds every region's
  elite/sub-boss/boss options (including random choices) with title, power, counter
  tip, deck summary and up to five key-card ids; `CampaignSession.boss_dossier()`
  exposes it; `campaign_boss_dossier_screen.gd` renders four region tabs, roster and
  detail panel with clickable `CardView`s. Opened from the home **Boss Dossier**
  button or route header **BOSS DOSSIER**; the route entry starts on the current act
  and resolved variant and returns via **Back to route**. Covered by unit and UI
  scenario tests, including 130% UI scale width.

**Result (400-campaign Standard setup: 4 seeds x 20 runs x 5 primary factions,
opening starter, `--camp cycle --draft pick`):**

| Metric | Previous audit | This audit |
|---|---|---|
| Clears | 29/400 (7.25%) | 38/400 (9.50%) |
| Battle wins | 4893/5264 (92.95%) | 5039/5401 (93.30%) |
| Avg rounds per battle | 12.66 | 12.50 |
| Per-seed clears (100 each) | 10 / 9 / 5 / 5 | 12 / 9 / 5 / 12 |
| `c4` losses | 2.5% (reported rate) | 13/323 (4.0%) |
| `e4` losses | 75/238 (31.5%) | 75/257 (29.2%) |
| `s3` losses | 35/85 (41.2%) | 25/104 (24.0%) |
| `s4` losses | 21/50 (42.0%) | 41/79 (51.9%) |

| Boss node | Variant | Battles | Losses |
|---|---|---|---|
| `c4` | Fangmaster Vex | 166 | 7 (4.2%) |
| `c4` | Lazydragon | 157 | 6 (3.8%) |
| `e4` | Flamehide Alpha | 71 | 16 (22.5%) |
| `e4` | Kamicron | 86 | 29 (33.7%) |
| `e4` | Red Dragon | 100 | 30 (30.0%) |
| `s3` | Vault Sentinel | 21 | 6 (28.6%) |
| `s3` | Frosty | 14 | 1 (7.1%) |
| `s3` | Murble | 12 | 3 (25.0%) |
| `s3` | Fishmon | 23 | 7 (30.4%) |
| `s3` | Blue Dragon | 22 | 2 (9.1%) |
| `s3` | Archmage | 12 | 6 (50.0%) |
| `s4` | Shadow Sovereign | 79 | 41 (51.9%) |

**What changed in losses:**
- Lazydragon (3.8%) and Fangmaster Vex (4.2%) match as Act II sub-boss choices.
- Red Dragon (30.0%) sits between Flamehide Alpha (22.5%) and Kamicron (33.7%).
- `s3` overall falls to 24.0% from 41.2%: the Flying Carpet replacement changes the
  seeded early/mid runs, the new options spread 104 battles across six variants
  (small-sample rates range 7.1%–50.0%), and more runs reach Act IV. In this
  pre-removal audit `s4` was still the main wall (51.9%), with 38/400 clears; see
  the Umbral Toll removal below for the current balance.

### Umbral Toll removal (2026-12-23)

**Problem:** `s4` Shadow Sovereign's Umbral Toll power (`toll`) was the last wall
in the campaign. It drained 1 HP through armor from round 3, healed a wounded
enemy, and summoned two Wraithguard below half. In the previous 400-campaign
Standard audit it caused 41/79 losses (51.9%) on `s4` and held clears to 38/400.

**Change:**
- Removed the final boss `power` block from `s4` in `campaign.json`. Shadow
  Sovereign keeps its fixed nine-creature, three-item deck and has no scripted
  power.
- Removed `toll` from the game: `fire_toll` and `most_wounded_slot` in
  `battle_encounter_system.gd`, `SUPPORTED_POWERS`, `ROUND_SHIFT_POWERS` and
  `POWER_SHIFT_LABELS` in `campaign_encounter_builder.gd`, the route-screen
  `POWER_NOTES` hint, the dossier `POWER_TIPS` hint (the dossier now shows the
  standard no-power tip), and the toll tests. The `tok_wraith` token card stays
  in `cards.json` and `campaign.json` as unused data.
- Updated docs and changelog. `GAME_DESIGN.md` lists six powers without `toll`;
  `ARCHITECTURE.md` matches the encounter system.

**Result (400-campaign Standard setup: 4 seeds x 20 runs x 5 primary factions,
opening starter, `--camp cycle --draft pick`, same seeds as the prior audit):**

| Metric | Previous audit | This audit |
|---|---:|---:|
| Clears | 38/400 (9.50%) | 69/400 (17.25%) |
| Battle wins | 5039/5401 (93.30%) | 5070/5401 (93.87%) |
| Avg rounds per battle | 12.50 | 12.48 |
| Per-seed clears (100 each) | 12 / 9 / 5 / 12 | 16 / 17 / 17 / 19 |
| `s4` losses | 41/79 (51.9%) | 10/79 (12.7%) |
| Act IV loss rate | 23.8% | 77/453 (17.0%) |

- Every non-`s4` node keeps its previous battle and loss count. `s4` is no
  longer the main wall: `e4` (75/257, 29.2%), `s3` (25/104, 24.0%) and `e5`
  (36/182, 19.8%) now have higher arrival loss rates.
- `s4` wins rose from 38 to 69, and 10 of 79 arrivals still lose to the
  remaining fixed deck and three armors. This matches the earlier saved-fight
  counterfactual (69/79 with the boss power disabled).
- Clears by primary faction: war 18/80, fortune 15/80, balance 12/80, nature
  12/80, chaos 12/80; all five factions still clear.

### Elite tier unification and Elite-vs-Boss audit (2026-12-23)

**Problem:** Pre-boss encounters used two labels: `ELITE` for the fixed Act I
node and `SUB-BOSS` for random variants in Acts II-IV. Fixed boss-deck core
cards were called lieutenants. The request was to group elite and lieutenant
on one tier, call all of them Elite, and compare Elite to Bosses.

**Change:**
- The Boss Dossier now labels every pre-boss option `ELITE`; the `SUB-BOSS`
  label and the random-variant override are removed. Dossier entries carry a
  `tier` (`elite`/`boss`), and the roster groups entries under `ELITE` and
  `BOSS` headings.
- `campaign.json` renames `bossDeck.lieutenants` to `eliteCore` in all eight
  authored elite decks, and changes all eight `SUB-BOSS — ...` titles to
  `ELITE — ...`. The Dossier deck summary for those variants now reads
  `Elite deck · fixed core ...`.
- `campaign_encounter_builder.gd`, tests, `GAME_DESIGN.md`, `UI_DESIGN.md`,
  `CARD_DESIGN.md`, `README.md` and this plan use the single tier name Elite
  and the term elite core. Earlier audit sections below keep the historical
  names "sub-boss" and "lieutenants" for the same Elite tier and elite core.
- The full 16-row Elite-vs-Boss comparison table is in `GAME_DESIGN.md` §9.1.

**Result (current 400-campaign Standard audit: 4 seeds x 20 runs x 5 primary
factions, opening starter, `--camp cycle --draft pick`, seeds
20261219-20261222; the bot stops at its first loss):**

| Metric | Previous audit (Umbral Toll removal) | This audit |
|---|---:|---:|
| Clears | 69/400 (17.25%) | 59/400 (14.75%) |
| Battle wins | 5070/5401 (93.87%) | 4581/4922 (93.07%) |
| Avg rounds per battle | 12.48 | 11.95 |
| Per-seed clears (100 each) | 16 / 17 / 17 / 19 | 16 / 14 / 11 / 18 |

| Tier | Nodes / variants | Battles | Losses | Loss rate |
|---|---:|---:|---:|---:|
| **Elite** | 4 / 12 | 1008 | 206 | **20.4%** |
| **Boss** | 4 / 4 | 802 | 42 | **5.2%** |
| All elite and boss fights | 8 / 16 | 1810 | 248 | 13.7% |

- Elite fights are harder than Boss fights overall: 206/1008 losses (20.4%)
  against 42/802 (5.2%). `c4` Fangmaster Vex alone is 116/172 (67.4%), the
  largest wall in the campaign and 116 of all 341 campaign losses. Without that
  variant, Elite is 90/836 (10.8%), still about twice the Boss rate.
- The other variants: Boarlord Gruff 15/386 (3.9%), Lazydragon 4/166 (2.4%),
  Flamehide Alpha 14/47 (29.8%), Kamicron 23/65 (35.4%), Red Dragon 7/76
  (9.2%), Vault Sentinel 4/19 (21.1%), Frosty 5/17 (29.4%), Murble 3/9
  (33.3%), Fishmon 9/22 (40.9%), Blue Dragon 1/19 (5.3%), Archmage 5/10
  (50.0%). Bosses: Verdant Tyrant 11/371 (3.0%), Hollow King 2/218 (0.9%),
  Ember Colossus 19/144 (13.2%), Shadow Sovereign 10/69 (14.5%).
- The full 16-row table (power, deck shape, fixed core, loss rate) is in
  `GAME_DESIGN.md` §9.1. Reproduce the per-variant losses with the
  `campaign_sim.gd` option `--stats 1` on seeds 20261219-20261222; `--verbose`
  now also prints the resolved variant name on each battle line.
- This pass changes labels and data keys only; gameplay is unchanged. The
  comparison shows `c4` Fangmaster Vex as an open balance follow-up; it was not
  changed here.

### Shield/Rock Armor Decay nerf (2026-12-23)

**Request:** nerf Shield and Rock Armor to have no durability and `Decay 3`
(new keyword: a card with Decay X is destroyed after X turns).

**Change:**
- `godot/data/cards.json`: Shield `220172` and Rock Armor `220252` drop their
  `hp` field and add passive `decay` 3 while keeping Shield 2 and Mshield 1.
  Descriptions are `Shield 2 · Mshield 1 · Decay 3`.
- New value keyword `decay` in `BattleContent.KNOWN_POWERS` and
  `KeywordSymbols` (active on armor, equip, and equipped units only), with an
  hourglass icon. `Slot.item_decay` is set from the item's Decay value,
  resets on replacement/clean, and counts down at the start of its controller's
  preparation through `BattleStatusSystem.tick_item_decay` and
  `BattleEngine._begin_prep` for both sides. At 0, the item is removed and a
  destroy event drives the `SHATTERED` animation.
- Card views and detail popups hide durability when a definition has no `hp`;
  battle card instances keep `hp` absent in that case. AI and True Power item
  scoring do not add proposal value for `decay`.
- Destroy/Disarm now check `Slot.has_item()` instead of `cur_ad > 0` in the
  consume and on-hit paths, so zero-durability equipment remains strippable.
  `BattleAI._ai_spell_value` values a strip target as `max(cur_ad, 1.0) * 1.2`.
- The Fortune True Power benchmark replaces Rock Armor `220252` with Metal Cap
  `220022`.

**Result (400-campaign Standard audit, seeds 20261219-20261222):**

| Metric | Before | After |
|---|---:|---:|
| Clears | 59/400 (14.75%) | 57/400 (14.25%) |
| Battle wins | 4581/4922 (93.07%) | 4603/4946 (93.07%) |
| Avg rounds per battle | 11.95 | 12.00 |
| Elite losses | 206/1008 (20.4%) | 201/1010 (19.9%) |
| Boss losses | 42/802 (5.2%) | 44/809 (5.4%) |
| `c4` Fangmaster Vex | 116/172 (67.4%) | 109/172 (63.4%) |

Vex drops 4.0 points but remains the main Act II wall: Shield 2 + Mshield 1 for
three rounds still carries the early defense. Overall clears slip slightly
from 59 to 57 because the shared strip rule also affects other zero-durability
equipment and changes route paths; shortening or removing Vex's items is still
the stronger follow-up.

### Shield/Rock Armor Decay 1 follow-up (2026-12-23)

**Request:** lower Shield and Rock Armor to `Decay 1` so the armor breaks on the
next turn after equip and works as a one-turn boost.

**Change:**
- `godot/data/cards.json`: Shield `220172` and Rock Armor `220252` change
  passive `decay` from 3 to 1; descriptions become
  `Shield 2 · Mshield 1 · Decay 1`. Both keep no `hp` durability and stay
  `elite` Fortune armor.
- The Decay engine rule is unchanged: the item counts down at the start of
  its controller's preparation and is destroyed at 0 with a `destroy` event.
  Decay 1 protects through the opponent's next turn, then breaks at the start
  of its controller's next preparation.
- Tests: `test_content.gd` checks both definitions use Decay 1;
  `test_battle_engine.gd` checks real Shield and Rock Armor on a Fortune monster
  against a live enemy attack and on an enemy unit at enemy preparation;
  `test_keyword_symbols.gd` card-face and popup fixtures use Decay 1.

**Result (400-campaign Standard audit, seeds 20261219-20261222):** drops
versus Decay 3: clears 57/400 (14.25%) -> 59/400 (14.75%); battle wins
4603/4946 (93.07%) -> 4596/4937 (93.09%); losses 343 -> 341; average rounds
12.00 -> 12.01; Elite 201/1010 (19.9%) -> 201/1008 (19.9%); Boss 44/809 (5.4%)
-> 42/807 (5.2%); `c4` Fangmaster Vex 109/172 (63.4%) -> 110/172 (64.0%).

Vex stays essentially flat: Shield 2 and Mshield 1 for one enemy turn still
blunts the early attack. Overall clears rise by 2 because the shorter protection
changes later route paths; Vex remains the main Act II wall.

### Boss rotation (2026-12-23)

**Request:** if Vex still wins too many times after Decay 1, have the next act's
boss replace Vex on `c4`, move the final boss up one act, and make Vex the final
boss.

**Change:**

- `godot/data/campaign.json`: `c4` now uses Ember Colossus with the seeded
  12-candidate War/mixed guard pool (7 guards, 4 items capped at level 1/cost
  3/score 210) and `flamewave` "Molten Core", `ELITE — Furnace of War`; Lazydragon
  stays as the alternate choice. `e5` receives Shadow Sovereign's fixed 9M+3I
  deck (no scripted power, `BOSS — The Road Ends`) without `final`. `s4` receives
  Fangmaster Vex's fixed 11M+5I deck (Aeon L4 plus five reserved Fortune items),
  `plunder` "Plunder", `FINAL BOSS — The Road Ends`, and keeps `final: true`.
  Node names, types and `hp`/`exp` metadata stay unchanged.
- Tests: `test_campaign_encounters.gd` covers the Vex final encounter, Shadow
  Sovereign on `e5`, the Ember Colossus pool on `c4`, elite deck reservation on
  `s4`, seeded choices and dossier entries; `test_campaign_factions.gd` checks the
  `c4` Flame Wave route note and Act IV dossier names.
- Docs: `GAME_DESIGN.md` §9.1, `CARD_DESIGN.md`, `godot/README.md`, `CHANGELOG.md`,
  `TO_UPDATE_LIST.md` §15.

**Result (400-campaign Standard audit, seeds 20261219-20261222):**

| Metric | Before rotation (Decay 1) | After rotation |
|---|---:|---:|
| Clears | 59/400 (14.75%) | 32/400 (8.00%) |
| Battle wins | 4596/4937 (93.09%) | 5079/5447 (93.24%) |
| Losses | 341 | 368 |
| Avg rounds per battle | 12.01 | 12.44 |
| Elite losses | 201/1008 (19.9%) | 143/1092 (13.1%) |
| Boss losses | 42/807 (5.2%) | 102/949 (10.7%) |
| `c4` Fangmaster Vex | 110/172 (64.0%) | — |

Post-rotation variant losses: `c4` Ember Colossus 30/172 (17.4%), `c4`
Lazydragon 4/164 (2.4%), `e5` Shadow Sovereign 36/194 (18.6%), `s4` Fangmaster
Vex 50/82 (61.0%); `w5` 13/371 (3.5%), `c5` 3/302 (1.0%), `w4` 15/386 (3.9%).
See `GAME_DESIGN.md` §9.1 for all 16 rows.

The rotation removes the Act II wall: `c4` losses fall from 64.0% to 17.4% for
Ember Colossus and 2.4% for Lazydragon. Shadow Sovereign on `e5` is 36/194
(18.6%). However Vex as the `s4` final boss is the hardest fight in the game at
50/82 (61.0%) losses, so overall clears fall from 59/400 to 32/400 and battle
wins rise only slightly in rate while more runs reach the late acts. The next
balance follow-up, if desired, is to tune the final Vex deck or Plunder.

### Lazydragon c4 buff (2026-12-23)

**Request:** buff Lazydragon on `c4` to stats similar to Ember Colossus; also
identify which cards make Fangmaster Vex difficult.

**Change:**
- `godot/data/campaign.json`: Lazydragon's `bossDeck` now uses
  `supportValueBudget` 800, `maxMonsters` 7 and four fixed level-1 items: Light
  Tiara `22018` (Rally 1 · Mshield 1), Captains Shield `22021` (Rally 1 ·
  Mshield 1), neutral Wooden Bracers `26029` (Rally 2) and Crossbow `32024`
  (Ranged 2 · Disease · Charge 1). Core, support list and `plunder` "Hoard
  Toll" are unchanged. With cap 7 and budget 800 the builder always draws four
  supports, so every Lazydragon deck fields 7 creatures + 4 items, the same
  shape as Ember Colossus's seeded pool (7 guards + 4 items capped at level 1,
  cost 3, score 210).
- Tests: `test_campaign_encounters.gd` adds
  `test_c4_lazydragon_matches_ember_deck_shape` (cap, budget, four item ids,
  item level/cost/score caps, Fortune/neutral fit, top-four support budget
  invariant and 24 seeded decks) and pins
  the dossier summary as `Elite deck · fixed core 3 · max 7 creatures · support
  budget 800 · 4 items`. The generic pool item-kind test skips `bossChoices`
  nodes; their fixed items are checked against the resolved deck's monster kinds
  by the boss-deck test.
- Docs: `GAME_DESIGN.md` §9.1, `CARD_DESIGN.md`, `godot/README.md`,
  `CHANGELOG.md`, `TO_UPDATE_LIST.md` §16.

**Result (400-campaign Standard audit, seeds 20261219-20261222):**

| Metric | After rotation | This audit |
|---|---:|---:|
| Clears | 32/400 (8.00%) | 30/400 (7.50%) |
| Battle wins | 5079/5447 (93.24%) | 4983/5353 (93.09%) |
| Losses | 368 | 370 |
| Avg rounds per battle | 12.44 | 12.43 |
| Elite losses | 143/1092 (13.1%) | 150/1076 (13.9%) |
| Boss losses | 102/949 (10.7%) | 102/926 (11.0%) |
| `c4` Ember Colossus | 30/172 (17.4%) | 30/172 (17.4%) |
| `c4` Lazydragon | 4/164 (2.4%) | 19/164 (11.6%) |
| `s4` Fangmaster Vex | 50/82 (61.0%) | 51/81 (63.0%) |

- Combined `c4` losses rise from 34/336 (10.1%) to 49/336 (14.6%); Lazydragon
  now sits nearer Ember Colossus (11.6% vs 17.4%, difference 5.8 points, inside
  sampling noise for 164-172 battles). The first tuning pass (Light Tiara,
  Pendant of Courage, Crossbow, Shield) gave 16/164 (9.8%); the final Rally-heavy
  set raised it to 19/164 (11.6%).
- Clears dip by 2 because more runs stop at `c4`; later nodes keep similar rates
  (`s4` Vex 51/81, 63.0%; `e5` Shadow Sovereign 35/187, 18.7%).
- **Vex card probe (no data change):** 100 AI-vs-AI battles per variant (20 seeds
  against the five fixed 7M+7I benchmark decks, Vex always the enemy with
  `plunder`) gave Vex 81% wins. Removing all five items drops it to 50% (-31
  points), removing Aeon L4 `150154` to 53% (-28), removing both Dust Maiden
  `120023` copies to 47% (-34), and removing one copy of each four 2-cost core
  card (Dust Maiden, Notarat, Tux Shooter, Flying Carpet) to 49% (-32).
  Individual item removals cost 4-9 points (Molten Crossbow 9, Crossbow 8,
  Short Bow 7, Rock Armor 5, Shield 4); removing `plunder` costs 10 points.
  The probe uses fixed benchmark decks, not late-campaign player decks, so the
  deltas are guidance.

### Boarlord regular and Hollow King/Verdant boss swap (2026-12-24)

**Request:** move Boarlord Gruff back to regular play, move Hollow King from
`c5` to Act I and buff it until about 95% pass, and buff Verdant Tyrant until
only about 90% pass.

**Change:**
- `godot/data/campaign.json`: `w4` becomes a `skirmish` with Boarlord Gruff's
  fixed 8M+0I deck and no scripted power (`muster` removed). Hollow King moves
  from `c5` to `w5` as Act I boss with an all-level-4 fixed Fortune deck
  (`120134, 120074, 120064, 120104, 120054, 120044, 120014, 120024`, 61 HP,
  no items) and no power. Verdant Tyrant moves from `w5` to `c5` as Act II boss
  with `overgrowth` and the fixed 8M+3I deck (`140024, 150184, 140034, 140044,
  140154, 140174, 140164, 140184` plus Protector `240272`, Excalibur `340292`,
  Heralds Bow `340232`). Node names/icons and hp/exp stay in place; Act I has
  no elite.
- Tests and docs updated; see `GAME_DESIGN.md` §9.1 and `TO_UPDATE_LIST.md` §18.

**Result (400-campaign Standard audit, seeds 20261219-20261222):**

| Metric | Value |
|---|---:|
| Clears | 42/400 (10.50%) |
| Battle wins | 5014/5372 (93.34%) |
| Losses | 358 |
| Avg rounds per battle | 12.04 |
| Elite losses (3 nodes / 11 variants) | 135/700 (19.3%) |
| Boss losses (4 nodes) | 122/944 (12.9%) |
| `w4` Boarlord Gruff (regular) | 7/386 (1.8% loss = 98.2% pass) |
| `w5` Hollow King (target 95% pass) | 14/379 (3.7% loss = 96.3% pass) |
| `c5` Verdant Tyrant (target 90% pass) | 34/303 (11.2% loss = 88.8% pass) |

Hollow King's first item buffs overshot on seed 20261219 (7-8 losses out of
95); two level-4 monster upgrades (Griffin `120133` -> `120134`, Ninjafox
`120073` -> `120074`) landed near the measured targets. Verdant Tyrant's
level-4 roster and three Nature items held near the 90% pass target.

### Random same-faction draft probe (2026-12-24)

**Question:** is "randomly picking cards in your same faction that you already
have" a viable campaign strategy? If random picks win easily, either the draft
design has an issue or the enemies are too weak.

**Method:** `campaign_sim.gd --draft random` picks a seeded random legal card
from the tabs of the starter factions (primary + partner for the default duo
starter; add `--probe mono-draft` for primary only; `--duo solo` has one tab).
It uses no card score or synergy and declines only when no legal card fits.
The baseline is the best-score pick across all five tabs, with the same seeds
and settings.

**Result (400-campaign Standard audit, seeds 20261219-20261222: 4 seeds x 20
runs x 5 primary factions, opening starter, `--camp cycle`, no help):**

| Draft policy | Clears | Battle wins | Losses | Avg rounds | `w5` loss | `c5` loss | `e5` loss | `s4` loss |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Best-score pick, all 5 tabs | 42/400 (10.50%) | 5014/5372 (93.34%) | 358 | 12.04 | 14/379 (3.7%) | 34/303 (11.2%) | 33/179 (18.4%) | 41/83 (49.4%) |
| Random, starter factions (primary + partner) | 9/400 (2.25%) | 3503/3894 (89.96%) | 391 | 10.95 | 71/349 (20.3%) | 35/182 (19.2%) | 24/76 (31.6%) | 12/21 (57.1%) |
| Random, primary faction only (`--probe mono-draft`) | 12/400 (3.00%) | 3492/3880 (90.00%) | 388 | 10.84 | 72/354 (20.3%) | 38/174 (21.8%) | 30/81 (37.0%) | 7/19 (36.8%) |

Random same-faction picks are not a viable clear strategy. They cut clears
from 42/400 (10.50%) to 9/400 (2.25%) with both starter factions and 12/400
(3.00%) with the primary faction only. Battle wins fall from 93.34% to 89.96%
and 90.00%, and boss losses rise sharply: `w5` Hollow King goes from
14/379 (3.7%) to 71/349 (20.3%) / 72/354 (20.3%), and `c5` Verdant Tyrant
from 34/303 (11.2%) to 35/182 (19.2%) / 38/174 (21.8%). Random decks still
win about 90% of individual battles, so regular fights stay forgiving; the
campaign gate is the elite and boss wall. Best-score picks across all five
tabs still perform far better than either random same-faction policy, so no
card, enemy, or draft change was made.

### W4 Vanguard elite and W5 seeded bosses (2026-12-24)

**Request:** move Boarlord into the `w5` seed of possible bosses and buff until
the average win rate is below 95%, and make sure `w4` is below 85% pass.

**Change:**
- `godot/data/campaign.json`: `w4` is an `elite` again (name "Boarlord's Camp",
  icon 🛡️, hp 30, exp 22) led by Boarlord's Vanguard with the fixed all-level-4
  8M deck (`140014, 140024, 140024, 140044, 140054, 140074, 140104, 150184`), no
  items and `muster`. `w5` keeps The Heartroot and authors `bossChoices` with
  two seeded bosses: Hollow King (fixed 8M Fortune deck `120134, 120074, 120064,
  120104, 120054, 120044, 120014, 120024` plus Fortune armor Monk Armor `22011`;
  no power) and Boarlord Gruff (`BOSS — Lord of the War-Camp`, the same
  all-level-4 8M deck plus Nature armor Plain Clothes `240011`, power `muster`).
  `w5` has no pool and no top-level power.
- Tests and docs updated; see `GAME_DESIGN.md` §9.1 and `TO_UPDATE_LIST.md`
  section 20.

**Result (400-campaign Standard audit, seeds 20261219-20261222; same setup as
the previous audit):**

| Metric | Before | After |
|---|---:|---:|
| Clears | 42/400 (10.50%) | 33/400 (8.25%) |
| Battle wins | 5014/5372 (93.34%) | 4284/4651 (92.11%) |
| Losses | 358 | 367 |
| Avg rounds per battle | 12.04 | 12.21 |
| Elite tier | 135/700 (19.3%; 3 nodes / 11 variants) | 175/951 (18.4%; 4 nodes / 12 variants) |
| Boss tier | 122/944 (12.9%; 4 nodes / 4 variants) | 115/776 (14.8%; 4 nodes / 5 variants) |
| `w4` (Boarlord regular before / Vanguard after) | 7/386 (1.8% loss = 98.2% pass) | 73/386 (18.9% loss = 81.1% pass) |
| `w5` Hollow King | 14/379 (3.7% loss = 96.3% pass) | 8/151 (5.3% loss = 94.7% pass) |
| `w5` Boarlord Gruff | — | 19/162 (11.7% loss = 88.3% pass) |
| `w5` seeded bosses average | 14/379 (3.7% loss = 96.3% pass) | 27/313 (8.6% loss = 91.4% pass) |

Targets: `w4` pass is 81.1%, below 85%; `w5` average pass is 91.4%, below 95%
win (and both seeded bosses are individually below 95% pass). Clears fall from
42 to 33 because Act I now has a real elite before a harder boss pool.

**Tuning trail (seed 20261219, 100 campaigns):**
- `w4` with the all-level-4 8M deck, `muster` and three strong Nature items
  (Protector `240272`, Excalibur `340292`, Heralds Bow `340232`) lost 60/96
  (62.5%); removing the items gave 22/96 (22.9%) and held at 18.9% over 400.
- `w5` Boarlord Gruff with the same deck and three strong items lost 9/22
  (40.9%); without items it lost 2/38 (5.3%); Rock Armor `240252` gave 7/38
  (18.4%); Plain Clothes `240011` gave 4/38 (10.5%) and landed at 11.7% over
  400.
- Hollow King with his fixed 8M Fortune deck lost 14/379 (3.7%) before; adding
  Monk Armor `22011` gave 2/36 (5.6%) on seed 20261219 and 5.3% over 400.

### Regular skirmish difficulty ramp (2026-12-24)

**Request:** make regular battles rise at a smooth rate, from a low floor to
elite/boss values, so each one feels slightly harder.

**Target:** loss rate climbs in campaign order across the eleven skirmish nodes
`w1, w2, w3, c1, c2, c3, e1, e2, e3, s1, s2`, starting at 0% and ending near
15%, just below the elite tier (18.5% in the 400-campaign audit). Skirmish data
only changed; elite/boss decks and powers stayed as they were (the existing
Red Dragon worktree deck is included in the audit).

**Changes (`godot/data/campaign.json`):**
- `w2`: monster `maxCost` 3 to 4 (same cost band as `w3`, but keeps size 6,
  4 items at item level 2/cost 3 vs `w3`'s size 7 and 5 level-3 items).
- `c1`: chaos level-3 curated 14-card `monsterIds` allowlist (includes the two
  640-score level-3 cards Musculard and Dungeonmaster), 8 monsters, 5 items at
  item level 3/cost 4.
- `c2`: chaos level-3 to 4 curated 20-card allowlist (strong L3/L4 chaos plus
  level-4 Dungeonmaster 800), 8 monsters, 5 level-3/cost-4 items.
- `c3`: fixed Gilded Fang deck becomes 10 level-4 monsters (three Fortune
  bandits plus seven chaos monsters, Big Pliers replaced by a second Pileogoo)
  with five chaos/Fortune items (Monk Armor `250112` is the 420-score upgrade).
- `e1`: War/mixed 17-card allowlist (six level-4 War guards, three 400-score
  War hitters, Demon Dwarf, Giantrat and six mixed extras), 8 monsters, 5 items.
- `e2`: War/mixed 16-card allowlist (seven War guards, Triclops, Fisher Monger,
  Fr. Silence, Acolyte, Arcane Garbage, Snakecharmer, Flying Carpet, Mad Dwarf
  and Skeleton), 8 monsters, 5 items.
- `e3`: fixed deck adds a fifth War armor (second Spiked Leggings `210032`), so
  the 16-monster deck fields 5 items.
- `s1`: pool size 7 to 8, still 3 level-3/cost-4 items.
- `s2`: curated 15-card balance/chaos level-4 allowlist (includes 800-score
  Rock Monster, Calamity, Musculard and Dungeonmaster) draws 8 monsters and
  5 items.

**Result (400-campaign Standard audit, seeds 20261219-20261222; same setup as
the W4 Vanguard / W5 audit: 4 seeds x 20 runs x 5 primary factions, opening
starter, `--camp cycle --draft pick`, bot stops at first loss):**

| Node | Enemy | Before loss | Target | After loss |
|---|---|---:|---:|---:|
| `w1` | Thicket Prowlers | 0/400 (0.0%) | 0% | 0/400 (0.0%) |
| `w2` | Gnarl Pack | 0/400 (0.0%) | ~1.5% | 8/400 (2.0%) |
| `w3` | Grove Wardens | 14/400 (3.5%) | ~3.5% | 13/392 (3.3%) |
| `c1` | Scuttling Brood | 1/286 (0.3%) | ~5% | 10/282 (3.5%) |
| `c2` | Spore Hosts | 0/285 (0.0%) | ~6.5% | 14/272 (5.1%) |
| `c3` | Gilded Fang Bandits | 0/285 (0.0%) | ~8% | 20/258 (7.8%) |
| `e1` | Ash Scouts | 4/216 (1.9%) | ~9% | 14/188 (7.4%) |
| `e2` | Ember Warband | 9/212 (4.2%) | ~10.5% | 19/174 (10.9%) |
| `e3` | Flame Dancers | 24/203 (11.8%) | ~12% | 18/155 (11.6%) |
| `s1` | Vault Wardens | 15/120 (12.5%) | ~13.5% | 11/91 (12.1%) |
| `s2` | Shade Twins | 8/105 (7.6%) | ~15% | 12/80 (15.0%) |

Baseline "Before" numbers are from the earlier 400-campaign audit (Red Dragon C
state) before this pass. Regular losses rise from 0.0% at `w1` to 15.0% at `s2`
in small steps; `c3` (7.8%) and `e1` (7.4%) are level within sampling noise,
and late skirmishes cluster at 10.9-15.0% below the elite tier. The same audit
gives overall 17/400 campaign clears (4.25%), 3801/4184 battle wins (90.85%),
383 losses, 13.22 average rounds; Elite 152/822 (18.5%) and Boss 92/670
(13.7%). The setup has fewer late-node arrivals (91-155 battles), so each late
node carries about plus or minus 2-3% sampling noise; five full 400-campaign
passes were used during tuning.

**Tuning trail (400-campaign aggregate unless noted):**
- `c1` with lv3-only size8/5 items: 3.5%; adding Acolyte `150074` pushed it to
  7.1% in a 400 pass, so the final list keeps the 14-card version.
- `c2` 18-card allowlist at 242 average score: 4.2-5.1%; adding Dungeonmaster
  800 and the extra 640s held 5.1%.
- `c3` 9 level-3 monsters with no items: 0/285; 10 level-4 monsters + five 210
  items: 5.0%; with the 420 Monk Armor: 7.8%.
- `e1` 15-card allowlist: ~5.7% across seed screens; 17-card version with
  Demon Dwarf/Giantrat: 7.4%; adding Summitwitch `130084` overshot to 14.4% in
  a 400 pass, so it was removed.
- `e2` 16-card strong allowlist: 12.1-13.0%; swapping Snoozemon for Fr. Silence
  and Demon Dwarf for Arcane Garbage settled at 10.9%.
- `e3` adding the fifth Spiked Leggings kept it at 11.6-12.1%.
- `s1` size 7 to 8 moved it from ~10.7% to 12.1%; itemCount 4 overshot to 17.2%
  in a 400 pass, so size 8 with 3 items stayed.
- `s2` curated strong list (18-22 cards) gave 12.9-14.3%; pruning to 15 top
  cards gave 15.0%.
- Overall clears moved from 30/400 (baseline C audit) to 17/400 as regular
  fights became real losses; the elite/boss wall stays the main gate (`s4`
  29/46 = 63.0%).

**Checks:** focused `test_campaign_encounters.gd` + `test_campaign_session.gd`
72/72 tests, 27,836 asserts passed. Full gate `run_checks.py --tests`: 448/448
tests, 38,553 asserts, changed-line coverage 612/654 (93.6%), static checks
passed.

### Regular skirmish 5% floor and 6-15% ladder (2026-12-24)

**Request:** use the Balance Lab Python script for parallel tuning instead of
serial campaign runs; buff `w1`+ to at least a 5% loss rate and then follow the
6, 7, 8, 9, 10, 11, 12 and 15% ladder, with up to 2 percentage points of
tolerance.

**Target:** all three Act I skirmishes (`w1`, `w2`, `w3`) at 5%+ loss; then
`c1` 6%, `c2` 7%, `c3` 8%, `e1` 9%, `e2` 10%, `e3` 11%, `s1` 12% and `s2` 15%,
each within plus or minus 2 percentage points. Data changed for skirmish nodes
only; elite and boss decks and powers stayed as they were.

**Changes (`godot/data/campaign.json`):**
- `w1`: pool becomes an 8-card Nature L1-L2 allowlist (`140092, 140152,
  140142, 140112, 140082, 140072, 140122, 140091`), maxCost 4, 8 monsters and
  5 items at item level 2/cost 4; keeps `openingDeployLimit` 1.
- `w2`: 7 monsters (from 6) and 5 items (from 4); `w3`: 8 monsters (from 7)
  and 6 items (from 5).
- `c1`: 18-card chaos L4 allowlist adds Musculard `150094`, Dungeonmaster
  `150114`, Acolyte `150074` and Demon Dwarf `150084` to the prior 14-card
  list; 8 monsters, 5 level-3/cost-4 items.
- `c2`: 9 monsters (from 8) from the unchanged 20-card allowlist; 5 items.
- `e1`: 18-card War/mixed allowlist adds Cat Knight `110144`; 8 monsters, 5
  items.
- `e3`: removes Unused Gloves `210072` from the fixed deck, so the 16-monster
  deck fields 4 War items instead of 5.
- `s1`: 7 monsters (from 8) and 2 items (from 3) from the balance L4 pool
  (maxScore 400).
- `c3`, `e2` and `s2` are unchanged.

**Result (400-campaign Standard audit, seeds 20261219-20261222; Balance Lab
4-seed parallel run, same setup as the prior audit: 4 seeds x 20 runs x 5
primary factions, opening starter, `--camp cycle --draft pick`, bot stops at
first loss):**

| Node | Enemy | Target | Previous ramp | After | Gap to target |
|---|---|---:|---:|---:|---:|
| `w1` | Thicket Prowlers | >=5% | 0/400 (0.0%) | 27/400 (6.8%) | +1.8 |
| `w2` | Gnarl Pack | >=5% | 8/400 (2.0%) | 24/373 (6.4%) | +1.4 |
| `w3` | Grove Wardens | >=5% | 13/392 (3.3%) | 21/349 (6.0%) | +1.0 |
| `c1` | Scuttling Brood | 6% | 10/282 (3.5%) | 15/254 (5.9%) | -0.1 |
| `c2` | Spore Hosts | 7% | 14/272 (5.1%) | 17/239 (7.1%) | +0.1 |
| `c3` | Gilded Fang Bandits | 8% | 20/258 (7.8%) | 14/222 (6.3%) | -1.7 |
| `e1` | Ash Scouts | 9% | 14/188 (7.4%) | 14/166 (8.4%) | -0.6 |
| `e2` | Ember Warband | 10% | 19/174 (10.9%) | 18/152 (11.8%) | +1.8 |
| `e3` | Flame Dancers | 11% | 18/155 (11.6%) | 17/134 (12.7%) | +1.7 |
| `s1` | Vault Wardens | 12% | 11/91 (12.1%) | 11/84 (13.1%) | +1.1 |
| `s2` | Shade Twins | 15% | 12/80 (15.0%) | 12/73 (16.4%) | +1.4 |

Every target is within the 2-point tolerance. Overall the audit clears 17/400
campaigns (4.25%) with 3373/3756 battle wins (89.80%), 383 losses and 14.09
average rounds; Elite is 118/714 (16.5%) and Boss 75/596 (12.6%). Late
skirmishes still end near the elite tier; `s2` is slightly above its 15%
target but inside tolerance.

**Tuning trail (Balance Lab 4-seed parallel screens, 400 campaigns per job):**
- `w1` keeping `openingDeployLimit` 1 and widening to an 8-card Nature L1-L2
  allowlist with 8 monsters and 5 level-2 items gave 6.8%; `w2` size 7 / 5
  items gave 6.4%; `w3` size 8 / 6 items gave 6.0%.
- `c1` with the four extra L4 chaos cards gave 5.9%; `c2` size 9 gave 7.1%;
  `e1` with Cat Knight gave 8.4%.
- `e3` unchanged gave 14.2% (outside the 11% target plus 2). Removing Metal
  Cap `210022` gave 11.9% but pushed `s1`/`s2` to 15.7%/18.6%; removing
  Unused Gloves `210072` gave 12.7% and was kept; removing Fur `210052`
  collapsed `e3` to 4.5%.
- With the `e3` fix, `s1` at the old size 8 / 3 items was 15.5%; size 7 gave
  14.3% and size 7 / 2 items gave 13.1%. `s2` stayed unchanged (old 15-card
  allowlist, size 8 / 5 items) at 16.4%; size 7 collapsed it to 0% and adding
  a weak card dropped it to about 5%, so no `s2` change was kept.

**Checks:** focused `test_campaign_encounters.gd` + `test_campaign_session.gd`
72/72 tests, 28,728 asserts passed. Full gate `run_checks.py --tests`: 448/448
tests, 39,445 asserts, changed-line coverage 611/653 (93.6%), static checks
passed.

### Chromatic Hydra post-game boss (2026-12-24)

**Request:** add the Chromatic Hydra post-game boss with **Melee 5, Rally 2**
and **Immunity**, starting on the board and summoning minions. Note that the
earlier **Melee 3 / Rally 1** version made it too squishy: test runs killed the
Hydra in 2 runs.

**Design:**
- Unlock: after the first Fangmaster Vex (`s4`) clear, the RUN COMPLETE screen
offers **Challenge Chromatic Hydra** (primary action). Each completed run grants
one attempt (`run.hydra_attempted`). The Hydra is optional and never changes the
normal node path.
- Body: `990001` Chromatic Hydra, 100 HP (5 colored heads x 20 HP), cost 0,
white/neutral `#f2eee2` tint, enemy pool, `bossOnly`. In the engine its self
Rally 2 makes Melee 5 attack at 7. Damage persists on the profile across runs;
the next challenge starts at the persisted HP.
- Heads: `tok_hydra_war` (2 HP, Melee 2, Reach), `tok_hydra_nature` (2 HP, Melee 1,
Reach, Thorns 1), `tok_hydra_fortune` (2 HP, Ranged 2), `tok_hydra_balance`
(2 HP, Magic 1, Shield 1), `tok_hydra_chaos` (2 HP, Melee 1, Reach, Disease).
One head is summoned every enemy turn starting round 2 in the cycle War, Nature,
Fortune, Balance, Chaos until 2 heads are alive; board slots hold the boss at
front (slot 0) and heads in slots 1-2. A full brood gives every living head
+1 attack/+1 HP every 2 turns (even setup turns). Re-summoned heads arrive
with the same ramp: `clamp((setup_turn - 1) / 2, 0, 3)` attack and HP.
- Phases: <=75 HP grants Trample 2; <=50 HP fires one Flame Wave 1 (armor first);
<=25 HP adds +2 Melee. Each phase fires once; skipping thresholds fires every
skipped phase once.
- Win/loss: killing the boss wins immediately (`hydra_slain`) even while heads
live. Timeout (round 50) is always a loss, even with more player monsters.
- Persistence: finish on any result (win, loss, timeout, surrender) commits the
damage taken and marks the run attempt used. A kill sets `hydra_hp` 0, increments
`hydra_clears`, and leaves the Hydra slain (no further challenge buttons). A
failed profile write leaves HP and `hydra_attempted` unchanged. Profile version
is now 4; versions 1-3 migrate (`hydra_hp` 100, `hydra_clears` 0), and version 3
run history still loads. The run log gets a `hydra` event.

**Balance note (why Melee 5 / Rally 2):** Melee 3 / Rally 1 made the Hydra too
squishy; test runs killed it in 2 runs. Using 13 post-Vex winning decks (156
battles per variant):

| Hydra line | Avg damage / fight | Median | Range | One-run kills | Fights to kill 100 HP |
|---|---:|---:|---:|---:|---|
| Melee 5 / Rally 2 | 38.8 | 34 | 15-95 | 0% | avg 3.16 (median 3, range 2-5) |
| Melee 3 / Rally 1 (too squishy) | 91.2 | 95 | - | 41% | avg 1.60 (max 2) |

Melee 3 / Rally 1 died in 2 runs; Melee 5 / Rally 2 keeps the fight alive for
about three post-game runs while still rewarding focused decks.

**Changes:** `godot/data/cards.json` (boss + 5 heads), `godot/data/campaign.json`
(token mirrors), Hydra art/layout keys (`tools/art/artgen/`, 197 art keys),
`battle_engine.gd`, `battle_combat_resolver.gd`, `battle_encounter_system.gd`,
`campaign_session.gd`, `campaign_encounter_builder.gd`, `campaign_run_log.gd`,
`campaign_home_screen.gd`, `campaign_menu.gd`, `campaign_profile_screen.gd`,
`battle_result_overlay.gd`, `main.gd`, `ui_factory.gd` (white), plus tests and
docs.

**Checks:** full gate `python3 godot/tools/checks/run_checks.py --tests`:
467/467 tests, 40,008 asserts, changed-line coverage 1148/1227 (93.6%),
static checks passed.


### Branching routes, Forge camp, reserve rules and permanent goals (2026-12-24)

Request: fix three manual-play UI defects, add branching routes, add a useful
camp reward, keep stored cards out of deck limits with reserve swaps, add
permanent goals and fix balance on fixed seeds.

- **Routes:** seven skirmish steps (`w2`, `w3`, `c2`, `c3`, `e2`, `e3`, `s2`)
  each fork to one tuned alternate (`w2b` ... `s2b`). All 19 main steps and
  `all_nodes()` = 26 are exercised by encounter/scout/save tests; the route map
  marks the chosen seal and fork pills switch the active encounter.
- **Forge camp:** one owned creature, equip or armor card (deck or reserve)
  gains +2 HP and costs 1 less on every copy for the rest of the run. It was
  first tested at +1 HP; +2 HP and cost -1 with a highest-cost bot pick made it
  a real option (seed 20261224, `--route seeded --camp forge --runs 10`: 2/50
  clears, 4.0%, 418/466 wins 89.7%, 48 losses, 6,724 rounds). `cycle` uses
  Forge, Crystal, then Recruit across the three camps; Rest stays selectable via
  `--camp rest` and the camp screen. The Crystal camp boon rises from +1 to +2
  (`CAMP_CRYSTAL_GAIN = 2`) so it stays a strong pick beside Forge. An empty
  forge pool (no eligible owned card) falls back to the Crystal reward in the
  session itself; the route map also keeps earlier chosen branch seals.
- **Reserve rules:** recruits never disable draft offers; a pick that overflows
  the deck cap (15 + 15 starter, 12 + 12 pack) moves to `run.reserve`, which
  never counts toward deck limits. Remove lists deck plus reserve in both modes,
  and the deck editor swaps reserve cards in and out.
- **Permanent goals:** profile version 5 adds `faction_clears` and derives six
  goals and titles (First Light/Road Walker, Road Regular, Tier Climber, Five
  Banners/Five-Banner Champion, Collector, Hydra Slayer; all six gives Legend of
  the Shadow Road). Migration covers versions 1-4.
- **UI defects:** embedded subwindows keep popup focus from leaking to the game
  window; closing a popup hides and frees it before focus moves; `_apply_move`
  clears the hand slot immediately before the deploy animation; Retry releases
  focus and resets pending keys before focusing Enter encounter. Regression tests
  cover the first click after a popup closes, the hand slot during the deploy
  animation, and Enter right after a mouse Retry.

**Fixed-seed balance gate:** `--mode full --opening starter --faction all --runs 10
--seed 20261219 --route seeded --camp cycle --min-clear 5` clears 4/50 campaigns
(8.0%), 499/545 battles won (91.6%), 46 losses, 7,445 rounds; CI fails below 5%.
Before this camp pass the same seed with the old +1 Crystal camp cleared 0/100 in
a 100-run main-route sample (771/871 wins, 88.5%), matching the pre-pass 400-campaign
audit (17/400, 4.25%). The +2 Crystal camp, Forge camp and Forge/Crystal/Recruit
cycle fix that baseline without changing cards or encounters. The seed-20261219
route-first sample is 2/25 (8.0%) with the new camp balance. CI also smoke-tests
`--route alternate --camp forge` and full-gate Forge (`--camp forge`, seed
20261224 runs 10: 2/50 clears, 4.0%).

## 8. Guardrails

- Rules stay in `scripts/core/` with zero Node dependencies; the map, drafts
  and saves are data plus presentation only.
- One win-condition source of truth: `check_game_over()`. Any new victory
  type extends it and never bypasses it.
- Animations never decide rules; the presenter may drift, the final sync may
  not.
- No new card-specific code: every new behaviour is a power id the engine
  already understands, or a new engine power with a rules test first.
