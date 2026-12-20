# Card Design Rules — Monster Battle CCG

How the card pools are built, what "balanced" means here, and which rules
the tests enforce. The single source of truth is `godot/data/cards.json`;
edit that file directly.

Tools:

- `godot/data/cards.json` — the single canonical card database (440 player
  cards, 1,117 enemy cards), each card tagged with its `pool`.
- `python3 godot/tools/checks/effect_cost_audit.py` — reports effective crystal
  costs and over/under-budget cards from `godot/data/effect_costs.json`.
  Shared cost math lives in `godot/tools/checks/effect_cost.py` (also defines
  `upgrade_cost`).
- `godot/tests/unit/test_content.gd::test_player_pool_design_rules` and
  `::test_effect_cost_table_and_binary_cost_text` — enforce the rules and
  cost checks on the committed JSON in CI. `::test_all_non_consume_cards_use_active_keywords`
  keeps consume-only and inactive keywords out of every non-consume card.
- `godot/docs/EFFECT_COST_DESIGN.md` — the effect price table, chassis
  values, dynamic-upgrade formula, and audit decisions.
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
   carries keywords the engine can resolve for its card type. `cleave` and
   `flying` are inactive; `heal`, `heal_all`, `chance`, `draft`, `silence`,
   `entangle`, `swap`, `damage*`, `destroy`, `unsummon` and `disease_all`
   only resolve on the **consume** path. Disease is live: Diseased units
   get -1 Melee, Ranged and Magic strength for 2 rounds (`immunity` blocks
   it). Player units/equipment never carry consume-only keywords
   (`REAL_PASSIVES` whitelist), and the enemy pool was cleaned of phantom
   consume-only/inactive keywords too (see below).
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
   keyword has no cards. Battle randomness outside card effects is limited
   to seeded deck draws and enemy pool draws (see Randomness decisions).

## The two pools

| File | Contents |
|---|---|
| `godot/data/cards.json` | single canonical database: 440 `pool: "player"` cards (level 1; 99 monsters, 326 equipment, 15 consumes) and 1,117 `pool: "enemy"` cards (509 monsters, 307 equips, 301 armors: levels 2+, three scripted tokens, three `flags: 0` tutorial/boss cards, and 35 plain armors with durability but no powers) |

- `flags=0` cards — Triglodite Brute `119001`, Gerbip king `149018`,
  Vibranium Armor `21901` — are the designed rule-breakers from the original
  balance audit: glass cannon, multi-attack boss, dur-99 armor. They stay
  out of the player pool and out of random enemy pools.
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
  is a scripted token, a `flags: 0` boss/rule-breaker, or a level 2–8
  upgraded copy of an existing player card. None were added to the player
  pool in the 2026-12-19 pass: they would duplicate names and break the
  level-1 player balance rules. Player decks still reject enemy-pool cards.
- **Enemy cleanup:** enemy non-consume cards no longer carry consume-only or
  inactive keywords. This removed 185 phantom power entries from 177 cards.
  Seventeen equipment cards had no stats or usable powers left and were
  deleted; the armor cards affected by the cleanup keep their durability.
  The cleanup does not change any art key, boss card or encounter deck.

### Enemy balance pass (2026-12-19)

Enemy cards stay outside the player dominance, clone, rarity and cost rules,
but their factions were pulled closer together:

- 28 enemy equipment cards costing 5 or 6 were removed; no campaign item cap
  allowed them. Raising `w3` to item level 3 / cost 4 and `c3` to item level
  3 makes all remaining 608 enemy equipment cards reachable in a random pool
  or a fixed deck. Random pools also skip tokens and `flags: 0` cards.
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
- **Unused consume RNG stays isolated.** `chance`, `entangle` and `swap`
  are consume-only legacy effects with no cards in `cards.json`; their
  seeded branches remain for replay determinism if content ever uses them.
- **Cosmetic randomness has no gameplay effect.** Card art, battle effect
  particles, sound pitch and title backdrop use local random values; token
  ids only get a seeded unique suffix. Neither changes stats, targets or
  turn order.

## Enforced rules (player pool only)

Checked by `test_player_pool_design_rules` in CI:

- **Dominance**: no pair `(a, b)` where `a` is same-faction as `b` (or
  either side is neutral `all`), `a.cost ≤ b.cost`, chassis ≥, effects ⊇,
  and at least one strict. Color-vs-color pairs are exempt (faction
  chassis identities differ by design).
- **Clones**: no two same-faction cards with identical type, cost, stats,
  attack powers and effect map.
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
  `drain_crystal`, `immunity`, `reach`, `regenerate`, `stealth`) print no
  number on player cards; the engine ignores the stored number and the
  cost model counts them once. The tests read the set from the table,
  not a second hardcoded list.
- **Kits**: every non-consume keyword is inside the card's data-derived
  faction kit ∩ `REAL_PASSIVES` (monsters additionally stay on their own
  faction's monster keywords).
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
breaks the rules above. The enemy cleanup was one-time data maintenance:
do not re-add consume-only or inactive keywords to non-consume cards.

## Known exemptions, documented on purpose

- **Color-vs-color dominance** (~70 pairs): two different factions' cards
  are different identities, not two choices inside one deck. Not enforced.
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
