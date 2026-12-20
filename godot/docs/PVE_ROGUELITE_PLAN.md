# PVE Plan — The Shadow Road (Godot)

Status: **M0–M4 implemented (M4 uses option A, the wipeout-only final boss);
inter-act camps, camp boons and the persistent run log are live.**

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
- **Faction starter decks** (`data/factions.json`): pick one of five factions,
  get its 10-creature/7-item deck and matching opening hand.
- **Recruit draft after each win** (`campaign_session.gd`, `campaign_menu.gd`):
  preview all five factions' three offers, recruit one card, or skip to remove
  a card from the deck. Offers are deterministic for the save. Every fifth
  draft (run nodes 3, 8, 13 and 18) one shared neutral `all` armor or equip
  card fills the third slot on every faction tab (two-copy limit), marked
  `NEUTRAL GEAR AVAILABLE`; the seed only picks which neutral card.
  Neutral consumes stay out of the draft.
- **Inter-act camps and boons** (`campaign_session.gd`, `campaign_menu.gd`):
  after the victory draft that opens Acts II, III and IV (node indices 5,
  10 and 15) the run enters a camp. Each camp offers one choice: Rest
  (remove up to two cards from the deck), Recruit (bonus recruit draft; backing
  out returns to the camp) or Crystal (+1 starting crystal for the rest of
  the run, applied only to the player's side). A camp does not consume a
  route node.
- **Run log** (`user://run_log.json`, schema version 1): every run writes
  battle (with rounds), recruit, remove and camp events; reward and camp
  events record the source battle node. The active log is
  capped at 64 entries and is deleted and rewritten when a new run starts,
  so old runs cannot pile up.
- **Run save** (`user://shadow_road.json`, schema version 1): route, deck,
  opening hand, draft phase, camp phase and retry state survive a reload.
- **Scripted encounter powers** in `battle_engine.gd`: `muster`, `plunder`,
  `bloodlust`, `overgrowth`, `hunger`, `flamewave`, `warding` and `toll`.
- **Content**: 440 player cards and 1,117 enemy cards in a single canonical
  `godot/data/cards.json`. Random enemy pools skip tokens and `flags: 0`
  rule-breakers; every remaining enemy equipment card is reachable in a pool
  or fixed deck. Enemy non-consume cards carry only active keywords.
  Disease is live: Diseased units get -1 Melee, Ranged and Magic strength for
  2 rounds; consume `Disease` and `Disease All` apply it too. See
  `CARD_DESIGN.md`.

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
  optional opening-deploy limit. Pools draw monsters and capped items that
  fit the pool faction; neutral `all` items and consume cards are always
  legal, but equip/armor must match a pool monster kind. Tokens and
  `flags: 0` cards never enter random pools; `w3` allows item level 3/cost 4
  and the pool now at `c5` (moved from `c3`) allows item level 3, so Nature
  and Fortune enemy gear is reachable. Acts II and III swap late-skirmish
  and boss battle designs: `c3` and `e3` use fixed decks (no scripted
  power), while `c5` and `e5` use the old late-skirmish pools with their
  `hunger` and `flamewave` powers. The route screen and recruit draft
  header scout the exact seeded enemy creatures and items before the
  player enters the encounter.
- **Elite** — fixed deck (monsters plus any authored items in `deckIds`,
  each equip/armor matching a deck monster faction) and one scripted power;
  no random items are added.
- **Boss** — scripted power and boss card; the final node has `final: true`.
  Acts I and IV bosses use fixed decks. After the 2026-12-20 swap, `c5`
  and `e5` use seeded pools (the former late-skirmish pools) and `c3`/`e3`
  use fixed decks with no scripted power, making the act boss the harder
  fight.
- **Camp** — between acts after the boss victory recruit: Rest (remove up to
  two cards), Recruit (bonus draft) or Crystal (+1 starting crystal for the
  rest of the run).
- **Recruit draft** — after every victory, with deterministic offers and the
  skip-to-thin alternative.
- **Retry** — a loss marks the run failed but does not advance the node;
  **Retry encounter** returns to the route map at the same node. Retry keeps
  the same battle seed, so the enemy roster and draw order repeat; a loss is
  learnable, not a shuffle reroll.

Not implemented yet:

- No run boons beyond the three camp choices above (`run.boons` currently
  stores only `start_crystals`).

## 4. Content pipeline

`godot/data/cards.json` is the single card source. `campaign.json` is the
single campaign source (`schemaVersion`, starter collection, tokens, regions
and nodes). There is no generated `run_acts` copy and no exporter: edit the
two JSON files directly, then run:

```sh
python3 godot/tools/checks/run_checks.py --tests
```

`campaign_session.gd` validates node decks, pools and faction starters when it
loads a run; `test_campaign_session.gd`, `test_campaign_encounters.gd`,
`test_campaign_factions.gd` and `tests/simulations/campaign_sim.gd` cover the flow.

## 5. Milestones

| Milestone | Status | Notes |
|---|---|---|
| **M0 — Engine parity** | Done | Full battle rules, deck-wipeout win condition, seeded determinism, scripted powers, GUT suite, CI. |
| **M1 — Battle feel** | Done | Presenter animations, sound hooks, shake, log, fast mode, settings dialog, hand fan layout. |
| **M2 — Run scaffold** | Done | `campaign.json`, route map, encounter launch, five-faction starter picker, recruit draft, deck thinning, save/reload, retry. |
| **M3 — Encounter variety** | Done | Seeded pools, fixed elite/boss decks, scripted powers (muster, plunder, bloodlust, overgrowth, hunger, flamewave, warding, toll), opening-deploy limits, inter-act camps (rest/recruit/crystal), camp boons and the persistent run log. |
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
instead of a 25% roll and added the route and draft enemy roster previews. See
`CARD_DESIGN.md` for the full randomness decisions.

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

### Camp rewards and Act II–III boss swap (2026-12-20, current build)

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
recruit, rest in order). The simulator uses only public session helpers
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

## 8. Guardrails

- Rules stay in `scripts/core/` with zero Node dependencies; the map, drafts
  and saves are data plus presentation only.
- One win-condition source of truth: `check_game_over()`. Any new victory
  type extends it and never bypasses it.
- Animations never decide rules; the presenter may drift, the final sync may
  not.
- No new card-specific code: every new behaviour is a power id the engine
  already understands, or a new engine power with a rules test first.
