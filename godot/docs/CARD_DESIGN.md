# Card Design Rules — Monster Battle CCG

How the card pools are built, what "balanced" means here, and which rules
the tests enforce. The single source of truth is `godot/data/cards.json`;
edit that file directly.

Tools:

- `godot/data/cards.json` — the single canonical card database (454 player
  cards, 862 enemy cards), each card tagged with its `pool`.
- `python3 godot/tools/checks/effect_cost_audit.py` — reports effective crystal
  costs and over/under-budget cards from `godot/data/effect_costs.json`.
  Shared cost math lives in `godot/tools/checks/effect_cost.py` (also defines
  `upgrade_cost`).
- `godot/tests/unit/test_content.gd::test_player_pool_design_rules` and
  `::test_effect_cost_table_and_binary_cost_text` — enforce the rules and
  cost checks on the committed JSON in CI. `::test_all_non_consume_cards_use_active_keywords`
  keeps consume-only keywords out of every non-consume card, and
  `::test_every_known_power_is_used_by_a_card` rejects unused or retired powers.
- `godot/docs/EFFECT_COST_DESIGN.md` — the effect price table, chassis
  values, dynamic-upgrade formula, and audit decisions.
- `godot/docs/DESIGN_ARCHIVE.md` — retired powers, rejected too-broken designs
  (including Crystal Drain) and parked potential designs.
- `godot/docs/FINISHER_DESIGN.md` — crystal-economy probe, why the player
  finisher tier is cost 6 (not 7), and the implemented per-faction 6-cost
  finishers with their distinct stat spreads.

## The design principles

These came out of the design review (user requirements and the original
faction identity and balance audit documents):

1. **Rarity buys complexity, never raw power.** A `rarity`/`epic` card is
   never a bigger number than a `normal`/`rare` card at the same cost — it
   carries an extra keyword instead (rarity/epic always have ≥ 2 effects;
   normal/rare usually have 1).
2. **No card is strictly better than another** at the same or lower cost.
   "Strictly better" = chassis (hp/attack/durability) ≥ **and** effect set
   ⊇, with something strictly greater (including the cost itself: an
   identical cheaper card still counts). This kills the old ladder smell
   where a higher tier was the same card with bigger numbers.
3. **Every player card is unique and has its own role** — no two cards in
   a faction share chassis, cost and effects (clones are violations).
4. **Faction color is the rule system.** Each faction only rolls keywords
   its own cards already use (see the data-derived faction keyword pools),
   so decks read as colors. Cross-color
   comparisons are identity comparisons, not pick-abilities — enforced
   rules stop at same-faction plus neutral.
5. **Text must be real.** Every non-consume card (player and enemy) only
   carries keywords the engine can resolve for its card type. `heal`,
   `heal_all`, `silence`, `damage*`, `destroy`, `unsummon` and `disease_all`
   only resolve on the **consume** path. Disease is live: Diseased units
   get -1 Melee, Ranged and Magic strength for 2 rounds and cannot activate
   Demoralize while Diseased (active Demoralize stays). Heal and Heal All remove
   Disease first, then heal HP (`immunity` blocks Disease; `unhealable` blocks
   the heal and its Disease cleanse). Player units/equipment never carry consume-only keywords
   (`REAL_PASSIVES` whitelist). The old inactive keywords (`cleave`, `flying`),
   unused powers (`draft`, `chance`, `entangle`, `swap`) and the hidden `armor`
   alias were removed on 2026-12-24; see `DESIGN_ARCHIVE.md`.
6. **Enemies and bosses may break the balance rules.** Enemy cards stay
   outside the player dominance, clone, rarity-floor, kit and cost checks,
   so encounters can be unfair. Their keywords must still be active on the
   card's own type.
7. **Monster keywords use fixed outcomes, not coin flips.** Counter returns
   half the melee hit (rounded up); Thrash hits the front-most back-row
   unit; Aggro ties go to the first eligible unit in slot order. Enemy
   cards are upgraded copies of player cards, so both sides use the same
   deterministic rules. Armor no longer has a chance to block ranged hits;
   armor always absorbs ranged damage normally. The old `chance` consume
   keyword was removed and archived in `DESIGN_ARCHIVE.md`. Battle randomness
   outside card effects is limited to seeded deck draws and enemy pool draws
   (see Randomness decisions).

## The two pools

| File | Contents |
|---|---|
| `godot/data/cards.json` | single canonical database: 454 `pool: "player"` cards (level 1; 112 monsters, 327 equipment, 15 consumes) and 862 `pool: "enemy"` cards (289 monsters, 280 equips, 293 armors: 285 monsters at levels 2–4, three scripted level-1 tokens, the level-1 `flags: 0` Triglodite Brute, 35 plain armors with durability but no powers, and the level-1 `flags: 0` Vibranium Armor) |

- `flags=0` cards — Triglodite Brute `119001` and Vibranium Armor `21901` —
  are the designed rule-breakers from the original balance audit: glass cannon
  and dur-99 armor. They stay out of the player pool and out of random enemy
  pools. (Gerbip king `149018`, the old level-8 rule-breaker, was removed with
  the other level 5–8 monsters on 2026-12-22.)
- The loader (`content_loader.gd::load_game_content`) reads `cards.json`
  into one id → card dictionary. Every card carries its `pool`, and
  `BattleContent.validate_content` rejects any player deck that references
  an enemy-pool card.
- Tokens (`tok_sapling`, `tok_whelp`, `tok_wraith`) are enemy-pool, carry
  `token: true`, and are skipped by random enemy pools; the engine summons
  them by id.
- **Neutral draft offers:** all 60 neutral `all` armor and equip cards can
  enter a player deck through the recruit draft. Every fifth draft (run
  nodes 3, 8, 13 and 18) one shared neutral gear card fills the third
  offer on every faction tab; the seed only picks which neutral card. The
  two-copy deck limit still applies, and the draft screen marks it
  `NEUTRAL GEAR AVAILABLE`. Neutral consume cards stay out of the draft.
- **Enemy card availability:** enemy cards stay enemy-only. Every enemy card
  is a scripted token, a `flags: 0` boss/rule-breaker, or a level 2–4
  upgraded copy of an existing player card. None were added to the player
  pool in the 2026-12-19 pass: they would duplicate names and break the
  level-1 player balance rules. Player decks still reject enemy-pool cards.
  Enemy copies of Red Dragon, Blue Dragon, Lazydragon and Archmage are
  `bossOnly` boss cards (levels 2–4); their level-1 player copies stay in the
  player pool. Three level-4 enemy monsters (`110074` Hexed Admiral, `110194`
  Eagle Archer, `150154` Aeon) and six enemy equipment cards (Shield `220172`,
  Rock Armor `220252`, Short Bow `320022`, Crossbow `320242`, Molten Crossbow
  `320301`, Staff of Flight `350252`) are `elite`-reserved: random pools and
  boss support/item draws skip them, while authored elite and final-boss content
  uses them (`s4` final boss Vex includes Aeon L4 and the five reserved Fortune
  items; `e4` elites field the L4 eagles; s3 Blue Dragon fields Staff of
  Flight). The equipment
  marks come from the equal-cost 5M+5I swap pass (section 10 of
  `TO_UPDATE_LIST.md`). The L4 admiral is
  now the Hexed Admiral commander, and two enemy-only unit keywords exist:
  `hexed` (magic attacks deal double damage to the unit before Mshield and
  Reflect reduce it) and `unhealable` (all healing is blocked, including Heal
  and Heal All and their Disease cleanse; Regenerate still saves it from a lethal hit). Both are
  presence-only keywords with value 1 on these two cards only. Shield
  `220172` and Rock Armor `220252` now have no `hp` durability and carry the
  new `decay` value keyword (`Decay 1`, passive): an equipped item counts down
  at the start of its controller's preparation and is destroyed when it
  reaches 0, so Decay 1 protects for one round. `decay` is active only on
  armor/equip cards and equipped units; AI and True Power item scoring do not
  count it as a positive effect. These
  armors remain removable by Destroy/Disarm because those effects now check
  for any attached item (`Slot.has_item()`), not positive durability. The
  enemy-only keywords are not in the player pool or `effect_costs.json`, so
  player cost rules are unchanged.
- **Enemy cleanup:** enemy non-consume cards no longer carry consume-only or
  inactive keywords. This removed 185 phantom power entries from 177 cards.
  Seventeen equipment cards had no stats or usable powers left and were
  deleted; the armor cards affected by the cleanup keep their durability.
  The cleanup does not change any art key, boss card or encounter deck.

### Level 5–8 cleanup and dragon/Archmage bosses (2026-12-22)

The card database had 220 enemy monsters at levels 5–8. They were upgraded
copies of existing names, used by no act (the campaign tops out at level 4;
only `s4` — then Shadow Sovereign, now the `e5` boss — used the level-5
Kingmushrhum `140155`), and 155 of them belonged
to names absent from every campaign pool. Difficulty tiers use cumulative
rule modifiers (`elite_hp`, `boss_hp`, `power_shift`, `start_crystal_delta`,
`skirmish_hp`), not enemy level upgrades, so these cards were dead data and
outliers rather than a usable difficulty tier. They were all deleted:
`cards.json` drops from 1,536 to 1,316 cards (454 player, 862 enemy), and every
card is now level 4 or lower. The Shadow Sovereign encounter (now on `e5`) uses
the level-4 Kingmushrhum `140154`.
Every `art_key` stays because all 220 removed cards shared art with lower-level
copies; `Gerbip king` (`149018`) was the only name that existed only at level 8.

The enemy copies (levels 2–4) of the four boss families Red Dragon, Blue
Dragon, Lazydragon and Archmage are now `bossOnly` (12 cards). They appear as
seeded random elites: Lazydragon joins `c4` with the `plunder` power, Red
Dragon joins `e4` with `bloodlust`, and Blue Dragon and Archmage join `s3` with
`warding`. Their authored boss decks keep fixed cores, supported creature caps
and support budgets, and the player level-1 copies remain draftable. The level-1
Lazydragon `120091`
was removed from the `e1`/`e2`/`c4` enemy pool allowlists and replaced by
Flying Carpet `120103`, because Lazydragon is now a boss encounter only.

On `c4` Lazydragon now matches Ember Colossus's 7-creature + 4-item deck shape:
`supportValueBudget` 800, `maxMonsters` 7 and four level-1 items — Light Tiara
`22018`, Captains Shield `22021`, neutral Wooden Bracers `26029` and Crossbow
`32024`. Its 400-campaign losses rise from 4/164 (2.4%) to 19/164 (11.6%)
against Ember Colossus's 30/172 (17.4%).

### Enemy balance pass (2026-12-19)

Enemy cards stay outside the player dominance, clone, rarity and cost rules,
but their factions were pulled closer together:

- 28 enemy equipment cards costing 5 or 6 were removed; no campaign item cap
  allowed them. Raising `w3` to item level 3 / cost 4 and `c3` to item level
  3 makes all remaining 608 enemy equipment cards reachable in a random pool
  or a fixed deck. Random pools also skip tokens, `elite` cards and `flags: 0` cards.
- Non-fixed level-2/3 faction armors were capped at +1.5 CV (level 2) and
  +2.0 CV (level 3) by durability; under-budget Balance armors with margin
  ≤ +1.0 CV gained +1 durability; 14 Balance equips at ≤ -0.5 CV lost 1
  cost; three level-4 Balance monster outliers were trimmed.
- Mean raw CV minus printed cost for level-2/3 equipment: armor War 1.34,
  Fortune 1.24, Balance 1.11, Nature 1.20, Chaos 1.07; equip War 0.60,
  Fortune 0.33, Balance 0.24, Nature 0.43, Chaos 0.25. Level-2/3/4 enemy
  monster means stay within 0.34 CV of each other.
- Neutral enemy items keep their flexibility premium (mean armor -0.04,
  equip -0.93 CV); authored fixed-encounter cards were left unchanged.

### Randomness decisions (2026-12-19)

RNG is kept only where it creates variety the player can see or plan around:

- **Card draws and opening hands are seeded.** Both decks use one seeded
  Fisher-Yates shuffle, and every opening hand always has 2 monsters and 2
  items, so a draw cannot leave a side without a body or an item. The first
  campaign fight uses the starter's fixed opening picks.
- **Retry is deterministic.** A campaign battle uses the shared
  `CampaignSession.battle_seed(run.seed, node)` helper for both the enemy
  deck and the shuffle. Retrying a lost encounter gives
  the same enemy roster and draw order, so a loss can be learned instead of
  rerolled. Training battles use a fresh seed each launch.
- **Enemy pool decks are scouted.** Skirmish pools still draw a seeded
  subset of legal monsters and capped items, but the route screen and the
  recruit draft header list the exact enemy creatures and items before the
  player enters the next fight. The roster stays fixed for that save and node.
- **Neutral gear has a fixed cadence.** Neutral gear fills the third draft
  slot every fifth draft (run nodes 3, 8, 13 and 18, four offers per run)
  instead of a 25% chance roll. Faction offers are still seeded and
  previewable across all five tabs with a two-copy deck limit; the seed only
  picks which cards are offered.
- **Retired consume powers are gone.** `chance`, `entangle`, `swap` and the
  duplicate `draft` alias had no cards in `cards.json`; their engine branches,
  AI scoring, metadata, icons and tests were removed on 2026-12-24. See
  `DESIGN_ARCHIVE.md`. Seeded RNG now serves only deck draws, pool draws and
  enemy pool choices.
- **Cosmetic randomness has no gameplay effect.** Card art, battle effect
  particles, sound pitch and title backdrop use local random values; token
  ids only get a seeded unique suffix. Neither changes stats, targets or
  turn order.

## Enforced rules (player pool only)

Checked by `test_player_pool_design_rules` in CI:

- **Dominance**: no pair `(a, b)` where `a` shares a faction with `b`
  (dual-faction cards count as both parents; either side neutral `all` also
  counts), `a.cost ≤ b.cost`, chassis ≥, effects ⊇, and at least one strict.
  Pairs with no shared faction are exempt (faction chassis identities differ
  by design).
- **Clones**: no two cards with the same full `kind_list` and identical type,
  cost, stats, attack powers and effect map.
- **Rarity floor**: `rarity`/`epic` monsters, equips and armors carry ≥ 2
  non-attack effects. Consumes are exempt (one-shot identity).
- **Chassis bands** (player monsters): hp within `(4,4) (3,4) (5,5)
  (6,6) (7,7) (8,10)` for cost 1–6; attack within `1 / 1–3 / 1–2 / 1–3 /
  1–2 / 1–5`. The cost-6 HP range is 8–10 so the five faction finishers can
  each have their own stat spread. Armor durability 1–6; equip attack 0–3.
- **Effect budget**: Σ canonical effect values ≤ `max(4, cost + 2)`
  (non-consumes). Presence-only keywords count once, whatever number is
  stored.
- **Effect cost**: effective crystal cost (see `EFFECT_COST_DESIGN.md`)
  may not exceed printed cost by more than the legacy tolerance (+1.5 CV).
  The price table is `godot/data/effect_costs.json`.
- **Presence-only text**: keywords in `effect_costs.json → presence_only`
  (`aggro`, `breaker`, `cautious`, `counter`, `disease`, `disarm`,
  `drain_crystal`, `fear`, `immunity`, `onslaught`, `reach`, `regenerate`,
  `spoils`, `stealth`) print no
  number on player cards; the engine ignores the stored number and the
  cost model counts them once. The tests read the set from the table,
  not a second hardcoded list.
- **Kits**: every non-consume keyword is inside the card's data-derived
  faction kit ∩ `REAL_PASSIVES` (monsters additionally stay on their own
  faction's monster keywords; dual-faction monsters may use the union of both
  parent monster kits).
- **Starters are sacred**: cards listed in `battle_setup.json`'s player
  deck keep their simple one-keyword teaching text.

## Editing cards

`godot/data/cards.json` is canonical: edit it directly. The player pool was
built once from the original legacy CSV with a documented balance pass
(phantom passives restored, out-of-kit keywords re-picked, rarity floor
filled, dominance/clone repairs, and the documented cost-fix pass: five
over-budget and thirteen under-budget cards). That
one-time exporter and its override files are gone; do not add a second
source or regenerate cards from legacy CSVs.

A follow-up on 2026-12-19 tightened player gear prices: seven neutral items
at -1.5 CV (`26004`, `26013`, `26024`, `36006`, `36015`, `36018`, `36026`)
and Balance Medusa Shield (`23022`) dropped 1 cost; three neutral cards
(`26012`, `36004`, `36013`) stay at -1.5 CV because the lower cost would
create strict dominance; War Battle Axe (`31022`), Fortune Feather Cap
(`22013`), Nature Hammer (`34020`) and Nature Hunters Bow (`34009`) went
from cost 2 to 3, and War Molten Crossbow (`31030`) from 3 to 4 so it does
not dominate Battle Axe.

After an edit, run:

```sh
python3 godot/tools/checks/effect_cost_audit.py
make godot-test
```

`test_player_pool_design_rules`, `test_effect_cost_table_and_binary_cost_text`
and `test_all_non_consume_cards_use_active_keywords` reject any edit that
breaks the rules above. `test_every_known_power_is_used_by_a_card` rejects
unused or retired power names; put removed designs in `DESIGN_ARCHIVE.md`.
The enemy cleanup was one-time data maintenance: do not re-add consume-only
keywords to non-consume cards.

### War back-row pass (2026-12-20; partly rolled back 2026-12-21)

War keeps Melee as its identity (18 of 20 player monsters still carry Melee;
Admiral Eagle and Eagle Archer stay the two dedicated Ranged units), but its
melee line no longer sits idle in the back row while the front waits to die:

- **Reach melee** (`110041` Lost Explorer, `110061` Headless, `110091` Red
  Dragon, `110101` Twinaxe) can attack from slots 1-2. Lost Explorer,
  Twinaxe and Headless each trade one Melee point (2 -> 1) for Reach, so
  Charge, Thrash and Breaker still fire through Reach. Red Dragon trades
  Shield 1 for Reach to give Thrash 2 a protected back-row home. Long Spear
  (`31019`) now carries Reach (Thorns 1 · Rally 1 · Reach), so any War melee
  unit can gain the role through equipment.
- **Starter effect:** War's starter has two Reach melee monsters (Headless
  and Twinaxe) plus Long Spear, which replaces Short Sword in the starter
  item list, alongside the two dedicated ranged eagles. Eight of ten starter
  monsters remain melee-capable.
- **Draft effect:** Lost Explorer and Red Dragon bring the same formation
  choice to the draft pool, so Reach is not only an opening-deck trick.
- **Costs:** every changed card lands at +0.0 or +0.5 CV over printed cost
  (inside the +1.5 tolerance), keeps the effect budget, and introduces no
  clones or enforced dominance pairs. Lost Explorer, Twinaxe, Headless and
  Red Dragon sit at 3.0/3.0/3.0/4.0 effective CV for costs 3/3/3/4; Long
  Spear moves from 2.5 to 3.5 effective CV at cost 3.
- **Simulation check:** the 20-seed random-deck balance sim moved War from
  52.5% to 59.4% (still under Balance's 65.6%); the fixed melee-heavy deck
  rose from 37.5% to 66.3%. A full-mode War campaign bot run cleared 19/19
  battles. Follow-up campaign probes (2026-12-21, `PVE_ROGUELITE_PLAN.md`)
  link War's campaign clear lead mainly to Reach: the pass added Reach to five
  War player cards (seven total with Heavy Gloves and Obsidian Spear). With
  tie-fair draft picks, removing Reach from War's current player cards cut a
  50-run probe from 3 clears (war 3/10) to 1 (war 0/10); removing Rally left 1
  clear and fewer battle wins. The probes are directional and keep the pass's
  stat trades.

### War balance pass (2026-12-21)

Follow-up to the Reach/Rally probes in `PVE_ROGUELITE_PLAN.md`: War lost part of its
back-row and Rally edge while keeping its identity.

- **Reach trimmed:** Lost Explorer (`110041`) and Twinaxe (`110101`) lose Reach and get
  Melee 2 back (`Melee 2 · Charge 1`, `Melee 2 · Thrash 1`). Reach melee stays on
  Headless (`110061`) and Red Dragon (`110091`); Long Spear (`31019`), Heavy Gloves
  (`21004`), Obsidian Spear (`31031`) and Briar Oathkeeper (`190101`) still carry Reach.
  War's starter has one Reach monster (Headless) plus Long Spear.
- **Rally eased:** only four War cards keep Rally 2: Spiked Helmet (`21015`, now
  Magic 1 · Rally 2), Captains Shield (`21021`, Rally 2 · Shield 1) and the two starter
  eagles (Admiral Eagle `110071`, Eagle Archer `110191`). Every other War Rally card is
  Rally 1: Heavy Gloves (`21004`), Protector (`21027`), Ring of Mages (`31021`) and
  Excalibur (`31029`) drop to Rally 1; Ring of Poison (`31006`) is Thorns 2 · Rally 1;
  Combat Staff (`31013`) is Magic 2 · Counter · Rally 1. All sit inside the +1.5 CV
  tolerance, keep the effect budget, and pass the dominance, clone and rarity-floor
  rules.
- **Result:** the 50-run starter bot snapshot moved from 4/50 clears (all War) to 3/50
  clears (War 2, Fortune 1), and War's starter clear share fell from 4/10 to 2/10.
- **Mixed deck reward:** a battle deck with 4 or more second-faction cards (dual cards
  count once, neutral `all` never) starts every battle with +1 crystal. See
  `PVE_ROGUELITE_PLAN.md` and `GAME_DESIGN.md`.

### Two-faction bridge cards (2026-12-21, complete set)

The ten `190101`-`190110` cards are the complete two-colored player bridge set.
They answer two gaps: mixing a second faction was allowed but no card rewarded
it, and the cost-5 player monster tier had only Fortune's Lazydragon and
Chaos's Blue Dragon. Each bridge costs 5, has a 7 HP / 2 attack body, carries
three non-attack effects taken only from its two parent monster kits, and has
a `lore` paragraph that explains why the two factions joined and why the
combined role is worth five crystals.

| ID | Name | Factions | Body | Attack & effects | Role |
|---|---|---|---|---|---|
| `190101` | Briar Oathkeeper | War / Nature | 7 HP | Melee 2, Reach, Thorns 1, Regenerate | Back-row line-holder that sustains itself |
| `190102` | Thornwrit Oracle | Nature / Balance | 7 HP | Magic 2, Antimagic 1, Thorns 1, Regenerate | Durable anti-magic caster |
| `190103` | Ledger Sphinx | Balance / Fortune | 7 HP | Magic 2, Reflect 2, Mshield 1, Antimagic 1 | Self-protecting back-rank support |
| `190104` | Mirage Corsair | Fortune / Chaos | 7 HP | Ranged 2, Stealth, Drain Crystal, Demoralize 1 | Evasive raider that gains crystals on kills |
| `190105` | Cinderbrand Reaver | Chaos / War | 7 HP | Melee 2, Demoralize 2, Charge 1, Rally 1 | Shock bruiser that breaks and rallies lines |
| `190106` | Spoils Bombardier | War / Fortune | 7 HP | Ranged 2, Breaker, Charge 1, Drain Crystal | Armor-cracking gunner that pays crystals |
| `190107` | Bastion Justicar | War / Balance | 7 HP | Melee 2, Shield 1, Counter, Antimagic 1 | Durable anti-magic front liner |
| `190108` | Gilded Thornseer | Nature / Fortune | 7 HP | Magic 2, Reflect 1, Regenerate, Stealth | Hidden caster that reflects spells and heals |
| `190109` | Blightroot Behemoth | Nature / Chaos | 7 HP | Melee 2, Disease, Thorns 1, Regenerate | Disease bruiser that punishes attacks |
| `190110` | Entropy Magister | Balance / Chaos | 7 HP | Magic 2, Disarm, Disease, Mshield 1 | Disruptive caster that strips gear |

They cover all ten pairs of the five factions: each faction meets the other
four twice. All ten sit at +0.0 to +1.0 effective CV over printed cost
(Briar Oathkeeper +0.5, Thornwrit Oracle 0.0, Ledger Sphinx +1.0, Mirage
Corsair 0.0, Cinderbrand Reaver 0.0, Spoils Bombardier 0.0, Bastion Justicar
0.0, Gilded Thornseer +0.5, Blightroot Behemoth 0.0, Entropy Magister 0.0;
effect budgets 3/3/4/3/4/3/3/3/3/3). Rules for them:

- **Drafting:** a dual card appears in each parent faction's recruit tab (the
  existing `faction_id in kind_list` filter) and shares one two-copy limit.
  Pack opening caps cards at cost 4, so bridge cards are draft-only.
- **Balance checks:** dominance is enforced whenever two cards share a faction,
  so a dual card is compared against both parent factions. Clones use the full
  `kind_list`, so only cards with the same pair can clone each other. Keywords
  stay inside the union of the two parent monster kits.
- **UI:** `CardView` and `UnitView` draw a split rounded frame (first faction
  color left, second right), the type/name label reads `War / Nature`-style
  names, and right-click details add a `LORE` block. `BattleEngine` carries
  `lore` on card instances so battle popups show it too. The draft
  second-faction hint counts a dual card once as a card crossing the starter.
- **Art:** each card has a unique key and SVG; the art generator matches dual
  records to both faction tints and custom palettes/environments for the ten
  keys. Total art keys: 191.


### War formation package (2026-12-22)

Four rare War cards add a way to break enemy formation, a sacrifice payoff
and a melee follow-up. The package keeps War melee-first (all three new
monsters have Melee 2) and uses three new presence-only keywords:

| ID | Name | Type | Cost | Chassis | Text | Role |
|---|---|---|---|---|---|---|
| `110211` | Dread Vanguard | Monster | 3 | 5 HP | Melee 2 · Fear · Demoralize 1 | Front-line bruiser that pulls a fragile back-row unit forward |
| `110221` | Shieldwall Veteran | Monster | 3 | 5 HP | Melee 2 · Shield 1 · Aggro | Durable front liner that draws enemy ranged fire |
| `110231` | Bloodied Champion | Monster | 4 | 6 HP | Melee 2 · Thrash 1 · Onslaught | Cleanup attacker that chains kills |
| `21030` | Trophy Plate | Armor | 3 | 4 durability | Spoils · Rally 1 | Formation armor that turns sacrifices into board damage |

- **Fear** (1.0 CV, presence-only): once per battle per unit. When a living
  attacker's Melee attack leaves its target alive, swap the enemy front unit with the occupied
  enemy back-row slot that has the lowest current HP (tie: lower slot index).
  It resolves after Thrash and Trample. A lethal hit or an empty back row does
  not consume Fear.
- **Onslaught** (1.5 CV, presence-only): once per round per unit. When a Melee
  attack kills its target, the attacker immediately makes one more Melee attack
  against the enemy front. `prepare_attack_auras` clears the flag at the start
  of each attack phase; the extra attack is not recursive.
- **Spoils** (1.0 CV, presence-only): when the owner sacrifices a card, each
  living unit with Spoils deals 1 damage to the enemy front. Damage uses the
  `others` path with no source (ignores Shield, Mshield, Reflect, armor and
  Warding). A carrier that is itself the sacrificed board unit does not
  trigger; the forced empty-board penalty does not trigger Spoils either.
- **Card rules:** all four are rare with two non-attack effects; effective CV
  stays within +1.5 of printed cost. Art keys `dread_vanguard`,
  `shieldwall_veteran`, `bloodied_champion` and `trophy_plate` are generated by
  the same art generator, bringing the total to 191 keys.

## Known exemptions, documented on purpose

- **Color-vs-color dominance** (~70 pairs): two different factions' cards
  with no shared faction are different identities, not two choices inside one
  deck. Pairs that share a faction (including dual-faction cards) are enforced.
- **Faction variants** (Plain Clothes × 5 etc.): same chassis and cost
  across colors with the color's own keyword — that *is* the faction
  rule, not a clone (clones are same-faction only).
- **Consume values** are exempt from the effect budget: one-shots are
  tuned as whole packages (`Shuriken` = Silence 2 + Disease All 1).
- **Enemy pool**: outside the player balance rules — boss cards included —
  but every non-consume keyword must be active for the card type and every
  equip must keep at least one usable power.

## Validation

```bash
python3 godot/tools/checks/effect_cost_audit.py   # effect cost report
make godot-test                            # GUT suite incl. design rules
```

`BattleContent.validate_content` also checks every card's `power_list`: it must
be an array of objects with only `name`, `value`, `target_type` and `type`.
The name must be in `BattleContent.KNOWN_POWERS` (the same 46 names in
`KeywordSymbols.KEYWORDS`; a GUT test keeps the two lists in parity), `value`
must be a nonnegative integer, `type` must be `active` or `passive`, and
`target_type` must be empty, `own`, `enemy` or `all`. Unknown or malformed
power entries fail startup validation and GUT tests. `check_godot_sanity.py`
reads `KNOWN_POWERS` from `battle_content.gd`, checks the same field rules in
`cards.json`, and also requires at least one dual-faction player card for every
pair of the five factions.
