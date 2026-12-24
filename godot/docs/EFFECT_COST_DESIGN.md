# Effect Cost Design — Crystals, Extra Effects, and Dynamic Upgrades

This document fixes the crystal value (CV) of every extra effect a unit or
item can carry. It answers two questions:

1. What does an extra keyword point cost in crystals?
2. How should a card upgrade be priced without a hardcoded graph of levels?

The machine-readable source is `godot/data/effect_costs.json`. Shared
math lives in `godot/tools/checks/effect_cost.py` (`build_cv`, `effective_cost`,
`card_price`, `upgrade_cost`), imported by
`godot/tools/checks/effect_cost_audit.py`. The GUT test
`test_effect_cost_table_and_binary_cost_text` checks the player cards in
`godot/data/cards.json` and their text against the table.

## Decisions in one minute

- **The table is priced in crystals, with half-crystal steps.** Values in
  `effect_costs.json` are CV: `0.5` = half a crystal, `1.0` = one crystal.
- **All prices are `ceil`-rounded crystals.** A card's build price for its
  chassis + effects is `ceil(total CV)`. A 3/3 melee body is 3 CV and a
  3-cost card.
- **Thorns 1 costs +0.5 CV, so adding it alone adds +1 crystal.** Thorns 2
  costs +1.0 CV, so it adds +1 crystal total, not +2. Worked example:
  3/3 melee at 3 crystals → Thorns 1 totals 3.5 CV → 4 crystals;
  Thorns 2 totals 4.0 CV → 4 crystals; Thorns 3 totals 4.5 CV → 5 crystals.
- **Presence-only keywords cost once, not by their stored number.**
  `counter`, `breaker`, `reach`, `immunity`, and the other keywords in
  `effect_costs.json → presence_only` count as a single effect in cost
  math, and player card text prints no number next to them. A stored value
  of 2 or 3 is legacy label data that the engine ignores; it must not look
  like extra value.
- **Dead or negative effects cost 0 CV until they become real.** `cautious`
  is 0 (a drawback). `disease` is implemented and costs 0.5 CV
  (presence-only): Diseased units get -1 Melee, Ranged and Magic strength
  for 2 rounds, and Demoralize does not activate while Diseased; Heal/Heal All
  removes Disease first, then heals HP.
- **Dynamic upgrades pay `ceil(new CV) - ceil(old CV)`.** This telescopes,
  so upgrading Thorns 1 → 2 then 2 → 3 costs the same as jumping to 3
  directly. Rounding headroom is kept; there is no sequential-upgrade
  discount.
- **Existing pool tolerance is +1.5 CV over printed cost.** Five cards
  exceeded it and were fixed (see below). The audit and GUT test fail if
  any player card goes over again.

## Effect price table

CV is per point for scaling keywords and a flat price for presence-only
keywords. `scales: true` means `CV × value`; `scales: false` means one
payment of `CV` when present, whatever the stored number says.

| Keyword | CV | Scales | Why this price |
|---|---:|---|---|
| `thorns` | 0.5 / pt | yes | Each melee hit bounces 1 damage. Same price as 1 HP or 1 Shield. |
| `shield` | 0.5 / pt | yes | Absorbs 1 melee/ranged damage. |
| `mshield` | 0.5 / pt | yes | Absorbs 1 magic damage. |
| `rally` | 0.5 / pt | yes | +1 melee/ranged to allied units when their side attacks (until that side's next attack phase). |
| `demoralize` | 0.5 / pt | yes | -1 melee/ranged to enemy units when its side attacks; Disease blocks activation while Diseased but does not clear an active one. |
| `antimagic` | 0.5 / pt | yes | -1 magic to enemy units this round. |
| `charge` | 0.5 / pt | yes | +value melee/ranged on the first attack only. |
| `thrash` | 0.5 / pt | yes | Splash to the front-most back-row unit after melee. |
| `boost` | 0.5 / pt | yes | Adds its value to the holder's armor. |
| `reflect` | 1.0 / pt | yes | Reduces magic damage and hurts the caster. Double Thorns because it also cuts the hit. |
| `trample` | 1.0 / pt | yes | Hits every enemy back-row unit after a front melee hit. |
| `breaker` | 0.5 flat | no | Niche armor interaction (1.5× armor damage). |
| `aggro` | 0.5 flat | no | Redirects enemy ranged; ties go to the first Aggro unit in slot order. Often a downside on a fragile holder. |
| `stealth` | 0.5 flat | no | Back row avoids ranged targeting; conditional. |
| `counter` | 1.0 flat | no | Returns half the incoming melee hit, rounded up. |
| `reach` | 1.0 flat | no | Back-row melee can attack; unlocks a role rather than a number. |
| `disarm` | 1.0 flat | no | On a hit removes armor/equipment; swing effect, dead vs no items. |
| `drain_crystal` | 1.0 flat | no | +1 crystal per kill only; stored values are ignored. Snowballs if unanswered, so never scale it or drain the enemy pool. |
| `immunity` | 1.0 flat | no | Blanket protection from consume targeting and four statuses. |
| `regenerate` | 1.0 flat | no | Survives one lethal hit at 1 HP per battle; once only and still removable. |
| `disease` | 0.5 flat | no | Diseased units get -1 Melee, Ranged and Magic strength for 2 rounds; Demoralize does not activate while Diseased, and Heal/Heal All removes Disease first. |
| `fear` | 1.0 flat | no | Once per battle, a surviving Melee hit swaps the enemy front with the lowest-current-HP back-row unit. |
| `onslaught` | 1.5 flat | no | Once per round, a Melee kill grants one immediate extra Melee attack against the enemy front. |
| `spoils` | 1.0 flat | no | When the owner sacrifices a card, each living Spoils unit deals 1 damage to the enemy front, ignoring Shield and armor. |
| `crystal` | 1.0 / pt | yes | Used by enemy gear and Dragon's Tear: +1 extra crystal when the card is sacrificed from hand (items/armor); no effect while equipped. |
| `cautious` | 0.0 flat | no | Drawback: turns off the holder's own Thorns and Counter for the round. |

Notes:

- `reflect` is priced at 1.0 because the 2026 balance pass made it a
  deterministic partial bounce (`min(damage, reflect)`); a caster's
  `mshield` can still reduce it.
- `regenerate` starts at 1.0, not 2.0. It saves a body once, but does not
  stop removal, silence, or consume cards, and only fires once per battle.
  If simulations show it overperforming, raise it centrally in
  `effect_costs.json` and re-run the audit.
- Consume cards are **outside this table**: one-shot spells are tuned as
  whole packages (damage/silence/destroy/etc.). The audit and upgrade
  formula skip `type: consume`.
- Retired powers live in `DESIGN_ARCHIVE.md`. Crystal Drain and similar
  enemy-crystal denial or value-scaled drain designs were too strong and must
  not return; the live `drain_crystal` stays at +1 crystal on a kill.

## Chassis value

A card's total CV is chassis CV plus effect CV. Chassis values are in
`effect_costs.json → chassis`:

| Card type | Chassis CV |
|---|---|
| Monster | `0.5 × (HP + attack)` |
| Armor | `0.5 × durability + 0.5 × attack` |
| Equip | `1.5 + 0.5 × attack` |

- **Monster:** a 3/3 melee body is `0.5 × (3 + 3) = 3.0 CV`. One attack
  point and one HP are both half a crystal. A 5/2 body is 3.5 CV.
- **Armor:** durability 4 is 2.0 CV. Attack powers on armor (Melee, Ranged
  or Magic) are worth 0.5 CV per point, the same as equip attack; the engine
  merges item attack powers on armor, so they count. Durability 3 with
  Melee 2 is `1.5 + 1.0 = 2.5 CV`. Effects are added on top; armor gets no
  free effect slot.
- **Equip:** the 1.5 base pays for occupying an item slot and attaching to
  any unit; each attack point is 0.5 CV. A 1-attack weapon with a 0.5 CV
  effect totals `1.5 + 0.5 + 0.5 = 2.5 CV`.
- **Consumes:** not priced by this formula.

## Worked example: Thorns on a 3-crystal 3/3

Chassis CV = `0.5 × (3 + 3) = 3.0`. Effect CV = `0.5 × thorns value`.

| Card | Total CV | `ceil(total CV)` | Cost vs vanilla |
|---|---:|---:|---:|
| 3/3 melee | 3.0 | 3 | — |
| 3/3 melee, Thorns 1 | 3.5 | 4 | +1 |
| 3/3 melee, Thorns 2 | 4.0 | 4 | +1 |
| 3/3 melee, Thorns 3 | 4.5 | 5 | +2 |
| 3/3 melee, Thorns 4 | 5.0 | 5 | +2 |
| 3/3 melee, Thorns 1 + Shield 1 | 4.0 | 4 | +1 |

So "+1 crystal for Thorns 1" is correct as a standalone upgrade. "Thorns 2
is +2 crystals" is not: two Thorns points are 1.0 CV, which fits in the
same one-crystal increment. A second half-crystal effect (Shield 1) can
join Thorns 1 inside that same +1 because the total is 1.0 CV.

## Dynamic upgrades instead of hardcoded levels

The earlier card system hardcoded chains of `next_card_id` cards. The level
chains are legacy content; this pass does
not rewrite that system, but defines the pricing rule that replacement
upgrades must use.

For a card state with chassis CV `C` and effect CV `E`:

```
total_cv(state) = C(type, hp, attack) + E(effects)
card_price(state) = ceil(total_cv(state))          # crystals, half rounds up

upgrade_cost(old_state -> new_state)
    = max(0, card_price(new_state) - card_price(old_state))
```

- Upgrade steps are data, not card IDs: `+1 HP`, `+1 attack`, `thorns +1`,
  `add shield 1`, etc. Each power in the new state is priced from
  `effect_costs.json`.
- A 3/3 melee (3 CV, price 3) upgraded with Thorns 1: new price `ceil(3.5)`
  = 4, so the upgrade costs 1 crystal.
- Thorns 1 (price 4) → Thorns 2 (price 4): upgrade costs 0 crystals. The
  half-crystal was already paid by rounding up. This is intentional
  headroom, not a discount loop: the total spent is still 4, and a direct
  jump to Thorns 2 also costs 1 over vanilla.
- All upgrades telescope: `Σ price(new) - price(old) = final price -
  initial price`. No sequence of small steps can reach a cheaper final
  price than a direct upgrade.
- If a card starts from a legacy printed cost that differs from
  `ceil(total_cv)`, the delta formula still works and preserves the legacy
  price anchor. Only future changes are charged.

Migration plan when dynamic upgrading is implemented:

1. Keep the existing `level` field for display/filtering; it no longer
   creates a new card row per level.
2. Store upgrade options as data on the base card (`add/raise` effect,
   `hp +1`, `attack +1`); compute the crystal price from this table.
3. Remove `next_card_id` chains from the legacy upgrade data only after
   the new upgrade UI reads the data-driven options.
4. Re-run the audit when any effect CV changes; the table stays the single
   price source for both new cards and upgrades.

## Existing pool audit

Legacy cards predate this table. To audit them without rewriting the
whole pool, the audit subtracts a **1.5 CV legacy monster discount** from
monster build CV (the old pool priced monster bodies about 1.5 CV below
the raw stat formula; average difference is now +0.06 CV). Armor and
equipment use the formulas above unchanged. The table's
`legacy.over_tolerance` allows up to **+1.5 CV** over printed cost before
a card fails the audit; the effect-cost audit and GUT test enforce the same limit.

Audit result after the fixes below (player pool, non-consume):

- Monsters: 99 cards, mean +0.06 CV, median 0.00, 0 over, 0 under tolerance.
- Armor: 157 cards, mean +0.11 CV, median 0.00, 0 over, 0 under tolerance.
- Equipment: 169 cards, mean +0.03 CV, median 0.00, 0 over, 0 under tolerance.
- All player cards are within ±1.5 CV of printed cost.

**2026-12-19 armor-attack, crystal and cost fixes:** `build_cv` now prices
Melee, Ranged and Magic powers on armor at 0.5 CV per point. Fifteen player
armors carry such powers and were undercounted by 0.5–1.0 CV before this
fix; the armor mean is +0.11 CV after the extra trims below. `crystal` was
added to the table for cards that give extra crystals when sacrificed
(mostly enemy gear, plus the Dragon's Tear consume). Player cost trims: `26004`, `26013`, `26024`, `36006`, `36015`,
`36018`, `36026` and `23022` cost 1 less; `26012`, `36004` and `36013` stay
at -1.5 CV because a lower cost would create dominance. Legacy discounts
were normalized: `31022`, `22013`, `34020` and `34009` went from cost 2 to
3, and `31030` from 3 to 4 so it does not dominate `31022`.

### Five cards fixed because they exceeded the tolerance

| Card | Before | Effective before | After | Effective after |
|---|---|---:|---|---:|
| `140131` Sabershark (Nature) | c6 9/5, Melee 5, Thorns 3 + Regenerate 1 | +2.0 | Thorns 2 + Regenerate 1 | +1.5 |
| `24028` Infectious Armor (Nature) | c3 durability 5, Thorns 4 + Regenerate 1 | +2.5 | durability 4, Thorns 3 + Regenerate 1 | +1.5 |
| `31022` Battle Axe (War) | c2 Melee 2 + Shield 1 + Counter 1 | +2.0 | Melee 1 + Shield 1 + Counter 1 | +1.5 |
| `32030` Molten Crossbow (Fortune) | c2 Ranged 3 + Counter 1 + Stealth 1 | +2.5 | cost 3, same powers | +1.5 |
| `34030` Molten Crossbow (Nature) | c2 Ranged 3 + Aggro 1 + Regenerate 1 | +2.5 | cost 3, same powers | +1.5 |

Why these were outliers: the earlier balance pass's rarity floor added a
second effect to cards that were already at the top of their cost, and a
few low-cost epic/rarity weapons carried attack 3 or 2 plus a second
effect. The effect-cost audit and GUT test reject any new player card
above the tolerance, so this cannot silently return.

These five fixes were applied after the dominance/clone repair pass and
are part of `godot/data/cards.json`. The GUT test checks dominance,
clones, kits, bands and cost on the current data. Only these five
non-consume player cards changed stats or effects in that pass; other
player card changes were descriptions (presence-only keywords no longer
print a number).

### Under-budget cards fixed in the cost pass

Thirteen cards were more than 1.5 CV below their printed cost. Seven had
their printed costs lowered. Five gained a small effect to use the unused
budget (`26004`, `26016`, `36006`, `36013`, `35018`). `25015` both lowered
its cost and normalized its stored Disease value from 2 to 1 so the
dominance check stays valid:

| Card | Type | Fix |
|---|---|---|
| `26004` Heavy Gloves | armor | c5, add Shield 2 |
| `25015` Spiked Helmet | armor | c4 -> c3, Disease stored value 2 -> 1 |
| `26015` Spiked Helmet | armor | c5 -> c4 |
| `26016` Fighting Gloves | armor | c4, add Regenerate 1 |
| `22022` Medusa Shield | armor | c5 -> c4 |
| `23022` Medusa Shield | armor | c5 -> c4 |
| `26022` Medusa Shield | armor | c6 -> c4 |
| `36006` Ring Of Poison | equip | c5, add Thorns 2 |
| `36012` Ebony Staff | equip | c5 -> c4 |
| `36013` Combat Staff | equip | c5, add Shield 1 |
| `35018` Poison Shot | equip | c4, add Ranged 1 |
| `36018` Poison Shot | equip | c5 -> c4 |
| `36021` Ring Of Mages | equip | c5 -> c4 |

The audit now reports `under=0` and `over=0` for every player type, and
`test_effect_cost_table_and_binary_cost_text` checks both limits.

### Reviewed and left alone on purpose

- **Disease cards** now use the live Disease effect at 0.5 CV
  presence-only: Diseased units get -1 Melee, Ranged and Magic strength
  for 2 rounds. The audit prices them with the other presence-only
  keywords.
- **Rarity/complexity**: rarity buys a second keyword, but it still pays
  CV. Cards already at the +1.5 tolerance should not get a third effect
  without raising cost or trimming another effect. The effect-budget rule
  (`sum canonical effect values <= max(4, cost + 2)`, checked by
  `test_player_pool_design_rules`) remains as a coarse guard; the CV
  check is the economic rule.

## Presence-only keywords: cost and text

The engine and UI already treat these keywords as presence-only:
`aggro`, `breaker`, `cautious`, `counter`, `disease`, `disarm`,
`drain_crystal`, `fear`, `immunity`, `onslaught`, `reach`, `regenerate`,
`spoils`, `stealth`.
`keyword_symbols.gd::NON_SCALING` also hides their numbers.

`effect_costs.json` owns the list in `presence_only` and marks each row
`scales: false`; `effect_cost.py::validate_table` rejects a mismatch. The
audit and GUT test read that list instead of keeping copies.

Decisions for this pass:

- **Cost:** the shared helper, effect-budget rule and cost validation
  count each presence-only keyword once, whatever stored value is present.
- **Player card text:** player card descriptions in `cards.json` omit the
  number for these keywords (`Counter · Shield`, not
  `Counter 2 · Shield`). The GUT test rejects any player description that
  prints a digit next to a presence-only keyword, or omits the keyword.
- **Stored data:** existing player `power_list` values stay as legacy
  label data (52 non-consume player cards have a stored 2 or 3; one
  consume card does too). Rewriting those numbers
  would change dominance comparisons that use stored values and cascade
  into a large repair pass; the engine never reads the number, so there
  is no gameplay reason to do that migration now. Enemy-pool cards stay
  outside this audit; their consume-only and inactive keywords were
  removed separately (see `CARD_DESIGN.md`).
- **Future migration:** if stored values are normalized to 1 later, run
  it as a balance pass with the simulator and audit together. Dominance
  and clone checks still compare stored numbers today (known follow-up).
- If a keyword later becomes scaling in the engine, update
  `effect_costs.json` (move it out of `presence_only`, set
  `scales: true`) and `keyword_symbols.gd::NON_SCALING`, plus the engine,
  then re-run the audit.

## Verification

From the repository root:

```bash
python3 godot/tools/checks/effect_cost_audit.py
make godot-test
```

The audit fails on any card with an effective cost over tolerance or a
missing effect-cost entry, and on a malformed cost table. The GUT test
`test_effect_cost_table_and_binary_cost_text` repeats the checks against
the cards in `godot/data/cards.json` and their text, including the worked
Thorns/upgrade example and chassis spot checks. The audit runs the same
self-check through `effect_cost.py` (`card_price`, `upgrade_cost`) before
reporting cards.
