# To Update List

Curated follow-ups from the top-10 outlier pass, the Eagle rally pass, the Aeon
cost / Admiral Eagle Charge follow-up, the Aeon nerf/level progression pass,
the 6M+6I brute-force check, the elite reservation pass, the elite weakness
keyword pass, the Aeon L4 Mshield removal pass, the equal-cost equipment
swap pass, the Elite tier unification / Elite-vs-Boss comparison pass,
the Shield/Rock Armor Decay pass, the timeout result pass, the Decay 1
follow-up, the boss rotation pass, the Lazydragon c4 buff / Vex card probe pass,
the Rally/Demoralize action-time, Disease delay, and heal-cleanse pass,
the Boarlord regular / Hollow King–Verdant boss swap pass, the random
same-faction draft probe, the W4 Vanguard / W5 seeded boss pass, the
regular skirmish difficulty ramp, and the regular skirmish 5% floor and 6-15%
ladder pass.
All numbers are headless AI-vs-AI True Power with both sides played unless
noted. Sections 1-11 record no full campaign run (campaign smoke test only);
section 12 reports a 400-campaign audit; section 13 records the timeout result
pass; section 14 records the Decay 1 follow-up; section 15 records the boss
rotation pass; section 16 records the Lazydragon c4 buff and Vex card probe;
section 17 records the Rally/Demoralize action-time, Disease delay, and
heal-cleanse pass; section 18 records the Boarlord regular / Hollow King–Verdant
boss swap pass; section 19 records the random same-faction draft probe;
section 20 records the W4 Vanguard / W5 seeded boss pass; section 21 records the
regular skirmish difficulty ramp; section 22 records the regular skirmish 5%
floor and 6-15% ladder pass.

`110074` was renamed from Admiral Eagle to Hexed Admiral in the elite weakness
keyword pass; older sections use the new name for the same card. Current
numbers for the changed elite monster cards are in section 9, the elite
equipment pass is in section 10, the Elite tier / boss comparison is in
section 11, the Decay pass is in section 12, the timeout result pass is in
section 13, the Decay 1 follow-up is in section 14, the boss rotation pass is
in section 15, the Lazydragon c4 buff / Vex card probe is in section 16, and the
Rally/Demoralize action-time, Disease delay, and heal-cleanse pass is in section 17,
and the Boarlord regular / Hollow King–Verdant boss swap pass is in section 18,
the random same-faction draft probe is in section 19, and the W4 Vanguard / W5
seeded boss pass is in section 20.
Sections 1-10 use the
historical names "sub-boss" and "lieutenants" for the same Elite tier and elite
core.

## 1. Curated To Update List

The brute-force check tests the fixed 5M+5I start plus one legal enemy monster
and the attachable 6th item. The threshold is a gain of **more than +50.0
percentage points** of True Power from 5M+5I to 6M+6I. The screen is 20
seeds/side (200 games per deck). The two top cards plus the changed Hexed
Admiral L4 were rechecked at 300 seeds/side (3000 games per deck). The three
elite cards also have a 20-seed comparison against the other 33 monsters used
by elite nodes (section 6).

### Resolved by the elite reservation pass (earlier pass)

The three L4 cards are now `elite`-reserved enemies and appear in authored
elite encounters instead of random pools:

- `110074` Hexed Admiral L4 and `110194` Eagle Archer L4 replace the L3 copies
  as Kamicron and Red Dragon lieutenants in `e4` Alpha's Ridge.
- `150154` Aeon L4 joins the fixed `c4` Fangmaster Vault deck.
- Random campaign pools and boss support draws skip `elite` cards
  (`CampaignEncounterBuilder._is_pool_drawable`). Authored fixed decks and fixed
  sub-boss cores can use them.
- True Power keeps `elite` cards in its 261-entry ladder pool so the benchmark
  and brute-force screen stay unchanged; the flag is a campaign reservation.

Elite win-rate comparison (6M+6I True Power, 20 seeds/side, base **16.0%**):
the three reserved cards are the top 3 of the 36 non-boss monster cards used by
the four elite encounters (fixed decks plus fixed sub-boss lieutenants).

| Rank | Card | Level | 20-seed True Power | 20-seed jump | 300-seed True Power | 300-seed jump |
|---:|---|---:|---:|---:|---:|---:|
| 1 | **Eagle Archer `110194`** (elite) | 4 | 62.5% | +46.5 | 60.6% | +43.7 |
| 2 | **Aeon `150154`** (elite) | 4 | 61.0% | +45.0 | 59.9% | +43.0 |
| 3 | **Hexed Admiral `110074`** (elite) | 4 | 55.0% | +39.0 | 52.9% | +36.0 |

The best other elite cards on the 20-seed screen are Sharp Flake L4 `130014`
(53.0%, +37.0; 50.7%, +33.8 at 300 seeds), Dust Maiden L3 `120023` (51.0%) and
Bookworm L4 `130034` (49.0%). The full 36-card table is in section 6.

- The other 33 elite encounter cards average **35.9%** (median 35.0%, range
  22.5–53.0%). The 10 other level-4 cards average 42.9% (best: Sharp Flake L4
  53.0%). At 300 seeds the top other card, Sharp Flake L4, is 50.7% (1521/3000,
  23 timeouts); the elite three are 2.2 to 15.9 points above it. The remaining
  elite roster cards have 20-seed values only.
- The eight `bossOnly` sub-boss cards (Lazydragon, Kamicron, Red Dragon,
  Frosty, Murble, Fishmon, Blue Dragon, Archmage) are outside the legal enemy
  ladder pool and are not part of this comparison.
- The full 36-card table is in section 6. `110194` Eagle Archer L4 was the open
  card after the previous follow-up; it is now reserved as an elite card, not
  nerfed. No stats or descriptions changed on the three cards in this pass.

### Resolved by the Aeon cost / Eagle Charge follow-up (earlier pass; same benchmark)

The 300-seed 5M+5I base is now **16.9%** (507/3000, 4 timeouts) and the 20-seed
screen base is **16.0%** (32/200). The old benchmark base was 14.1% (300 seeds)
and 15.5% (20 seeds).

| Card | Level / quality | Stats now | Before follow-up (old benchmark, 300 seeds) | Now (300 seeds) | Jump now | Change |
|---|---|---|---:|---:|---:|---|
| Aeon `150154` | L4, rarity, Chaos, **cost 3**, HP 7 | Magic 2 · Mshield 1 · Demoralize 2 | 59.7% (+45.6) | 59.9% | +43.0 | Cost 2 → 3 |
| Hexed Admiral `110074` | L4, rarity, War, cost 4, HP 9 | Ranged 2 · Rally 2 · Charge 2 | 49.8% (+35.7) | 52.9% | +36.0 | Charge 3 → 2 |

- Aeon L4 cost 3 lowers its combat rating from 7.600 to 6.514. It leaves the
  Chaos benchmark; Bloglodyte L4 `150024` takes its place. The max enemy deck
  and the 5M+5I base are unchanged. The Chaos benchmark is weaker, so **every
  True Power number rose** against it. Compare only numbers from the same
  benchmark run; the old values are kept as history.
- Aeon L4 is still near the top (20-seed screen 61.0%, +45.0). Its jump fell
  from +45.6 to +43.0 at 300 seeds even though the base rose 2.8 points.
- Hexed Admiral L4 Charge 3 → 2 makes its first ranged hit 1 damage smaller.
  Charge adds to both Melee and Ranged strength, so the old Charge 3 did boost
  its Ranged attack. On the 20-seed screen it moved from 55.5% (+40.0, old
  benchmark) to 55.0% (+39.0, new benchmark). Its 300-seed jump is +36.0 (old
  +35.7); the new benchmark base is 2.8 points higher, which hides most of the
  cut.
- The new 20-seed screen has no card above +50.0. Eagle Archer L4 `110194` has
  the highest jump (62.5%, +46.5; 60.6%, +43.7 at 300 seeds). Aeon L4 is still
  #2 on the screen (61.0%, +45.0).

### Resolved by the top-10 outlier pass (earlier pass; old benchmark)

These numbers use the old Chaos benchmark (Aeon L4 inside it). The old 300-seed
base was 14.1% (422/3000, 4 timeouts). Max deck, 5M+5I base and all benchmark
decks did not change in that pass.

| Card | Level / quality | Stats now | Before (300 seeds) | Now (300 seeds) | Jump now | Change |
|---|---|---|---:|---:|---:|---|
| Aeon `150153` | L3, rarity, Chaos, cost 2, HP 6 | Magic 2 · Mshield 1 · Demoralize 1 | 56.0% (+41.9) | 45.1% | +31.0 | Demoralize 2 → 1 |
| Dust Maiden `120023` | L3, normal, Fortune, cost 2, HP 6 | Magic 2 · Reflect 1 | 50.8% (+36.7) | 43.2% | +29.1 | Reflect 2 → 1 |
| Dust Maiden `120024` | L4, normal, Fortune, cost 2, HP 7 | Magic 2 · Reflect 1 | 54.2% (+40.1) | 46.4% | +32.3 | Reflect 2 → 1 |
| Acolyte `150074` | L4, rarity, Chaos, cost 3, HP 8 | Magic 2 · Demoralize 2 · Disease 2 | 54.0% (+39.9) | 47.5% | +33.4 | Demoralize 3 → 2 |
| Demon Dwarf `150084` | L4, rarity, Chaos, cost 3, HP 8 | Magic 2 · Demoralize 2 · Disease 2 | 54.0% (+39.9) | 47.5% | +33.4 | Demoralize 3 → 2 |
| Arcane Garbage `150163` | L3, normal, Chaos, cost 2, HP 6 | Magic 2 · Demoralize 1 | 49.4% (+35.3) | 38.6% | +24.5 | Demoralize 2 → 1 |
| Arcane Garbage `150164` | L4, normal, Chaos, cost 2, HP 7 | Magic 2 · Demoralize 1 | 53.6% (+39.5) | 42.0% | +27.9 | Demoralize 2 → 1 |
| Polar Lizard `140074` | L4, rarity, Nature, cost 4, HP 9 | Magic 2 · Mshield 4 · Thorns 2 | 53.6% (+39.5) | 51.0% | +36.9 | Thorns 3 → 2 |

Arcane Garbage L3 was just outside the top 10. It moved with L4 so the L3 copy
does not outrank the L4 copy.

### Resolved by the Eagle rally pass (earlier pass; old benchmark)

| Card | Level / quality | Stats now | 6M+6I True Power (300 seeds, old benchmark) | Jump | Change |
|---|---|---|---:|---:|---|
| Eagle Archer `110194` | L4, rare, War, cost 4, HP 9 | Ranged 3 · Rally 2 · Breaker 2 | 53.4% | +39.3 | Rally 4 → 2 |
| Hexed Admiral `110074` | L4, rarity, War, cost 4, HP 9 | Ranged 2 · Rally 2 · Charge 2 | 49.8% | +35.7 | Rally 4 → 2 |
| Eagle Archer `110193` | L3, rare, War, cost 4, HP 8 | Ranged 3 · Rally 2 · Breaker 2 | 49.0% | +34.9 | Rally 3 → 2 |

Enemy copies `110192`, `110072` (L2) and `110073` (L3 Admiral) were capped the
same way. Player starters `110191` and `110071` already had Rally 2. Admiral
Eagle L4 later capped Charge at 2 in the follow-up.

### Watch list (not flagged)

Numbers are the current 20-seed screen after the follow-up (base 16.0%) unless
noted. They are under the +50 threshold; the highest is +42.0. None of these
cards was rechecked at 300 seeds; that run covered Eagle Archer L4, Aeon L4 and
Hexed Admiral L4. The screen has only 200 games per card, so expect noise of
about ±3–4 points. The values are higher than the old 300-seed watch numbers
mostly because the Chaos benchmark is now weaker, not because these cards
changed.

| Card | Level / quality | 20-seed True Power | Jump | Note |
|---|---|---:|---:|---|
| Ninjutsurtle `120084` | L4, rarity, Fortune | 58.0% | +42.0 | 14 timeouts in 200 games. |
| Acolyte `150074` | L4, rarity, Chaos | 58.0% | +42.0 | Unchanged stats. |
| Demon Dwarf `150084` | L4, rarity, Chaos | 58.0% | +42.0 | Unchanged stats. |
| Aeon `150153` | L3, rarity, Chaos | 57.0% | +41.0 | Demoralize 1 applied earlier. |
| Acolyte `150073` | L3, rarity, Chaos | 55.5% | +39.5 | Watch. |
| Demon Dwarf `150083` | L3, rarity, Chaos | 55.5% | +39.5 | Watch. |
| Eagle Archer `110193` | L3, rare, War | 55.0% | +39.0 | Rally 2 cap applied. |
| Rock Monster `130094` | L4, epic, Balance | 54.5% | +38.5 | 8 timeouts in 200 games. |
| Cryeel `140194` | L4, rare, Nature | 53.5% | +37.5 | Watch. |
| Sharp Flake `130014` | L4, normal, Balance | 53.0% | +37.0 | Watch. |
| Arcane Garbage `150164` | L4, normal, Chaos | 53.0% | +37.0 | Demoralize 1 applied earlier. |
| Qigong Leezard `120174` | L4, normal, Fortune | 50.5% | +34.5 | Watch. |
| Polar Lizard `140074` | L4, rarity, Nature | 49.0% | +33.0 | Thorns 3 → 2 applied; now lower. |
| Bookworm `130034` | L4, normal, Balance | 49.0% | +33.0 | Watch. |

## 2. Changes made

### Elite reservation pass (earlier pass)

- `godot/data/cards.json`: added `"elite": true` to `110074` Hexed Admiral L4,
  `110194` Eagle Archer L4 and `150154` Aeon L4. Their stats and descriptions
  did not change.
- `godot/data/campaign.json`: `e4` Kamicron and Red Dragon lieutenants changed
  from L3 to L4 eagles (`110074`, `110194`); `c4` Fangmaster Vault `deckIds`
  gained `150154` Aeon L4 (11 monsters).
- `godot/scripts/core/campaign_encounter_builder.gd`: `_is_pool_drawable` skips
  `elite` cards, so random pools and `bossDeck` support draws exclude them;
  fixed `deckIds` and fixed sub-boss cores can use them.
- `godot/tests/support/true_power.gd`: comment only. The True Power ladder pool
  deliberately keeps elite cards; `sixth_monster_probe.gd` doc comment notes it.
- Tests: new `test_elite_cards_are_reserved_monsters_and_equipment` (renamed
  when equipment marks were added) in
  `test_content.gd`; new `test_elite_cards_are_reserved_for_elite_encounters`
  in `test_campaign_encounters.gd` (also checks boss support draws skip elite
  cards); the pool test in `test_campaign_session.gd` now also rejects elite
  draws; new `test_elite_cards_stay_in_true_power_ladder_pool` in
  `test_true_power.gd`.
- Checks: `run_checks.py` passed (127 files). `test_content.gd` 22/22 (2016
  asserts); `test_campaign_encounters.gd` 22/22 (11342 asserts);
  `test_campaign_session.gd` 47/47 (12907 asserts); `test_true_power.gd` 7/7
  (190 asserts). Campaign smoke: 5/5 campaigns, 95/95 battles, 264 rounds.
- Docs updated: `README.md`, `GAME_DESIGN.md`, `CARD_DESIGN.md`,
  `PVE_ROGUELITE_PLAN.md` and this file.

### Aeon cost / Eagle Charge follow-up (earlier pass; same benchmark)

Two enemy cards changed, with matching descriptions:

| ID | Card | Change | Text now |
|---|---|---|---|
| `150154` | Aeon L4 | Cost 2 → 3 | Magic 2 · Mshield 1 · Demoralize 2 |
| `110074` | Hexed Admiral L4 | Charge 3 → 2 | Ranged 2 · Rally 2 · Charge 2 |

- Aeon L1–L3 stay cost 2; only L4 moves to cost 3. No HP or power values
  changed on Aeon in this follow-up.
- Charge applies to both Melee and Ranged strength in
  `BattleModel._physical_strength`, so Hexed Admiral's Charge is active on its
  first Ranged attack. Keyword text already says "Melee and Ranged".
- Reach lets a Melee attacker attack from the back row
  (`slot_attack_melee`: `pos == 0 or has_power("reach")`). It adds no Ranged
  strength. Plain Reach items (Heavy Gloves, Long Spear) do nothing for a
  ranged-only Eagle. Enemy Melee + Reach items (for example Twilight `320271`,
  Melee 3 · Reach · Charge 1, or Obsidian Spear `320311`, Melee 3 · Reach ·
  Charge 2) can switch an Eagle to Melee because Melee wins over Ranged when
  both powers exist. The measured War 6M+6I item set has no Reach item: the
  sixth item is Fighting Gloves `210162` (Melee 2 · Rally 1).
- Tests: the Aeon progression test (now
  `test_aeon_level_progression_scales_demoralize_without_l4_mshield`) now also
  checks cost (2/2/2/3). New `test_admiral_eagle_caps_charge_at_two` locks
  all four Admiral Eagle copies and descriptions. New
  `test_charge_buffs_ranged_first_attack_once` in `test_battle_engine.gd` locks
  the Ranged + Charge interaction.
- Checks: `run_checks.py` passed (127 files). `test_content.gd` passed 21/21
  with 1993 asserts; `test_battle_engine.gd` passed 142/142 with 786 asserts.
  Campaign smoke passed 5/5 campaigns (95/95 battles, 311 rounds).

### Top-10 outlier pass (earlier pass; old benchmark)

Eight enemy cards changed, with matching descriptions. No cost or HP changed:

| ID | Card | Change | Text now |
|---|---|---|---|
| `150153` | Aeon L3 | Demoralize 2 → 1 | Magic 2 · Mshield 1 · Demoralize 1 |
| `120023` | Dust Maiden L3 | Reflect 2 → 1 | Magic 2 · Reflect 1 |
| `120024` | Dust Maiden L4 | Reflect 2 → 1 | Magic 2 · Reflect 1 |
| `150074` | Acolyte L4 | Demoralize 3 → 2 | Magic 2 · Demoralize 2 · Disease 2 |
| `150084` | Demon Dwarf L4 | Demoralize 3 → 2 | Magic 2 · Demoralize 2 · Disease 2 |
| `150163` | Arcane Garbage L3 | Demoralize 2 → 1 | Magic 2 · Demoralize 1 |
| `150164` | Arcane Garbage L4 | Demoralize 2 → 1 | Magic 2 · Demoralize 1 |
| `140074` | Polar Lizard L4 | Thorns 3 → 2 | Magic 2 · Mshield 4 · Thorns 2 |

- The cuts are level caps that keep the level order and family identity:
  - Aeon L3 drops to Demoralize 1; L4 keeps Demoralize 2. Aeon now scales
    Demoralize 1/1/1/2 with +1 HP each level (and L4 costs 3 after the
    follow-up).
  - Dust Maiden L3/L4 both cap Reflect at 1, like L1/L2. Levels now add only HP.
  - Acolyte and Demon Dwarf L4 drop Demoralize 3 → 2. L4 still has 8 HP and
    Disease 2 over L3's 7 HP and Disease 1.
  - Arcane Garbage L3/L4 both cap Demoralize at 1. The pair moves together so
    L4 stays stronger than L3; levels now add only HP.
  - Polar Lizard L4 drops Thorns 3 → 2. It keeps +1 HP and +1 Mshield over L3.
- Result on the old benchmark: the eight changed cards sat at +24.5 to +36.9
  points, down from +35.3 to +41.9.
- All eight cards and descriptions are locked by
  `test_top_outlier_nerfs_cap_effects` (earlier pass); Aeon L3 is also covered
  by the Aeon test.

### Eagle rally pass (earlier pass)

All enemy copies of Eagle Archer, Admiral Eagle (L1-L3) and Hexed Admiral (L4) cap Rally at 2:

| ID | Card | Change | Text now |
|---|---|---|---|
| `110192` | Eagle Archer L2 | Rally 3 → 2 | Ranged 3 · Rally 2 |
| `110193` | Eagle Archer L3 | Rally 3 → 2 | Ranged 3 · Rally 2 · Breaker 2 |
| `110194` | Eagle Archer L4 | Rally 4 → 2 | Ranged 3 · Rally 2 · Breaker 2 |
| `110072` | Admiral Eagle L2 | Rally 3 → 2 | Ranged 2 · Rally 2 |
| `110073` | Admiral Eagle L3 | Rally 3 → 2 | Ranged 2 · Rally 2 · Charge 2 |
| `110074` | Hexed Admiral L4 | Rally 4 → 2 | Ranged 2 · Rally 2 · Charge 2 |

- Player starter copies `110191` and `110071` already had Rally 2. Admiral
  Eagle L4 later capped Charge at 2 in the follow-up.
- `TruePower.monster_combat_rating` prices Rally exponentially:
  `0.35 * (pow(2, Rally) - 1)` (Rally 1 = 0.35, 2 = 1.05, 3 = 2.45, 4 = 5.25).
  Item rating stays linear on purpose, so max-deck items do not change.
- Eagle Archer L4 falls from rating 7.475 to 7.300. It stays above Triclops
  `110034` (7.125), so it remains the 7th War benchmark monster. It is not in
  the max enemy deck. The War benchmark is weaker because its Eagle copy now
  has Rally 2, and its card order changed (Eagle moved from 3rd to 7th).
- The max enemy deck, 5M+5I base and max items are unchanged.

### Disease rule check (not adopted)

Tested at 60 seeds/side (600 games per deck) against the post-nerf Eagle cards:

- Current Disease is binary: the power value (1, 2 or 3) is ignored, Diseased
  gives -1 Melee, Ranged and Magic strength for a fixed 2 rounds, and it
  expires on its own. At the time of this check, Heal cards (`heal` and
  `heal_all`) only restored HP and did not clear Disease; the current rule
  (section 17) makes Heal remove Disease first. Eagle test decks carry no heal
  cards, so a heal-cleanse clause would not change these measurements; it was
  not added then.
- Current Disease only lands on melee and ranged hits. Adding "diseased units
  cannot give or receive Rally" changed almost nothing: base 13.3%; Eagle
  Archer L4 jump +41.5 → +41.0, Hexed Admiral L4 +38.0 → +38.0, Eagle Archer
  L3 +34.5 → +34.9.
- If Disease also lands on magic hits and diseased units cannot give or receive
  Rally, it helps: base 15.0%; Eagle Archer L4 +34.8, Hexed Admiral L4 +33.3,
  Eagle Archer L3 +30.2 (about 5–7 points lower). Source-only and target-only
  variants were similar (+35.7/+33.7 and +35.2/+33.7).
- That would be a broad combat change: magic Disease cards, keyword text/UI,
  healing and effect-cost checks would need review. It is not needed for the
  Eagle problem. Engine files `battle_status_system.gd` and
  `battle_combat_resolver.gd` were left unchanged.
- The exploratory variants used temporary local edits to those engine files
  (restored byte-exact afterwards); no engine patch is kept.

### Aeon level-4 nerf and progression (earlier passes)

- `150154` Aeon L4 (enemy copy, Chaos, rarity, cost 2 at the time, later cost 3
  in the follow-up, HP 7): Mshield **3 → 1**.
  Rating fell from 8.067 to 7.600, so Aeon left the max enemy deck. The later
  cost 3 move lowers it to 6.514 and takes it out of the Chaos benchmark.
  - Max enemy deck monsters: Sabershark `140134`, Ninjafox `120074`,
    Crocodime `120114`, Boocan `120154`, Dungeonmaster `150114`,
    Wolf Rider `110054`, Barrier Knight `110184`, Tux Shooter `120044`,
    Lapia `140054`, Eelectric `140104`.
  - Max enemy deck items: Fighting Gloves `210162`, `220162`, `240162`,
    `250162`; Fur Armor `210052`, `220052`, `240052`; Wooden Bracers `220292`,
    `240292`; Spiked Helmet `220152`.
  - The 6M+6I step adds Wolf Rider `110054` and Fighting Gloves `210162`.
    The Chaos benchmark used to include Aeon L4; it now includes Bloglodyte L4
    `150024` after the follow-up.
- All Aeon copies capped Mshield at 1 at that time (L4 later lost Mshield; see
  section 9). Progression then:

| ID | Level / pool | HP | Text |
|---|---|---:|---|
| `150151` | L1, player | 4 | Magic 2 · Mshield 1 · Demoralize 1 |
| `150152` | L2, enemy | 5 | Magic 2 · Mshield 1 · Demoralize 1 |
| `150153` | L3, enemy | 6 | Magic 2 · Mshield 1 · Demoralize 1 |
| `150154` | L4, enemy | 7 | Magic 2 · Mshield 1 · Demoralize 2 |

- L1–L3 cost 2; L4 costs 3 after the follow-up.
- `150152` changed from `Magic 2 · Mshield 2` to
  `Magic 2 · Mshield 1 · Demoralize 1`. `150153` changed from
  `Magic 2 · Mshield 2 · Demoralize 1` to `Magic 2 · Mshield 1 · Demoralize 2`,
  then to Demoralize 1 in the top-10 pass. Player Aeon `150151` did not change.
- Aeon values then: L4 59.9% (+43.0, 300 seeds) and 61.0% (+45.0, 20-seed
  screen); L3 57.0% (+41.0, 20-seed screen only). See section 9 for the current
  L4 value.

## 3. True Power after the passes

The follow-up changed the Chaos benchmark (Aeon L4 out, Bloglodyte L4 in), so
all values are higher than the earlier table. The max enemy deck is unchanged.
Current 20-seed values use `--seeds 20 --battle-seeds 50`; the 60-seed basis
uses `--seeds 60 --battle-seeds 60`. Timeouts count in the win rate. The last
two columns are from the current 60-seed basis run.

| Enemy value | Size | Before follow-up (60 seeds, old benchmark) | Now 20 seeds | Now 60-seed basis | Timeouts (60 seeds) | Avg rounds (60 seeds) |
|---:|---|---:|---:|---:|---:|---:|
| 0 | 4M+4I | 0.0% | 0.0% | 0.0% | 0 | 7.8 |
| 17 | 5M+5I | 15.7% | 19.0% | 18.8% | 0 | 9.5 |
| 33 | 6M+6I | 22.2% | 27.0% | 29.2% | 1 | 11.0 |
| 50 | 7M+7I | 46.0% | 52.5% | 54.8% | 24 | 14.3 |
| 67 | 8M+8I | 60.0% | 69.0% | 71.8% | 31 | 14.8 |
| 83 | 9M+9I | 62.7% | 75.5% | 73.3% | 42 | 16.3 |
| 100 | 10M+10I | 78.7% | 87.0% | 87.2% | 31 | 15.2 |

The 5M+5I → 6M+6I jump is +10.4 points on the new 60-seed basis (18.8% → 29.2%)
and +8.0 points on 20 seeds (19.0% → 27.0%). The old 60-seed jump was +6.5
points. The War benchmark did not change; the weaker Chaos benchmark lifts all
ladder and starter numbers.

Balance starter (10M+7I):

| Metric | Before follow-up | Now 20 seeds | Now 60-seed basis |
|---|---:|---:|---:|
| True Power vs benchmark | 62.0% (60 seeds) | 63.5% (127/200, 4 timeouts) | 63.0% (378/600, 15 timeouts) |
| Direct 50% win-rate enemy value | 54.9 / 100 | 54.9 / 100 | 53.6 / 100 |
| True-Power-matched enemy value | 79.0 / 100 | 61.3 / 100 | 58.2 / 100 |

Current 60-seed starter: 15 timeouts, 11.0 average rounds. Direct Balance wins
on 60 seeds: 97.5% vs 4M+4I, 86.7% vs 5M+5I, 63.3% vs 6M+6I, 59.2% vs 7M+7I,
15.8% vs 8M+8I, 14.2% vs 9M+9I and 13.3% vs 10M+10I. On 20 seeds the starter
True Power is 63.5% (4 timeouts, 10.8 average rounds) and direct wins are 98%,
88%, 63%, 64%, 15%, 13% and 13%.

## 4. Fixed deck basis

`balance_sim.gd` hand-picked `FIXED_DECKS` (10M+7I player-card examples),
measured against the current benchmark at 60 seeds/side (600 games each),
seed base 20261223 + 1100000, with a temporary probe over the `FIXED_DECKS`
constant. The probe was not kept; use `power_probe.gd` for the reproducible
single-deck reference.

| Fixed deck | True Power | Record | Timeouts | Avg rounds |
|---|---:|---:|---:|---:|
| War | 6.7% | 40/600 | 10 | 11.8 |
| Fortune | 7.8% | 47/600 | 1 | 10.2 |
| Balance | 51.3% | 308/600 | 0 | 9.3 |
| Nature | 18.7% | 112/600 | 32 | 14.9 |
| Chaos | 33.3% | 200/600 | 17 | 13.7 |
| All-five average | 23.6% | 707/3000 | 60 | 12.0 |
| Balance starter (same run) | 63.7% | 382/600 | 10 | 10.8 |

Old values before the follow-up were War 5.8%, Fortune 4.3%, Balance 50.7%,
Nature 16.8%, Chaos 30.3%, all-five average 21.6% and starter 62.0%. Only
fixed Balance lands near the starter band (51.3%); the five-deck average is
23.6%. Use **fixed Balance 51.3%** as the single Fixed Deck reference, or
**23.6%** as the five-deck fixed average. The ladder top is 87.2% at 10M+10I.

## 5. Brute-force 6M+6I check (snapshot after Aeon cost follow-up)

### Scope and method

- The card data now marks three L4 cards (`110074`, `110194`, `150154`) as
  `elite`. The legal enemy ladder pool used by True Power stays enemy-pool
  monsters that are not `bossOnly`, not tokens and not `flags: 0` rule-breakers:
  **261 entries**, 87 monster families at levels 2, 3 and 4. True Power keeps
  `elite` cards in this ladder pool so the benchmark and screen stay comparable;
  campaign random pools skip them (section 6).
- Player-pool level-1 monsters are not legal in an enemy ladder deck.
- Threshold: a True Power gain over +50.0 percentage points from the fixed
  5M+5I deck to the 6M+6I deck after adding one monster.
- Deck rule: keep the 5M+5I base monsters and items fixed. For each candidate,
  build the best legal 6M+6I deck under the same max-deck item rule (highest
  rated attachable enemy items, cost weight 0.25, full enemy item pool). The
  6th item is part of the step; for War candidates it is Fighting Gloves
  `210162` (Melee 2 · Rally 1, 6 armor).
- Run at that time: all 261 candidates were screened at 20 seeds/side (200 games
  each) after the follow-up. Eagle Archer L4 `110194` and Aeon L4 `150154` (the
  top two on that screen) plus the changed Hexed Admiral L4 `110074` were
  rechecked at 300 seeds/side (3000 games each). The other top cards have
  20-seed values only. Earlier top-20 300-seed numbers belong to the old
  benchmark.

### Results

- Screen at that time (20 seeds/side): 5M+5I base **16.0%** (32/200), threshold line
  66.0%. No candidate crosses it. The highest are Eagle Archer L4 `110194`
  62.5% (+46.5), Aeon L4 `150154` 61.0% (+45.0), Ninjutsurtle L4 `120084`,
  Acolyte L4 `150074` and Demon Dwarf L4 `150084` 58.0% (+42.0) each, Aeon L3
  `150153` 57.0% (+41.0), Acolyte L3 `150073` and Demon Dwarf L3 `150083` 55.5%
  (+39.5) each, Hexed Admiral L4 `110074` and Eagle Archer L3 `110193` 55.0%
  (+39.0) each, Rock Monster L4 `130094` 54.5% (+38.5), Cryeel L4 `140194`
  53.5% (+37.5), Sharp Flake L4 `130014` and Arcane Garbage L4 `150164` 53.0%
  (+37.0) each, and Polar Lizard L4 `140074` 49.0% (+33.0).
- 300-seed confirmation at that time: 5M+5I base 16.9% (507/3000, 4 timeouts).
  Eagle Archer L4 60.6% (+43.7, 1 timeout); Aeon L4 59.9% (+43.0, 17 timeouts);
  Hexed Admiral L4 52.9% (+36.0, 0 timeouts).
- Benchmark change: Aeon L4 cost 3 lowers its rating to 6.514, so it leaves the
  five-deck benchmark. The Chaos benchmark uses Bloglodyte L4 `150024` in its
  place. The max deck and 5M+5I base are unchanged. Because the Chaos benchmark
  is weaker, every True Power value rose; compare only values from the same
  benchmark run.
- Before the follow-up (old benchmark, 300 seeds, base 14.1%): Aeon L4 59.7%
  (+45.6), Eagle Archer L4 53.4% (+39.3), Polar Lizard L4 51.0% (+36.9),
  Hexed Admiral L4 49.8% (+35.7), Eagle Archer L3 49.0% (+34.9). Pre-nerf Eagle
  history: Eagle Archer L4 66.5% (+52.8), Hexed Admiral L4 64.1% (+50.4), base
  13.7%.
- The official 6M+6I deck (Wolf Rider `110054`) measures 29.2% at 60 seeds
  (175/600), +10.4 points over its 18.8% 5M+5I baseline.

### Reproduce

The probe is kept at `godot/tests/simulations/sixth_monster_probe.gd`.

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 20
```

It prints `BASE` and one `RESULT` line per candidate. Use
`--ids 110194,150154,110074` for the current 300-seed confirmation,
`--start/--end` to batch candidates, and `--info 1` to print the max, 5M+5I and
6M+6I decks.

300-seed confirmation command at that time:

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 300 --ids 110194,150154,110074
```

To recheck the current 20-seed top 20 at 300 seeds:

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 300 --ids 110194,150154,120084,150074,150084,150153,150073,150083,110074,110193,130094,140194,130014,150164,120024,120023,120174,140074,110192,130034
```

## 6. Elite enemy comparison (earlier pass; before weakness keywords)

The four campaign elite nodes (`w4`, `c4`, `e4`, `s3`) use fixed decks and
fixed sub-boss cores (a `bossId` plus its `lieutenants`). The comparison group
here is every unique legal enemy-pool monster in those lists after the campaign
wiring: **36 cards**, the three `elite`-reserved cards plus 33 other elite
encounter cards. `bossOnly` sub-boss bosses and player-pool level-1 monsters
are outside the legal enemy ladder pool and are not included.

These comparison numbers are from before the elite weakness keyword pass
and the Mshield removal; see section 9 for the current Hexed Admiral L4 and
Aeon L4 values.

Method: `godot/tests/simulations/sixth_monster_probe.gd`, 5M+5I to 6M+6I, 20
seeds/side (200 games per card) with the default seed base. Base 5M+5I is
**16.0%** (32/200, 0 timeouts). Jump is points over that base. The three
reserved cards and the best other elite card (Sharp Flake L4) were also
confirmed at 300 seeds/side (3000 games per card; base 16.9%, 507/3000, 4
timeouts).

| Rank | Card | Level | Group | 20-seed True Power | Jump | 300-seed |
|---:|---|---:|---|---:|---:|---:|
| 1 | Eagle Archer `110194` | 4 | **Reserved elite** | 62.5% | +46.5 | 60.6% |
| 2 | Aeon `150154` | 4 | **Reserved elite** | 61.0% | +45.0 | 59.9% |
| 3 | Hexed Admiral `110074` | 4 | **Reserved elite** | 55.0% | +39.0 | 52.9% |
| 4 | Sharp Flake `130014` | 4 | Other elite | 53.0% | +37.0 | 50.7% |
| 5 | Dust Maiden `120023` | 3 | Other elite | 51.0% | +35.0 | — |
| 6 | Bookworm `130034` | 4 | Other elite | 49.0% | +33.0 | — |
| 7 | Naughty Imp `150184` | 4 | Other elite | 47.0% | +31.0 | — |
| 8 | Snakecharmer `130043` | 3 | Other elite | 46.5% | +30.5 | — |
| 9 | Snakecharmer `130044` | 4 | Other elite | 46.5% | +30.5 | — |
| 10 | Snakecharmer `130042` | 2 | Other elite | 45.5% | +29.5 | — |
| 11 | Ghostshield `130024` | 4 | Other elite | 44.5% | +28.5 | — |
| 12 | Sky Drake `150104` | 4 | Other elite | 44.5% | +28.5 | — |
| 13 | Ghostshield `130023` | 3 | Other elite | 43.0% | +27.0 | — |
| 14 | Fishcat `130054` | 4 | Other elite | 42.5% | +26.5 | — |
| 15 | Gloat `110024` | 4 | Other elite | 41.5% | +25.5 | — |
| 16 | Polar Lizard `140072` | 2 | Other elite | 41.0% | +25.0 | — |
| 17 | Bookworm `130032` | 2 | Other elite | 37.5% | +21.5 | — |
| 18 | Eelectric `140102` | 2 | Other elite | 36.5% | +20.5 | — |
| 19 | Sharp Flake `130012` | 2 | Other elite | 35.0% | +19.0 | — |
| 20 | Ghostshield `130022` | 2 | Other elite | 35.0% | +19.0 | — |
| 21 | Naughty Imp `150182` | 2 | Other elite | 35.0% | +19.0 | — |
| 22 | Fishcat `130052` | 2 | Other elite | 32.5% | +16.5 | — |
| 23 | Triglodite `110014` | 4 | Other elite | 31.5% | +15.5 | — |
| 24 | Leezard `120053` | 3 | Other elite | 31.0% | +15.0 | — |
| 25 | Tux Shooter `120043` | 3 | Other elite | 30.5% | +14.5 | — |
| 26 | Wolf Rider `110054` | 4 | Other elite | 29.0% | +13.0 | — |
| 27 | Lapia `140053` | 3 | Other elite | 29.0% | +13.0 | — |
| 28 | Notarat `120033` | 3 | Other elite | 28.5% | +12.5 | — |
| 29 | Flying Carpet `120103` | 3 | Other elite | 28.0% | +12.0 | — |
| 30 | Mushrhum `140023` | 3 | Other elite | 26.0% | +10.0 | — |
| 31 | Furryspider `140062` | 2 | Other elite | 26.0% | +10.0 | — |
| 32 | Butterbat `140043` | 3 | Other elite | 24.5% | +8.5 | — |
| 33 | Headless `110063` | 3 | Other elite | 24.0% | +8.0 | — |
| 34 | Lost Explorer `110043` | 3 | Other elite | 23.5% | +7.5 | — |
| 35 | Gerbip `140013` | 3 | Other elite | 22.5% | +6.5 | — |
| 36 | Butterbat `140042` | 2 | Other elite | 22.5% | +6.5 | — |

- The other 33 elite encounter cards average **35.9%** (median 35.0%, range
  22.5-53.0%). The 10 other level-4 cards average 42.9% (best: Sharp Flake L4
  53.0%). The three reserved cards are above every other elite encounter card
  on the 20-seed screen: Hexed Admiral L4 is +2.0 over Sharp Flake L4, Aeon L4
  +8.0 and Eagle Archer L4 +9.5. At 300 seeds the margins over Sharp Flake L4
  are +2.2, +9.2 and +15.9 points (Hexed Admiral, Aeon, Eagle Archer).
- Timeouts count in the win rate. In the 300-seed confirmation: Eagle Archer L4
  1 timeout, Aeon L4 17, Hexed Admiral L4 0, Sharp Flake L4 23.
- The True Power benchmark and 5M+5I base did not change in this pass; the
  `elite` flag is a campaign reservation rule and the ladder pool still contains
  all 261 legal enemy-ladder monsters. Compare only values from this benchmark
  (section 5).

Reproduce (36-card elite screen, 20 seeds/side):

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 20 --ids 110194,150154,110074,130014,120023,130034,150184,130043,130044,130042,130024,150104,130023,130054,110024,140072,130032,140102,130012,130022,150182,130052,110014,120053,120043,110054,140053,120033,120103,140023,140062,140043,110063,110043,140013,140042
```

## 7. Limits

- Results are headless AI-vs-AI simulations, not player testing or campaign
  clear rates. Campaign smoke after the elite wiring passes: 5/5 campaigns
  cleared, 95/95 battles, 264 rounds.
- Screening uses 200 games per card (20 seeds/side). In the elite comparison
  only Eagle Archer L4, Aeon L4, Hexed Admiral L4 and the top other elite card
  Sharp Flake L4 have 300-seed values; the other 32 elite roster cards have
  20-seed values only. It measures card-in-deck True Power, not campaign
  encounter clear rates. Cards near the top need higher-seed confirmation.
- Timeouts count in the win rate. In the current 20-seed screen Summitwitch L4
  `130084` has 29/200 timeouts, Ninjutsurtle L4 14/200 and Rock Monster L4
  8/200. The old 300-seed screen had Ninjutsurtle L4 205/3000 and Rock Monster
  L4 210/3000 under the old benchmark.
- The 6M+6I step adds one monster and one attachable item. A candidate that
  unlocks a strong faction item gets that item's value too.
- True Power uses the benchmark decks built from the same enemy pool. Aeon L4
  cost 3 changed the Chaos benchmark card and order, which shifts all True
  Power values. The max deck and 5M+5I base did not change. Compare only values
  from the same benchmark run.
- Only legal enemy-pool monster candidates are brute-forced in section 5.
  Equal-cost equipment swaps are covered in section 10; spell changes are out
  of scope for this list.
- The Disease rule check used 60 seeds/side on three eagle cards only and was
  not adopted.


## 8. Elite weakness keyword pass (previous pass)

Request: rename the L4 Admiral Eagle elite into a specific commander with a
keyword that makes magic deal double damage to him; make elite Aeon unable to
be healed; check whether this fixes both cards.

### Changes

- `110074` Admiral Eagle -> **Hexed Admiral**. Adds `hexed` (passive unit
  keyword, value 1): incoming magic attack damage is doubled in
  `BattleCombatResolver.damage_slot` before Reflect and Mshield reduce it.
  Card text is `Ranged 2 · Rally 2 · Charge 2 · Hexed`. Stats, cost, HP and art
  key are unchanged.
- `150154` Aeon adds `unhealable` (passive unit keyword, value 1): `heal_slot`
  returns early, Heal/Heal All targets skip an Unhealable ally, blocked heals
  emit no heal animation, and AI healing value skips the unit (it does not value
  Heal or count an Unhealable ally in Heal All). Card text is
  `Magic 2 · Mshield 1 · Demoralize 2 · Unhealable`. Stats, cost and HP are
  unchanged. Regenerate is not healing and still saves the unit from a lethal
  hit.
- Both are presence-only unit keywords (`UNIT_ONLY`, `NON_SCALING`) with
  metadata, descriptions and code-drawn icons, and are in
  `BattleContent.KNOWN_POWERS`. `TruePower.monster_combat_rating` and the AI
  monster score give them 0 proposal value, so max deck, 5M+5I base and all
  benchmark decks stay unchanged. Only these two cards in `cards.json` carry
  the keywords. No player-pool card uses them, so `effect_costs.json` and
  player cost rules are unchanged.

### True Power results (6M+6I probe, same benchmark)

Base 5M+5I is **16.9%** (507/3000, 4 timeouts) at 300 seeds and **16.0%**
(32/200, 0 timeouts) at 20 seeds. Jump is points over that base.

| Card | Before (20 seeds) | After (20 seeds) | Before (300 seeds) | After (300 seeds) | Change (300 seeds) |
|---|---:|---:|---:|---:|---:|
| Hexed Admiral `110074` | 55.0% (+39.0) | 49.5% (+33.5) | 52.9% (+36.0, 0 timeouts) | 48.3% (+31.4, 1449/3000, 0 timeouts) | **-4.6 points** |
| Aeon `150154` | 61.0% (+45.0) | 61.0% (+45.0) | 59.9% (+43.0, 17 timeouts) | 59.9% (+43.0, 1797/3000, 17 timeouts) | **0.0 points** |

- **Hexed helps the admiral.** It drops the L4 card by 5.5 points on the
  20-seed screen and 4.6 points at 300 seeds. Hexed Admiral L4 now sits below
  Aeon L4 (59.9%), Eagle Archer L4 (60.6%) and Sharp Flake L4 at 300 seeds
  (50.7%); on the 20-seed screen it is 49.5% vs Sharp Flake L4 53.0%. It is
  still one of the strongest elite encounter cards, but no longer over the
  other reserved elites.
- **Unhealable does not change Aeon yet.** True Power decks use only enemy
  `equip`/`armor` items, so neither candidate nor benchmark decks contain
  Heal or Heal All, and no enemy item grants healing or Regenerate. The
  authored `c4` fixed deck with Aeon L4 has no items either (Fangmaster Vex
  path). The keyword works in the engine and tests, but Aeon's True Power stays
  exactly 59.9% (same 17 timeouts). It needs a further change if it must drop,
  such as a stat/Demoralize/cost cut or an enemy healing source for Unhealable
  to stop.
- Current elite top four (300 seeds): Eagle Archer L4 60.6%, Aeon L4 59.9%,
  Sharp Flake L4 50.7%, Hexed Admiral L4 48.3%. On 20 seeds: Eagle Archer L4
  62.5%, Aeon L4 61.0%, Sharp Flake L4 53.0%, Hexed Admiral L4 49.5%.
- Benchmark check: `--info 1` before and after shows the same max deck, 5M+5I
  base and five benchmark decks; base stayed 16.9% (507/3000, 4 timeouts).
- Campaign smoke after the keyword pass: 5/5 campaigns cleared, 95/95 battles
  won, 264 rounds.

Reproduce:

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 20 --ids 150154,110074
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 300 --ids 110074,150154
```

## 9. Aeon L4 Mshield removal (previous pass)

Request: get rid of Mshield on Aeon level 4.

### Changes

- `150154` Aeon L4 drops `Mshield 1`. Card text is now
  `Magic 2 · Demoralize 2 · Unhealable`. Stats, cost 3, HP 7, art key,
  `elite`, `unhealable` and the rest of the card are unchanged.
- Aeon L1-L3 keep Mshield 1. Only L4 loses it.
- `test_aeon_level_progression_scales_demoralize_without_l4_mshield` in
  `test_content.gd` locks all four Aeon copies: L1-L3 keep Mshield 1, L4 has
  no Mshield, and L4 text is `Magic 2 · Demoralize 2 · Unhealable`.
  `test_elite_commander_and_aeon_carry_new_weakness_keywords` also locks the
  new L4 text.

### True Power results (6M+6I probe, same benchmark)

Base 5M+5I is **16.9%** (507/3000, 4 timeouts) at 300 seeds and **16.0%**
(32/200, 0 timeouts) at 20 seeds. Jump is points over that base.

| Card | Before (20 seeds) | After (20 seeds) | Before (300 seeds) | After (300 seeds) | Change (300 seeds) |
|---|---:|---:|---:|---:|---:|
| Aeon `150154` | 61.0% (+45.0) | 55.5% (+39.5, 111/200, 3 timeouts) | 59.9% (+43.0, 1797/3000, 17 timeouts) | 53.4% (+36.5, 1601/3000, 17 timeouts) | **-6.5 points** |

- Aeon L4 drops 5.5 points on the 20-seed screen and 6.5 points at 300 seeds.
  Its proposal rating falls from 6.514 to 6.314 because Mshield no longer adds
  0.35 to its combat value. The max enemy deck, 5M+5I base and five benchmark
  decks stay the same (`--info 1` before and after is identical). Aeon L4 stays
  outside the Chaos benchmark.
- Current elite top four (300 seeds): Eagle Archer L4 60.6%, Aeon L4 53.4%,
  Sharp Flake L4 50.7%, Hexed Admiral L4 48.3%. On 20 seeds: Eagle Archer L4
  62.5%, Aeon L4 55.5%, Sharp Flake L4 53.0%, Hexed Admiral L4 49.5%.
  Aeon L4 is still #2 among the elite cards, but its margin over Sharp Flake L4
  fell from +9.2 to +2.7 points at 300 seeds and from +8.0 to +2.5 points on
  20 seeds.
- Unhealable still has no effect on True Power because no enemy item or
  benchmark deck provides healing; that result from section 8 is unchanged.
  Mshield removal is what lowered Aeon L4 here.
- Checks: `run_checks.py` passed (127 files). `test_content.gd` 23/23 (2026
  asserts); `test_true_power.gd` 7/7 (190 asserts). Campaign smoke: 5/5
  campaigns cleared, 95/95 battles won, 264 rounds.

Reproduce:

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 20 --ids 150154
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/sixth_monster_probe.gd -- --seeds 300 --ids 150154
```

## 10. Equal-cost equipment swap pass (this pass)

Request: use the same fixed 5M+5I deck and replace each base equipment card
with every other legal enemy equipment card of the same cost. Check whether
any equipment is problematic; such equipment can be reserved for elite boss
fights.

### Method

- Fixed 5M+5I monsters: Sabershark `140134`, Ninjafox `120074`, Crocodime
  `120114`, Boocan `120154`, Dungeonmaster `150114`.
- Fixed 5M+5I items: Fighting Gloves `220162` (cost 3, Fortune), Fighting
  Gloves `240162` (cost 3, Nature), Fighting Gloves `250162` (cost 3, Chaos),
  Fur Armor `220052` (cost 2, Fortune), Wooden Bracers `220292` (cost 1,
  Fortune).
- For each of the five item slots, swap that slot with every other legal
  enemy-pool equip or armor card with the same cost. A swap must pass
  `TruePower.validate_enemy_deck` (copy cap and attachable items) and is
  measured with the same benchmark and seeds as section 5.
- **272 swaps were valid**: slot 0 cost 3 (76), slot 1 cost 3 (75), slot 2
  cost 3 (78), slot 3 cost 2 (40), slot 4 cost 1 (3). The other same-cost
  cards cannot attach to this monster mix (or break the deck rule).
- Screen: all 272 swaps at 20 seeds/side (base **16.0%**, 32/200, 0 timeouts).
  The other 237 swaps ran a 60-seed/side screen (base **15.2%**, 91/600, 1
  timeout; best 18.8%). **55 swaps were confirmed at 300 seeds/side** (base
  **16.9%**, 507/3000, 4 timeouts): the top 35 from the 20-seed screen, 11
  close or defensive swaps, and 9 top remaining 60-seed ties (all 17.0% on
  60 seeds; 17.4-17.8%, +0.5 to +0.9 at 300 seeds). The other 217 swaps have
  only the 60-seed screen; its best unconfirmed score was 16.8% (+1.7).
  Among all 55 confirmed swaps, no other swap crossed +5 points or 100
  timeouts.
- Outlier rule: reserve a swap when it reaches **+5.0 points** at 300 seeds,
  or **100 timeouts** in 3000 games. Both limits are far above the base
  (16.9%, 4 timeouts).

### Results (300 seeds/side)

| Slot | Base item | Swapped item | Cost | Win rate | Jump | Record | Timeouts | Decision |
|---:|---|---|---:|---:|---:|---:|---:|---|
| 3 | Fur Armor `220052` | **Molten Crossbow `320301`** (Fortune equip) | 2 | 24.1% | +7.2 | 723/3000 | 2 | Reserved |
| 0 | Fighting Gloves `220162` | **Crossbow `320242`** (Fortune equip) | 3 | 23.7% | +6.8 | 710/3000 | 4 | Reserved |
| 3 | Fur Armor `220052` | **Short Bow `320022`** (Fortune equip) | 2 | 22.9% | +6.0 | 687/3000 | 3 | Reserved |
| 2 | Fighting Gloves `250162` | **Staff of Flight `350252`** (Chaos equip) | 3 | 22.1% | +5.2 | 663/3000 | 3 | Reserved |
| 3 | Fur Armor `220052` | Sight Bracers `220082` (Fortune armor) | 2 | 21.6% | +4.7 | 647/3000 | 6 | Near miss; stays normal |
| 3 | Fur Armor `220052` | **Shield `220172`** (Fortune armor) | 2 | 20.8% | +3.9 | 624/3000 | 158 | Reserved (stall) |
| 0 | Fighting Gloves `220162` | **Rock Armor `220252`** (Fortune armor) | 3 | 20.5% | +3.6 | 616/3000 | 122 | Reserved (stall) |

- The four win-rate outliers are 5.2 to 7.2 points above the base. The next
  best was Sight Bracers at +4.7, below the +5.0 rule. Crossbow `320241`
  (+1.7), Short Bow `320021` (+2.9) and Staff of Flight `350251` (+3.1) are
  not outliers.
- Shield `220172` and Rock Armor `220252` cause 158 and 122 timeouts in 3000
  games, against 4 for the base. Every other confirmed swap has at most 25
  timeouts, so these two are stall outliers even though their win-rate jumps
  are smaller.
- The best 60-seed result (Captains Shield `250212`, 18.8%) was 20.4% (+3.5)
  at 300 seeds. The 9 remaining 17.0% ties were 17.4-17.8% (+0.5 to +0.9) at
  300 seeds, and the best unconfirmed 60-seed swap was 16.8% (+1.7). Other
  checked items were at most +3.5.
- Scope limit: only cards that can attach to this fixed 5M+5I monster mix were
  tested. Other-faction copies of the same equipment names (for example Nature
  Molten Crossbow `340301` or Short Bow `340022`) cannot attach to this mix and
  stay normal; test them with a matching faction deck before marking them.

### Changes

- `godot/data/cards.json`: added `"elite": true` to **six equipment cards**:
  Shield `220172`, Rock Armor `220252`, Short Bow `320022`, Crossbow `320242`,
  Molten Crossbow `320301` and Staff of Flight `350252`. Random campaign pools
  and item draws skip them. True Power keeps them in its item pool so future
  measurements stay comparable.
- `godot/data/campaign.json`: the c4 Fangmaster Vex fixed `deckIds` now
  includes the five reserved Fortune items (`220172`, `220252`, `320022`,
  `320242`, `320301`) after Aeon L4. s3 Blue Dragon already fields Staff of
  Flight `350252` in its boss-deck items. Sight Bracers `220082` stays normal.
- Tests: `test_elite_cards_are_reserved_monsters_and_equipment` in
  `test_content.gd` locks the three elite monsters and six elite equipment
  cards; `test_elite_cards_stay_in_true_power_ladder_pool` checks the elite
  equipment stays in True Power; `test_elite_cards_are_reserved_for_elite_encounters`
  checks elite items stay out of random pools and are used by c4 and s3.
- New probe: `godot/tests/simulations/equipment_swap_probe.gd`. It supports
  `--seeds`, `--seed-base`, `--slots`, `--ids`, `--pairs` and `--info 1`.
- Checks: `run_checks.py` passed (128 files). `test_content.gd` 23/23 (2063
  asserts); `test_true_power.gd` 7/7 (208 asserts); `test_campaign_encounters.gd`
  22/22 (11378 asserts); `test_campaign_session.gd` 47/47 (12908 asserts).
  Campaign smoke passed 5/5 campaigns, 95/95 battles, 264 rounds.

Reproduce:

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/equipment_swap_probe.gd -- --info 1
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/equipment_swap_probe.gd -- --seeds 20
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/equipment_swap_probe.gd -- --seeds 300 --pairs '3:320301,0:320242,3:320022,2:350252,3:220082,3:220172,0:220252'
```
## 11. Elite tier unification and Elite-vs-Boss comparison (this pass)

Request: group elite and lieutenant on the same tier, call all of them "elite",
and create a table comparing these Elite to the Bosses.

### Changes

- `godot/scripts/core/campaign_boss_dossier.gd`: removed the `SUB-BOSS` label
  override for random elite options; every pre-boss option now uses `ELITE`.
  Added `tier` (`elite`/`boss`) to dossier nodes and options. Changed the
  Dossier deck summary from `Boss deck` to `Elite deck`. Fixed core reads
  `bossDeck.eliteCore` instead of `lieutenants`.
- `godot/scripts/core/campaign_encounter_builder.gd`: fixed core reads
  `bossDeck.eliteCore`; comments use elite deck/elite core.
- `godot/data/campaign.json`: renamed all eight `bossDeck.lieutenants` keys to
  `eliteCore`; changed all eight choice `bossTitle` strings from `SUB-BOSS — ...`
  to `ELITE — ...`.
- `godot/scripts/ui/campaign/campaign_boss_dossier_screen.gd`: roster heading is
  `ENEMY ROSTER · n OPTIONS`, with tier groups `ELITE · n OPTION(S)` and
  `BOSS · n OPTION(S)`; every non-boss entry reads `ELITE · name`.
- `godot/tests/simulations/campaign_sim.gd`: `--verbose` now prints the resolved
  variant name on each battle line, and new `--stats 1` prints a per-node
  variant win/loss summary that reproduces the comparison table.
- Tests: updated Dossier unit and UI assertions; added `tier` and label checks
  for every dossier node and variant, including a check that no `SUB-BOSS`
  title remains.
- Docs: `GAME_DESIGN.md` §9.1 has the full 16-variant comparison table;
  `PVE_ROGUELITE_PLAN.md` has the audit record; `UI_DESIGN.md`, `CARD_DESIGN.md`,
  `godot/README.md` and `CHANGELOG.md` match. Sections 1-10 above use the
  historical names "sub-boss" and "lieutenants" for the same Elite tier and
  elite core.

### Elite vs Boss audit (current 400-campaign Standard setup)

4 seeds x 20 runs x 5 primary factions, opening starter, `--camp cycle
--draft pick`, seeds 20261219-20261222. The bot stops at its first loss, so a
loss rate is losses divided by battles reaching that node.

| Metric | Previous audit (Umbral Toll removal) | This audit |
|---|---:|---:|
| Clears | 69/400 (17.25%) | 59/400 (14.75%) |
| Battle wins | 5070/5401 (93.87%) | 4581/4922 (93.07%) |
| Avg rounds per battle | 12.48 | 11.95 |
| Per-seed clears (100 each) | 16 / 17 / 17 / 19 | 16 / 14 / 11 / 18 |

| Tier | Nodes / variants | Losses | Loss rate |
|---|---:|---:|---:|
| **Elite** | 4 / 12 | 206/1008 | **20.4%** |
| **Boss** | 4 / 4 | 42/802 | **5.2%** |
| All elite and boss fights | 8 / 16 | 248/1810 | 13.7% |

- Elite is harder than Boss overall. `c4` Fangmaster Vex is the main outlier:
  116/172 (67.4%) losses, 116 of the 341 total campaign losses. Without Vex,
  Elite is 90/836 (10.8%), still about twice the Boss rate.
- Boss rates: Verdant Tyrant 11/371 (3.0%), Hollow King 2/218 (0.9%), Ember
  Colossus 19/144 (13.2%), Shadow Sovereign 10/69 (14.5%).
- Other Elite rates: Boarlord Gruff 15/386 (3.9%), Lazydragon 4/166 (2.4%),
  Flamehide Alpha 14/47 (29.8%), Kamicron 23/65 (35.4%), Red Dragon 7/76 (9.2%),
  Vault Sentinel 4/19 (21.1%), Frosty 5/17 (29.4%), Murble 3/9 (33.3%), Fishmon
  9/22 (40.9%), Blue Dragon 1/19 (5.3%), Archmage 5/10 (50.0%).
- The full 16-row table (power, deck shape, fixed core, loss rate) is in
  `GAME_DESIGN.md` §9.1. This pass changes labels and data keys only; balance is
  unchanged. `c4` Fangmaster Vex remains an open balance follow-up.

### Checks

- `python3 godot/tools/checks/run_checks.py` passed (128 files).
- `test_campaign_encounters.gd` 22/22 passed (11467 asserts).
- `test_campaign_factions.gd` 36/36 passed (1230 asserts).
- Campaign smoke passed 5/5 campaigns, 95/95 battles, 264 rounds.
- `campaign_sim.gd --stats 1 --verbose` prints resolved variants and the
  per-variant summary.
- Verification `campaign_sim.gd` seed 20261219 run matched the audit: 16/100
  clears, 1151/1235 battles won, 84 losses.

Reproduce the per-variant table (run for seeds 20261219-20261222 with the same
options; `--stats 1` prints `losses/battles` and loss rate per variant):

```sh
python3 godot/tools/run_godot.py --headless --path godot -s res://tests/simulations/campaign_sim.gd -- --mode full --opening starter --faction all --runs 20 --seed 20261219 --camp cycle --draft pick --stats 1
```

## 12. Shield and Rock Armor durability removal and Decay 3

Request: nerf Shield and Rock Armor to have no durability and `Decay 3` (new
keyword: a card with Decay X is destroyed after X turns).

### Changes

- `godot/data/cards.json`: Shield `220172` and Rock Armor `220252` drop `hp`
  and add passive `decay` 3; descriptions become
  `Shield 2 · Mshield 1 · Decay 3`. Both stay `elite` Fortune armor.
- `godot/scripts/core/battle_model.gd`: `Slot.item_decay`, set from the merged
  Decay value in `set_item`, and reset in `set_monster`, `clean_item`, and on
  item replacement. Added `Slot.has_item()`.
- `godot/scripts/core/battle_combat_resolver.gd`: consume and on-hit
  `destroy`/`disarm` now check `has_item()` instead of `cur_ad > 0`, so
  zero-durability equipment is still strippable.
- `godot/scripts/core/battle_status_system.gd`: `tick_item_decay(actor)`
  decrements each item once at its controller's preparation and returns
  `destroy` events.
- `godot/scripts/core/battle_engine.gd`: `_begin_prep` ticks decay for both
  sides through `_tick_item_decay` and emits `cmd_battle_attack` events;
  `_make_card_instance` keeps `hp` absent when a definition has no `hp`.
- `godot/scripts/core/battle_content.gd`, `keyword_symbols.gd`,
  `keyword_icon_drawer.gd`: `decay` is in `KNOWN_POWERS` and keyword metadata,
  active only on armor, equip, and equipped units; its value is shown and it
  has a code-drawn hourglass icon.
- `godot/scripts/core/battle_ai.gd`: strip targets with an item are valued as
  `max(cur_ad, 1.0) * 1.2`, including zero-durability equipment; item scoring
  does not add value for Decay. `godot/tests/support/true_power.gd` adds no
  item proposal value for Decay.
- Tests: `test_content.gd` checks the two card definitions and uniqueness;
  `test_battle_engine.gd` covers player and enemy countdown, no-durability
  damage with Shield/Mshield, the destroy event, replacement reset, and
  Destroy/Disarm removal of zero-durability items; `test_keyword_symbols.gd`
  covers active/value rules, icon, popup text, and the empty durability footer.
- Docs: `GAME_DESIGN.md` §4.3/§9.1, `CARD_DESIGN.md`, `PVE_ROGUELITE_PLAN.md`,
  `godot/README.md`, `CHANGELOG.md`.

### Notes

- Decay timing: an equipped item counts down at the start of its controller's
  preparation (player or enemy) and is destroyed at 0. Decay 3 protects through
  three full rounds. Replacing the item resets the countdown.
- Destroy/Disarm remove any attached item, including zero-durability armor;
  a unit with no item emits no destroy event.
- Fortune True Power benchmark now uses Metal Cap `220022` instead of Rock
  Armor `220252`; compare True Power values only within runs from the same
  benchmark. Fresh power probe: 20 seeds/50 battle seeds gives ladder
  0.0/18.5/29.5/52.0/69.5/76.0/87.0% and Balance starter 62.5% (60.2 matched);
  60 seeds gives 0.0/18.8/31.2/55.0/72.5/74.0/87.3% and starter 63.5%.
- 400-campaign Standard audit (seeds 20261219-20261222): 57/400 clears
  (14.25%), 4603/4946 battle wins (93.07%), 343 losses, 12.00 average rounds;
  Elite 201/1010 (19.9%), Boss 44/809 (5.4%), `c4` Fangmaster Vex 109/172
  (63.4%) vs 116/172 (67.4%) before. Vex remains an outlier; overall clears
  slipped from 59 to 57 because the shared strip rule changes other fights
  and route paths.

### Checks

- `test_battle_engine.gd` 153/153, `test_content.gd` 24/24,
  `test_keyword_symbols.gd` 19/19, `test_true_power.gd` 7/7.
- `python3 godot/tools/checks/run_checks.py` passed (128 source files; duplication and Godot sanity checks); `effect_cost_audit.py` passed (all player cards within +1.5 CV).
- Campaign audit: `campaign_sim.gd --mode full --opening starter --faction all --runs 20 --seed <20261219..20261222> --camp cycle --draft pick --stats 1`; true power probe check: `power_probe.gd --seeds 20 --battle-seeds 50` and `--seeds 60 --battle-seeds 50`.



## 13. Timeout result and retry rule

Request: on timeout, the player wins if they outnumber the enemy or tie
(survived); otherwise the player must retry the encounter, with a
`Time limit reached` result.

### Changes

- `battle_engine.gd`: added `end_reason` plus `END_WIPEOUT`, `END_TIMEOUT`, and
  `END_SURRENDER`; every `_finish(winner, reason)` pushes `reason` in
  `cmd_battle_over`. At `MAX_ROUNDS = 50` the player wins when
  `own.get_monster_total() >= enemy.get_monster_total()` and otherwise loses;
  both timeout paths set `end_reason = "timeout"`.
- `battle_log.gd`: `timeout_outcome(won, own_total, enemy_total)` is the one
  timeout formatter for the battle log and result overlay; win/loss comes from
  `won` and totals only split outnumber vs tie on a win. Timeout banners and
  result headings show **TIME LIMIT REACHED**; lines say `Time limit reached`
  with the outnumber/tie/loss detail.
- `battle_result_overlay.gd`: uses `BattleLog.timeout_outcome`; timeout
  heading is **TIME LIMIT REACHED**; timeout loss primary is **Retry encounter**
  for both campaign and training.
- `main.gd`: passes `timeout` to the overlay; campaign timeout loss **Retry
  encounter** calls `CampaignSession.retry_current()`, keeps `battle_active`,
  and restarts the same encounter in place via `_start_battle()`. Training
  timeout loss **Retry encounter** runs the existing rematch action. A timeout
  win advances like a normal win.
- Tests: `test_battle_engine.gd` covers outnumber win, tie win, enemy-outnumber
  loss, end reasons and `cmd_battle_over` reason; `test_battle_presenter.gd`
  covers timeout banner/log/status text; `test_ui_components.gd` covers timeout
  overlay variants; `test_main_scene.gd` runs the round-50 `handle_attack()`
  result through playback and overlay, then checks the in-place retry keeps the
  same battle seed, enemy roster, enemy opening hand and node.
- Docs: `GAME_DESIGN.md` §1/§9.5, `ARCHITECTURE.md`, `UI_DESIGN.md`,
  `PVE_ROGUELITE_PLAN.md`, `godot/README.md`, ADR-0003, `CHANGELOG.md`.

### Notes

- Tying totals includes hand, draw pile and board, and counts as survival;
  HP, attack, crystals and board position do not matter.
- A timeout loss is still a normal defeat: campaign records a failed run and
  defeat, and marks phase `"failed"` before the overlay retry returns to
  `"route"` at the same node and seed. Training uses **Retry encounter** for
  its rematch action.
- `battle_setup.json` still matches `BattleEngine.MAX_ROUNDS = 50`; `max_rounds`
  remains HUD/validation only.

### Checks

- `test_battle_engine.gd` 154/154, `test_battle_presenter.gd` 24/24,
  `test_ui_components.gd` 18/18, `test_main_scene.gd` 13/13.
- `python3 godot/tools/checks/run_checks.py --tests` passed: 432/432 tests,
  changed-line coverage 92.5% (target 80%).

## 14. Shield and Rock Armor Decay 1 follow-up (this pass)

Request: lower Shield and Rock Armor from Decay 3 to `Decay 1` so the armor
breaks on the next turn after equip and acts as a one-turn boost.

### Changes

- `godot/data/cards.json`: Shield `220172` and Rock Armor `220252` change the
  passive `decay` value from 3 to 1; descriptions become
  `Shield 2 · Mshield 1 · Decay 1`. Both keep no `hp` durability and stay
  `elite` Fortune armor.
- Decay engine rule unchanged: `Slot.item_decay` is set from the merged Decay
  value and counts down at the start of its controller's preparation; at 0
  `clean_item()` removes the item and emits a `destroy` event. Decay 1 protects
  through the opponent's next turn and breaks at the start of the controller's
  next preparation.
- Tests: `test_content.gd` checks both definitions use Decay 1 and no other
  card has Decay; `test_battle_engine.gd` checks real Shield and Rock Armor on a
  Fortune monster against a live enemy attack (Shield 2/Mshield 1, no durability,
  one-round protection, next-prep destroy event) and on an enemy unit at enemy
  preparation; `test_keyword_symbols.gd` card-face and popup fixtures use Decay 1.
- Docs: `GAME_DESIGN.md` §4.3/§9.1, `CARD_DESIGN.md`, `PVE_ROGUELITE_PLAN.md`,
  `godot/README.md`, `CHANGELOG.md`.

### Notes

- Decay 1 protects for one round. A player who equips Shield or Rock Armor in
  their preparation has Shield 2 and Mshield 1 during the enemy turn that
  follows, then breaks at the start of their next preparation. An enemy that
  equips it in its preparation has it for the player's next turn, then breaks
  at the start of the enemy's next preparation.
- Shield and Rock Armor still have no `hp` durability, and only these two cards
  carry Decay.
- Fortune True Power benchmark still uses Metal Cap `220022`; no change.
- 400-campaign Standard audit (seeds 20261219-20261222): 59/400 clears
  (14.75%), 4596/4937 battle wins (93.09%), 341 losses, 12.01 average rounds;
  Elite 201/1008 (19.9%), Boss 42/807 (5.2%), `c4` Fangmaster Vex 110/172
  (64.0%) vs 109/172 (63.4%) at Decay 3. Overall clears move from 57 to 59
  because the shorter protection changes later route paths.

### Checks

- `test_battle_engine.gd` 156/156, `test_content.gd` 24/24,
  `test_keyword_symbols.gd` 19/19.
- `python3 godot/tools/checks/run_checks.py --tests` passed: 434/434 tests,
  changed-line coverage 92.5% (target 80%).

## 15. Boss rotation follow-up (this pass)

Request: after Decay 1 still left Vex at 110/172 (64.0%) losses on `c4`, have
the next act's boss replace Vex on `c4`, move the final boss up one act, and make
Vex the final boss.

### Changes

- `godot/data/campaign.json`: `c4` now fields Ember Colossus as its default
  choice with the seeded 12-candidate War/mixed pool (7 guards, 4 items capped
  at level 1/cost 3/score 210), `flamewave` "Molten Core" and `ELITE — Furnace
  of War`; Lazydragon stays as the alternate choice. `e5` receives Shadow
  Sovereign's fixed 9M+3I deck (no scripted power, `BOSS — The Road Ends`, no
  `final`). `s4` receives Fangmaster Vex's fixed 11M+5I deck (Aeon L4 plus five
  reserved Fortune items), `plunder` "Plunder", `FINAL BOSS — The Road Ends`,
  and keeps `final: true`. Node names, types and `hp`/`exp` stay unchanged.
- Tests: `test_campaign_encounters.gd` checks Vex's final encounter, Shadow
  Sovereign on `e5`, Ember Colossus's pool on `c4`, elite deck reservation on
  `s4`, seeded choices and dossier entries; `test_campaign_session.gd` probes
  pool nodes without `bossChoices` so `c4`'s base pool is tested instead of its
  Lazydragon boss deck; `test_campaign_factions.gd` checks the `c4` Flame Wave
  route note and Act IV dossier names.
- Docs: `GAME_DESIGN.md` §9.1, `CARD_DESIGN.md`, `PVE_ROGUELITE_PLAN.md`,
  `godot/README.md`, `CHANGELOG.md`.

### Notes

- 400-campaign Standard audit (seeds 20261219-20261222): 32/400 clears (8.00%),
  5079/5447 battle wins (93.24%), 368 losses, 12.44 average rounds; Elite
  143/1092 (13.1%), Boss 102/949 (10.7%). `c4` Ember Colossus 30/172 (17.4%) /
  Lazydragon 4/164 (2.4%) vs Vex 110/172 (64.0%) before; `e5` Shadow Sovereign
  36/194 (18.6%); `s4` Fangmaster Vex 50/82 (61.0%).
- The rotation removes the Act II wall, but Vex as the `s4` final boss is now the
  main gate and overall clears fall from 59/400 to 32/400. A follow-up could tune
  Vex's final deck or Plunder if the clear rate is too low.
- Fortune True Power benchmark and cards are unchanged.

### Checks

- `test_campaign_encounters.gd` 22/22, `test_campaign_session.gd` 47/47,
  `test_campaign_factions.gd` 36/36.
- `python3 godot/tools/checks/run_checks.py --tests` passed: 434/434 tests,
  36,493 asserts, changed-line coverage 504/545 = 92.5% (target 80%).

## 16. Lazydragon c4 buff and Fangmaster Vex card probe (this pass)

Request: buff Lazydragon on `c4` to stats similar to Ember Colossus, and
identify which cards make Fangmaster Vex difficult to beat.

### Changes

- `godot/data/campaign.json`: Lazydragon `bossDeck` changes
  `supportValueBudget` 700 -> 800, `maxMonsters` 8 -> 7, and `items` []
  -> [22018, 22021, 26029, 32024] (Light Tiara, Captains Shield, neutral
  Wooden Bracers, Crossbow; all level 1, cost <= 3, score <= 210). The fixed
  core (Lazydragon `120094`, Tux Shooter `120043`, Notarat `120033`), support
  list and `plunder` "Hoard Toll" stay unchanged. Cap 7 plus budget 800 fills
  all four support slots, so every Lazydragon deck is 7 creatures + 4 items,
  matching Ember Colossus's seeded pool shape (7 guards + 4 items).
- Tests: `test_campaign_encounters.gd` adds
  `test_c4_lazydragon_matches_ember_deck_shape`, including the invariant that the
  four highest support scores fit the budget (so four supports always fill), and
  pins the dossier deck summary (max 7 creatures, budget 800, 4 items); the
  generic pool item-kind check skips `bossChoices` nodes because their fixed
  items are validated by the boss-deck test against the resolved deck.
- Docs: `GAME_DESIGN.md` §9.1, `CARD_DESIGN.md`, `PVE_ROGUELITE_PLAN.md`,
  `godot/README.md`, `CHANGELOG.md`.
- No Vex card data changed.

### Notes

- 400-campaign Standard audit (seeds 20261219-20261222): 30/400 clears
  (7.50%), 4983/5353 battle wins (93.09%), 370 losses, 12.43 average rounds;
  Elite 150/1076 (13.9%), Boss 102/926 (11.0%). `c4` Ember Colossus 30/172
  (17.4%) is unchanged; `c4` Lazydragon rises from 4/164 (2.4%) to 19/164
  (11.6%), combined `c4` 49/336 (14.6%); `s4` Fangmaster Vex 51/81 (63.0%);
  `e5` Shadow Sovereign 35/187 (18.7%). The first item pass (Light Tiara,
  Pendant of Courage, Crossbow, Shield) gave Lazydragon 16/164 (9.8%); the final
  Rally-heavy set gives 19/164 (11.6%). Clears dip from 32 to 30 because more
  runs stop at the harder `c4`.
- Vex card probe (100 games per variant: 20 seeds vs the five fixed 7M+7I
  benchmark decks, Vex always enemy with `plunder`): base 81/100 (81.0%).
  Removal deltas: all five items -31.0 (50.0%); Aeon L4 `150154` -28.0 (53.0%);
  Dust Maiden `120023` x2 -34.0 (47.0%); Tux Shooter `120043` x2 -13.0 (68.0%);
  Notarat `120033` x2 -9.0 (72.0%); one copy of each four 2-cost core cards
  -32.0 (49.0%); Molten Crossbow `320301` -9.0 (72.0%); Crossbow `320242` -8.0
  (73.0%); Short Bow `320022` -7.0 (74.0%); Leezard `120053` -7.0 (74.0%);
  Abobinable `120061` -8.0 (73.0%); Rock Armor `220252` -5.0 (76.0%); Shield
  `220172` -4.0 (77.0%); Flying Carpet `120103` x2 -4.0 (77.0%); no `plunder`
  -10.0 (71.0%). With 100 games per variant each result has about +/-4 points
  of sampling noise; the fixed benchmark decks differ from late-campaign player
  decks, so treat deltas as guidance. The largest drivers are Aeon, the pair of
  Dust Maidens, the item package and the four cheap 2-cost core cards, plus
  Plunder; Shield and Rock Armor are smaller after their Decay 1 change.

### Checks

- `test_campaign_encounters.gd` 23/23, `test_campaign_session.gd` 47/47,
  `test_campaign_factions.gd` 36/36.
- `python3 godot/tools/checks/run_checks.py --tests` passed: 435/435 tests,
  36,622 asserts, changed-line coverage 504/545 = 92.5% (target 80.0%).

## 17. Rally/Demoralize action-time, Disease delay, and heal-cleanse (this pass)

Request: make Rally and Demoralize activate when their side's action time (attack
phase) arrives, so a newly played 3-Melee unit attacks before enemy Demoralize
applies and is only demoralized after the enemy attacks. Disease must not remove
active Demoralize at once; it blocks Demoralize while the source is Diseased unless
healed. Heal/Heal All must affect Disease first, then HP.

### Changes

- `battle_status_system.gd`:
  - `prepare_attack_auras` clears and recomputes `antimagicd`/`charged`/`cautious`
    (`Model.PHASE_AURAS`) for both sides each attack phase, but clears `rallied`
    only from the attacking side's units and `demoralized` only from the defending
    side's units, then applies the attacking side's Rally/Demoralize through
    `_apply_side_auras`. Defending side Rally/Demoralize effects stay until that
    side's next attack phase.
  - Active `demoralized` entries record `"sources": {slot_instance_id: value}` when
    Demoralize activates, so units deployed after the source side's last attack
    stay clean until that side attacks again.
  - `refresh_demoralize_from(source_actor)` filters each target's recorded sources
    to living sources that still have `demoralize`, then recomputes the max or
    clears the status. It runs when a source is killed, unsummoned, sacrificed or
    loses its item (armor break, Destroy, Disarm, decay or replacement); hooks are
    in `battle_combat_resolver.gd`, `battle_deployment_system.gd` and
    `battle_engine.gd`. Disease does not call it: an active contribution stays
    until the source side's next attack phase.
  - `_apply_side_auras` skips Demoralize while the source is Diseased.
    `apply_disease` only applies Diseased for 2 rounds. `clear_disease_for_heal`
    removes Disease from a healable slot so Heal/Heal All can apply to Disease
    before HP.
- `battle_combat_resolver.gd`: `heal_slot` clears Disease first through
  `clear_disease_for_heal`, emits a `status_clear` event, then restores HP with the
  heal's full value (a full-HP Diseased unit is cured; Unhealable blocks both).
- `battle_ai.gd`: `_ai_heal_value` values missing HP and curing Disease, with an
  extra bonus for a Diseased Demoralize source, so enemy AI heals before attacking.
- `battle_event_animator.gd`: handles `status_clear` by removing the status icon
  immediately and showing CURED.
- `battle_model.gd`: added `PHASE_AURAS`; noted the Demoralize source map in the
  `status_map` comment.
- Keyword popup text (`keyword_symbols.gd`) and docs (`GAME_DESIGN.md` §5/§7,
  `ARCHITECTURE.md`, `CARD_DESIGN.md`, `EFFECT_COST_DESIGN.md`, `CHANGELOG.md`)
  updated.
- Tests: `test_battle_engine.gd` keeps the new Rally timing, fresh-unit and
  source-removal tests and covers Disease keeping active Demoralize, multiple
  Disease sources with removal, blocking at the next enemy phase, a healed source
  reactivating, Heal/Heal All Disease-first HP restore, Unhealable, `status_clear`
  events, and enemy AI healing then activating Demoralize in the same turn.
  `test_keyword_symbols.gd` checks the updated Disease/Heal text;
  `test_battle_presenter.gd` covers the immediate `status_clear` icon removal.

### Checks

- `test_battle_engine.gd` 166/166 (1,042 asserts); `test_keyword_symbols.gd`
  19/19 (489 asserts); `test_battle_presenter.gd` status_clear test 1/1.
- Campaign smoke (`campaign_sim.gd --mode smoke --runs 1`): 5/5 campaigns cleared,
  95/95 battles won, 0 losses, 262 rounds.
- `python3 godot/tools/checks/run_checks.py --tests`: 446/446 tests, 36,714 asserts,
  changed-line coverage 603/646 = 93.3% (target 80.0%); duplication and sanity
  checks passed. `battle_event_animator.gd` changed-line coverage 16/16 = 100.0%.

## 18. Boarlord regular / Hollow King–Verdant boss swap

Request: Boarlord Gruff felt too weak for an elite, Hollow King was too easy as
the Act II boss, and Verdant Tyrant needed its pass rate lowered. Move Boarlord
back to regular play, move Hollow King to Act I and buff it until about 95% pass,
and buff Verdant until only about 90% pass.

### Changes

- `godot/data/campaign.json`: `w4` is now a `skirmish` with the Boarlord Gruff
  fixed 8M+0I deck and no `power` (`muster` removed); its node name/icon and
  hp/exp stay unchanged. `w5` is the Act I boss Hollow King with the fixed
  8M+0I all-level-4 Fortune deck (`120134, 120074, 120064, 120104, 120054,
  120044, 120014, 120024`; 61 HP), no power and `BOSS — His Hunger Unending`.
  `c5` is the Act II boss Verdant Tyrant with `overgrowth`, `BOSS — Warden of
  the Woods` and the fixed 8M+3I deck (`140024, 150184, 140034, 140044,
  140154, 140174, 140164, 140184, 240272, 340292, 340232`). Act I has no elite.
- Tests: `test_campaign_encounters.gd` adds a direct `w4` regression test
  (skirmish type, fixed Boarlord deck, no pool, no scripted power), retargets
  the retry/power test to c5, covers `w5` Hollow King's fixed Fortune deck and
  `c5` Verdant Tyrant's fixed deck + Overgrowth, uses `w5` for power-free boss
  tier checks and `c5` for the tier 5 Overgrowth round shift, drops `w5` from
  the mixed-roster core map, and updates dossier data. `test_campaign_factions.gd` moves the tier-5
  Overgrowth route note to c5 and updates the Act I dossier UI test (1 option,
  no ELITE group, Hollow King title, `NO SCRIPTED POWER`, 8 creatures + 0 items).
- Docs: `GAME_DESIGN.md` §9.1, `CHANGELOG.md`, `PVE_ROGUELITE_PLAN.md`,
  `TO_UPDATE_LIST.md` §18.

### Result (400-campaign Standard audit, seeds 20261219-20261222)

| Metric | Value |
|---|---:|
| Clears | 42/400 (10.50%) |
| Battle wins | 5014/5372 (93.34%) |
| Losses | 358 |
| Avg rounds per battle | 12.04 |
| Elite losses | 135/700 (19.3%) |
| Boss losses | 122/944 (12.9%) |
| `w4` Boarlord Gruff (regular) | 7/386 (1.8% loss = 98.2% pass) |
| `w5` Hollow King (target 95% pass) | 14/379 (3.7% loss = 96.3% pass) |
| `c5` Verdant Tyrant (target 90% pass) | 34/303 (11.2% loss = 88.8% pass) |

Tuning trail: Hollow King's early item buffs (Light Tiara `22018`, then Plain
Clothes `22011`) pushed seed 20261219 to 7-8/95 losses, too hard; upgrading
Griffin `120133` -> `120134` alone gave 8/379 losses (97.9% pass) over 4 seeds;
upgrading Ninjafox `120073` -> `120074` as well landed at the final row. Verdant
Tyrant's level-4 roster plus Nature items held near the 90% pass target.

### Checks

- Focused: `test_campaign_encounters.gd` 25/25 (13,140 asserts);
  `test_campaign_factions.gd` boss-dossier 2/2, difficulty/route 1/1.
- `python3 godot/tools/checks/run_checks.py --tests`: 448/448 tests, 36,751
  asserts, changed-line coverage 605/646 = 93.7% (target 80.0%), duplication
  and sanity checks passed.

## 19. Random same-faction draft probe

Request: test "randomly picking cards in your same faction that you already
have" to see if it is a viable strategy. If random picks win easily, either
the draft design has an issue or enemies are too weak.

### Changes

- `godot/tests/simulations/campaign_sim.gd`: added `--draft random`, a seeded
  policy that picks uniformly from legal cards on the tabs of the starter
  factions (primary + partner for duo; primary only with `--probe mono-draft`,
  and solo automatically). Duplicate cards across tabs are deduped and no
  score is used.
- `godot/README.md`: documented the new draft mode.
- `godot/docs/PVE_ROGUELITE_PLAN.md`: recorded the probe results. No card,
  enemy, or draft data changed.

### Result (400-campaign Standard audit, seeds 20261219-20261222)

| Draft policy | Clears | Battle wins | Losses | Avg rounds | `w5` loss | `c5` loss | `e5` loss | `s4` loss |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Best-score pick, all 5 tabs | 42/400 (10.50%) | 5014/5372 (93.34%) | 358 | 12.04 | 14/379 (3.7%) | 34/303 (11.2%) | 33/179 (18.4%) | 41/83 (49.4%) |
| Random, starter factions (primary + partner) | 9/400 (2.25%) | 3503/3894 (89.96%) | 391 | 10.95 | 71/349 (20.3%) | 35/182 (19.2%) | 24/76 (31.6%) | 12/21 (57.1%) |
| Random, primary faction only (`--probe mono-draft`) | 12/400 (3.00%) | 3492/3880 (90.00%) | 388 | 10.84 | 72/354 (20.3%) | 38/174 (21.8%) | 30/81 (37.0%) | 7/19 (36.8%) |

### Decision

No balance change. Random same-faction picks clear far fewer campaigns, win
fewer battles, and lose much more often at `w5` and `c5` than best-score picks.
Random decks still win about 90% of individual fights, so the campaign gate is
the elite/boss wall. Best-score picks over all five tabs remain far stronger;
this probe does not separate card score from tab breadth as the cause.

### Checks

- `campaign_sim.gd --mode smoke --faction all --runs 1 --draft random`: 5/5
  campaigns cleared, 95/95 battles won, 0 losses; the same with `--duo solo`.
- Full 400-campaign audits above for `--draft random` and
  `--draft random --probe mono-draft`; each exits 1 because the bot stops at
  campaign losses, as expected.
- Static `python3 godot/tools/checks/run_checks.py`: 128 source files scanned,
  duplication and Godot sanity checks passed.
- `python3 godot/tools/checks/run_checks.py --tests`: 448/448 tests, 36,751
  asserts, changed-line coverage 605/646 = 93.7% (target 80.0%), duplication
  and sanity checks passed.

## 20. W4 Vanguard elite and W5 seeded boss choices

Request: move Boarlord into the W5 seed of possible bosses and buff until the
average win rate is below 95%, and make sure W4 is below 85% pass.

### Changes

- `godot/data/campaign.json`: `w4` is an `elite` again ("Boarlord's Camp",
  icon 🛡️, hp 30, exp 22) led by Boarlord's Vanguard with a fixed all-level-4
  8M+0I deck (`140014, 140024, 140024, 140044, 140054, 140074, 140104,
  150184`) and `muster`. `w5` keeps The Heartroot and adds `bossChoices`:
  Hollow King (fixed 8M Fortune deck plus Fortune armor Monk Armor `22011`,
  no power) and Boarlord Gruff (`BOSS — Lord of the War-Camp`, fixed
  all-level-4 8M deck plus Nature armor Plain Clothes `240011`, power
  `muster`). `w5` has no pool and no top-level power.
- Tests: `test_campaign_encounters.gd` replaces the w5 single-boss and w4
  skirmish tests with w5 two-choice fixed deck/Muster checks and w4 Vanguard
  elite checks; extends seeded choice, tier-modifier (Muster shift and
  Boarlord/Hollow King tier checks), and dossier coverage; `test_campaign_session.gd`
  counts fixed choice items in equipment reachability; `test_campaign_factions.gd`
  updates the Act I dossier UI for one elite and two boss options.
- Docs: `GAME_DESIGN.md` §9.1, `CHANGELOG.md`,
  `godot/docs/PVE_ROGUELITE_PLAN.md`, `TO_UPDATE_LIST.md` section 20.

### Result (400-campaign Standard audit, seeds 20261219-20261222)

| Metric | Before | After |
|---|---:|---:|
| Clears | 42/400 (10.50%) | 33/400 (8.25%) |
| Battle wins | 5014/5372 (93.34%) | 4284/4651 (92.11%) |
| Losses | 358 | 367 |
| Avg rounds per battle | 12.04 | 12.21 |
| Elite tier | 135/700 (19.3%) | 175/951 (18.4%) |
| Boss tier | 122/944 (12.9%) | 115/776 (14.8%) |
| `w4` | Boarlord regular 7/386 (1.8% loss = 98.2% pass) | Boarlord's Vanguard 73/386 (18.9% loss = 81.1% pass) |
| `w5` Hollow King | 14/379 (3.7% loss = 96.3% pass) | 8/151 (5.3% loss = 94.7% pass) |
| `w5` Boarlord Gruff | — | 19/162 (11.7% loss = 88.3% pass) |
| `w5` average | 14/379 (3.7% loss = 96.3% pass) | 27/313 (8.6% loss = 91.4% pass) |

Both targets pass: W4 pass is 81.1% (below 85%), and W5 average win is 91.4%
(below 95%; both boss options are also individually below 95% pass). Overall
clears fall from 42 to 33 because Act I now has an elite and a harder boss pool.

Tuning trail (seed 20261219, 100 campaigns): W4 with the all-level-4 8M deck,
`muster` and three strong Nature items lost 60/96 (62.5%); without items it
lost 22/96 (22.9%) and landed at 18.9% over 400. W5 Boarlord Gruff with three
strong items lost 9/22 (40.9%); without items 2/38 (5.3%); Rock Armor `240252`
7/38 (18.4%); Plain Clothes `240011` 4/38 (10.5%) and 11.7% over 400.
Hollow King adding Monk Armor `22011` went from 14/379 (3.7%) to 2/36 (5.6%)
on seed 20261219 and 5.3% over 400.

### Checks

- Focused: `test_campaign_encounters.gd`, `test_campaign_session.gd`,
  `test_campaign_factions.gd`: 108/108 tests, 27,788 asserts, passed.
- `python3 godot/tools/checks/run_checks.py --tests`: 448/448 tests passed,
  37,253 asserts, changed-line coverage 605/646 (93.7%), static checks passed.
- Static `python3 godot/tools/checks/run_checks.py`: 128 source files scanned,
  duplication and Godot sanity checks passed.
- Full 400-campaign audit logs above; runs exit 1 on lost campaigns, expected.

## 21. Regular skirmish difficulty ramp

Request: make regular battles progress at a smooth rate, from a low floor up
to elite/boss values, so each one feels slightly harder.

### Changes

- `godot/data/campaign.json`: eleven skirmish nodes retuned (details and
  before/after table in `PVE_ROGUELITE_PLAN.md`): `w2` cost band up; `c1`/`c2`
  curated chaos allowlists with 8 monsters and 5 level-3 items; `c3` fixed
  10M+5I all-level-4 Gilded Fang deck; `e1`/`e2` stronger mixed War allowlists
  with 8 monsters and 5 items; `e3` gains a fifth War armor; `s1` draws 8
  monsters; `s2` uses a 15-card balance/chaos L4 allowlist with 5 items.
- Docs updated: `GAME_DESIGN.md` §9.1, `CHANGELOG.md`,
  `godot/docs/PVE_ROGUELITE_PLAN.md`, `godot/README.md`, this section.
  No test assertions were changed; existing roster legality tests cover the
  new allowlists and fixed deck.

### Result (400-campaign Standard audit, seeds 20261219-20261222)

Regular-node loss rates rise from 0.0% at `w1` to 15.0% at `s2`:
`w1` 0/400 (0.0%), `w2` 8/400 (2.0%), `w3` 13/392 (3.3%), `c1` 10/282 (3.5%),
`c2` 14/272 (5.1%), `c3` 20/258 (7.8%), `e1` 14/188 (7.4%), `e2` 19/174
(10.9%), `e3` 18/155 (11.6%), `s1` 11/91 (12.1%), `s2` 12/80 (15.0%).
`c3`/`e1` are level within sampling noise; late skirmishes end just below the
Elite tier. Overall 17/400 campaigns clear (4.25%), 3801/4184 battles won
(90.85%), 383 losses, 13.22 average rounds; Elite 152/822 (18.5%), Boss
92/670 (13.7%).

### Checks

- Focused `test_campaign_encounters.gd`, `test_campaign_session.gd`: 72/72
  tests, 27,836 asserts passed.
- `python3 godot/tools/checks/run_checks.py --tests`: 448/448 tests, 38,553
  asserts, changed-line coverage 612/654 (93.6%), static checks passed.
- Four seed logs (`--seed 20261219..20261222 --runs 20 --mode full --camp
  cycle --stats 1`); each exits 1 on lost campaigns, as expected.

## 22. Regular skirmish 5% floor and 6-15% ladder

Request: use the Balance Lab Python script for parallel tuning instead of
linear campaign runs; buff `w1`+ to at least a 5% loss rate and then 6, 7, 8,
9, 10, 11, 12, 15% (up to 2 percentage points tolerance).

### Changes

- `godot/data/campaign.json`: skirmish-only retune (full before/after table in
  `PVE_ROGUELITE_PLAN.md`): `w1` 8-card Nature L1-L2 allowlist, 8 monsters /
  5 items; `w2` 7/5; `w3` 8/6; `c1` 18-card chaos L4 allowlist; `c2` 9
  monsters; `e1` adds Cat Knight `110144` to an 18-card allowlist; `e3` drops
  Unused Gloves `210072` (16M+4I); `s1` 7 monsters / 2 items. `c3`, `e2`,
  `s2` and all elite/boss data unchanged.
- Tests: `test_campaign_encounters.gd` updates the w1 scout preview totals
  from 5 creatures / 3 items to 8 / 5; the early-limits test stays dynamic.
- Docs updated: `GAME_DESIGN.md` §9.1, `CHANGELOG.md`, `godot/README.md`,
  `godot/docs/PVE_ROGUELITE_PLAN.md`, this section.

### Result (400-campaign Standard audit, seeds 20261219-20261222)

Every step is within 2 percentage points of its target: `w1` 27/400 (6.8%,
floor 5%+), `w2` 24/373 (6.4%, 5%+), `w3` 21/349 (6.0%, 5%+), `c1` 15/254
(5.9%, target 6%), `c2` 17/239 (7.1%, 7%), `c3` 14/222 (6.3%, 8%), `e1`
14/166 (8.4%, 9%), `e2` 18/152 (11.8%, 10%), `e3` 17/134 (12.7%, 11%), `s1`
11/84 (13.1%, 12%), `s2` 12/73 (16.4%, 15%). Overall 17/400 campaigns clear
(4.25%), 3373/3756 battles won (89.80%), 383 losses, 14.09 average rounds;
Elite 118/714 (16.5%), Boss 75/596 (12.6%).

### Checks

- Focused `test_campaign_encounters.gd`, `test_campaign_session.gd`: 72/72
  tests, 28,728 asserts passed.
- `python3 godot/tools/checks/run_checks.py --tests`: 448/448 tests, 39,445
  asserts, changed-line coverage 611/653 (93.6%), static checks passed.
- Four seed logs from the final Balance Lab run (`--seed 20261219..20261222
  --runs 20 --mode full --opening starter --faction all --camp cycle
  --stats 1`); each exits 1 on lost campaigns, as expected.

## 23. Chromatic Hydra post-game boss

Request: implement the Hydra with **Melee 5, Rally 2** and **Immunity**,
summoning minions, noting that Melee 3 / Rally 1 made it too squishy and got it
killed in 2 runs.

### Changes

- `godot/data/cards.json`: add `990001` Chromatic Hydra (100 HP, white, Melee
  5, Rally 2, Immunity, `bossOnly`, enemy pool) and `tok_hydra_war`,
  `tok_hydra_nature`, `tok_hydra_fortune`, `tok_hydra_balance`, `tok_hydra_chaos`
  (2 HP each; War Melee 2 + Reach, Nature Melee 1 + Reach + Thorns 1, Fortune
  Ranged 2, Balance Magic 1 + Shield 1, Chaos Melee 1 + Reach + Disease).
- `godot/data/campaign.json`: add the five token mirrors.
- Art: `tools/art/artgen/monsters.py` + `common.py` map the six new art keys;
  `generate_card_art.py` adds 6 SVGs (191 -> 197 keys).
- Core: `battle_engine.gd` starts the boss on the enemy front slot at persisted
  HP, owns Hydra win (`hydra_slain`) and timeout-loss rules; `battle_encounter_system.gd`
  adds `fire_hydra` (phase one-shots at 75/50/25 HP, color-cycle summons up to
  two, full-brood +1/+1 every two turns, ramped newer summons);
  `battle_combat_resolver.gd` marks boss death; `campaign_session.gd` profile v4
  adds `hydra_hp`/`hydra_clears`, Hydra unlock/availability/encounter/begin/finish
  APIs and `run.hydra_attempted`; `campaign_encounter_builder.gd` builds the
  Hydra encounter; `campaign_run_log.gd` adds a `hydra` event.
- UI: run-end Hydra status and **Challenge Chromatic Hydra** primary action,
  one-attempt message, slain line, profile post-game line, white faction colour,
  Hydra result overlay (`HYDRA SLAIN`, HP left, damage dealt, **Return to
  Shadow Road**, never retry in place), and `main.gd` Hydra flow.
- Balance note: Melee 3 / Rally 1 made the Hydra too squishy and got it killed
  in 2 runs. Using 13 post-Vex winning decks (156 battles/variant), Melee 5 /
  Rally 2 averages 38.8 damage per fight (median 34, range 15-95), 0% one-run
  kills, and 3.16 fights to kill 100 HP (median 3, range 2-5); Melee 3 / Rally
  1 averages 91.2 damage per fight (median 95), 41% one-run kills, and 1.60
  fights (max 2).
- Tests: `test_content.gd` (Hydra cards, tokens, mirrors), `test_battle_engine.gd`
  (start board, persisted HP, Immunity, summons/cap/ramp, phase one-shots,
  boss-death win, timeout loss), `test_campaign_session.gd` (unlock, encounter,
  persistent damage, one attempt per run, slain state, migration, save failure),
  `test_ui_components.gd` (Hydra overlay and white faction),
  `test_campaign_factions.gd` (run-end challenge, status, profile, guards),
  `test_main_scene.gd` (Hydra battle load, timeout loss, kill flow).
- Docs updated: `GAME_DESIGN.md` §8.3/§9.5/§9.8, `UI_DESIGN.md`,
  `PVE_ROGUELITE_PLAN.md`, `CHANGELOG.md`, `godot/README.md`, this section.

### Audit follow-up

- `finish_hydra_battle()` now rejects a slain Hydra (`hydra_hp() <= 0`), so a
  later completed run cannot increment `hydra_clears` again.
- Hydra commit order is run-attempt first, profile second: `run.hydra_attempted`
  is saved before profile damage, and a failed run save leaves HP/attempts
  untouched. A failed profile save rolls the run attempt flag back on disk and
  restores the profile error. Tests cover both failing-run and failing-profile
  paths.
- Unsaved Hydra results now show the damage actually dealt even though profile
  HP stays unchanged, with the `could not be saved` wording; overlay win without
  a save shows VICTORY instead of HYDRA SLAIN.
- Card/builder/run-end copy now says the Hydra starts on the front slot and
  summons up to two heads from round 2, matching the engine cap; at 1 head the
  status says `1 head remains`.
- `main.gd` uses `engine.hydra_damage_dealt()` instead of recomputing damage.

### Checks

- Focused content/engine/campaign/UI tests: 316 tests run, plus Hydra-focused
  `test_campaign_session.gd` 3/3, `test_ui_components.gd` 1/1,
  `test_main_scene.gd` 3/3 and `test_campaign_factions.gd` 1/1 after the audit
  fixes.
- `python3 godot/tools/checks/run_checks.py --tests`: 467/467 tests, 40,008
  asserts passed; changed-line coverage 1148/1227 (93.6%); static checks
  passed.
- An interrupted first full-gate run left the test user setting
  `playback_settings.cfg` at `ui_scale=130`; restoring it to 100 (isolated
  test user data, not a repo file) fixed the 130%-scale layout/click failures
  in the rerun. `test_campaign_encounters.gd` card count updated 1316 -> 1322
  for the six new cards.

## 24. Shadow Road UI fixes, branching routes, Forge camp, reserve rules, goals and balance (this pass)

Request: fix three manual-play UI defects with regression tests, add branching
routes, add a useful camp reward, keep stored cards out of deck limits with
reserve swaps, add permanent goals, and fix balance on fixed seeds.

### Changes

- **Branching routes:** `godot/data/campaign.json` adds one `branch` alternate
  node to each of seven skirmish steps (`w2b`, `w3b`, `c2b`, `c3b`, `e2b`, `e3b`,
  `s2b`; 19 main steps, `all_nodes()` = 26). Alternates reuse prior tuned pools
  and hp/exp budgets. `campaign_session.gd` adds `all_nodes()`, `node_options()`,
  `chosen_route_node_id(step)`, `choose_route_node(id)` and saves `run.route_path`;
  `current_node()` resolves saved picks for preview, scout, battle and retry.
  `campaign_route_screen.gd` adds `PATH FORK` pills (`route_option` meta), swaps
  the active map seal and resets focus to **Enter encounter** on a pick; fork
  steps use body separation 6 to stay inside the 900px window.
- **Forge camp:** `CAMP_OPTION_FORGE = "forge"` and phase `"forge"`; one owned
  creature, equip or armor with positive HP (deck or reserve, once per card) gets
  `run.card_upgrades[id] = 1`. All copies gain +2 HP and cost 1 less in later
  battles (`FORGED_HP_BONUS = 2`, `FORGED_COST_DISCOUNT = 1`), applied by
  `BattleEngine._forged_card_def` through `player_upgrades` and shown by
  `card_for_display`/campaign card grids. New `campaign_forge_screen.gd`; camp
  screen is a 2x2 grid with Rest, Recruit, Crystal and Forge (camp card panel
  460x178). Forge starts at +1 HP; +2 HP and cost -1 with a highest-cost bot pick
  makes it useful (seed 20261224, `--route seeded --camp forge --runs 10`: 2/50
  clears, 4.0%, 418/466 wins 89.7%). Crystal camp boon rises from +1 to +2
  (`CAMP_CRYSTAL_GAIN = 2`); `CAMP_CYCLE` is now `["forge", "crystal", "recruit"]`
  so the three camps use Forge, Crystal and Recruit (Rest stays selectable via
  `--camp rest` and the camp screen). `choose_camp_option("forge")` falls back to
  the Crystal reward when no owned card is eligible.
- **Reserve rules:** `can_add_recruit(id)` only checks that the card exists, so
  starter-mode draft offers never disable; recruits overflow to `run.reserve`
  when the pile reaches `deck_editor_limit(pile)` (15 starter, 12 pack). Draft
  screen has one compact gold deck/reserve line with the reserve swap hint and
  body separation 3; remove screen lists `collection_card_ids()` and removes
  reserve copies; deck editor swaps deck/reserve cards with the cap unchanged.
- **Permanent goals:** `PROFILE_VERSION = 5` adds `faction_clears` (recorded once
  per clear for the primary faction, cleaned on load; versions 1-4 migrate).
  Six goals/titles (`permanent_goals`, `completed_goal_count`, `profile_title`):
  First Light/Road Walker, Road Regular (3 clears), Tier Climber (Tier 1+ clear),
  Five Banners/Five-Banner Champion (all five factions), Collector (100 cards),
  Hydra Slayer; all six gives "Legend of the Shadow Road", default "Wanderer".
  `campaign_profile_screen.gd` shows `WARBAND TITLE` and a 3x2 goal grid; history
  scroll max 230.
- **UI defects:** `godot/project.godot` sets `window/subwindows/embed_subwindows=true`;
  `card_detail_popup.gd` `dismiss`, campaign popup/menu cleanup and `main.gd`
  release focus and hide before freeing popups; `battle_playback.gd` updates the
  hand through `hud.set_hand` before the deploy animation; `campaign_menu.gd`
  `_retry` releases focus, resets pending keys and focuses the route primary.
  Regression tests: first real click after closing deck/detail popups, hand slot
  cleared while deploy playback is busy, Enter right after a mouse Retry.
  Audit follow-ups: View deck left-click details use `card_for_display` so forged
  stats match the card face; the route map rebuilds cleared seals and names from
  `chosen_route_node_id(step)` so earlier branches stay visible; dead duplicated
  Forge fallback in `card_scroll_grid` removed; empty Forge falls back to Crystal
  in the session with a test.
- **Simulator and CI:** `campaign_sim.gd` adds `--route first|seeded|alternate`,
  `--camp forge`, `--min-clear N` (percent gate; losses count; exit 0 only when
  reached), per-faction clear lines and save checks for `route_path`/
  `card_upgrades`. Workflow adds an alternate+forge smoke run and a fixed-seed
  full gate step. Docs updated: README, GAME_DESIGN, UI_DESIGN, ARCHITECTURE,
  PVE_ROGUELITE_PLAN, CHANGELOG.

### Fixed-seed balance

- Balance change: Crystal camp boon +1 -> +2 (`CAMP_CRYSTAL_GAIN`), Forge camp
  +2 HP and -1 cost on one owned card, and simulator cycle order Forge, Crystal,
  Recruit (Rest explicit option). Forge policy stays 2/50 (4.0%) on seed 20261224
  runs 10 (418/466 wins 89.7%). No card or encounter data changed.
- Gate command: `--mode full --opening starter --faction all --runs 10 --seed
  20261219 --route seeded --camp cycle --min-clear 5` -> 4/50 clears (8.0%),
  499/545 wins (91.6%), 46 losses, 7,445 rounds; exit 0. Seed 20261219 route-first
  runs 5 -> 2/25 (8.0%). Before the camp pass, seed 20261219 runs 20 route-first
  was 0/100 clears (771/871 wins 88.5%), and the pre-pass 400-campaign audit was
  17/400 (4.25%). README, PVE plan, CHANGELOG and CI gate now record the new
  seed-20261219 result.

### Checks

- Focused after audit fixes: crystal/forge/empty-forge unit tests, camp UI test,
  forged View deck detail check, route map branch-history test and route fork test
  pass; `test_campaign_encounters.gd` 25/25 earlier.
- Static `python3 godot/tools/checks/run_checks.py`: 130 source files, duplication
  check passed, Godot sanity checks passed.
- Full gate `python3 godot/tools/checks/run_checks.py --tests`: 476/476 tests,
  40,418 asserts, 21 scripts, all passed; changed-line coverage 1502/1605
  (93.6%, target 80.0%); static checks passed. Isolated test user setting stayed
  at `ui_scale=100`.

## 25. Inactive keyword cleanup, unused power removal and design archive (this pass)

Request: list the inactive keywords, delete unused powers, and keep an archive
design note that says why Crystal Drain and similar designs were too broken.

### Inactive and unused findings

- `KeywordSymbols.INACTIVE` listed `cleave` and `flying`.
- `KeywordSymbols.STATUS_INFO` had inactive status `painted` ("Not active in
  battles yet.").
- Zero cards in `godot/data/cards.json` used `cleave`, `flying`, `draft`,
  `chance`, `entangle` or `swap`.
- Engine code also accepted hidden consume alias `armor` (not in `KNOWN_POWERS`,
  zero cards; `boost` is the live armor-gain power).
- `drain_crystal` is live on 35 card entries (11 player entries), so it stays.
  The archive records why the unbounded or enemy-crystal-drain version is too
  broken to revive and why the live power is capped at +1 on a kill.

### Changes

- `battle_content.gd`: `KNOWN_POWERS` drops the six retired names (40 remain,
  exactly the 40 names used by cards).
- `keyword_symbols.gd`: removed retired `KEYWORDS` rows, `entangled` and
  `painted` statuses, removed `INACTIVE`, and trimmed `CONSUME_ONLY` and
  `NON_SCALING`; `keyword_icon_drawer.gd` removes their icon mappings/branches.
- `battle_model.gd`: removed `ST_ENTANGLED`, `ST_PAINTED` and `can_attack()`.
- `battle_combat_resolver.gd`: removed `chance` damage, `draft` crystal alias,
  consume `swap` (and `swap_front_with_back`) and `armor` consume alias; the
  `swap` event and `fear_swap` stay for the live Fear keyword.
- `battle_status_system.gd`: removed the `entangle` status power.
- `battle_ai.gd`: removed scoring and target rules for retired powers and the
  hidden `armor` alias.
- Tests: removed retired fixture cards and dead tests; keyword/UI/presenter
  tests use live `silenced` status; added
  `test_every_known_power_is_used_by_a_card` and
  `test_validation_rejects_retired_power_names`.
- New `godot/docs/DESIGN_ARCHIVE.md` lists removed powers, rejected too-broken
  designs (Crystal Drain, random burst, hard lock, random shuffle) and parked
  potential designs. Updated `CARD_DESIGN.md`, `GAME_DESIGN.md`,
  `EFFECT_COST_DESIGN.md`, README docs lists and `CHANGELOG.md`.
- Audit follow-up: `BattleStatusSystem.apply_status_power` drops the dead
  `value`/`caster_actor` parameters; stale Entangle/chance mentions removed
  from `ARCHITECTURE.md`, `UI_DESIGN.md` and the animator comment; added
  `test_retired_powers_and_statuses_are_absent_from_all_metadata`.

### Checks

- Focused: `test_battle_engine.gd` 167/167, `test_content.gd` 26/26,
  `test_keyword_symbols.gd` 20/20 after the audit follow-up,
  `test_battle_presenter.gd` 25/25.
- Static `python3 godot/tools/checks/run_checks.py`: 130 source files, duplication
  check passed, Godot sanity checks passed.
- Full gate `python3 godot/tools/checks/run_checks.py --tests`: 475/475 tests,
  40,429 asserts, 21 scripts, all passed; changed-line coverage 1509/1612
  (93.6%, target 80.0%); static checks passed. Isolated test user setting stayed
  at `ui_scale=100`.
- Metadata counts: `KNOWN_POWERS` 40 == `KEYWORDS` 40 == powers used by cards 40;
  `STATUS_INFO` 7 live statuses. Zero inactive keywords and zero unused powers
  remain.
