# Changelog

Notable development snapshots. Release archives are built by the `v*` tag workflow.

## Unreleased

### Battle rules
- Rally and Demoralize now activate when their side's attack phase arrives and stay
  until that side's next attack phase. A unit played after the enemy last attacked
  attacks without enemy Demoralize until the enemy attacks again. Antimagic, Charge
  and Cautious keep their per-attack refresh. Disease does not remove an active
  Demoralize; a Diseased source cannot activate Demoralize until it is healed or
  Disease expires, and Heal and Heal All remove Disease first and then heal HP
  (Unhealable blocks both). Removing, unsummoning, disarming, decaying or killing
  a source still clears its active Demoralize contribution immediately. New units
  are not demoralized until the enemy attacks again. See `GAME_DESIGN.md` §7.
- Removed the inactive keywords `cleave` and `flying`, the inactive `painted`
  status, the unused powers `draft`, `chance`, `entangle` and `swap`, and the
  hidden consume `armor` alias from metadata, icons, AI, engine branches and
  tests. Every remaining power is used by at least one card. Removed powers,
  parked ideas and rejected designs (including why Crystal Drain and similar
  designs are too strong) are recorded in `godot/docs/DESIGN_ARCHIVE.md`.

### Campaign and content
- Shadow Road pass: seven skirmish steps (`w2`, `w3`, `c2`, `c3`, `e2`, `e3`,
  `s2`) fork to tuned alternate encounters (`all_nodes()` 26), with route fork
  pills and saved `run.route_path`. New **Forge** camp option: all copies of one
  owned creature, equip or armor gain +2 HP and cost 1 less for the run; the
  Crystal camp now grants +2 starting crystals, and the simulator `cycle` is
  Forge, Crystal, Recruit (Rest stays selectable). Recruits overflow to `run.reserve` at the deck
  cap, reserve cards never count toward deck limits, and the remove screen and
  deck editor handle reserve swaps. Profile version 5 adds `faction_clears`, six
  permanent goals and titles (all six gives Legend of the Shadow Road) shown on
  the Profile screen. Fixed three UI defects (popup close swallowing the next
  click, a ghost hand card during the deploy animation, Enter swallowed right
  after a mouse Retry) with regression tests. Simulator gains `--route
  first|seeded|alternate`, `--camp forge` and `--min-clear N`; fixed-seed gate
  `--seed 20261219 --route seeded --camp cycle --runs 10 --min-clear 5` clears
  4/50 (8.0%), up from the pre-pass 0/100 seed-20261219 sample. View-deck
  forged details and earlier route-fork map history are fixed too. See
  `godot/docs/TO_UPDATE_LIST.md` section 24.
- Added the **Chromatic Hydra** post-game boss with **Melee 5, Rally 2** and
  **Immunity**. After the first Fangmaster Vex (`s4`) clear, the RUN COMPLETE
  screen offers **Challenge Chromatic Hydra** once per completed run. The Hydra
  (`990001`, 100 HP = 5 heads x 20 HP, white `#f2eee2`, cost 0) starts on the
  enemy front slot; its HP persists on the profile across runs. Each enemy turn
  from round 2 it summons one colored head (War, Nature, Fortune, Balance,
  Chaos) up to two living heads; a full brood gains +1 attack/+1 HP every two
  turns and newer heads arrive with the ramp. At <=75/50/25 HP it gains Trample
  2, fires one Flame Wave 1, and gains +2 Melee. Killing the boss wins at once
  (`hydra_slain`) even with heads alive; round-50 timeout is always a loss.
  Damage commits on any result and marks `hydra_attempted`; a kill sets
  `hydra_hp` 0, increments `hydra_clears`, and keeps it slain. Result primary is
  **Return to Shadow Road** (no in-place retry). Profile version 4 migrates
  versions 1-3; run log adds a `hydra` event; art keys 191 -> 197. **Balance
  note:** Melee 3 / Rally 1 made the Hydra too squishy and test runs killed it
  in 2 runs; in the 13-deck post-Vex simulation (156 battles each) 5/2 averages
  38.8 damage per fight and 3.16 fights to kill (0% one-run kills) vs 91.2 and
  1.60 fights (41% one-run kills) for 3/1. See `godot/docs/TO_UPDATE_LIST.md`
  section 23.
- Retuned all eleven regular skirmishes for a 5%+ floor and the
  6/7/8/9/10/11/12/15% ladder (up to 2 points tolerance): `w1` draws 8 monsters
  and 5 items from an 8-card Nature L1-L2 allowlist, `w2` 7/5, `w3` 8/6, `c1`
  adds four L4 chaos cards to an 18-card allowlist, `c2` draws 9 monsters, `e1`
  adds Cat Knight `110144`, `e3` drops Unused Gloves `210072` (16M+4I), and
  `s1` draws 7 monsters and 2 items; `c3`, `e2` and `s2` stay unchanged. In
  the 400-campaign Standard audit (seeds 20261219-20261222) regular losses are
  `w1` 6.8%, `w2` 6.4%, `w3` 6.0%, `c1` 5.9%, `c2` 7.1%, `c3` 6.3%, `e1`
  8.4%, `e2` 11.8%, `e3` 12.7%, `s1` 13.1%, `s2` 16.4%; every target from
  `c1` to `s2` is within 2 percentage points. Overall 17/400 clears, 3373/3756
  battle wins (89.80%), 383 losses, 14.09 average rounds; Elite 16.5%, Boss
  12.6%. See `godot/docs/TO_UPDATE_LIST.md` section 22.
- Retuned all eleven regular skirmishes for a smooth loss ramp from 0.0% at
  `w1` to 15.0% at `s2` (previous spread had 0.0-0.3% in Act II, 1.9-11.8% in
  Act III and a `s1` to `s2` dip from 12.5% to 7.6%): `w2` uses cost-4 monsters, `c1`/`c2` draw
  curated chaos rosters, `c3` is a fixed 10M+5I all-level-4 Gilded Fang deck,
  `e1`/`e2` use stronger mixed War allowlists, `e3` adds a fifth War armor,
  `s1` draws 8 monsters and `s2` uses a curated balance/chaos L4 roster. In
  the 400-campaign Standard audit (seeds 20261219-20261222) regular losses are
  `w1` 0.0%, `w2` 2.0%, `w3` 3.3%, `c1` 3.5%, `c2` 5.1%, `c3` 7.8%, `e1`
  7.4%, `e2` 10.9%, `e3` 11.6%, `s1` 12.1%, `s2` 15.0% (`c3`/`e1` level
  within noise); overall 17/400 clears, 3801/4184 battle wins (90.85%), 383
  losses, 13.22 average rounds, Elite 18.5%, Boss 13.7%. See
  `godot/docs/TO_UPDATE_LIST.md` section 21.
- Moved Boarlord Gruff into a seeded `w5` boss pool and restored `w4` as an
  elite: `w4` is Boarlord's Vanguard (fixed all-level-4 8M deck, `muster`,
  no items), and `w5` seeds two bosses. Hollow King adds Fortune armor Monk
  Armor `22011` to his fixed 8M Fortune deck (no power); Boarlord Gruff fields
  an upgraded all-level-4 fixed 8M deck plus Nature armor Plain Clothes
  `240011` and `muster`. In the 400-campaign Standard audit `w4` is 73/386
  (18.9% loss = 81.1% pass, target below 85%) and `w5` averages 27/313
  (8.6% loss = 91.4% pass, target below 95% win; Hollow King 8/151 = 94.7%
  pass, Boarlord Gruff 19/162 = 88.3% pass). Overall 33/400 clears (8.25%),
  4284/4651 battle wins (92.11%), 367 losses, 12.21 average rounds. See
  `godot/docs/TO_UPDATE_LIST.md` section 20.
- Added `campaign_sim.gd --draft random` to test random same-faction draft
  picks (primary + partner tabs for duo; `--probe mono-draft` for primary
  only). In the 400-campaign Standard audit random same-starter-faction
  picks clear 9/400 (2.25%) vs 42/400 (10.50%) for best-score picks,
  with 3503/3894 (89.96%) battle wins vs 5014/5372 (93.34%); primary-only random
  picks clear 12/400 (3.00%). Random same-faction picks are not a
  viable clear strategy, so no card, enemy, or draft data changed. See
  `godot/docs/TO_UPDATE_LIST.md` section 19.
- Rebalanced the Act I–II boss lineup: Boarlord Gruff moves back to regular
  play on `w4` as a fixed 8M+0I skirmish with no scripted power (Muster removed),
  Hollow King moves from `c5` to the Act I boss `w5` with an all-level-4 fixed
  Fortune deck (Griffin `120134`, Ninjafox `120074`; 61 HP, 8M+0I, no power),
  and Verdant Tyrant moves from `w5` to the Act II boss `c5` with `overgrowth`
  and a fixed 8M+3I deck of level-4 monsters (seven Nature plus Naughty Imp
  `150184`) plus Protector `240272`, Excalibur `340292` and Heralds Bow
  `340232`. Act I then had no elite; node names/icons and hp/exp stay in place.
  In the 400-campaign Standard audit `w5` Hollow King is 14/379 (3.7% loss =
  96.3% pass), `c5` Verdant Tyrant is 34/303 (11.2% loss = 88.8% pass), and
  `w4` Boarlord Gruff is 7/386 (1.8% loss = 98.2% pass); overall 42/400 clears
  (10.50%), 5014/5372 battle wins (93.34%), 358 losses, 12.04 average rounds.
  See `godot/docs/TO_UPDATE_LIST.md` section 18.
- Buffed the alternate `c4` elite Lazydragon to match Ember Colossus's
  7-creature + 4-item deck shape: `supportValueBudget` 700 → 800, `maxMonsters`
  8 → 7, and four level-1 items (Light Tiara `22018`, Captains Shield `22021`,
  neutral Wooden Bracers `26029`, Crossbow `32024`). In the 400-campaign Standard
  audit Lazydragon losses rise from 4/164 (2.4%) to 19/164 (11.6%) against Ember
  Colossus's 30/172 (17.4%); overall clears are 30/400 (7.50%), battle wins
  4983/5353 (93.09%), losses 370, average rounds 12.43, and `s4` Vex is 51/81
  (63.0%). See `godot/docs/TO_UPDATE_LIST.md` section 16.
- Rotated the late bosses after the Decay 1 audit still showed Fangmaster Vex
  as the main loss source (110/172, 64.0%). `c4` now fields Ember Colossus in
  place of Vex: it uses the seeded 12-candidate War/mixed pool (7 guards, 4 weak
  items) and `flamewave` "Molten Core" as `ELITE — Furnace of War`, while
  Lazydragon remains the alternate. Shadow Sovereign (the former final boss)
  moves up to `e5` with its fixed 9M+3I deck, no scripted power and `BOSS — The
  Road Ends`. Fangmaster Vex becomes the `s4` final boss with its fixed 11M+5I
  deck (Aeon L4 plus five reserved Fortune items), `plunder` "Plunder" and
  `FINAL BOSS — The Road Ends`. In the 400-campaign Standard audit clears are
  32/400 (8.00%), battle wins are 5079/5447 (93.24%), losses are 368 and
  average rounds are 12.44; `c4` Ember Colossus is 30/172 (17.4%) vs Vex's
  110/172 (64.0%), `e5` Shadow Sovereign is 36/194 (18.6%), and `s4` Vex is
  50/82 (61.0%) as the new final-boss wall. See `godot/docs/TO_UPDATE_LIST.md`
  section 15.
- Timeout results now use explicit timeout wording. At round 50 the player wins if
  their remaining monster total is greater than or equal to the enemy's (outnumber or
  tie, meaning they survived); if the enemy has more monsters, the battle is lost and
  the result overlay offers **Retry encounter**, which restarts the same encounter in
  place. `BattleEngine.end_reason` and `cmd_battle_over.data.reason` report `"timeout"`
  (also `"wipeout"` and `"surrender"`); the playback banner and result overlay heading
  show **TIME LIMIT REACHED**, and the log, status and overlay line say "Time limit
  reached" instead of wipeout text. Training timeout losses also label their rematch
  button **Retry encounter**. See `godot/docs/TO_UPDATE_LIST.md` section 13.
- Shield `220172` and Rock Armor `220252` lose their `hp` durability and gain
  `Decay 1` (`Shield 2 · Mshield 1 · Decay 1`). Decay is a new value keyword: an
  equipped item counts down at the start of its controller's preparation and is
  destroyed when it reaches 0, so Decay 1 acts as a one-turn boost: it protects
  through the opponent's next turn and breaks at the start of its controller's
  next preparation. Both cards keep Shield 2 and Mshield 1 while equipped, card
  views hide durability when `hp` is absent, and AI/True Power item scoring does
  not count Decay as a benefit. Destroy and Disarm now remove any attached item,
  including zero-durability armor, so these cards stay strippable. In the
  400-campaign Standard audit clears are 59/400 (14.75%), battle wins are
  4596/4937 (93.09%), and Vex losses are 110/172 (64.0%) vs 109/172 (63.4%) at
  Decay 3; the Fortune True Power benchmark replaces Rock Armor with Metal Cap
  `220022`. See `godot/docs/TO_UPDATE_LIST.md` section 14.
- Unified the pre-boss tier under one name, Elite. The Boss Dossier now groups
  its roster under `ELITE` and `BOSS`, labels every `w4`/`c4`/`e4`/`s3` option
  `ELITE` (no more `SUB-BOSS` tags), and shows an `Elite deck · fixed core ...`
  summary for authored elite decks. `campaign.json` renames
  `bossDeck.lieutenants` to `eliteCore` and changes all eight `SUB-BOSS — ...`
  titles to `ELITE — ...`. `GAME_DESIGN.md` §9.1 adds a 16-row Elite-vs-Boss
  comparison table. A fresh 400-campaign Standard audit gives 59/400 clears
  (14.75%), 4581/4922 battle wins (93.07%) and 11.95 average rounds; Elite
  losses are 206/1008 (20.4%) vs Boss 42/802 (5.2%), with `c4` Fangmaster Vex
  at 116/172 (67.4%) as the main outlier. Gameplay is unchanged. See
  `godot/docs/PVE_ROGUELITE_PLAN.md` and `godot/docs/TO_UPDATE_LIST.md`
  section 11.
- Removed the final boss Umbral Toll power (`s4` `power` block). Shadow
  Sovereign keeps its fixed nine-monster, three-item deck and now has no
  scripted power. Removed `toll` from the encounter system, builder,
  route-screen and dossier hints, and tests; the Wraithguard token card stays
  in data. In the 400-campaign Standard audit clears rose from 38/400 (9.50%)
  to 69/400 (17.25%), battle wins from 5039/5401 (93.30%) to 5070/5401
  (93.87%), and `s4` losses fell from 41/79 (51.9%) to 10/79 (12.7%); all
  non-`s4` nodes are unchanged. See `godot/docs/PVE_ROGUELITE_PLAN.md`.
- Removed all 220 level 5–8 enemy monsters from `godot/data/cards.json`.
  `cards.json` drops from 1,536 to 1,316 cards (454 player, 862 enemy; 289 enemy
  monsters: 285 at levels 2–4, three level-1 tokens and level-1 Triglodite Brute).
  The campaign tops out at enemy level 4 and difficulty tiers only add rule
  modifiers, so those cards were unreachable data; only `s4` used a level-5 card
  (`140155` Kingmushrhum), now the level-4 `140154`. Every remaining card is level
  1–4, and all removed cards shared SVG art with lower-level copies; `Gerbip king`
  (`149018`) was the only name removed entirely.
- Marked all 12 enemy copies (levels 2–4) of Red Dragon, Blue Dragon, Lazydragon
  and Archmage `bossOnly` (their level-1 player copies stay draftable) and added
  them as seeded random elite choices with authored boss decks: Lazydragon on
  `c4` (`plunder`, "Hoard Toll", budget 700, cap 8), Red Dragon on `e4`
  (`bloodlust`, "Inferno Roar", budget 300, cap 6), Blue Dragon on `s3` (`warding`,
  "Storm Ward", budget 1500, cap 8, all-caster Chaos support, Staff of Flight
  `350252`) and Archmage on `s3` (`warding`, "Arcane Ward", budget 600, cap 8).
  Level-1 Lazydragon `120091` was replaced by Flying Carpet `120103` in the
  `e1`/`e2`/`e5` enemy pool allowlists. In the same 400-campaign Standard audit
  clears are 38/400 (9.50%) vs 29/400 (7.25%), battle wins 5039/5401 (93.30%) vs
  4893/5264 (92.95%); variant losses are c4 Fangmaster Vex 7/166 (4.2%) /
  Lazydragon 6/157 (3.8%), e4 Flamehide Alpha 16/71 (22.5%) / Kamicron 29/86
  (33.7%) / Red Dragon 30/100 (30.0%), s3 Vault Sentinel 6/21 (28.6%) / Frosty
  1/14 (7.1%) / Murble 3/12 (25.0%) / Fishmon 7/23 (30.4%) / Blue Dragon 2/22
  (9.1%) / Archmage 6/12 (50.0%), and s4 Shadow Sovereign 41/79 (51.9%). See
  `godot/docs/PVE_ROGUELITE_PLAN.md`.
- Added the Region Boss Dossier (`godot/scripts/core/campaign_boss_dossier.gd`,
  `campaign_boss_dossier_screen.gd`, `CampaignSession.boss_dossier()`), opened from
  a new home **Boss Dossier** button beside Card Explorer and a **BOSS DOSSIER**
  button in the route header. Four region tabs group every elite and boss
  option (including each random variant) with power, counter tip, deck summary and
  clickable key `CardView`s; from the route it opens on the current act and
  resolved variant and returns with **Back to route**.
- Removed the 35 broken enemy gear cards from `godot/data/cards.json`: 27
  attack-4 weapons (6 Battle Axe, 5 Long Sword, 5 Obsidian Spear, 5 Twilight
  and 6 Molten Crossbow copies) and 8 Infectious Armor enemy copies. `cards.json` dropped from 1,571 to 1,536 cards at that point (454 player,
  1,082 enemy; now 1,316 after the level 5–8 removal above); shared card art stays because every removed `art_key` is still
  used by another copy.
- Added seeded elite choices and hand-built boss decks to `e4` and `s3`.
  Every enemy copy of Frosty, Murble, Fishmon and Kamicron is `bossOnly` and
  never enters a random pool. `e4` chooses Flamehide Alpha or Kamicron
  (`110124`: fixed elite core `110073` Admiral Eagle and `110193` Eagle
  Archer, support value budget 300, cap 6, item `210072`); `s3` chooses Vault
  Sentinel, Frosty (`130064`), Murble (`130114`) or Fishmon (`130194`). Each
  `bossDeck` fields its fixed boss, elite core and items first, then shuffles
  authored support monsters while their score fits the value budget and the
  monster count fits the cap. `CampaignSession.current_node()` resolves the
  choice from `battle_seed(run_seed, node_index)`, so route preview, scout,
  battle and retry agree. Every act already has an elite immediately
  before its boss (`w4→w5`, `c4→c5`, `e4→e5`, `s3→s4`); no new nodes were added.
  In the same 400-campaign Standard audit clears are 29/400 (7.25%) vs 25/400
  (6.25%), battle wins 4893/5264 (92.95%) vs 4885/5260 (92.87%), and e4/s3
  variant loss rates are Kamicron 44/115 (38.3%) vs Flamehide 31/123 (25.2%)
  and Frosty 9/20 (45.0%), Murble 7/17 (41.2%), Fishmon 8/22 (36.4%) vs Vault
  Sentinel 11/26 (42.3%). See `godot/docs/PVE_ROGUELITE_PLAN.md`.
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
  Demon Dwarf, Butterbat, Flying Carpet, Lava Ooze, Sharp Flake, Mad Dwarf or
  Rock Monster; Flying Carpet `120103` later replaced Lazydragon when Lazydragon
  became an elite-only encounter); `e3`/`e4` and the fixed `w4`/`w5`/`c3` decks swap some melee copies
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
  Dwarf, Rock Monster, Flying Carpet and Butterbat. The boss draws 7 guards, so back-row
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
