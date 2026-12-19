# Card Design Rules — Monster Battle CCG

How the card pools are built, what "balanced" means here, and which rules
the tools enforce. Source of truth for stats remains
`archive/legacy_lua/csv_data/all_card_config.csv`; this document describes the Godot-side
export that turns it into playable pools.

Tools:

- `python3 godot/tools/export_cards.py` — regenerates both pools and
  **fails the build** if any rule below is broken.
- `python3 godot/tools/effect_cost_audit.py` — reports effective crystal
  costs and over/under-budget cards from `godot/data/effect_costs.json`.
  Shared cost math lives in `godot/tools/effect_cost.py` (used by the
  exporter and audit; also defines `upgrade_cost`).
- `godot/tools/card_overrides.json` — hand-curated escapes (pool moves,
  full power rewrites, hp/cost tweaks) applied by the exporter.
- `godot/tests/test_content.gd::test_player_pool_design_rules` and
  `::test_effect_cost_table_and_binary_cost_text` — re-check the
  committed JSON and card text in CI, independently of the exporter.
- `godot/docs/EFFECT_COST_DESIGN.md` — the effect price table, chassis
  values, dynamic-upgrade formula, and audit decisions.
- `godot/docs/FINISHER_DESIGN.md` — crystal-economy probe, why the player
  finisher tier is cost 6 (not 7), and the implemented per-faction 6-cost
  finishers with their distinct stat spreads.

## The design principles

These came out of the design review (user requirements + the repo's own
`archive/legacy_lua/docs/FACTION_IDENTITY.md` / `archive/legacy_lua/docs/BALANCE_AUDIT.md`):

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
   its own cards already use (see the keyword pools in
   `archive/legacy_lua/docs/FACTION_IDENTITY.md`), so decks read as colors. Cross-color
   comparisons are identity comparisons, not pick-abilities — enforced
   rules stop at same-faction plus neutral.
5. **Text must be real.** A player card only ever prints keywords the
   engine actually reads for units/items (the `REAL_PASSIVES` whitelist in
   `tools/export_cards.py`). `cleave` and `flying` are never read anywhere;
   `heal`, `chance`, `draft`, `silence`, `entangle`, `swap`, `crystal`,
   `damage*`, `destroy`, `unsummon` only resolve on the **consume** path —
   player units/equipment never carry them. (Notable finding: the original
   CSV puts phantom keywords on dozens of level-1 cards, e.g. an
   "Healing Flute" whose heal did nothing — the export re-picks them.)
6. **Enemies and bosses may break the rules.** The enemy pool keeps the
   original data untouched, phantoms included: it is allowed to be unfair.

## The two pools

| File | Contents |
|---|---|
| `godot/data/cards_player.json` | level-1 cards with `flags=1` — the draftable player pool (440 cards) |
| `godot/data/cards_enemy.json` | every level > 1 card, the three scripted tokens, and the three `flags=0` tutorial/boss cards (1,162 cards) |

- `flags=0` cards — Triglodite Brute `119001`, Gerbip king `149018`,
  Vibranium Armor `21901` — are the designed rule-breakers
  (`archive/legacy_lua/docs/BALANCE_AUDIT.md`): glass cannon, multi-attack boss, dur-99
  armor. They stay out of the player pool.
- The loader (`content_loader.gd::load_game_content`) merges both files
  into one id → card dictionary and tags every card with `pool`.
  `BattleEngine.validate_content` rejects any player deck that references
  an enemy-pool card.
- Tokens (`tok_sapling`, `tok_whelp`, `tok_wraith`) are enemy-pool; the
  engine summons them by id.

## Enforced rules (player pool only)

Checked by the exporter **and** `test_player_pool_design_rules` in CI:

- **Dominance**: no pair `(a, b)` where `a` is same-faction as `b` (or
  either side is neutral `all`), `a.cost ≤ b.cost`, chassis ≥, effects ⊇,
  and at least one strict. Color-vs-color pairs are exempt and only
  reported by the exporter (faction chassis identities differ by design).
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
  cost model counts them once. The exporter derives its set from the
  table, not a second hardcoded list.
- **Kits**: every non-consume keyword is inside the card's data-derived
  faction kit ∩ `REAL_PASSIVES` (monsters additionally stay on their own
  faction's monster keywords).
- **Starters are sacred**: cards listed in `battle_setup.json`'s player
  deck are never rewritten by the repair pass (their simple one-keyword
  text is the teaching material).

## How the export pass works

Order of operations in `tools/export_cards.py`:

1. Build cards from the CSV (kind bits, tints, power lists) and assign
   pools (`level == 1 && flags != 0` → player).
2. Derive `DATA_KITS[(faction, type)]` from the unmodified CSV — a card
   may only ever roll keywords its faction already uses on that card type
   somewhere in the official data.
3. **Restore phantom passives**: non-attack powers rolled value 0 are
   engine no-ops that still print; player non-consumes get value 1.
   (Consumes keep 0: `destroy`/`unsummon` are binary, and the text renders
   without a number.)
4. **Normalize kits**: replace any keyword outside the real kit with a
   free kit keyword at value 1 (the old text did nothing, so this is a
   strict improvement).
5. **Rarity floor**: add kit keywords to rarity/epic cards below 2 effects.
6. **Repair**: resolve enforced dominance/clones by re-picking effects —
   name swaps first, then value ±1, then (for equal-chassis twins) a
   two-card move that rewrites both cards to disjoint sets. Only
   non-attack effects are touched; attack powers, hp and cost never change.
7. Apply `card_overrides.json` (pre-repair entries), then post-repair
   overrides (`"post": true`), regenerate descriptions (presence-only
   keywords print no number on player cards), then validate — chassis
   bands, rarity floor, kits, dominance, clones and effective cost must
   pass or any violation exits non-zero before a byte is written.

## Overrides schema

```json
{
  "36014": { "pool": "enemy" },
  "31016": { "powers": [["disease", 2], ["rally", 1]] },
  "21002": { "hp": 3, "cost": 2, "attack": { "melee": 2 }, "quality": "rare" },
  "32030": { "post": true, "cost": 3 }
}
```

- `pool` — move a card between pools (applied before the balance pass).
- `powers` — full replacement list of `[name, value]` pairs (attacks are
  kept unless listed).
- `hp`, `cost`, `quality`, `attack` — targeted stat edits (`attack` sets
  the value of an existing attack power).
- `post` — apply this entry after the repair pass instead of before it.
  Use it for cost/staleness fixes that would otherwise disturb repair's
  equilibrium and rewrite unrelated cards. Validation still runs after
  post entries.

The exporter still validates after overrides, so a hand edit cannot break
a rule.

## Known exemptions, documented on purpose

- **Color-vs-color dominance** (~70 pairs): two different factions' cards
  are different identities, not two choices inside one deck. Reported by
  the exporter, not enforced.
- **Faction variants** (Plain Clothes × 5 etc.): same chassis and cost
  across colors with the color's own keyword — that *is* the faction
  rule, not a clone (clones are same-faction only).
- **Consume values** are exempt from the effect budget: one-shots are
  tuned as whole packages (`Shuriken` = Silence 2 + Disease All 3).
- **Enemy pool**: no rules at all — original data, boss cards included.

## Regenerating

```bash
python3 godot/tools/export_cards.py   # from the repo root; writes both JSONs
make godot-test                       # CI: GUT suite incl. design rules
```
