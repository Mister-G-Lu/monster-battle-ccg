# Card Design Rules — Monster Battle CCG

How the card pools are built, what "balanced" means here, and which rules
the tests enforce. The single source of truth is `godot/data/cards.json`;
edit that file directly.

Tools:

- `godot/data/cards.json` — the single canonical card database (440 player
  cards, 1,145 enemy cards), each card tagged with its `pool`.
- `python3 godot/tools/effect_cost_audit.py` — reports effective crystal
  costs and over/under-budget cards from `godot/data/effect_costs.json`.
  Shared cost math lives in `godot/tools/effect_cost.py` (also defines
  `upgrade_cost`).
- `godot/tests/test_content.gd::test_player_pool_design_rules` and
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

## The two pools

| File | Contents |
|---|---|
| `godot/data/cards.json` | single canonical database: 440 `pool: "player"` cards (level-1 cards with `flags=1`) and 1,145 `pool: "enemy"` cards (levels 2+, three scripted tokens, three `flags=0` tutorial/boss cards, and 41 plain armors with durability but no powers: 26 cleaned here and 15 that were already plain) |

- `flags=0` cards — Triglodite Brute `119001`, Gerbip king `149018`,
  Vibranium Armor `21901` — are the designed rule-breakers from the original
  balance audit: glass cannon, multi-attack boss, dur-99 armor. They stay
  out of the player pool.
- The loader (`content_loader.gd::load_game_content`) reads `cards.json`
  into one id → card dictionary. Every card carries its `pool`, and
  `BattleContent.validate_content` rejects any player deck that references
  an enemy-pool card.
- Tokens (`tok_sapling`, `tok_whelp`, `tok_wraith`) are enemy-pool; the
  engine summons them by id.
- **Enemy cleanup:** enemy non-consume cards no longer carry consume-only or
  inactive keywords. This removed 185 phantom power entries from 177 cards.
  Seventeen equipment cards had no stats or usable powers left and were
  deleted; the armor cards affected by the cleanup keep their durability.
  The cleanup does not change any art key, boss card or encounter deck.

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

After an edit, run:

```sh
python3 godot/tools/effect_cost_audit.py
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
python3 godot/tools/effect_cost_audit.py   # effect cost report
make godot-test                            # GUT suite incl. design rules
```
